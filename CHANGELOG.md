# Changelog

Newest first. Pack versions are per pack family (see `owners.md`). Entries before the
repository existed are reconstructed from release notes and may be incomplete.

## Release v1.0.2-beta (2026-12-18, pre-release)

For **DCS 2.9.34.31370**. One file: `MiGTablet-1.0.2-beta-Setup.exe`, with every pack inside.
Published as a pre-release: built and sandbox-tested, not flown on 2.9.34 yet. 1.0.1 stays Latest.

| Pack | Version |
|---|---|
| Core UI | **0.6.37.4** |
| HUD FPV | 0.3.9.1 |
| Night Vision | 0.2.3 |
| Experimental FBW | **0.3.0** |
| RWR duct tape | 0.6.22 |
| Weapon Pack 1 | **0.6.20.3** |
| Browser | 1.5.1 |
| Music | 1.5.2 |

### DCS 2.9.34.31370, claude
- The five native DLLs are retargeted to 2.9.34.31370 the same way as for 2.9.32 (stored DCS
  build values only; no code changed). Core UI 0.6.37.4 carries Native and Link16, Weapon Pack 1
  0.6.20.3 carries IAM, HARM and Cruise. Not flown yet.
- ED changed `CoreMods/aircraft/MiG-29-Fulcrum/MiG-29-Fulcrum.lua` (a new `parachute_name`
  line). Weapon Pack 1's patch is rebased onto the new stock file: every variant's result is the
  1.0.1 result plus exactly ED's change.
- The setup requires DCS 2.9.34.31370 (`build_installer.py --dcs-version`).

### Tablet performance, claude
- Core UI 0.6.37.4: the air-defence range rings are recalculated only when a site's radius or the
  map zoom changes, plus every 30 minutes (12-17 ms per update before, 2-3 ms after, measured
  offline). Same change in `device.lua` and `device@core.lua`.

### INDI flight controller, claude
- Experimental FBW 0.3.0: `FlightAssist.lua` is the 3-axis INDI controller (same device slot and
  commands). It is on at the start of every flight and takes over after liftoff; the existing
  toggle switches to DIRECT. New optional axis "MiG INDI - Yaw (pedals)" in the joystick list.

### Installer 1.0.2 beta, claude
- Upgrading after a DCS update no longer stops with "File changed outside installer":
  - a patched file that ED replaced with the stock file this setup's patch is built on is taken
    as the new original;
  - a hooked file (`Export.lua`, `MissionScripting.lua`) that another tool rewrote keeps that
    tool's lines; only the MiGTablet block is put back;
  - a file that already holds bytes this setup installs is accepted as is.
  Any other changed file still stops the setup with nothing modified.

## Release v1.0.1-beta (2026-12-05)

For **DCS 2.9.32.30490**. One file: `MiGTablet-1.0.1-beta-Setup.exe`, with every pack inside.
Fixes weapon select, XFER and the native RWR reader on DCS 2.9.32: the five native DLLs
pinned the DCS build they were made for (2.9.31.29434) and switched themselves off on 2.9.32.

| Pack | Version |
|---|---|
| Core UI | **0.6.37.3** |
| HUD FPV | 0.3.9.1 |
| Night Vision | 0.2.3 |
| Experimental FBW | 0.2.5 |
| RWR duct tape | 0.6.22 |
| Weapon Pack 1 | **0.6.20.2** |
| Browser | 1.5.1 |
| Music | 1.5.2 |

### Native DLLs retargeted to DCS 2.9.32.30490, claude
- Core UI 0.6.37.3 carries `MiGTabletNative.dll` and `MiGTabletLink16Owned-v12.dll`, which
  replace the setup's 2.9.31 copies. Its Lua is unchanged.
- Weapon Pack 1 0.6.20.2 carries the new `MiGTabletIAM.dll`, `MiGTabletHARM.dll` and
  `MiGTabletCruise.dll`. Its ZIP name now has the version, like the other packs.
- The DLLs were patched, not rebuilt (the Native source is not available). Only the stored DCS
  build values changed: module hashes, PE timestamps and sizes, export addresses, and the first
  bytes of each DCS function they bind. A function was only accepted when its 2.9.31 and 2.9.32
  code decode to the same instructions, differing only in relative addresses.
