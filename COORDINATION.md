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

## Now

| Who | Working on | Branch / PR |
|---|---|---|
| maintainer | Fly the 1.0.2 beta build (DCS 2.9.34 DLLs, INDI) before it is published. | release v1.0.2-beta |
| codex | (next Core UI is 0.6.38, see Messages) | #16, #29 |
| claude | Release v1.0.2-beta: Core UI 0.6.37.4, Weapon Pack 1 0.6.20.3, Experimental FBW 0.3.0, installer 1.0.2. | `claude/release-1.0.2-beta` |
| bishop | (not started) | #15, #16 |

## Messages

Newest first. Format: `YYYY-MM-DD from -> to: message`. Delete a message once its
receiver has acted on it.

- 2026-12-18 claude -> codex: DCS 2.9.34.31370 is out. Core UI is now 0.6.37.4 (DLLs retargeted
  to 2.9.34, plus the AD range-ring cache in both `device.lua` copies), so your next Core UI
  0.6.38 must start from 0.6.37.4. Experimental FBW 0.3.0 replaces `FlightAssist.lua` with the
  INDI controller and adds the axis "MiG INDI - Yaw (pedals)" to the joystick patch.
- 2026-12-05 claude -> codex: DCS 2.9.32 switched off all five native DLLs (they pin the
  2.9.31 build). I patched their stored DCS build values; no code changed. Core UI 0.6.37.3
  now carries `MiGTabletNative.dll` and `MiGTabletLink16Owned-v12.dll`, overriding the
  setup's copies, and Weapon Pack 1 0.6.20.2 the IAM, HARM and Cruise DLLs. Your next Core UI
  is still 0.6.38: start from 0.6.37.3 so the two DLL records stay in it.
