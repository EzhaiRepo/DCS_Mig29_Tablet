"""Catch edits that land in only one copy of a file that has component variants (issue #2).

Some installed files exist twice in a pack: a default copy and one or more component variants (for
example Core UI's device.lua and device@core.lua - the installer always installs the @core copy). The
copies differ on purpose, so they can't simply be compared. Instead the *accepted* difference between
the default and each variant is recorded under tests/variants/<Mod>/, and this check fails when that
difference changes - i.e. when someone edited one copy but not the other.

    python -I tools/variant_check.py            check (exit 1 on any change)
    python -I tools/variant_check.py --accept   record the current differences (after an intended change;
                                                the pull request then shows exactly how they changed)
"""
import difflib
import json
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent
PACKS, ACCEPTED = ROOT / 'packs', ROOT / 'tests' / 'variants'


def text(p):
    return p.read_bytes().decode('utf-8').replace('\r\n', '\n').splitlines(keepends=True)


def pairs():
    """(mod, default file, variant file) for every local text file record with variants."""
    for folder in sorted(d for d in PACKS.iterdir() if (d / 'pack.json').is_file()):
        m = json.loads((folder / 'pack.json').read_text(encoding='utf-8'))
        for f in m['files']:
            base = f.get('blob', '')
            if not base.startswith('src/'):
                continue
            for v in f.get('variants', []):
                ref = v.get('blob', '')
                if ref.startswith('src/'):
                    yield folder.name, folder / base, folder / ref


def main():
    accept = '--accept' in sys.argv
    seen, bad = set(), 0
    for mod, a, b in pairs():
        try:
            diff = ''.join(difflib.unified_diff(text(a), text(b), a.name, b.name, n=2))
        except UnicodeDecodeError:
            continue
        rec = ACCEPTED / mod / (b.name + '.diff')
        seen.add(rec)
        if accept:
            rec.parent.mkdir(parents=True, exist_ok=True)
            rec.write_text(diff, encoding='utf-8', newline='\n')
            print(f'recorded  {mod}/{b.name}  ({diff.count(chr(10))} diff lines)')
            continue
        if not rec.is_file():
            bad += 1
            print(f'NEW       {mod}/{b.name}: no accepted difference recorded - run with --accept and review it')
        elif rec.read_text(encoding='utf-8') != diff:
            bad += 1
            old = rec.read_text(encoding='utf-8').splitlines(keepends=True)
            dd = list(difflib.unified_diff(old, diff.splitlines(keepends=True), 'accepted', 'now', n=0))
            print(f'CHANGED   {mod}: {a.name} and {b.name} no longer differ only in the accepted way.')
            print('          If you edited one copy, make the same edit in the other. If the new difference is')
            print('          intended, run: python -I tools/variant_check.py --accept   (change in the difference:)')
            for line in dd[2:22]:
                print('            ' + line.rstrip('\n')[:150])
        else:
            print(f'ok        {mod}/{b.name}')
    stale = sorted(p for p in ACCEPTED.rglob('*.diff') if p not in seen) if ACCEPTED.exists() else []
    for p in stale:
        if accept:
            p.unlink()
            print(f'removed   {p.relative_to(ACCEPTED).as_posix()} (variant no longer exists)')
        else:
            bad += 1
            print(f'STALE     {p.relative_to(ACCEPTED).as_posix()}: variant no longer exists - run with --accept')
    if not accept:
        print(f'{len(seen) - bad + len(stale) if bad else len(seen)} of {len(seen)} variant pairs match their accepted difference')
    sys.exit(1 if bad and not accept else 0)


if __name__ == '__main__':
    main()
