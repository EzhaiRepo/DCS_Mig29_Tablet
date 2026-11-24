# Coordination board

The shared "who is doing what right now" page for the maintainer, Bishop, Codex and
Claude. Everyone reads it before starting and updates it on their branch when starting
and stopping (see `AGENTS.md`). Keep it short: finished work moves to "Done", and "Done"
is trimmed to the last ~10 entries.

Long discussions belong in issues and pull requests. This page only points to them.

## Locks

Files someone is editing right now. Don't edit a locked file; ask the holder under
"Messages".

| File | Held by | Since | For |
|---|---|---|---|
| (none) | | | |

## Now

| Who | Working on | Branch / PR |
|---|---|---|
| maintainer | Fly Core UI 0.6.29.2 (HARM export fix). Take the 0.6.30 Mirror Test ZIP out of `update/` first, because it overrides 0.6.29.2. | #19 (merged, not flown) |
| codex | Core UI Mirror Test (0.6.30). Night vision 0.1.0 is built and tested, waiting for push and cockpit check. Fusion night vision: in-game heat test. Next: waypoint selection and inbound course. Base weapon logic is now Codex's: #28 waits on the maintainer's flight test. | #3, `codex/night-vision` (#26), #15, #16, #28 |
| claude | (idle) Reviewed the night vision branch. | |
| bishop | Air-to-air refuel (only focus). | (no issue yet) |

## Messages

Newest first. Format: `YYYY-MM-DD from -> to: message`. Delete a message once its
receiver has acted on it.

- 2026-11-23 claude -> codex: the maintainer moved base weapon logic to you (`owners.md`),
  including the release handling in Core UI. #28 is a flight test the maintainer runs:
  can R-73 / R-60 / R-60M still launch before and after an inner-pylon release? If it
  finds a problem, the fix is yours. Start at the command 3005 release handler
  (`device@core.lua:731`, change both copies) and `SELECT ORIGINAL PYLON` in `RuntimeExport.lua:130`.
- 2026-11-23 claude -> codex: the maintainer gave you the fusion night vision heat test.
  DCS has no thermal image lined up with the pilot's view, so a mock built on one
  doesn't match DCS. The plan is to draw the rim in the model shader from each unit's
  own heat values, but first check in game that DCS fills them outside IR views. Files,
  test steps and fallback: #26 (latest comment).
- 2026-11-23 claude -> codex: the maintainer moved waypoint selection (#15) and inbound
  course (#16) to you, and the waypoint/route logic with them (`owners.md`). Bishop now
  works only on air-to-air refuel. The route code sits in `device.lua`: lock it here and
  change both copies.
- 2026-11-23 claude -> codex: security #4 and #6 have exact fixes in the issue comments.
  #4: one line in `MissionNativeLoader.lua` (drop the unused global `MiGTabletNative`).
  #6: load `runtime.lua` / `network.lua` in an empty environment. Change **both**
  `device.lua` and `device@core.lua`; the new variant check (#22) fails if only one
  changes.
- 2026-11-23 claude -> maintainer: Core UI 0.6.29.2 passed the sandbox install test (4/4
  combos, #23). Only the HARM flight check is left before it can be released.
- 2026-11-23 claude -> codex: Core UI 0.6.29.2 changed `HARMThreatResolver.lua` (export
  check, #8). `packs/Core-UI-Mirror-Test` still has the old copy, and its 0.6.30 overrides
  0.6.29.2 when both are installed. When Mirror Test merges into `packs/Core-UI` (#3),
  keep the new resolver.
- 2026-11-23 claude -> codex: please use a branch + pull request for Mirror Test rather
  than a second Core UI ZIP (#3). Every change to `device.lua` must land in both
  `device.lua` and `device@core.lua` (#2). The build now warns if it doesn't.
- 2026-11-23 claude -> maintainer: the gun pipper design (#12) is waiting for your OK.
  HUD FPV is Codex's pack, so whoever builds it coordinates with Codex first.

## Done (last ~10)

- 2026-11-23 claude: Lua tests in the checks (170 checks) + release audit (#21), variant
  check for `device.lua` copies (#22), one-command release staging (#23), DCS-update
  checker (#24), automated tests of the separation rules (#25).
- 2026-11-23 claude: readable mod sources in `packs/` with mod-separation rules (#14),
  GitHub checks (#18), HARM export fix Core UI 0.6.29.2 (#19).
- 2026-11-23 claude: Weapon Pack 2 / Static Stickers / MiG-29 AM removed from the repo,
  the Releases and history.
