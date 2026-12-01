-- HUD FPV 0.3.9.1: global HUD keys, velocity-based marker, same-tick updates, alignment rules.
-- Run: python -I tools/run_lua_tests.py
local pass, fail = 0, 0
local function check(n, c) if c then pass = pass + 1; print("PASS " .. n) else fail = fail + 1; print("FAIL " .. n) end end
local ROOT = "packs/HUD-FPV/"
local function read(path) local f = assert(io.open(ROOT .. path, "rb")); local s = f:read("*a"); f:close(); return s end
local DEVICE = "src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/FPV/FPVDevice.lua"
local PATCH = "patches/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/command_defs.lua.op1.txt"

-- 1. The key list (command_defs.lua patch) in the DCS input-profile environment -----------------
local function keyList(filename, path)
    local env = {devices = {HUD = 1}, getfenv = getfenv, pcall = pcall, type = type, rawget = rawget,
        tostring = tostring, ipairs = ipairs, table = table, filename = filename,
        _ = function(s) return s end}
    env.external_profile = function() return {keyCommands = {}} end
    local chunk = assert(loadstring(read(PATCH), "=command_defs patch"))
    setfenv(chunk, env)
    chunk()
    return env.external_profile(path).keyCommands
end
local kb = keyList("C:/DCS/Mods/aircraft/MiG-29-Fulcrum/Input/MiG-29-Fulcrum/keyboard/default.lua",
    "Config/Input/Aircrafts/common_keyboard_binding.lua")
local globalOnly = #kb == 5
for i, action in ipairs(kb) do
    globalOnly = globalOnly and action.down == 10979 + i and action.cockpit_device_id == nil and action.value_down == 1
        and action.category == "MiG Tablet HUD"
end
check("keyboard: 5 HUD keys bound to global commands 10980-10984, no device number", globalOnly)
local combo = kb[1] and kb[1].combos and kb[1].combos[1]
check("keyboard: toggle defaults to Left Ctrl + Left Shift + H", combo and combo.key == "H"
    and combo.reformers[1] == "LCtrl" and combo.reformers[2] == "LShift" and kb[2].combos == nil)
local js = keyList("C:/DCS/Mods/aircraft/MiG-29-Fulcrum/Input/MiG-29-Fulcrum/joystick/default.lua",
    "Config/Input/Aircrafts/common_joystick_binding.lua")
check("joystick: same 5 global commands, no default buttons", #js == 5 and js[1].down == 10980
    and js[1].cockpit_device_id == nil and js[1].combos == nil)

-- 2. The device ---------------------------------------------------------------------------------
local t, params, rows, listened, wow, sensors
local function boot(opts)
    t, params, rows, listened, wow = 0, {}, {}, {}, false
    function get_model_time() return t end
    function make_default_activity() end
    function get_param_handle(k)
        if not params[k] then params[k] = {v = 0, get = function(s) return s.v end, set = function(s, v) s.v = v end} end
        return params[k]
    end
    sensors = {
        getSelfCoordinates = function() return 100 * t, 0, 0 end,
        getHeading = function() return 0 end, getPitch = function() return 0 end,
        getRoll = function() return 0 end, getAngleOfAttack = function() return 0 end,
        getVerticalAcceleration = function() return 1 end,
        getWOW_LeftMainLandingGear = function() return wow and 1 or 0 end,
        getWOW_RightMainLandingGear = function() return wow and 1 or 0 end,
    }
    if not (opts and opts.noVelocity) then
        -- Velocity differs from the position step on purpose: 10 m/s up, 10 m/s east.
        sensors.getSelfVelocity = function() return 100, 10, 10 end
    end
    function get_base_data() return sensors end
    GetSelf = function() return {listen_command = function(_, c) listened[#listened + 1] = c end} end
    print_message_to_user = nil
    lfs = nil
    log = {INFO = 1, write = function(_, _, s) rows[#rows + 1] = s end}
    dofile(ROOT .. DEVICE)
end
local function deg(k) return math.deg(params[k].v) end
local function near(a, b, e) return math.abs(a - b) < (e or 1e-9) end
local function logged(pattern) for _, r in ipairs(rows) do if r:match(pattern) then return r end end end

boot()
check("listens to global commands 10980-10984", #listened == 5 and listened[1] == 10980 and listened[5] == 10984)
update(); t = .01; update()
check("marker follows the velocity sensor (5.71 deg up and right)",
    params.MIGTAB_FPV_VALID.v == 1 and near(deg("MIGTAB_FPV_Y"), math.deg(math.atan2(10, 100)), 1e-6)
    and near(deg("MIGTAB_FPV_X"), math.deg(math.atan2(10, 100)), 1e-6))
check("logs the marker source once: velocity", logged("^fpv_source velocity$") ~= nil)
local y = params.MIGTAB_FPV_Y.v
update() -- same simulation tick
check("a second call in the same tick keeps the marker shown and unchanged",
    params.MIGTAB_FPV_VALID.v == 1 and params.MIGTAB_FPV_Y.v == y)
t = .02; update()
check("trace row still written after a same-tick call (pending sample kept)", logged("^centered t=0.010") ~= nil)
check("trace compares the marker with the distance travelled (raw_error_RU = marker - travel)",
    logged("raw_error_RU=5.711,5.711") ~= nil)

-- keys
SetCommand(10980, 0)
check("global toggle works whatever value DCS passes", params.MIGTAB_HUD_TRUE.v == 1)
SetCommand(10981, 1)
check("global Raise in flight moves only the FPV", near(deg("MIGTAB_HUD_ORIGIN"), 2.25) and near(deg("MIGTAB_LADDER_DATUM_Y"), 2))
SetCommand(3981, 1)
check("old device command 3981 still works", near(deg("MIGTAB_HUD_ORIGIN"), 2.5))
SetCommand(3981, 0)
check("old device command with value 0 is ignored", near(deg("MIGTAB_HUD_ORIGIN"), 2.5))
wow = true
SetCommand(10984, 1)
check("custom HUD on the ground: Right moves ladder and FPV together",
    near(deg("MIGTAB_LADDER_DATUM_X"), .25) and near(deg("MIGTAB_HUD_ORIGIN_X"), .5))
SetCommand(10980, 1); SetCommand(10982, 1)
check("stock HUD on the ground: Lower moves only the FPV",
    params.MIGTAB_HUD_TRUE.v == 0 and near(deg("MIGTAB_HUD_ORIGIN"), 2.25) and near(deg("MIGTAB_LADDER_DATUM_Y"), 2))

-- fallback without a velocity sensor
boot({noVelocity = true})
update(); t = .01; update()
check("without getSelfVelocity the marker uses the position step (level, centred)",
    params.MIGTAB_FPV_VALID.v == 1 and near(deg("MIGTAB_FPV_Y"), 0) and near(deg("MIGTAB_FPV_X"), 0))
check("logs the marker source: position_step", logged("^fpv_source position_step$") ~= nil)
check("start line names 0.3.9.1", logged("^start 0%.3%.9%.1 flight_test") ~= nil)

print(pass .. " passed, " .. fail .. " failed")