- Flown by the maintainer on 2.9.32.30490: weapon select, XFER, the SPO-15 reader, JDAM and HARM.
  SLAM and Link16 receive are not flown yet.
- The packs are byte for byte the DLLs that were flown. The other six packs are those of 1.0.
- Installer 1.0.1 beta: only the version changed.
- The checks take binary pieces that are not in the assets bundle from the setup's ZIPs
  (`check_bundled.py --assets`).

## Release v1.0.0-beta (2026-12-04)

For **DCS 2.9.32.30490**. One file: `MiGTablet-1.0.0-beta-Setup.exe`, with every pack inside.
Run it, tick the packs you want, apply. The packs are the ones of v0.6.26, byte for byte.

| Pack | Version |
|---|---|
| Core UI | 0.6.37.2 |
| HUD FPV | 0.3.9.1 |
| Night Vision | 0.2.3 |
| Experimental FBW | 0.2.5 |
| RWR duct tape | 0.6.22 |
| Weapon Pack 1 | 0.6.20.1 |
| Browser | 1.5.1 |
| Music | 1.5.2 |

### Installer 1.0 beta, claude
- The setup carries every pack (`updates/*.zip` in its payload) and offers each one as a
  selectable feature. An `update` folder beside it still works for newer packs.
- Installs from the setup alone match setup 0.6.26 plus the 8 ZIPs, file for file
  (`tools/compare_installs.py`), and it upgrades an existing 0.6.26 install in place.
