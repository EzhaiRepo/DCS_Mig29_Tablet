"""Build update ZIPs from the source folders under packs/ - one ZIP per folder, nothing shared.

    python -I tools/build_packs.py                 check every pack, build every ZIP into out/
    python -I tools/build_packs.py HUD-FPV RWR-Duct-Tape     only these folders (checks still cover all)
    python -I tools/build_packs.py --verify        also require each ZIP to be byte-identical to update/

Mod separation rules (the build stops on any of them):
  1. A pack folder only uses files inside itself. No folder reads another folder's files.
  2. Two packs with different ids may not install, patch or derive the same DCS/Saved Games file.
     The installer would refuse that combination ("Overlapping updates"), so we refuse it first.
  3. Two folders may not carry the same pack id AND version.
  4. A pack whose content changed must have a new version: the same id+version as a released
     pack (manifests/) with different content is refused, as the installer would refuse it.
  5. Patch text (patches/...) cannot be edited here. A patch record's hash is the hash of the
     patched stock DCS file, which this tool cannot recompute; use the pack owner's patch tool.

Edit a file under src/ and rebuild: its record (and variant) hash is updated automatically and
the old hash is kept in legacyHashes where the record has that list.
"""
import datetime
import hashlib
import json
import sys
import zipfile
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent
PACKS, ASSETS, OUT, RELEASED = ROOT / 'packs', ROOT / 'assets', ROOT / 'out', ROOT / 'manifests'
sys.path.insert(0, str(Path(__file__).resolve().parent))
from packformat import dump_manifest  # noqa: E402


class Stop(Exception):
    pass


def sha(b):
    return hashlib.sha256(b).hexdigest()


def load_pack(folder):
    m = json.loads((folder / 'pack.json').read_text(encoding='utf-8'))
    layout = json.loads((folder / 'layout.json').read_text(encoding='utf-8'))
    lock = layout.get('lock', {})
    blobs = {}       # blob name -> bytes, for this ZIP
    changed = []     # local sources that differ from the lock

    def resolve(ref, what):
        """Return the "blobs/<sha256>" name for a reference, loading the bytes."""
        if ref.startswith('blobs/'):
            return ref, None  # dependency on another pack / the setup
        if ref.startswith('asset:'):
            h = ref[6:]
            p = ASSETS / h
            if not p.is_file():
                raise Stop(f'{folder.name}: binary asset {h[:12]}... missing from assets/ (needed by {what}). '
                           'Get the assets bundle from the GitHub Release.')
            data = p.read_bytes()
            if sha(data) != h:
                raise Stop(f'{folder.name}: assets/{h[:12]}... is damaged')
        else:
            p = (folder / ref).resolve()
            if not p.is_relative_to(folder.resolve()):
                raise Stop(f'{folder.name}: {ref} points outside the pack folder (rule 1)')
            if not p.is_file():
                raise Stop(f'{folder.name}: {ref} is missing')
            data = p.read_bytes()
            if ref in lock and lock[ref] != sha(data):
                changed.append(ref)
                if not ref.startswith('src/'):
                    raise Stop(f'{folder.name}: {ref} was edited, but patch/shared pieces cannot be rebuilt here (rule 5)')
        h = sha(data)
        blobs['blobs/' + h] = data
        return 'blobs/' + h, h

    local_refs = {}
    for f in m['files']:
        what = f"{f['root']}:{f['path']}"
        if 'blob' in f:
            src_ref = f['blob']
            f['blob'], h = resolve(f['blob'], what)
            local_refs[id(f)] = src_ref
            if h and f.get('hash') != h:
                if f.get('hash') and 'legacyHashes' in f:
                    f['legacyHashes'] = sorted(set(f['legacyHashes']) | {f['hash']})
                f['hash'] = h
        for o in f.get('ops', []) + f.get('legacyReverse', []):
            if 'blob' in o:
                o['blob'], _ = resolve(o['blob'], what)
        for v in f.get('variants', []):
            if 'blob' in v:
                local_refs[id(v)] = v['blob']
                v['blob'], h = resolve(v['blob'], what)
                if h and v.get('hash') != h:
                    if v.get('hash') and 'legacyHashes' in f:
                        f['legacyHashes'] = sorted(set(f['legacyHashes']) | {v['hash']})
                    v['hash'] = h
            for o in v.get('ops', []):
                if 'blob' in o:
                    o['blob'], _ = resolve(o['blob'], what)
    for s in m.get('sharedPayloads', []):
        if 'blob' in s:
            s['blob'], _ = resolve(s['blob'], 'sharedPayloads')
    for ref in layout.get('unreferencedBlobs', []):
        resolve(ref, 'unreferenced')
    readme = (folder / 'README.txt').read_bytes()
    for ref, data in (('pack.json', (folder / 'pack.json').read_bytes()), ('README.txt', readme)):
        if ref in lock and lock[ref] != sha(data):
            changed.append(ref)
    return {'local_refs': local_refs, 'folder': folder, 'm': m, 'layout': layout, 'blobs': blobs, 'readme': readme, 'changed': changed}


def targets(m):
    t = set()
    for f in m['files']:
        t.add((f['root'], f['path'].lower()))
    return t


