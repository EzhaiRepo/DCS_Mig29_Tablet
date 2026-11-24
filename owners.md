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
| bishop | Bishop (GitHub: sBishop-611) | `bishop/` | own clone, own PC. Current focus: air-to-air refuel only. |
| codex | OpenAI Codex, run by the maintainer | `codex/` | own clone inside `D:\codex build` |
| claude | Claude Code, run by the maintainer | `claude/` | own clone inside `D:\claudebuild` |

Agents never commit to `main`, never push without the maintainer asking, and never
merge their own pull requests.

## Areas

| Area | Pack id / path | Owner | Notes |
|---|---|---|---|
| Core UI: map, airports, pages, mirror | `packs/Core-UI` (everything not listed below) | codex | |
| Core UI: waypoint / route logic | `packs/Core-UI`: `NavigationLines.lua` and the route code in `device.lua` | codex | Moved from Bishop on 2026-11-23: waypoint selection (#15), inbound course (#16). See "Hotspot". |
| Core UI: HARM threats and air-defence targeting | `packs/Core-UI`: `HARMThreats.lua`, `HARMThreatResolver.lua`, `AirDefense.lua` | claude | HARM PB fix, SR/TR selection. |
| Core UI: `device.lua` | `packs/Core-UI` | shared, see "Hotspot" | Codex and Claude both touch it. |
| HUD FPV overlay | `packs/HUD-FPV` | codex | The planned gun pipper would be a new component here (#12). |
| Experimental FBW | `packs/Experimental-FBW` | codex | |
| Night vision | `packs/Night-Vision` | codex | 0.1.0 test pack on branch `codex/night-vision` (#26), not merged yet. |
| RWR duct tape | `packs/RWR-Duct-Tape` | bishop | |
| Weapon Pack 1 | `packs/Weapon-Pack-1` | bishop | Weapon Pack 2 is not part of the project at the moment. |
| Base weapon logic | weapon integration in the setup payload and the weapon packs; the release handling in Core UI | codex | Moved from Bishop on 2026-11-23. First item: stock air-to-air launch after an inner-pylon release (#28). |
| Tablet model and cockpit modelling | model files in the setup payload (cockpit EDM, tablet model) | bishop | Binary; lives in the assets Release, not in git. |
| Air-to-air refuel | not in any pack yet | bishop | Bishop's only current focus. New pack when it starts: `packs/Air-Refuel`. |
| Browser / Music | `packs/Browser`, `packs/Music` | maintainer | No active owner; ask before changing. |
| Static Stickers / Sticker Generator, Weapon Pack 2, MiG-29 AM | not in this repository | maintainer | Not part of the project at the moment. |
| Installer (Setup EXE, update format) | setup payload | codex | Binary only in this repo; source not yet here (#10). |
| Release tooling, manifests, BASELINE, install tests | `tools/`, `manifests/`, `BASELINE.txt` | claude | |
| Docs | `README.md`, `CONTRIBUTING.md`, `CHANGELOG.md`, this file | maintainer | Anyone may propose edits. |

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
