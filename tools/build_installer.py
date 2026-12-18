r"""Build the single-file setup: compiled installer + payload with every update pack bundled.

    python -I tools/build_installer.py <base setup EXE> <folder of update ZIPs> <output EXE> [--dcs-version X]

- compiles installer/Manager.cs (with installer/MiGTablet.ico) using the .NET Framework 4 csc that
  ships with Windows, in a short temporary folder (csc cannot write its icon resource on long paths)
- takes the base payload (manifest.json + blobs) from the base setup EXE
- adds every ZIP of the folder as updates/<name>.zip, unchanged, and puts its SHA-256 on the
  manifest's compatibleUpdateHashes allow-list
- --dcs-version sets the DCS build the setup requires (manifest dcsVersion, checked against
  autoupdate.cfg); without it the base setup's value is kept
- writes <program><payload.zip><payload offset, 8 bytes><"MIGTAB01">

The setup then offers every bundled pack as a selectable feature (see installer/README.md).
"""
import hashlib
import io
import json
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CSC = Path(r'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe')
REFS = ['System.Windows.Forms', 'System.Drawing', 'System.Web.Extensions', 'System.IO.Compression',
        'System.IO.Compression.FileSystem']
sha = lambda b: hashlib.sha256(b).hexdigest()


def payload(exe):
    b = Path(exe).read_bytes()
    off, magic = struct.unpack('<Q8s', b[-16:])
    if magic != b'MIGTAB01':
        sys.exit(f'{exe}: no MiGTablet payload')
    return zipfile.ZipFile(io.BytesIO(b[off:-16]))


def compile_installer():
    tmp = Path(tempfile.mkdtemp(prefix='mtb'))
    try:
        for name in ('Manager.cs', 'MiGTablet.ico'):
            shutil.copy2(ROOT / 'installer' / name, tmp / name)
        r = subprocess.run([str(CSC), '/nologo', '/target:winexe', '/optimize-', '/win32icon:MiGTablet.ico',
                            '/out:manager.exe'] + ['/r:' + n + '.dll' for n in REFS] + ['Manager.cs'],
                           cwd=tmp, capture_output=True, text=True, encoding='mbcs', errors='replace')
        if r.returncode:
            sys.exit('csc failed:\n' + r.stdout + r.stderr)
        return (tmp / 'manager.exe').read_bytes()
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    args = sys.argv[1:]
    dcs_version = None
    if '--dcs-version' in args:
        i = args.index('--dcs-version')
        dcs_version = args[i + 1]
        del args[i:i + 2]
    base_exe, updates, out = Path(args[0]), Path(args[1]), Path(args[2])
    base = payload(base_exe)
    manifest = json.loads(base.read('manifest.json'))
    if dcs_version:
        manifest['dcsVersion'] = dcs_version
    zips = sorted(updates.glob('*.zip'), key=lambda p: p.name.lower())
    if not zips:
        sys.exit(f'no update ZIPs in {updates}')
    bundled, seen = [], {}
    for z in zips:
        data = z.read_bytes()
        m = json.loads(zipfile.ZipFile(io.BytesIO(data)).read('manifest.json'))
        if m.get('packSet') != manifest.get('packSet'):
            sys.exit(f'{z.name}: pack set {m.get("packSet")} does not match the setup ({manifest.get("packSet")})')
        identity = f'{m["id"]}@{m["version"]}'
        if identity in seen:
            sys.exit(f'{z.name}: same pack and version as {seen[identity]}')
        seen[identity] = z.name
        bundled.append((z.name, data, m))
    allow = list(manifest.get('compatibleUpdateHashes', []))
    for _, data, _ in bundled:
        if sha(data) not in allow:
            allow.append(sha(data))
    manifest['compatibleUpdateHashes'] = allow

    buf = io.BytesIO()
    with zipfile.ZipFile(buf, 'w') as new:
        new.writestr(zipfile.ZipInfo('manifest.json', (2026, 1, 1, 0, 0, 0)),
                     json.dumps(manifest, separators=(',', ':')), compress_type=zipfile.ZIP_DEFLATED)
        for info in base.infolist():
            if info.filename != 'manifest.json':
                new.writestr(info, base.read(info.filename), compress_type=info.compress_type)
        for name, data, _ in bundled:
            new.writestr(zipfile.ZipInfo('updates/' + name, (2026, 1, 1, 0, 0, 0)), data, compress_type=zipfile.ZIP_STORED)
    program = compile_installer()
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(program + buf.getvalue() + struct.pack('<Q8s', len(program), b'MIGTAB01'))

    check = payload(out)
    assert check.testzip() is None
    assert all(check.read('updates/' + n) == d for n, d, _ in bundled)
    print(f'{out.name}: {out.stat().st_size:,} bytes, SHA-256 {sha(out.read_bytes())}')
    print(f'  program {len(program):,} bytes; base payload from {base_exe.name} ({len(base.namelist())} entries); '
          f'requires DCS {manifest["dcsVersion"]}')
    for name, data, m in bundled:
        comps = ', '.join(c['id'] for c in m['components'])
        print(f'  bundled {name:42s} {m["id"]} {m["version"]:9s} [{comps}]  {sha(data)[:12]}')


if __name__ == '__main__':
    main()
