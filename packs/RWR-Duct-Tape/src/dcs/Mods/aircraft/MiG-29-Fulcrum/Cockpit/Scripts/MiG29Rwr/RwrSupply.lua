-- F4 modernization architecture: isolated generic supply, native MiG bus observed.
local dev=GetSelf()
make_default_activity(.1)
need_to_be_closed=false
local function supply()
 local ok,v=pcall(get_cockpit_draw_argument_value,308) -- native 0..30 V gauge
 local on=ok and type(v)=='number' and v>=20/30
 dev:AC_Generator_1_on(on);dev:AC_Generator_2_on(on);dev:DC_Battery_on(on)
 local good,volts=pcall(dev.get_AC_Bus_1_voltage,dev)
 get_param_handle('MIGRWR_RWR_BUS_VOLTAGE'):set(good and tonumber(volts) or 0)
 get_param_handle('MIGRWR_HDD_POWER'):set(on and 1 or 0)
end
function post_initialize() supply() end
function update() supply() end
