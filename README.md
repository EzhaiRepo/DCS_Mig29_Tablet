# MiGTablet for the DCS MiG-29

A kneeboard tablet and cockpit additions for the DCS World MiG-29 (Fulcrum):

- moving map with routes and airport information;
- HARM threat targeting with SR/TR selection;
- optional RWR tape, HUD flight-path overlay, experimental FBW, weapon packs, browser
  and music player.

DCS is pinned to **2.9.32.30490** (setup 0.6.26). Other DCS versions are not supported.

## Installing (players)

Download the latest **GitHub Release** (setup EXE plus `update` folder), keep them
together, close DCS and run the setup. `README.txt` holds the installer's own notes.
`BASELINE.txt` at the release tag lists the SHA-256 of every file, so you can check
your download.

## What's in this repository

| Path | What |
|---|---|
| `packs/<Mod>/` | Source of each update ZIP, one folder per mod: `src/` installed files, `patches/` text added to stock DCS files, `pack.json` install records. |
| `assets/` | Binary payloads (DLL, textures, models, sounds); not in git, downloaded from the `assets` Release. |
| `manifests/` | Install records of the setup and every update pack (generated). |
| `BASELINE.txt` | Hash list of the binaries of this build (generated). |
| `tools/` | Snapshot, audit and sandbox install-test scripts (Python 3). |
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
