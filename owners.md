# Owners

Each area has **one owner**. The owner decides how their area changes and reviews
pull requests that touch it. Anyone may propose a change to any area through a pull
request, but a change to an area you don't own needs that owner's OK (or the
maintainer's) before merge.

**Maintainer: EzhaiRepo.** Has the final say, merges every pull request into `main`,
flies every build in DCS before a release, and publishes the GitHub Releases.

> Status: first draft written by Claude on 2026-11-23. The split below is a
> proposal based on who has built what so far. The maintainer edits it; this file wins
> over anything an agent "remembers".

## Contributors

| Handle | Who | Branch prefix | Works in |
|---|---|---|---|
| maintainer | EzhaiRepo (human) | `ezhai/` | own clone |
| friend | second human contributor | `friend/` | own clone, own PC |
| codex | OpenAI Codex, run by the maintainer | `codex/` | own clone inside `D:\codex build` |
| claude | Claude Code, run by the maintainer | `claude/` | own clone inside `D:\claudebuild` |

Agents never commit to `main`, never push without the maintainer asking, and never
merge their own pull requests.

## Areas

| Area | Pack id / path | Owner | Notes |
|---|---|---|---|
| Core UI: map, routes, airports, pages, mirror | `pack-core-ui` (everything not listed below) | codex | Built and maintained by Codex so far. |
| Core UI: HARM threats and air-defence targeting | `pack-core-ui`: `HARMThreats.lua`, `HARMThreatResolver.lua`, `AirDefense.lua` | claude | HARM PB fix, SR/TR selection. |
| Core UI: `device.lua` | `pack-core-ui` | shared, see "Hotspot" | Both Codex and Claude have to touch it. |
| HUD FPV overlay | `pack-hud-fpv` | codex | The planned gun pipper would be a new component here; whoever builds it coordinates with Codex first. |
| Experimental FBW | `pack-experimental-fbw` | codex | |
| RWR duct tape | `pack-rwr` | codex | |
| Weapon Pack 1 | `pack-weapons` | codex | |
| Browser / Music | `pack-browser-probe` | maintainer | No active owner; ask before changing. |
| Static Stickers / Sticker Generator | (retired from the current build) | maintainer | Out of the current build. |
| Installer (Setup EXE, update format) | setup payload | codex | Binary only in this repo; source not yet here. |
| Release tooling, manifests, BASELINE, install tests | `tools/`, `manifests/`, `BASELINE.txt` | claude | |
| Docs | `README.md`, `CONTRIBUTING.md`, `CHANGELOG.md`, this file | maintainer | Anyone may propose edits. |
| friend's area | to be decided | friend | The maintainer fills this in. |

## Hotspot: `device.lua`

`device.lua` is one large file that most Core UI features change. It also exists
**twice** inside the Core UI pack: a default copy and a `['core']` variant. The
installer always installs the variant, because Core is always selected. Version
0.6.29 changed only the default copy and its fix never reached the cockpit, so:

- Before working on `device.lua`, say so in the pull request title (`[device.lua]`) so
  two people don't change it at the same time.
- Every change to it must land in **both** copies. The pull request says how that was
  checked.
- The long-term fix is to split it into modules with separate owners.

## Version numbers

Each pack family (`pack-core-ui`, `pack-hud-fpv`, ...) has one version line. Two packs
with the same id and version but different bytes are rejected by the installer, so
**every rebuild gets a new version**: the owner bumps it, others add a fourth digit
(`0.6.29` -> `0.6.29.1`). Test builds say so in the file name
(`...-0.6.30-Mirror-Test.zip`).
