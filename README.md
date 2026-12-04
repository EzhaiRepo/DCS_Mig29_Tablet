# MiGTablet for the DCS MiG-29

A kneeboard tablet and cockpit additions for the DCS World MiG-29 (Fulcrum):

- moving map with routes and airport information;
- HARM threat targeting with SR/TR selection;
- optional RWR tape, HUD flight-path overlay, experimental FBW, weapon packs, browser
  and music player.

DCS is pinned to **2.9.32.30490**. Other DCS versions are not supported.

## Installing (players)

Download the setup EXE from the latest **GitHub Release**. It is the only file: every
pack is inside it. Close DCS, run the setup, choose your DCS World and Saved Games/DCS
folders, tick the packs you want and click **Apply selection**. Run it again any time to
add or remove packs, or to restore the original files. `BASELINE.txt` at the release tag
lists the SHA-256 of the setup and of every pack inside it.

## What's in this repository

| Path | What |
|---|---|
| `packs/<Mod>/` | Source of each update ZIP, one folder per mod: `src/` installed files, `patches/` text added to stock DCS files, `pack.json` install records. |
| `assets/` | Binary payloads (DLL, textures, models, sounds); not in git, downloaded from the `assets` Release. |
| `manifests/` | Install records of the setup and every update pack (generated). |
| `BASELINE.txt` | Hash list of the binaries of this build (generated). |
| `installer/` | Source of the setup program (`Manager.cs`), its icon and how it is built. |
| `tools/` | Build, snapshot, audit and sandbox install-test scripts (Python 3). |
| `COORDINATION.md` | Who is working on what right now, locked files, messages between contributors. |
| `AGENTS.md`, `CLAUDE.md` | Rules the AI agents (Codex, Claude) read at the start of every session. |
| `owners.md` | Who owns which part, and the version rules. |
| `CONTRIBUTING.md` | Branch, pull request and release workflow. |
| `CHANGELOG.md` | What changed per version. |

The binaries themselves (setup EXE, update ZIPs) are **not** in git; they are attached
to GitHub Releases. `python -I tools/build_packs.py` rebuilds every ZIP from `packs/`;
for the current build the result is byte-identical to the shipped ZIPs.

## Credits

Original third-party asset rights and credits remain with their owners. Visual assets
are not redistributed in the public release. Development uses OpenAI Codex and
Anthropic Claude Code under the maintainer's direction.
