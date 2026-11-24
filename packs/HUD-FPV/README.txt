MiGTablet HUD FPV 0.3.4
The FPV ring and wings use the native HUD stroke setup used by the visible horizon.
With DCS closed replace the previous HUD FPV ZIP in update. Refresh the installer and apply the HUD feature.
Stock HUD is selected at startup. The existing Toggle true-angle HUD binding selects the custom ladder, horizon, alpha and G readouts. The existing raise/lower/left/right bindings adjust only the FPV.
For a cockpit check, hold a steady climb near 40 degrees. Capture the HUD with both the FPV and labeled bars visible. MIGTAB_FPV_TRACE in Saved Games/DCS/Logs/dcs.log reports aircraft pitch, same-frame flight-path angle, predicted custom ladder reading at the marker and nearest bar. The following half-second displacement is logged separately. Parked path is a synthetic horizon reference. Only a screenshot confirms rendered placement.

Default FPV alignment is +0.25 degrees right and +2.00 degrees up. Each fresh cockpit session starts a new flight_test segment in the DCS log.
Alpha enlarged to match the observed digit height; the G row has extra clearance.

Issue 17 alignment flight test (degrees)
Fly a level leg, a steady climb, a steady descent, then bank left and right.
Capture the HUD during each segment. In steady flight, tap each alignment axis
once and capture the before/after views. The marker should move independently
of the horizon and ladder. Keep cockpit view and zoom fixed for each pair.
In dcs.log filter MIGTAB_FPV_TRACE for "centered t=". Each row uses the
preceding and following simulation ticks to estimate travel at the marker time.
R is right, U is up. raw_error_RU compares the untrimmed command with travel.
hud_error_RU includes manual alignment and the default optical offset. These
are angular commands; a screenshot is needed to evaluate optical placement.
Parked samples have no measured travel direction and produce no centered row.
