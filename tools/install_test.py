r"""Install-test a release (setup + update folder) in a sandbox for several component combinations.
Each combo: fresh sandbox from true stock originals -> install -> uninstall -> byte-identical to stock.
Usage: python -I tools/install_test.py <setup.exe> <update folder> "combo1" "combo2" ...   (combo = comma list, "" = nothing)

Needs a stock DCS install and the Saved Games state of a MiGTablet install on this PC (its backups are the
true stock originals). Override the defaults with environment variables:
  MIGTAB_DCS   DCS World folder        (default E:\DCS World)
  MIGTAB_SG    Saved Games\DCS folder  (default %USERPROFILE%\Saved Games\DCS)
  MIGTAB_BOX   scratch folder for the sandbox, wiped on every run (default .\sandbox-install-test)
DCS must be closed while it runs: the sandbox copies files from the real DCS folder."""
import hashlib
import io
import json
import os
import shutil
import stat
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
SETUP, UPD_SRC, COMBOS = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3:]
REAL_DCS = Path(os.environ.get('MIGTAB_DCS', r'E:\DCS World'))
REAL_SG = Path(os.environ.get('MIGTAB_SG', Path.home() / 'Saved Games' / 'DCS'))
_states = sorted(REAL_SG.glob('MiGTabletManager/*/state.json'), key=lambda p: p.stat().st_mtime)
if not _states:
    sys.exit(f'no MiGTabletManager state.json under {REAL_SG}: install MiGTablet once with the real setup first')
REAL_STATE = _states[-1]
BOX = Path(os.environ.get('MIGTAB_BOX', 'sandbox-install-test')).resolve()
DCS, SG = BOX / 'DCS World', BOX / 'Saved Games' / 'DCS'
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
with open(SETUP, 'rb') as f:
    f.seek(-16, 2)
    off, _ = struct.unpack('<Q8s', f.read(16))
    f.seek(off)
    payload = zipfile.ZipFile(io.BytesIO(f.read(SETUP.stat().st_size - off - 16)))
    mans = [json.loads(payload.read('manifest.json'))]
    # From 1.0 the setup bundles its update packs (updates/*.zip).
    mans += [json.loads(zipfile.ZipFile(io.BytesIO(payload.read(n))).read('manifest.json'))
             for n in payload.namelist() if n.startswith('updates/') and n.endswith('.zip')]
mans += [json.loads(zipfile.ZipFile(p).read('manifest.json')) for p in UPD_SRC.glob('*.zip')]
need = {'autoupdate.cfg'} | {f['path'] for m in mans for f in m['files'] if f['root'] == 'dcs'} | \
       {f['source'] for m in mans for f in m['files'] if f.get('source')}
owned = {k.split(':', 1)[1].lower(): r for k, r in json.loads(REAL_STATE.read_text(encoding='utf-8'))['records'].items() if k.startswith('dcs:')}


def wipe():
    if BOX.exists():
        subprocess.run(['attrib', '-h', '-s', '-r', str(BOX / '*'), '/s', '/d'], capture_output=True)
        shutil.rmtree(BOX, onerror=lambda f, p, e: (os.chmod(p, stat.S_IWRITE), f(p)))


def fresh():
    wipe()
    DCS.mkdir(parents=True)
    SG.mkdir(parents=True)
    for rel in need:
        r = owned.get(rel.lower())
        src = (Path(r['backup']) if r['originalExists'] else None) if r else REAL_DCS / rel
        if src is not None and src.is_file():
            (DCS / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, DCS / rel)
    return {str(p.relative_to(DCS)): sha(p) for p in DCS.rglob('*') if p.is_file()}


def run(comps):
    r = subprocess.run([str(SETUP), '--apply', '--components', comps, '--dcs', str(DCS), '--sg', str(SG), '--updates', str(UPD_SRC)],
                       capture_output=True, text=True, encoding='utf-8', errors='replace')
    return r.returncode, ((r.stdout.strip().splitlines() or [''])[-1] or r.stderr.strip())[:200]


results = []
print('setup', SETUP.name, '| update', UPD_SRC, sorted(p.name for p in UPD_SRC.glob('*.zip')))
for combo in COMBOS:
    stock = fresh()
    code, msg = run(combo)
    ok_install = code == 0
    st = next(SG.glob('MiGTabletManager/*/state.json'), None)
    comps = json.loads(st.read_text(encoding='utf-8'))['components'] if st else []
    bad = []
    if st:
        for key, r in json.loads(st.read_text(encoding='utf-8'))['records'].items():
            t = Path(r['target'])
            if (sha(t) if t.is_file() else '') != r['lastHash']:
                bad.append(key)
    code2, msg2 = run('')
    now = {str(p.relative_to(DCS)): sha(p) for p in DCS.rglob('*') if p.is_file()}
    clean = code2 == 0 and now == stock
    ok = ok_install and not bad and clean
    results.append(ok)
    print(f'{"PASS" if ok else "FAIL"} [{combo}] install={code} ({msg}) installed={sorted(comps)} files_ok={not bad} uninstall_to_stock={clean}')
    if bad:
        print('      mismatched:', bad[:5])
wipe()
print(f'\n{sum(results)}/{len(results)} combos passed')
sys.exit(0 if all(results) else 1)