def check_separation(packs):
    by_target = {}
    seen = {}
    for p in packs:
        m = p['m']
        key = (m['id'], m['version'])
        if key in seen:
            raise Stop(f'{p["folder"].name} and {seen[key]} are both {key[0]} {key[1]} (rule 3)')
        seen[key] = p['folder'].name
        for t in targets(m):
            by_target.setdefault(t, []).append((m['id'], p['folder'].name))
    for t, owners in sorted(by_target.items()):
        ids = {i for i, _ in owners}
        if len(ids) > 1:
            raise Stop(f'{t[0]}:{t[1]} is touched by different mods {sorted({f for _, f in owners})} (rule 2)')


def check_version(p, manifest_bytes):
    m = p['m']
    for snap in RELEASED.glob('*.json'):
        if snap.name == 'setup.json':
            continue
        r = json.loads(snap.read_text(encoding='utf-8'))
        if r.get('id') == m['id'] and r.get('version') == m['version'] and r != json.loads(manifest_bytes):
            raise Stop(f'{p["folder"].name}: content changed but version is still {m["version"]}, which is already '
                       f'released as {snap.stem}.zip - raise the version in pack.json (rule 4)')


def build(p):
    m, layout = p['m'], p['layout']
    manifest = dump_manifest(m, layout['manifestJson'])
    check_version(p, manifest)
    identical = not p['changed']
    now = datetime.datetime.now().timetuple()[:6]
    stamp = (lambda n: tuple(layout['dateTime'][n])) if identical else (lambda n: now)
    entries = {'manifest.json': manifest, 'README.txt': p['readme'], **p['blobs']}
    order = [n for n in layout['order'] if n in entries]
    order += sorted(n for n in entries if n not in order)
    OUT.mkdir(exist_ok=True)
    zpath = OUT / layout['zipName'].replace('{version}', m['version'])
    with zipfile.ZipFile(zpath, 'w') as z:
        for n in order:
            info = zipfile.ZipInfo(n, stamp(n))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 0
            info.external_attr = 0o600 << 16
            z.writestr(info, entries[n], compresslevel=layout.get('compressLevel', 6))
    return zpath


def baseline_hashes():
    """file name -> SHA-256 from BASELINE.txt (the released build)."""
    out = {}
    path = ROOT / 'BASELINE.txt'
    if path.is_file():
        for line in path.read_text(encoding='utf-8').splitlines():
            parts = line.split()
            if len(parts) >= 2 and len(parts[0]) == 64:
                out[parts[1].split('/')[-1]] = parts[0]
    return out


def same_content(released, built, released_hash):
    """True when `released` is the BASELINE file and holds exactly the same entries as `built`."""
    if not released.is_file() or sha(released.read_bytes()) != released_hash:
        return False
    a, b = zipfile.ZipFile(released), zipfile.ZipFile(built)
    ia, ib = a.infolist(), b.infolist()
    return [(i.filename, i.date_time) for i in ia] == [(i.filename, i.date_time) for i in ib] and         all(a.read(i.filename) == b.read(i.filename) for i in ia)


def variant_drift(p):
    """Warn when a file and its component variants were not edited together (the 0.6.29 device.lua bug)."""
    edited = set(p['changed'])
    warn = []
    for f in p['m']['files']:
        lr = p['local_refs']
        refs = [r for r in [lr.get(id(f))] + [lr.get(id(v)) for v in f.get('variants', [])] if r]
        if len(refs) > 1 and edited & set(refs) and not set(refs) <= edited:
            warn.append(f"{f['path']}: edited {sorted(edited & set(refs))} but not {sorted(set(refs) - edited)}")
    return warn


def main(argv):
    verify = '--verify' in argv
    baseline = '--baseline' in argv
    only = [a for a in argv if not a.startswith('--')]
    folders = sorted(d for d in PACKS.iterdir() if (d / 'pack.json').is_file())
    unknown = set(only) - {d.name for d in folders}
    if unknown:
        raise Stop(f'no such pack folder: {sorted(unknown)}')
    packs = [load_pack(d) for d in folders]
    check_separation(packs)
    released = baseline_hashes() if baseline else {}
    bad = 0
    for p in packs:
        if only and p['folder'].name not in only:
            continue
        zpath = build(p)
        note = f'changed: {", ".join(p["changed"])}' if p['changed'] else 'unchanged'
        line = f'{p["folder"].name:24s} -> out/{zpath.name}  ({p["m"]["id"]} {p["m"]["version"]}, {note})'
        if verify:
            ref = ROOT / 'update' / zpath.name
            same = ref.is_file() and ref.read_bytes() == zpath.read_bytes()
            bad += not same
            line += '  IDENTICAL to update/' if same else '  DIFFERS from update/ (or not there)'
        if baseline:
            h = released.get(zpath.name)
            if h is None:
                line += '  NEW (not in BASELINE.txt)'
            elif h == sha(zpath.read_bytes()):
                line += '  matches BASELINE.txt'
            elif same_content(ROOT / 'update' / zpath.name, zpath, h):
                # Other platforms' zlib can compress the same bytes differently; the installer only
                # reads the content, so identical entries (names, order, times, data) count as a match.
                line += '  same content as the released ZIP (compressed differently on this machine)'
            else:
                bad += 1
                line += '  DIFFERS from BASELINE.txt under the same file name'
        print(line)
        for w in variant_drift(p):
            print('   WARNING (see issue #2):', w)
    if bad:
        raise Stop(f'{bad} ZIP(s) do not match the released build')


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except Stop as e:
        print('STOP:', e)
        sys.exit(1)
