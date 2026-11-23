"""After a DCS update: which of the mod's changes to stock DCS files still fit? (issue #13) Read-only.

    python -I tools/dcs_update_check.py [--dcs "E:\\DCS World"] [--sg "%USERPROFILE%\\Saved Games\\DCS"]

Uses the install records in manifests/ (setup + every update ZIP), so no setup EXE is needed.
For every record it looks at the file in your DCS install:
  patch   the file must be the stock file the patch was made for (baseHash) or the patched result
          (hash / variant hashes). Anything else: DCS changed the file - the patch must be rebased.
  derive  the source model must still be the one the derived file was built from (sourceHash).
  hook    the file must exist and still contain the line the hook attaches to (anchor).
  file    the mod's own files: absent (component not installed) or one of the known hashes.
          Anything else: changed by something else (another mod, a DCS repair, a manual edit).
It also compares the DCS version in autoupdate.cfg with the version the records were made for.
Exit code 1 when anything needs attention.
"""
import hashlib
import json
import os
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent


def arg(name, default):
    return Path(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else Path(default)


DCS = arg('--dcs', os.environ.get('MIGTAB_DCS', r'E:\DCS World'))
SG = arg('--sg', os.environ.get('MIGTAB_SG', Path.home() / 'Saved Games' / 'DCS'))
ROOTS = {'dcs': DCS, 'sg': SG}
_cache = {}


def sha(p):
    if p not in _cache:
        h = hashlib.sha256()
        with open(p, 'rb') as f:
            for chunk in iter(lambda: f.read(1 << 20), b''):
                h.update(chunk)
        _cache[p] = h.hexdigest()
    return _cache[p]


def main():
    manifests = sorted((ROOT / 'manifests').glob('*.json'))
    if not manifests:
        sys.exit('no manifests/ - run from the repository')
    records = defaultdict(list)   # (root, path lower) -> [(manifest, record)]
    versions = set()
    for mp in manifests:
        m = json.loads(mp.read_text(encoding='utf-8'))
        versions.add(m.get('dcsVersion'))
        for f in m['files']:
            records[(f['root'], f['path'].lower())].append((mp.stem, f))
    cfg = DCS / 'autoupdate.cfg'
    installed = None
    if cfg.is_file():
        mm = re.search(r'"version"\s*:\s*"([^"]+)"', cfg.read_text(encoding='utf-8', errors='replace'))
        installed = mm and mm.group(1)
    print(f'DCS install   : {DCS}  version {installed}')
    print(f'records made for DCS {", ".join(sorted(v for v in versions if v))}  ({len(manifests)} manifests, {len(records)} files)')
    problems, counts = [], defaultdict(int)
    for (root, _), recs in sorted(records.items()):
        name, f = recs[0]
        path = ROOTS[root] / f['path']
        kind = f['kind']
        known = set()
        for _, r in recs:
            known |= {r.get('hash')} | set(r.get('legacyHashes', [])) | {v.get('hash') for v in r.get('variants', [])}
        known.discard(None)
        if kind == 'patch':
            bases = {r.get('baseHash') for _, r in recs} - {None}
            if not path.is_file():
                problems.append(('MISSING', root, f['path'], 'stock file the mod patches is gone'))
            elif sha(path) in bases:
                counts['patch: stock, patch fits'] += 1
            elif sha(path) in known:
                counts['patch: patched and intact'] += 1
            else:
                problems.append(('CHANGED', root, f['path'], 'stock file changed - patch must be rebased'))
        elif kind == 'derive':
            src = ROOTS[root] / f['source']
            if not src.is_file():
                problems.append(('MISSING', root, f['source'], f'source of derived {Path(f["path"]).name} is gone'))
            elif sha(src) != f['sourceHash']:
                problems.append(('CHANGED', root, f['source'], f'model changed - {Path(f["path"]).name} must be rebuilt'))
            else:
                counts['derive: source model unchanged'] += 1
        elif kind == 'hook':
            if not path.is_file():
                problems.append(('MISSING', root, f['path'], 'hooked file is gone'))
            else:
                text = path.read_text(encoding='utf-8', errors='replace')
                if f.get('anchor') and f['anchor'] not in text and f.get('start', '\0') not in text:
                    problems.append(('CHANGED', root, f['path'], f'anchor line not found: {f["anchor"][:60]}'))
                else:
                    counts['hook: anchor present'] += 1
        else:
            if not path.is_file():
                counts['file: not installed'] += 1
            elif not known or sha(path) in known:
                counts['file: matches a record'] += 1
            else:
                problems.append(('DIFFERS', root, f['path'], 'not any version the mod installs (other mod / DCS repair / edit?)'))
    for k in sorted(counts):
        print(f'  {counts[k]:4d}  {k}')
    if installed and installed not in versions:
        problems.insert(0, ('VERSION', 'dcs', 'autoupdate.cfg', f'DCS is {installed}, records are for {", ".join(sorted(v for v in versions if v))}'))
    if problems:
        print(f'\n{len(problems)} need attention:')
        for p in problems:
            print(f'  {p[0]:8s} {p[1]}:{p[2]}  - {p[3]}')
        sys.exit(1)
    print('\nOK: every patch, derived model and hook still fits this DCS install.')


if __name__ == '__main__':
    main()
