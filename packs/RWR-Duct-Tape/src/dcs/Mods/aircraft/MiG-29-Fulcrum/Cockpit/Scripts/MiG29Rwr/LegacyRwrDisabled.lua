-- Retain native class/links/panel controls, as F4 retains its RWR interface.
dofile(LockOn_Options.script_path..'ASE/L006LM/L006LM.lua')
device_timer_dt=172800
-- Disable reception explicitly, rather than claiming a long update period stops events.
-- Preserve antenna count/structure required by native damage and panel interfaces.
initial_check_sensitivity=300
initial_check_sensitivity_cw=300
pulse_power_level_threshold=300
cw_power_level_threshold=300
for _,eye in ipairs(eyes) do eye.sensitivity=300;eye.sensitivity_cw=300 end
