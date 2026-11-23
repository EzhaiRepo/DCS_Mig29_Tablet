"""Turn shipped update ZIPs into readable source folders under packs/ (one folder per ZIP).

    python -I tools/unpack_packs.py update/MiGTablet-HUD-FPV-0.3.2.zip [more ZIPs...]

For every ZIP this writes packs/<Name>/ where <Name> is the ZIP name without "MiGTablet-" and
without its version number (so the folder keeps its name when the version goes up):

  pack.json      the ZIP's manifest.json, with every payload reference that the ZIP itself
                 carries ("blobs/<sha256>") replaced by the readable file that holds it
                 ("src/...", "patches/...", "shared/..."). References to payloads that live in
                 another pack or in the setup stay "blobs/<sha256>" - those are dependencies.
  layout.json    ZIP file name pattern, entry order and timestamp, so build_packs.py can
                 reproduce the shipped ZIP byte for byte.
  README.txt     the pack's release notes (shipped inside the ZIP).
  src/<root>/<path>                  file records, at the path they are installed to
  src/<root>/<path minus ext>@<components>.<ext>   component variants of a file
  patches/<root>/<path>.op<N>[@<components>].txt   text inserted into a stock DCS file
  patches/<root>/<path>.reverse<N>.txt             old patch text used to undo older versions
  shared/<sha256>                    sharedPayloads (pieces other packs may need)

Binary payloads (DLL, EXE, textures, models, sounds) are not put in git. They go to
assets/<sha256> (git-ignored) and pack.json refers to them as "asset:<sha256>".
Every pack folder is self-contained: it holds its own copy of everything its ZIP holds,
even when another pack ships the same bytes. That keeps the mods separate.
"""
import hashlib
import json
import re
import sys
import zipfile
import zlib
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent
PACKS, ASSETS = ROOT / 'packs', ROOT / 'assets'
sys.path.insert(0, str(Path(__file__).resolve().parent))
from packformat import FORMATS, dump_manifest  # noqa: E402


def zlib_deflate(data, level):
    c = zlib.compressobj(level, zlib.DEFLATED, -15)
    return c.compress(data) + c.flush()


def is_text(data):
    if b'\0' in data[:65536]:
        return False
    try:
        data.decode('utf-8')
        return True
    except UnicodeDecodeError:
        return False


def folder_name(zip_name, version):
    stem = zip_name[:-4]
    stem = stem[len('MiGTablet-'):] if stem.startswith('MiGTablet-') else stem
    name = stem.replace('-' + version, '', 1) if ('-' + version) in stem else stem
    pattern = zip_name.replace(version, '{version}', 1) if version in zip_name else zip_name
    return name, pattern


def with_components(rel, comps):
    tag = '+'.join(comps) if comps else 'none'
    p = Path(rel)
    return str(p.with_name(f'{p.stem}@{tag}{p.suffix}')).replace('\\', '/')


