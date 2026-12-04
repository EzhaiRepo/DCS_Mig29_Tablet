# How we work

Four contributors: the maintainer, a friend, Codex and Claude (see `owners.md`).
Everyone uses the same flow. **Nobody changes `main` directly.**

## One-time setup

1. Get collaborator access: the maintainer adds you in GitHub under
   *Settings -> Collaborators*.
2. Clone into **your own folder**. Never share a working folder with another
   contributor or agent:

   ```
   git clone https://github.com/EzhaiRepo/DCS_Mig29_Tablet.git
   ```

3. Unpack the `assets` Release bundle into `assets/` (binary payloads the builds need).
   Then put the current binaries beside the clone: the setup EXE in the root and the update
   ZIPs in `update/`. Take them from the latest GitHub Release, or from the maintainer.
   Git ignores them (see `.gitignore`).
4. Agents commit under their own name, so history shows who did what:

   ```
   git config user.name "Claude (for EzhaiRepo)"
   ```

   Set it per clone (no `--global`).

## Every task

0. **Read `COORDINATION.md`.** Check what others are doing and which files are locked.
   Add your line under "Now" (and a lock for hotspot files) on your branch.

1. **Start from fresh `main`**

   ```
   git switch main
   git pull
   git switch -c claude/gun-pipper
   ```

   Use the branch prefix from `owners.md`. Use one branch per task.

2. **Work in your area.** If you need to touch someone else's area, say so in the pull
   request and ask them.

3. **Edit the source in `packs/<Mod>/src/`, raise `version` in `packs/<Mod>/pack.json`, build:**

   ```
   python -I tools/build_packs.py <Mod>
   ```

   The ZIP lands in `out/`. Copy it to `update/` (remove the older ZIP of the same mod).
   The build refuses to:
   - read files from another mod's folder;
   - let two different mods install or patch the same DCS file;
   - ship changed content under an already released version;
   - accept hand-edited patch text.

   Each mod stays its own ZIP. Never move files between mod folders without the owners'
   OK.

4. **Record and check:**

   ```
   python -I tools/setup_files.py        # once per setup version: base Lua for the tests
   python -I tools/check_lua.py
   python -I tools/run_lua_tests.py
   python -I tools/snapshot_release.py
   python -I tools/release_audit.py MiGTablet-0.6.26-Setup.exe update
   python -I tools/install_test.py MiGTablet-0.6.26-Setup.exe update "core" "core,rwr" "<your combo>"
   ```

   - `snapshot_release.py` updates `manifests/` and `BASELINE.txt`.
   - `release_audit.py` must show no new **MISSING** payloads. Those break installs.
   - `install_test.py` installs into a sandbox, checks every file, uninstalls, and checks
     DCS is back to byte-identical stock. Close DCS first.

5. **Commit.** The message says *what* changed and *why*, and how it was tested. Commit
   the pack's source and build script too, once that pack has source in the repo.

6. **Push your branch and open a pull request.** Attach the built ZIP to the pull
   request, or say where it is, so the maintainer can fly it. Include:
   - what changed in the cockpit (what the pilot will notice);
   - which install records changed (`git diff manifests/` shows it);
   - what was tested, and what was **not** tested (in-game flight, VR, multiplayer...).

   GitHub then runs the **checks** automatically (`.github/workflows/checks.yml`):
   - Lua syntax;
   - every mod is built with the separation rules;
   - unchanged mods must match `BASELINE.txt`.

   A red X means the change breaks one of the rules. The built ZIPs can be downloaded
   from the check run ("update-zips"). The sandbox install test still runs on a PC with
   DCS before a release.

7. **Review.** The maintainer, and the area owner if it isn't yours, reads the diff and
   flies the build. Fixes go on the same branch. The maintainer merges.

If `git pull` or the pull request reports a **conflict**, someone else changed the same
lines. Don't overwrite their work: merge `main` into your branch, keep both changes,
rebuild, and retest.

## Releases (maintainer)

1. Fly the merged changes. Pull requests labelled `needs-flight-test` must have been flown.
2. Stage the release on a branch:

   ```
   git switch -c release/v0.6.31
   python -I tools/stage_release.py            # dry run: shows which ZIPs get replaced
   python -I tools/stage_release.py --apply
   python -I tools/build_installer.py <previous setup EXE> update MiGTablet-<version>-Setup.exe
   python -I tools/check_bundled.py MiGTablet-<version>-Setup.exe update   # after snapshot_release.py
   python -I tools/snapshot_release.py
   python -I tools/install_test.py MiGTablet-<version>-Setup.exe <empty folder> "core" "core,rwr" "core,browser,music,experimental-fbw,hud-fpv,rwr,weapons,slam"
   python -I tools/compare_installs.py <previous setup EXE> update MiGTablet-<version>-Setup.exe "core" "<full selection>"
   ```

   From 1.0 the setup carries every pack. `build_installer.py` compiles `installer/Manager.cs`
   and bundles every ZIP in `update/` into the setup; `compare_installs.py` proves the new setup
   installs exactly like the previous setup plus those ZIPs (see `installer/README.md`).

   `stage_release.py` does four things:
   - builds every mod;
   - swaps each new ZIP into `update/`, moving the old one to `update/.replaced/`;
   - regenerates `manifests/` and `BASELINE.txt`;
   - stops if the release audit finds a missing payload piece.

   Close DCS before `install_test.py`.
3. Commit, open a pull request, and merge it once the checks are green.
4. Tag `main`:

   ```
   git tag v0.6.31
   git push origin v0.6.31
   ```

   GitHub then creates a **draft** Release with the setup EXE alone, after checking that it
   carries exactly the ZIPs in `BASELINE.txt`. The checks read the setup from the build Release
   named in `.github/workflows/checks.yml` (`SETUP_RELEASE`) and take the ZIPs from inside it;
   upload the setup EXE there first. No ZIPs go to GitHub.
   Check the draft, then publish.

## Never commit

- Binaries (EXE, ZIP, DLL): they go to Releases.
- API keys, tokens, passwords, anything from `Saved Games`.
- Third-party art or models: the public release excludes them for rights reasons.
- Files from another contributor's working folder that they haven't pushed themselves.
