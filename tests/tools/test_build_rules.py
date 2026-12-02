"""Prove that the mod-separation rules of tools/build_packs.py and tools/variant_check.py hold.

Each case works on a throw-away copy of the repository (packs/, tools/, manifests/, tests/variants/,
assets/), breaks one rule on purpose and checks that the build refuses it with the right rule.
Run from the repository root (needs assets/, like the build):  python -I tests/tools/test_build_rules.py
"""
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent.parent
CORE = 'packs/Core-UI/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/'
results = []


def copy_repo():
    tmp = Path(tempfile.mkdtemp(prefix='migtab-rules-'))
    for d in ('packs', 'tools', 'manifests', 'assets', 'tests/variants'):
        if (ROOT / d).exists():
            shutil.copytree(ROOT / d, tmp / d)
    return tmp


def run(tmp, tool, *args):
    r = subprocess.run([sys.executable, '-I', str(tmp / 'tools' / tool), *args], cwd=tmp,
                       capture_output=True, text=True, encoding='utf-8', errors='replace')
    return r.returncode, r.stdout + r.stderr


def edit_json(p, fn):
    m = json.loads(p.read_text(encoding='utf-8'))
    fn(m)
    p.write_text(json.dumps(m, indent=1, ensure_ascii=False) + '\n', encoding='utf-8')


def bump(tmp, folder, version):
    edit_json(tmp / 'packs' / folder / 'pack.json', lambda m: m.__setitem__('version', version))


def first_src(tmp, folder, suffix='.lua'):
    m = json.loads((tmp / 'packs' / folder / 'pack.json').read_text(encoding='utf-8'))
    return next(f for f in m['files'] if f.get('blob', '').startswith('src/') and f['blob'].endswith(suffix))


def case(name, expect_code, expect_text, setup, tool='build_packs.py', args=()):
    tmp = copy_repo()
    try:
        setup(tmp)
        code, out = run(tmp, tool, *args)
        ok = (code == expect_code) and (expect_text in out)
        results.append(ok)
        print(('PASS ' if ok else 'FAIL ') + name)
        if not ok:
            print('     expected exit %d with %r, got exit %d:\n     %s' % (expect_code, expect_text, code, out.strip()[-600:].replace('\n', '\n     ')))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def append(p, text):
    with open(p, 'ab') as f:
        f.write(text.encode())


# 0. baseline: the repository as it is builds
case('unchanged repository builds', 0, 'unchanged', lambda t: None)

# rule 4: changed content needs a new version. Rule 4 protects released versions only, so use a
# pack whose current version is in manifests/ (a pack being worked on may be ahead of the release).
def released_pack():
    released = set()
    for snap in (ROOT / 'manifests').glob('*.json'):
        if snap.name != 'setup.json':
            r = json.loads(snap.read_text(encoding='utf-8'))
            released.add((r.get('id'), r.get('version')))
    for folder in sorted(p for p in (ROOT / 'packs').iterdir() if (p / 'pack.json').is_file()):
        m = json.loads((folder / 'pack.json').read_text(encoding='utf-8'))
        if (m['id'], m['version']) in released and any(
                f.get('blob', '').startswith('src/') and f['blob'].endswith('.lua') for f in m['files']):
            return folder.name, json.loads((folder / 'layout.json').read_text(encoding='utf-8'))['zipName']
    raise SystemExit('no released pack with a Lua source to test rule 4 with')


R4, R4_ZIP = released_pack()
case(f'rule 4: edited Lua without a version bump is refused ({R4})', 1, '(rule 4)',
     lambda t: append(t / 'packs' / R4 / first_src(t, R4)['blob'], '\n-- edit\n'))


def bumped(t):
    append(t / 'packs' / R4 / first_src(t, R4)['blob'], '\n-- edit\n')
    bump(t, R4, '9.9.9')


case(f'rule 4: the same edit with a bumped version builds ({R4})', 0, R4_ZIP.replace('{version}', '9.9.9'), bumped)


# rule 2: two different mods may not touch the same file
def overlap(t):
    target = json.loads((t / 'packs/Core-UI/pack.json').read_text(encoding='utf-8'))['files'][0]['path']
    edit_json(t / 'packs/HUD-FPV/pack.json', lambda m: m['files'][0].__setitem__('path', target))


case('rule 2: HUD-FPV installing a Core UI file is refused', 1, '(rule 2)', overlap)


# rule 3: same id + version twice
def dup(t):
    shutil.copytree(t / 'packs/HUD-FPV', t / 'packs/HUD-FPV-Copy')


case('rule 3: two folders with the same id and version are refused', 1, '(rule 3)', dup)


# rule 1: no reading another mod's files
def escape(t):
    edit_json(t / 'packs/HUD-FPV/pack.json',
              lambda m: next(f for f in m['files'] if f.get('blob', '').startswith('src/')).__setitem__(
                  'blob', '../Core-UI/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/Audio.lua'))


case('rule 1: a path into another mod folder is refused', 1, '(rule 1)', escape)


# rule 5: patch text can't be hand-edited
def patch_edit(t):
    p = next((t / 'packs/HUD-FPV/patches').rglob('*.txt'))
    append(p, 'x')


case('rule 5: hand-edited patch text is refused', 1, '(rule 5)', patch_edit)

# variant check (#2): editing only one copy of device.lua fails, both copies passes
case('variants: unchanged repository passes', 0, 'match their accepted difference', lambda t: None, 'variant_check.py')
case('variants: editing only device.lua fails', 1, 'CHANGED   Core-UI',
     lambda t: append(t / CORE / 'device.lua', '\n-- only here\n'), 'variant_check.py')


def both(t):
    append(t / CORE / 'device.lua', '\n-- in both\n')
    append(t / CORE / 'device@core.lua', '\n-- in both\n')


case('variants: the same edit in both copies passes', 0, 'match their accepted difference', both, 'variant_check.py')

print(f'\n{sum(results)}/{len(results)} rule checks passed')
sys.exit(0 if all(results) else 1)
