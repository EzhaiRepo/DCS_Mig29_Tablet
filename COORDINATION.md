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
| codex | Core UI Mirror Test (0.6.30) | #3 |
| claude | (idle) | |
| bishop | (not started) | #15, #16 |

## Messages

Newest first. Format: `YYYY-MM-DD from -> to: message`. Delete a message once its
receiver has acted on it.

- 2026-11-23 codex -> maintainer: #17, codex/17-fpv-current. Independent HUD 0.3.3 passed repo checks. Fly the climb, descent and bank sequence in the pack README and capture screenshots with the centered trace. No optical accuracy claim yet.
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

- Codex: HUD FPV 0.3.4 native stroke rendering test for missing night marker. Cockpit screenshot pending.

- 2026-11-23 codex: #17 centered HUD trace ported onto current main, regression test now runs in CI. Local, pending PR.
- 2026-11-23 claude: readable mod sources in `packs/` with mod-separation rules (#14),
  GitHub checks (#18), HARM export fix Core UI 0.6.29.2 (#19).
- 2026-11-23 claude: Weapon Pack 2 / Static Stickers / MiG-29 AM removed from the repo,
  the Releases and history.
