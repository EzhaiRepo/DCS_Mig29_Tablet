MiGTablet Core UI 0.6.37.4 (MiGTablet 1.0.2 beta, DCS 2.9.34.31370)

MiGTabletNative.dll and MiGTabletLink16Owned-v12.dll retargeted to DCS 2.9.34.31370 (stored DCS build values only;
no code changed). Faster tablet updates: the air-defence range rings are recalculated only when a site's radius or
the map zoom changes, plus every 30 minutes (offline: 12-17 ms per update before, 2-3 ms after). Site positions,
labels and inside/outside colours stay live.

MiGTablet Core UI 0.6.37.3 (MiGTablet 1.0.1 beta, DCS 2.9.32.30490)

Same Lua as 0.6.37.2. This pack now also carries the two Tablet Core DLLs, retargeted to DCS 2.9.32.30490:
MiGTabletNative.dll and MiGTabletLink16Owned-v12.dll. They replace the 2.9.31 copies from the setup, which
switched themselves off on 2.9.32 (weapon select, XFER and the native SPO-15 reader did nothing).
Only the stored DCS build values changed (module timestamps, sizes and hashes); no code changed.
Flown on 2.9.32.30490: weapon select, XFER and the SPO-15 reader work. Link16 receive not flown yet.

MiGTablet Core UI 0.6.37.2 (issue 28 test)

Codex's 0.6.37.1 plus Claude's trigger fix. R-73 / R-60 / R-60M and the gun get the trigger
again after an inner-pylon tablet weapon is released:
- The tablet's weapon system only takes the trigger while a tablet weapon is there to release.
  Clearing a station no longer keeps every trigger press on the tablet for the rest of the flight.
- A tablet station whose last weapon has gone is deselected by itself, about half a second later.
- A hidden or switched-off tablet, or an open tablet input, only holds back tablet weapons.
While a loaded tablet station is selected, the trigger still releases that weapon.
Not yet checked in DCS.

MiGTablet Core UI 0.6.37.1 (issue 28 test)

On the Weapon page, tap a station marked EMPTY to clear its stale selection. Loaded selections are green. The DCS log records the tablet and native station numbers when the inventory shows that the selected station is empty.

MiGTablet Core UI 0.6.37

Home > Camera: tap LEFT, RIGHT, UP or DOWN to adjust the cockpit center mirror in steps. Both the physical mirror and the tablet use this orientation.

MiGTablet Core UI 0.6.36

Tap Camera on the home screen. Flip Image reverses the preview. Tap the home bar to return. The preview uses the DCS center mirror. If blank, enable cockpit mirrors using Toggle Mirrors (default M).

MiGTablet Core UI 0.6.35

Navigation > Settings > Open Camera previews the center mirror. Flip Image changes its left/right orientation. Close Camera returns to the map.
Cockpit snapshot files are parsed as data. The native module is private to the mission loader.
Built on stable Core UI 0.6.29.2 (ZIP SHA-256 3710446727721ec365f96de5c588fcd986bf9c803117ca08bfbc8409f4204c3e).

MiGTablet Core UI 0.6.29.2 (update family pack-core-ui)

HARM threat list now respects the server's object-export setting (issue #8). When a
multiplayer server blocks object export, the HARM resolver no longer reads the mission's
units, the same as the air-defence page already did. Everything else is unchanged from 0.6.29.1.

----- earlier notes -----
MiGTablet Core UI 0.6.29.1 (update family pack-core-ui)

Same as 0.6.29, but the airport-name tap is now also in the copy of device.lua that the
installer actually installs (the Core variant). 0.6.29 changed only the unused default
copy, so its change never reached the cockpit. Replace 0.6.29 / 0.6.28 with this ZIP.
Also new: tapping an airport marker opens that airport's information from any tab
(it used to only show a notice). A waypoint on top of an airport still takes the marker
tap; the airport name always opens the airport.

----- earlier notes -----
MiGTablet Core UI 0.6.28 (update family pack-core-ui)

Everything in Core UI 0.6.27, plus search and tracking radars of SA-2, SA-3, SA-5, SA-6,
SA-10 and SA-11 are selectable in HARM PB and show their role on the tablet:

  map symbol   2S / 2T, 3T, 5S / 5T, 6, 10S / 10T, 11S / 11L   (S search, T track, L launcher)
  AD detail    e.g. PREPLANNED SA-11 SR SNOW DRIFT / ...        (also in the XFER message)

New selectable radars: P-19 Flat Face (SA-2/3 SR, code 122), Tin Shield (SA-5 RLS_19J6 and
SA-10 40B6MD sr_19J6, code 130), P-14 Tall King (SA-5 SR, code 136 - tablet-only, DCS has no
HARM code for it), SA-10 Flap Lid B (5H63C 30H6_tr, joins code 110; the old catalog name
"S-300PS 30N6 tr" is not a DCS unit). Codes as in DCS AN_ALR_HarmIDs.lua.
SA-5 and SA-10 search radars now also draw their system's ring, like their tracking radars;
the P-19 draws none (shared by SA-2 and SA-3). Other AD units display exactly as before.

Not yet checked in DCS: map symbols at all zoom levels and live PB release on the new radars.

----- Core UI 0.6.27 notes -----
MiGTablet Core UI 0.6.27 (update family pack-core-ui)

Everything in Core UI 0.6.26, plus the HARM PB threat fix (formerly the separate
HARM Threats 0.1.0 ZIP; remove that ZIP and Core UI 0.6.26 from the update folder):

- HARM PB release no longer fails with RELEASE ERROR / DATA INCOMPLETE on SA-2, SA-3,
  SA-5, SA-11 and SA-22 sites. The mission-side resolver (HARMThreatResolver.lua) reads
  the exact DCS type of every live mission unit every ~5 s; the old name-by-ID lookup
  never matched those radars.
- SA-19 Tunguska (code 120) and Currenthill SA-15 Tor M2 (code 132) added to the HARM
  catalog (HARMThreats.lua, cockpit and mission copies): selectable and XFER-able in
  HARM PB. Codes as in DCS AN_ALR_HarmIDs.lua. Map symbols and rings unchanged.

Not yet checked in DCS: live HARM PB release on these sites.

----- Core UI 0.6.26 notes -----
MiGTablet Core UI 0.6.25 (update family pack-core-ui)

Everything in Core UI 0.6.24, plus: the tablet's 3072 touch zones now follow the tablet
when it is hidden. "Hide tablet" moves the tablet 20 m away (argument 970); before,
the touch zones stayed in place and kept catching clicks meant for the switches
behind the hidden tablet. clickable.lua sets updatable=true on the touch zones, the
same way DCS modules mark buttons on moving parts (sticks, seats). Browser 1.5.1 and
Music 1.5.2 keep working (they need Core UI 0.6.23 or later).
Not yet checked in DCS: that the switches behind are clickable while hidden, touch
behaviour when shown, and frame-time cost of 3072 updating touch zones.