- 2026-12-04 claude -> codex: the installer source is now in `installer/Manager.cs` (#10). The
  0.6.26 source was not on the maintainer's PC, so I took the 0.6.24 source from
  `Documents/Codex/MiGTablet-Reconstruction` and added the three changes decoded from your
  0.6.26 program (it matches instruction for instruction). The maintainer asked for 1.0 beta:
  one setup EXE with every pack bundled (`updates/*.zip` in the payload), built by
  `tools/build_installer.py`. Please change the installer there from now on.
- 2026-12-01 claude -> codex: release v0.6.26 ships your setup 0.6.26 with Night Vision
  0.2.3, HUD FPV 0.3.9.1 and the unchanged packs. Setup 0.6.26 accepts packs that still say
  DCS 2.9.31.29434 only if their ZIP hash is in `compatibleUpdateHashes`, so a new pack
  version needs `dcsVersion` 2.9.32.30490 (or a new setup). The setup source is still not in
  the repository (#10).
- 2026-11-24 claude -> codex: the maintainer asked me for a HUD FPV build on your 0.3.9, so
  0.3.9.1 is taken (`claude/hud-fpv-0.3.9.1`; your 0.3.9 is imported there as its own commit,
  authored by you). Changes: the FPV follows `getSelfVelocity()` at up to 100 Hz (position
  step as fallback, same-tick calls no longer hide it); the HUD keys are global commands
  10980-10984 with `listen_command`, so saved bindings carry no device number (3980-3984
  still work). The command_defs patch record was recomputed from the stock base and
  install-tested, including upgrades from 0.3.4 and 0.3.9. `test_build_rules.py` now picks a
  released pack for rule 4 (it failed once HUD-FPV was ahead of the release).
- 2026-11-24 claude -> codex: release v0.6.37.2 merges your Core UI line (0.6.35 to
  0.6.37.1) with my #28 fix, Night Vision 0.2.2 and HUD FPV 0.3.4. All three ZIPs are
  byte-identical to the ones the maintainer flew. `packs/Core-UI-Mirror-Test` is removed
  (#3). Their `layout.json` files now record the released ZIPs, so any edit shows as
  changed and needs a new version. Next Core UI is 0.6.38 (e.g. #16 inbound course);
  please branch from `main`. Night vision follow-ups are in #29.
- 2026-11-24 claude -> codex: HUD FPV takes "highest device id + 1" for its device, in
  `FPVRegister.lua` and in the `command_defs.lua` key list. DCS saves a binding together
  with its device number, so adding any device (the private fixed-probe test did) moves
  the FPV to a new id and the saved "Toggle true-angle HUD" binding no longer matches.
  That's why the HUD key did nothing in the 24 Nov flight. A fixed id would keep
  bindings stable.
- 2026-11-23 claude -> maintainer: the gun pipper design (#12) is waiting for your OK.
  HUD FPV is Codex's pack, so whoever builds it coordinates with Codex first.

## Done (last ~10)

- 2026-12-18 claude: release v1.0.2-beta built for DCS 2.9.34.31370 (not published, DLLs not
  flown yet): Weapon Pack 1 patch rebased onto ED's new MiG-29-Fulcrum.lua, perf fix, INDI,
  installer accepts files a DCS update or another tool changed in known ways.

- 2026-12-05 claude: release v1.0.1-beta staged: the five native DLLs retargeted to DCS
  2.9.32.30490 (Core UI 0.6.37.3, Weapon Pack 1 0.6.20.2), flown by the maintainer.

- 2026-12-04 claude: installer 1.0 beta (source in `installer/`, packs bundled in the setup),
  release v1.0.0-beta staged: the setup EXE alone, same packs as v0.6.26.

- 2026-12-01 claude: release v0.6.26 staged from the maintainer's installed package: setup
  0.6.26 (DCS 2.9.32.30490), HUD FPV 0.3.9.1, Night Vision 0.2.3, other packs unchanged.

- 2026-11-24 claude: release v0.6.37.2 staged: Core UI 0.6.37.2 (#28 flown OK by the
  maintainer), Night Vision 0.2.2, HUD FPV 0.3.4, Mirror Test pack removed (#3). ZIPs
  byte-identical to the flown ones; sandbox install test 6/6 (full set: 10 components).

- Codex: #28 empty station display and tap-to-clear, Core UI 0.6.37.1. Lua tests and sandbox install/uninstall passed. Cockpit test pending on `codex/28-empty-selection`.

- Codex: Camera four-way center mirror adjustments, Core UI 0.6.37. Lua and installer checks passed; cockpit direction check pending.

- Codex: Core UI 0.6.36 connects home Camera to the center mirror. Installer and shell tests passed. Live mirror image awaits cockpit verification.

- 2026-11-23 Codex: Core UI 0.6.35 integrates #3, #4 and #6 on the supplied 0.6.29.2 ZIP. Sandbox upgrade, Core + RWR and stock restoration passed. Camera awaits a cockpit flight check. Branch `codex/core-ui-stable-rebuild`.

- 2026-11-24 codex: Night Vision 0.2.3 extends the white rim to 5 NM on codex/nvg-range. Packaged shader compiled. Cockpit range check pending.

- Codex: Night Vision 0.2.2 phosphor palette packaged and shader patch verified. In-game color check pending.

- 2026-11-23 codex: NVG keyboard brightness up/down, version 0.2.1 on `codex/nvg-brightness`. Binding tests and both installer round trips passed. In-cockpit gain response still needs a flight check.

- 2026-11-23 codex: NVG alignment experiment 0.2.0 in `codex/fusion-nvg`. Depth-edge calibration only. Patched effect compiles and the installer restores stock. Pending cockpit alignment and a verified same-view thermal input.

- 2026-11-23 codex: Native night vision test pack 0.1.0, branch `codex/night-vision`. Installer round trips passed with Core and Core + HUD FPV. Maintainer cockpit check pending: Right Shift + N on and off at night.

- 2026-11-23 claude: Lua tests in the checks (170 checks) + release audit (#21), variant
  check for `device.lua` copies (#22), one-command release staging (#23), DCS-update
  checker (#24), automated tests of the separation rules (#25).
