"""Check the update ZIPs a setup carries against BASELINE.txt, byte for byte.

    python -I tools/check_bundled.py <setup EXE> [<update folder>] [--extract <folder>] [--assets <folder>]

From 1.0 the setup bundles every update pack (payload entries updates/*.zip) and the release ships the
setup alone, so the ZIPs that BASELINE.txt lists under update/ must be exactly the ones inside it.
- With an update folder, its ZIPs must match too (local staging).
- With --extract, the bundled ZIPs are written to that folder, e.g. for build_packs.py --baseline in the
  checks, which compares the built mods with the released ZIPs.
- With --assets, every blob inside the bundled ZIPs that the folder lacks is added to it under its
  SHA-256 name. The packs refer to binary pieces as asset:<SHA-256> (pack.json is in git), so the
  checks can take new DLLs from the setup instead of a new assets bundle on GitHub.
Exits 1 on any difference.
"""
import hashlib
import io
import struct
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sha = lambda b: hashlib.sha256(b).hexdigest()
args = sys.argv[1:]
extract = assets = None
if '--extract' in args:
    i = args.index('--extract')
    extract = Path(args[i + 1])
    del args[i:i + 2]
if '--assets' in args:
    i = args.index('--assets')
    assets = Path(args[i + 1])
    del args[i:i + 2]
setup = Path(args[0])
folder = Path(args[1]) if len(args) > 1 else None

b = setup.read_bytes()
off, magic = struct.unpack('<Q8s', b[-16:])
if magic != b'MIGTAB01':
    sys.exit(f'{setup.name}: no MiGTablet payload')
z = zipfile.ZipFile(io.BytesIO(b[off:-16]))
data = {n[len('updates/'):]: z.read(n) for n in z.namelist() if n.startswith('updates/') and n.endswith('.zip')}
inside = {n: sha(d) for n, d in data.items()}
baseline = {}
for line in (ROOT / 'BASELINE.txt').read_text(encoding='utf-8').splitlines():
    parts = line.split()
    if len(parts) >= 2 and len(parts[0]) == 64 and parts[1].startswith('update/'):
        baseline[parts[1][len('update/'):]] = parts[0]


def compare(label, other):
    bad = 0
    for name in sorted(set(inside) | set(other)):
        a, o = inside.get(name), other.get(name)
        state = 'same' if a == o else f'not in {label}' if o is None else 'not in setup' if a is None else 'DIFFERENT bytes'
        bad += a != o
        if a != o:
            print(f'{state:20s} {name}')
    print(f'{len(inside)} bundled vs {len(other)} in {label}: ' + ('OK' if not bad else f'{bad} difference(s)'))
    return bad


bad = 0 if inside else 1
if not inside:
    print(f'{setup.name} bundles no update ZIPs')
bad += compare('BASELINE.txt', baseline)
if folder is not None:
    bad += compare(str(folder), {p.name: sha(p.read_bytes()) for p in folder.glob('*.zip')})
if extract is not None and not bad:
    extract.mkdir(parents=True, exist_ok=True)
    for name, d in data.items():
        (extract / name).write_bytes(d)
    print(f'extracted {len(data)} ZIPs to {extract}')
if assets is not None and not bad:
    assets.mkdir(parents=True, exist_ok=True)
    added = 0
    for d in data.values():
        pack = zipfile.ZipFile(io.BytesIO(d))
        for n in pack.namelist():
            h = n[len('blobs/'):]
            if n.startswith('blobs/') and not (assets / h).is_file():
                blob = pack.read(n)
                if sha(blob) != h:
                    sys.exit(f'{n}: content does not match its name')
                (assets / h).write_bytes(blob)
                added += 1
    print(f'added {added} blobs from the bundled ZIPs to {assets}')
sys.exit(1 if bad else 0)
