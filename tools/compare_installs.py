r"""Prove that a setup installs exactly like a reference setup, in sandboxes (same approach as install_test.py).

    python -I tools/compare_installs.py <reference setup> <reference update folder> <new setup> "combo1" "combo2" ...

For every combo (comma list of component ids):
  1. fresh sandbox, install with the reference setup + its update folder  -> snapshot A
  2. fresh sandbox, install with the new setup alone (empty update folder) -> snapshot B
  3. A and B must match: every file under DCS World and Saved Games/DCS, the installed components,
     each record's lastHash/originalExists, and the backups the records use (by content)
Then once, for upgrades: install the first combo with the reference, re-apply it with the new setup
(must change nothing), apply the last combo with the new setup, uninstall everything -> stock.

Needs a stock DCS install and the Saved Games state of a MiGTablet install on this PC, like install_test.py.
DCS must be closed.
"""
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
from collections import Counter
from pathlib import Path

REF, REF_UPD, NEW, COMBOS = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), Path(sys.argv[3]).resolve(), sys.argv[4:]
REAL_DCS = Path(os.environ.get('MIGTAB_DCS', r'E:\DCS World'))
REAL_SG = Path(os.environ.get('MIGTAB_SG', Path.home() / 'Saved Games' / 'DCS'))
REAL_STATE = sorted(REAL_SG.glob('MiGTabletManager/*/state.json'), key=lambda p: p.stat().st_mtime)[-1]
BOX = Path(os.environ.get('MIGTAB_BOX', 'sandbox-compare')).resolve()
DCS, SG, EMPTY = BOX / 'DCS World', BOX / 'Saved Games' / 'DCS', BOX / 'no-updates'
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()


def manifests(exe):
    b = exe.read_bytes()
    off, _ = struct.unpack('<Q8s', b[-16:])
    z = zipfile.ZipFile(io.BytesIO(b[off:-16]))
    out = [json.loads(z.read('manifest.json'))]
    for n in z.namelist():
        if n.startswith('updates/') and n.endswith('.zip'):
            out.append(json.loads(zipfile.ZipFile(io.BytesIO(z.read(n))).read('manifest.json')))
    return out


mans = manifests(REF) + manifests(NEW) + [json.loads(zipfile.ZipFile(p).read('manifest.json')) for p in REF_UPD.glob('*.zip')]
need = {'autoupdate.cfg'} | {f['path'] for m in mans for f in m['files'] if f['root'] == 'dcs'} | \
       {f['source'] for m in mans for f in m['files'] if f.get('source')}
owned = {k.split(':', 1)[1].lower(): r for k, r in json.loads(REAL_STATE.read_text(encoding='utf-8'))['records'].items() if k.startswith('dcs:')}


def wipe():
    if BOX.exists():
        subprocess.run(['attrib', '-h', '-s', '-r', str(BOX / '*'), '/s', '/d'], capture_output=True)
        shutil.rmtree(BOX, onerror=lambda f, p, e: (os.chmod(p, stat.S_IWRITE), f(p)))


def fresh():
    wipe()
    for d in (DCS, SG, EMPTY):
        d.mkdir(parents=True)
    for rel in need:
        r = owned.get(rel.lower())
        src = (Path(r['backup']) if r['originalExists'] else None) if r else REAL_DCS / rel
        if src is not None and src.is_file():
            (DCS / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, DCS / rel)
    return tree(DCS)


def tree(root):
    return {str(p.relative_to(root)).replace('\\', '/'): sha(p) for p in root.rglob('*') if p.is_file()}


def run(setup, updates, comps):
    r = subprocess.run([str(setup), '--apply', '--components', comps, '--dcs', str(DCS), '--sg', str(SG), '--updates', str(updates)],
                       capture_output=True, text=True, encoding='utf-8', errors='replace')
    return r.returncode, ((r.stdout.strip().splitlines() or [''])[-1] or r.stderr.strip())[:150]


def snapshot():
    st = next(SG.glob('MiGTabletManager/*/state.json'))
    s = json.loads(st.read_text(encoding='utf-8'))
    home = st.parent
    sg_files = {k: v for k, v in tree(SG).items() if not k.startswith('MiGTabletManager/')}
    cache = {k.split('/', 2)[2]: v for k, v in tree(SG).items() if '/update-packages/' in k}
    return {
        'dcs': tree(DCS),
        'sg': sg_files,
        'cache': cache,
        'components': sorted(s['components']),
        'records': {k: (r['lastHash'], bool(r['originalExists'])) for k, r in s['records'].items()},
        # Backups the records use, by content (their names are random). Re-applying a selection also leaves
        # a few unused copies behind (0.6.26 does the same), so those are not compared.
        'backups': Counter(sha(p) for p in (home / 'backups').glob('*')
                           if p.name in {Path(r['backup']).name for r in s['records'].values() if r.get('originalExists')}),
        'version': s['version'],
    }


def diff(a, b):
    out = []
    for k in a:
        if a[k] != b[k]:
            if isinstance(a[k], dict):
                keys = sorted(set(a[k]) ^ set(b[k]) | {x for x in set(a[k]) & set(b[k]) if a[k][x] != b[k][x]})
                out.append(f'{k}: {len(keys)} differ, e.g. {keys[:3]}')
            else:
                out.append(f'{k}: {a[k]} vs {b[k]}')
    return out


results = []
print('reference', REF.name, '+', REF_UPD, '| new', NEW.name, 'alone')
for combo in COMBOS:
    fresh(); ca = run(REF, REF_UPD, combo); a = snapshot()
    fresh(); cb = run(NEW, EMPTY, combo); b = snapshot()
    d = diff(a, b)
    ok = ca[0] == 0 and cb[0] == 0 and not d
    results.append(ok)
    print(f'{"PASS" if ok else "FAIL"} [{combo}] reference={ca[0]} new={cb[0]} components={b["components"]} '
          f'dcs files={len(b["dcs"])} records={len(b["records"])} {"identical" if not d else "; ".join(d)}')
    if ca[0] or cb[0]:
        print('      ', ca[1], '|', cb[1])

first, last = COMBOS[0], COMBOS[-1]
stock = fresh()
c1 = run(REF, REF_UPD, first); s1 = snapshot()
c2 = run(NEW, EMPTY, first); s2 = snapshot()
same = not diff(s1, s2)
c3 = run(NEW, EMPTY, last); s3 = snapshot()
c4 = run(NEW, EMPTY, '')
clean = c4[0] == 0 and tree(DCS) == stock
ok = c1[0] == c2[0] == c3[0] == 0 and same and clean
results.append(ok)
print(f'{"PASS" if ok else "FAIL"} upgrade: reference [{first}] -> new same selection unchanged={same} -> new [{last}] '
      f'components={s3["components"]} -> uninstall back to stock={clean}')
if not same:
    print('      re-apply with the new setup changed:', '; '.join(diff(s1, s2)))
wipe()
print(f'\n{sum(results)}/{len(results)} checks passed')
sys.exit(0 if all(results) else 1)
