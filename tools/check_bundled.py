"""Check that a setup carries exactly the update ZIPs of a folder, byte for byte (read only).

    python -I tools/check_bundled.py <setup EXE> <update folder>

From 1.0 the setup bundles every update pack (payload entries updates/*.zip). The release ships the setup
alone, so the ZIPs listed in BASELINE.txt must be exactly the ones inside it. Exits 1 on any difference.
"""
import hashlib
import io
import struct
import sys
import zipfile
from pathlib import Path

sha = lambda b: hashlib.sha256(b).hexdigest()
setup, folder = Path(sys.argv[1]), Path(sys.argv[2])
b = setup.read_bytes()
off, magic = struct.unpack('<Q8s', b[-16:])
if magic != b'MIGTAB01':
    sys.exit(f'{setup.name}: no MiGTablet payload')
z = zipfile.ZipFile(io.BytesIO(b[off:-16]))
inside = {n[len('updates/'):]: sha(z.read(n)) for n in z.namelist() if n.startswith('updates/') and n.endswith('.zip')}
outside = {p.name: sha(p.read_bytes()) for p in folder.glob('*.zip')}
bad = 0
for name in sorted(set(inside) | set(outside)):
    a, o = inside.get(name), outside.get(name)
    state = 'same' if a == o else 'only in setup' if o is None else 'not in setup' if a is None else 'DIFFERENT bytes'
    bad += a != o
    print(f'{state:16s} {name}')
if not inside:
    print(f'{setup.name} bundles no update ZIPs')
    bad += 1
print(f'{len(inside)} bundled, {len(outside)} in {folder}: ' + ('OK' if not bad else f'{bad} difference(s)'))
sys.exit(1 if bad else 0)
