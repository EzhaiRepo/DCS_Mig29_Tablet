"""Read-only audit of a release (setup payload + update ZIPs):
 - every blob any manifest needs (file/variants/ops/legacyReverse/sharedPayloads) must exist somewhere in the set
 - same-id packs: which records a later version overrides, and whether content differs
 - header sanity (packSet, dcsVersion, baseMin/baseMax, minInstaller vs installer)
Usage: python release_audit.py <setup.exe> <update folder> [--known-missing tools/known_missing.txt]
With --known-missing, exits 1 when a payload piece is missing that the file does not list (the installer
would stop with "Missing payload" for some component combination).
"""
import io
import json
import os
import struct
import sys
import zipfile
from collections import defaultdict
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
setup, upd = Path(sys.argv[1]), Path(sys.argv[2])
with open(setup, 'rb') as f:
    f.seek(-16, 2)
    off, _ = struct.unpack('<Q8s', f.read(16))
    f.seek(off)
    base = zipfile.ZipFile(io.BytesIO(f.read(os.path.getsize(setup) - off - 16)))
# From 1.0 the setup bundles its update packs (updates/*.zip); a ZIP in the folder with the same bytes is not counted twice.
bundled = {n: base.read(n) for n in base.namelist() if n.startswith('updates/') and n.endswith('.zip')}
packs = [('SETUP', base)] + [('SETUP:' + n[8:], zipfile.ZipFile(io.BytesIO(b))) for n, b in sorted(bundled.items())]
packs += [(p.name, zipfile.ZipFile(p)) for p in sorted(upd.glob('*.zip')) if p.read_bytes() not in bundled.values()]
have = {}
for name, z in packs:
    for n in z.namelist():
        if n.startswith('blobs/'):
            have.setdefault(n, name)


def needed(f):
    out = []
    for b in [f.get('blob')] + [v.get('blob') for v in f.get('variants', [])]:
        if b:
            out.append(b)
    for ops in [f.get('ops', []), f.get('legacyReverse') or []] + [v.get('ops', []) for v in f.get('variants', [])]:
        out += [o['blob'] for o in ops if 'blob' in o]
    return out


bm = json.loads(base.read('manifest.json'))
print('setup', setup.name, 'base version', bm['version'], 'packSet', bm.get('packSet'), 'dcs', bm['dcsVersion'])
missing_total = defaultdict(set)
by_id = defaultdict(list)
for name, z in packs:
    m = json.loads(z.read('manifest.json'))
    if name != 'SETUP':
        by_id[m['id']].append((m['version'], name, m))
        hdr = f"id={m['id']} v={m['version']} minInstaller={m.get('minInstaller')} packSet={m.get('packSet')} dcs={m.get('dcsVersion')} base={m.get('baseMin')}-{m.get('baseMax')} requires={m.get('requiresUpdates')}"
    else:
        hdr = 'base payload'
    own = {n for n in z.namelist() if n.startswith('blobs/')}
    need = set()
    for f in m['files']:
        for b in needed(f):
            need.add(b)
            if b not in have:
                missing_total[b].add(f'{name}: {f["kind"]} {f["path"].split("/")[-1]}')
    shared = {s['blob'] for s in m.get('sharedPayloads', [])}
    for b in shared:
        if b not in have:
            missing_total[b].add(f'{name}: <sharedPayloads>')
    other = need - own
    print(f'\n== {name}: {hdr}')
    print(f'   records {len(m["files"])}, blobs needed {len(need)}, in own zip {len(need & own)}, from other packs {len([b for b in other if b in have])}, MISSING {len([b for b in other if b not in have])}; sharedPayloads {len(shared)} (present in set: {len([b for b in shared if b in have])})')
    for b in sorted(other):
        if b in have:
            print(f'   borrows {b[6:22]} from {have[b]}')
print('\n== MISSING from the whole release:')
for b, who in sorted(missing_total.items()):
    print(f'   {b}  needed by {sorted(who)}')
print('\n== same-id families (later version overrides earlier records for the same target):')
for pid, vs in by_id.items():
    if len(vs) < 2:
        continue
    vs.sort(key=lambda t: tuple(int(x) for x in t[0].split('.')))
    print(f'   {pid}: ' + ' -> '.join(f'{v} ({n})' for v, n, _ in vs))
    for i in range(1, len(vs)):
        a = {(f['root'], f['path']): f for f in vs[i - 1][2]['files']}
        b = {(f['root'], f['path']): f for f in vs[i][2]['files']}
        diff = [k[1] for k in a.keys() & b.keys() if json.dumps(a[k], sort_keys=True) != json.dumps(b[k], sort_keys=True)]
        print(f'      {vs[i][0]} overrides {len(a.keys() & b.keys())} records of {vs[i-1][0]}; differing: {len(diff)} {[d.split("/")[-1] for d in diff][:8]}')

if '--known-missing' in sys.argv:
    known_file = Path(sys.argv[sys.argv.index('--known-missing') + 1])
    known = {line.split()[0] for line in known_file.read_text(encoding='utf-8').splitlines()
             if line.strip() and not line.startswith('#')}
    new = sorted(b for b in missing_total if b.split('/', 1)[1] not in known)
    gone = sorted(known - {b.split('/', 1)[1] for b in missing_total})
    print()
    if gone:
        print(f'note: {len(gone)} listed piece(s) are no longer missing - remove them from {known_file.name}: ' +
              ', '.join(g[:12] for g in gone))
    if new:
        print(f'FAIL: {len(new)} payload piece(s) missing that are not known/accepted:')
        for b in new:
            print(f'   {b}  needed by {sorted(missing_total[b])}')
        sys.exit(1)
    print(f'OK: no new missing payload pieces ({len(missing_total)} known, listed in {known_file.name})')