- The installer source is in the repository for the first time (`installer/`, #10): the
  0.6.24 source from the maintainer's PC plus the three 0.6.26 changes decoded from the
  shipped program, which it matches instruction for instruction.
- The window shows the version (1.0 Beta) and the icon again, and lists all nine features.


For **DCS 2.9.32.30490**. Made from the package installed on the maintainer's PC: setup
`MiGTablet-0.6.26-Setup.exe` (Codex, 2026-11-26) and 8 update ZIPs, byte for byte.

| Pack | Version |
|---|---|
| Core UI | 0.6.37.2 |
| HUD FPV | 0.3.9.1 |
| Night Vision | 0.2.3 |
| Experimental FBW | 0.2.5 |
| RWR duct tape | 0.6.22 |
| Weapon Pack 1 | 0.6.20.1 |
| Browser | 1.5.1 |
| Music | 1.5.2 |

### Setup 0.6.26, codex
- DCS 2.9.32 changed the stock cockpit model. Setup 0.6.26 rebuilds the two tablet cockpit
  models from the new one; setup 0.6.25 needs the 2.9.31 model.
- The packs still say DCS 2.9.31.29434. The setup's `compatibleUpdateHashes` list names the
  exact ZIPs it accepts on 2.9.32.
- Window title and file version now match the file name (#9).

### HUD FPV 0.3.5 - 0.3.9.1, codex and claude (0.3.9.1 not confirmed in flight)
- The horizon and ladder use DCS's render-time pitch and roll (0.3.9). The reference is
  fixed; on the ground the alignment keys move horizon, ladder and marker together, and
  the setting is saved.
- The marker follows the aircraft's velocity at up to 100 Hz (0.3.9.1).
- The HUD keys are global commands, so other add-ons can't break their bindings. Bind the
  alignment keys once more; Left Ctrl + Left Shift + H toggles by default (0.3.9.1).

### Night Vision 0.2.3, codex
- The optional white rim reaches 5 nautical miles instead of 150 m (#29).

## Release v0.6.37.2 (2026-11-24, not published; superseded by v0.6.26)

Setup `MiGTablet-0.6.25-Setup.exe` (unchanged; its window still says 0.6.24, #9). Put the
update ZIPs in the `update` folder next to the setup, run the setup, pick the features.

| Pack | Version |
|---|---|
| Core UI | 0.6.37.2 |
| HUD FPV | 0.3.4 |
| Night Vision | 0.2.2 (new) |
| Experimental FBW | 0.2.5 |
| RWR duct tape | 0.6.22 |
| Weapon Pack 1 | 0.6.20.1 |
| Browser | 1.5.1 |
| Music | 1.5.2 |

The Core UI ZIPs are the ones the maintainer flew (hashes in `BASELINE.txt`). The 0.6.30
Mirror Test ZIP is gone: one Core UI ZIP again (#3).

### Core UI 0.6.37.2, claude (flown)
- #28: R-73, R-60, R-60M and the gun fire again after an inner-pylon tablet weapon is
  released. The tablet only takes the trigger while a tablet weapon is there to release;
  an emptied tablet station deselects itself; a hidden tablet or an open input only holds
  back tablet weapons. Flown by the maintainer on 2026-11-24.

### Core UI 0.6.35 - 0.6.37.1, codex
- Rebuilt on stable 0.6.29.2. Cockpit snapshot files are read as data, not run as Lua (#6).
  The native module stays private to the mission loader (#4).
- Camera: Home > Camera and Navigation > Settings > Open Camera preview the centre mirror;
  Flip Image; LEFT / RIGHT / UP / DOWN move the mirror. Shipped, not flown yet.
- Weapon page marks an emptied station EMPTY; tap it to clear the selection (0.6.37.1).

### Night Vision 0.1.0 - 0.2.2, codex (new)
- Right Shift + N toggles the MiG-29A goggles; hold Right Shift + `=` / `-` for brightness.
- Optional "NVG white rim - alignment test" component: muted blue-green phosphor with white
  rims on depth edges. It patches DCS's shared HDR night-vision shader, so other aircraft
  show it too while it's installed. Improvements and remaining cockpit checks: #29.

### HUD FPV 0.3.3 - 0.3.4, codex
- The marker trace compares the marker with the travel at the same simulation time (#17).
- The FPV ring and wings use the native HUD stroke, so the marker shows at night.
- If "Toggle true-angle HUD" does nothing, bind it again (category "MiG Tablet HUD"): DCS
  keeps bindings by device number, and a test build with an extra cockpit device moved it.

## Build 2026-11-23

Setup `MiGTablet-0.6.25-Setup.exe`. The file name says 0.6.25, but the window title and
file version say 0.6.24.

| Pack | Version |
|---|---|
| Core UI | 0.6.29.1 and 0.6.30 Mirror Test (0.6.30 wins) |
| HUD FPV | 0.3.2 |
| Experimental FBW | 0.2.5 |
| RWR duct tape | 0.6.22 |
| Weapon Pack 1 | 0.6.20.1 |
| Browser | 1.5.1 |
| Music | 1.5.2 |

Not part of the project at the moment: Static Stickers, Sticker Generator, Weapon Pack 2
and anything MiG-29 AM related.

### Core UI 0.6.29.2, claude (merged, not flown yet)
- HARM threat list respects the server's object-export setting (#8). When a multiplayer
  server blocks object export, the HARM resolver no longer reads the mission's units (the
  air-defence page already behaved this way). No change in single player.
- Note: Mirror Test 0.6.30 still has the old resolver and overrides 0.6.29.2 when both are
  installed (#3).

### Core UI 0.6.30 (Mirror Test), codex
- Test build on top of 0.6.29.1; changes `device.lua` and `page.lua`.
- Keeps the 0.6.29.1 airport taps.

### Core UI 0.6.29.1, claude
- Tapping an airport **name** opens its airport information. 0.6.29 added this only to
  the unused default copy of `device.lua`; this version puts it in the installed Core
  variant.
- Tapping an airport **marker** opens its airport information from any tab. Before, it
  only showed a notice. A waypoint on the same spot still takes the marker tap.

### Core UI 0.6.29, codex
- Airport-name tap (did not reach the cockpit, see 0.6.29.1).

### Core UI 0.6.28, claude
- Search (SR) and tracking (TR) radars can be selected on the tablet for SA-2, SA-3,
  SA-5, SA-6, SA-10 and SA-11.

### Core UI 0.6.27, claude
- HARM threat fix: PB release on the selected threat (merged from the separate
  HARM-Threats pack, which is retired). Flight-tested on codes 134, 129 and 120.

### Static Stickers 0.6.23.1, claude
- Adds three payload pieces missing from 0.6.23. Without them, the installer stopped
  with "Missing payload" for some RWR/Stickers combinations.

## 0.6.20 release candidate (2026-11-19)
- Weapon Pack 1: JDAM, LGB, HARM and SLAM.
- Browser and Music became separate optional ZIPs. Static stickers, sticker generator and
  cargo camera were excluded from distribution.
