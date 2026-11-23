"""Prepare update/ for a release in one step: build, swap in the new ZIPs, record, audit.

    python -I tools/stage_release.py            show what would change (nothing is touched)
    python -I tools/stage_release.py --apply    do it

Steps:
  1. build every mod from packs/ into out/ (with all separation rules)
  2. for each built ZIP that is not in update/ yet: remove the older ZIP of the same mod folder from
     update/ (moved to update/.replaced/, not deleted) and copy the new one in
  3. regenerate manifests/ and BASELINE.txt (tools/snapshot_release.py)
  4. release audit: stop if any payload piece is missing that tools/known_missing.txt doesn't list
Then review `git diff`, commit, tag and publish (see CONTRIBUTING.md, "Releases").
"""
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent
PACKS, OUT, UPDATE = ROOT / 'packs', ROOT / 'out', ROOT / 'update'
PY = [sys.executable, '-I']


def run(*args):
    r = subprocess.run(PY + [str(ROOT / 'tools' / args[0]), *args[1:]], cwd=ROOT, capture_output=True,
                       text=True, encoding='utf-8', errors='replace')
    return r.returncode, r.stdout + r.stderr


def main():
    apply = '--apply' in sys.argv
    code, log = run('build_packs.py')
    if code:
        sys.exit('build failed:\n' + log)
    plan = []
    for folder in sorted(d for d in PACKS.iterdir() if (d / 'layout.json').is_file()):
        pattern = json.loads((folder / 'layout.json').read_text(encoding='utf-8'))['zipName']
        version = json.loads((folder / 'pack.json').read_text(encoding='utf-8'))['version']
        new = pattern.replace('{version}', version)
        rx = re.compile('^' + re.escape(pattern).replace(re.escape('{version}'), r'[0-9][0-9.]*') + '$')
        old = sorted(p.name for p in UPDATE.glob('*.zip') if rx.match(p.name) and p.name != new)
        present = (UPDATE / new).is_file()
        if present and (UPDATE / new).read_bytes() != (OUT / new).read_bytes():
            # same name, different bytes: either rebuilt on another machine (fine) or changed without a version bump
            # (build_packs.py already refuses the latter), so keep the released file.
            pass
        if not present or old:
            plan.append((folder.name, old, new, present))
    if not plan:
        print('update/ already holds every built mod - nothing to stage')
    for mod, old, new, present in plan:
        print(f'{mod:22s} {", ".join(old) or "-":45s} -> {new}{"  (already there)" if present else ""}')
    if not apply:
        print('\n(dry run - run with --apply to change update/, manifests/ and BASELINE.txt)')
        return
    bak = UPDATE / '.replaced'
    for mod, old, new, present in plan:
        for o in old:
            bak.mkdir(exist_ok=True)
            shutil.move(str(UPDATE / o), str(bak / o))
        if not present:
            shutil.copy2(OUT / new, UPDATE / new)
    code, log = run('snapshot_release.py')
    if code:
        sys.exit('snapshot failed:\n' + log)
    setup = next(iter(sorted(ROOT.glob('*-Setup.exe'))), None)
    if setup is None:
        sys.exit('no setup EXE in the repository root - cannot audit')
    code, log = run('release_audit.py', str(setup), str(UPDATE), '--known-missing', str(ROOT / 'tools' / 'known_missing.txt'))
    print(log.strip().splitlines()[-1])
    if code:
        print(log)
        sys.exit('AUDIT FAILED - do not release. Old ZIPs are in update/.replaced/.')
    print('\nstaged. Replaced ZIPs are in update/.replaced/ (git-ignored). Next: git diff, commit, tag, publish.')


if __name__ == '__main__':
    main()
