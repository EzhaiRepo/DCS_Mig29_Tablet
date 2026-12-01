MiGTablet HUD FPV 0.3.9.1

0.3.9.1 (Claude, on Codex's 0.3.9)
- The FPV follows the aircraft's velocity up to 100 times a second instead of ground
  travel sampled every 0.05 s, so it moves as smoothly as the horizon and ladder.
- The HUD keys are now global commands. Bind the alignment keys (and the toggle, if you
  changed it) once more under "MiG Tablet HUD"; Left Ctrl + Left Shift + H toggles by
  default. From then on, other add-ons that add cockpit devices (FBW, night vision,
  test builds) no longer break these bindings.

With DCS closed, place the ZIP in the MiGTablet installer's update folder.
Refresh the installer and apply HUD FPV.

Each cockpit starts in the stock HUD mode. Use Toggle true-angle HUD to select
the custom horizon, pitch ladder, angle of attack and G readouts. The default
keyboard shortcut is Left Ctrl + Left Shift + H.

The 0-degree stroke and the labeled pitch bars share one attitude reference.
DCS supplies pitch and roll to the indicator when it draws the ladder. The
FPV follows the aircraft velocity up to 100 times a second. Bar spacing is 5 degrees through
60 degrees of aircraft pitch and 10 degrees beyond that.

Use the existing Raise, Lower, Move left and Move right HUD alignment commands.
With weight on the wheels and the custom HUD displayed, a keypress shifts the
horizon, the entire ladder and the FPV together. In flight, or while the stock
HUD is selected, the same keys adjust only the FPV. Each press moves 0.25 degrees.
Manual settings are stored in Config/MiGTablet-HUD-alignment.txt under the DCS
Saved Games profile and restored at the next spawn. The horizon reference is
fixed between manual adjustments. The pitch ladder starts horizontally centered
at the module's +2-degree sight position within its baked HUD picture. The
initial FPV offset is +0.25 degrees right and +2.00 degrees up in that picture.