def unpack(zpath):
    z = zipfile.ZipFile(zpath)
    raw = z.read('manifest.json')
    m = json.loads(raw)
    fmt = next((c for c in FORMATS if dump_manifest(m, c) == raw), None)
    assert fmt is not None, f'{zpath.name}: manifest.json is written in a format build_packs.py cannot reproduce'
    name, pattern = folder_name(zpath.name, m['version'])
    out = PACKS / name
    if out.exists():
        sys.exit(f'{out} already exists - remove it first if you really want to re-import {zpath.name}')
    names = set(z.namelist())
    given = {}  # blob -> local reference (first reference names the file)

    def place(blob, rel):
        if blob not in names:
            return blob  # lives in another pack or the setup: keep as dependency
        if blob in given:
            return given[blob]
        data = z.read(blob)
        h = blob.split('/', 1)[1]
        assert hashlib.sha256(data).hexdigest() == h, f'{zpath.name}: {blob} does not match its hash'
        if is_text(data):
            dest = out / rel
            assert dest.resolve().is_relative_to(out.resolve()), rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            assert not dest.exists(), f'name clash {rel}'
            dest.write_bytes(data)
            given[blob] = rel
        else:
            ASSETS.mkdir(exist_ok=True)
            (ASSETS / h).write_bytes(data)
            given[blob] = 'asset:' + h
        return given[blob]

    for f in m['files']:
        base = f"{f['root']}/{f['path']}"
        if 'blob' in f:
            f['blob'] = place(f['blob'], 'src/' + base)
        for i, o in enumerate(f.get('ops', [])):
            if 'blob' in o:
                o['blob'] = place(o['blob'], f'patches/{base}.op{i}.txt')
        for i, o in enumerate(f.get('legacyReverse', [])):
            if 'blob' in o:
                o['blob'] = place(o['blob'], f'patches/{base}.reverse{i}.txt')
        for v in f.get('variants', []):
            if 'blob' in v:
                v['blob'] = place(v['blob'], with_components('src/' + base, v.get('components')))
            for i, o in enumerate(v.get('ops', [])):
                if 'blob' in o:
                    o['blob'] = place(o['blob'], with_components(f'patches/{base}.op{i}.txt', v.get('components')))
    for s in m.get('sharedPayloads', []):
        if 'blob' in s:
            s['blob'] = place(s['blob'], 'shared/' + s['blob'].split('/', 1)[1])

    infos = z.infolist()
    for i in infos:
        assert (i.compress_type, i.create_system, i.external_attr) == (zipfile.ZIP_DEFLATED, 0, 0o600 << 16), \
            f'{zpath.name}: unexpected ZIP entry format for {i.filename}'
    level = None
    for lvl in (6, 3, 9, 1, 2, 4, 5, 7, 8):
        if all(len(zlib_deflate(z.read(i.filename), lvl)) == i.compress_size for i in infos):
            level = lvl
            break
    assert level is not None, f'{zpath.name}: compression level not reproducible'
    extra = [i.filename for i in infos if i.filename != 'manifest.json' and not i.filename.startswith('blobs/')]
    assert extra == ['README.txt'], f'{zpath.name}: unexpected entries {extra}'
    unused = sorted(n for n in names if n.startswith('blobs/') and n not in given)
    layout = {'zipName': pattern,
              'order': [i.filename for i in infos],  # blobs/<sha256>, manifest.json, README.txt
              'dateTime': {i.filename: list(i.date_time) for i in infos},
              'manifestJson': fmt, 'compressLevel': level, 'unreferencedBlobs': unused}
    out.mkdir(parents=True, exist_ok=True)
    (out / 'README.txt').write_bytes(z.read('README.txt'))
    for blob in unused:  # carried by the ZIP but named by no record: keep them so the ZIP stays identical
        place(blob, 'unreferenced/' + blob.split('/', 1)[1])
    layout['unreferencedBlobs'] = [given[b] for b in unused]
    (out / 'pack.json').write_text(json.dumps(m, indent=1, ensure_ascii=False) + '\n', encoding='utf-8', newline='\n')
    # lock: hashes of every source as shipped, so build_packs.py knows what was edited since
    lock = {r: hashlib.sha256((out / r).read_bytes()).hexdigest()
            for r in sorted(set(given.values()) | {'pack.json', 'README.txt'}) if not r.startswith('asset:')}
    layout['lock'] = lock
    (out / 'layout.json').write_text(json.dumps(layout, indent=1) + '\n', encoding='utf-8', newline='\n')
    texts = sum(1 for r in given.values() if not r.startswith('asset:'))
    print(f'{zpath.name} -> packs/{name}/  ({m["id"]} {m["version"]}): {texts} text files, '
          f'{len(given) - texts} binary assets, {len(unused)} unreferenced')


if __name__ == '__main__':
    for a in sys.argv[1:]:
        unpack(Path(a))
