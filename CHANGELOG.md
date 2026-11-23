# Changelog

Newest first. Pack versions are per pack family (see `owners.md`). Entries before the
repository existed are reconstructed from release notes and may be incomplete.

## Current build (2026-11-23)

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
