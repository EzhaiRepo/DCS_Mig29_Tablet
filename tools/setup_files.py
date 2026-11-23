"""Extract the setup's own text files (Lua etc.) into .setup/ (git-ignored) for tests and reading.

    python -I tools/setup_files.py [path/to/MiGTablet-*-Setup.exe]

Without an argument it uses the *-Setup.exe in the repository root. Files are written at
.setup/<root>/<installed path>; component variants as name@<components>.ext (like packs/).
Only the current install records are extracted (not the old stock copies kept for uninstall),
and only text files. Nothing is written into git.
"""
import io
import json
import struct
import sys
import zipfile
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / '.setup'


def payload(exe):
    with open(exe, 'rb') as f:
        f.seek(-16, 2)
        off, magic = struct.unpack('<Q8s', f.read(16))
        if magic != b'MIGTAB01':
            sys.exit(f'{exe}: no MiGTablet payload')
        f.seek(off)
        return zipfile.ZipFile(io.BytesIO(f.read(exe.stat().st_size - off - 16)))


def is_text(b):
    if b'\0' in b[:65536]:
        return False
    try:
        b.decode('utf-8')
        return True
    except UnicodeDecodeError:
        return False


def main():
    exe = Path(sys.argv[1]) if len(sys.argv) > 1 else next(iter(sorted(ROOT.glob('*-Setup.exe'))), None)
    if exe is None or not exe.is_file():
        sys.exit('no setup EXE: pass its path, or put it in the repository root')
    z = payload(exe)
    m = json.loads(z.read('manifest.json'))
    names = set(z.namelist())
    n = 0
    for r in m['files']:
        if r['kind'] != 'file':
            continue
        targets = [(r.get('blob'), r['path'])]
        for v in r.get('variants', []):
            p = Path(r['path'])
            targets.append((v.get('blob'), str(p.with_name(f"{p.stem}@{'+'.join(v.get('components') or ['none'])}{p.suffix}"))))
        for blob, rel in targets:
            if not blob or blob not in names:
                continue
            data = z.read(blob)
            if not is_text(data):
                continue
            dest = OUT / r['root'] / rel
            if not dest.resolve().is_relative_to(OUT.resolve()):
                continue
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            n += 1
    print(f'{n} text files from {exe.name} -> {OUT.relative_to(ROOT)}/')


if __name__ == '__main__':
    main()
