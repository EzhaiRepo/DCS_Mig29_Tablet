local register = assert(loadfile("packs/Night-Vision/src/Register.lua"))
local keyboard = assert(loadfile("packs/Night-Vision/src/Keyboard.lua"))
for _, fpv in ipairs({false, true}) do
    local env = setmetatable({devices = {HUD = 99}, LockOn_Options = {script_path = "cockpit/"}}, {__index = _G})
    local writes = 0
    local function writer() writes = writes + 1 end
    local function loader(path)
        assert(path == "cockpit/Tools.lua")
        env.writeParameter = writer
        if fpv then
            env.writeParameter = function(name, value)
                writer(name, value)
                env.devices.FPV = 100
                env.creators[100] = {"avLuaDevice"}
                env.writeParameter = writer
            end
        end
    end
    env.dofile = loader
    setfenv(register, env)()
    env.dofile("cockpit/Tools.lua")
    env.creators = {}
    env.writeParameter("HUD_INDICATOR_INDEX", 1)
    assert(env.dofile == loader and env.writeParameter == writer and writes == 1)
    local id = env.devices.HELMET_DEVICE
    assert(id == (fpv and 102 or 100) and env.creators[id][1] == "avNightVisionGogglesV2")
end
local profile = {keyCommands = {{name = "existing"}}}
setfenv(keyboard, setmetatable({
    iCommandPlane_Helmet_Brightess_Up = 124, iCommandPlane_Helmet_Brightess_Down = 125,
    folder = "keyboard/", iCommandViewNightVisionGogglesOn = 123, _ = function(s) return s end,
    external_profile = function(path, folder)
        assert(path == "keyboard/default.lua" and folder == "keyboard/")
        return profile
    end
}, {__index = _G}))
assert(keyboard() == profile and #profile.keyCommands == 4)
assert(profile.keyCommands[2].down == 123 and profile.keyCommands[2].combos[1].key == "N")
for i, key in ipairs({"=", "-"}) do
    local binding = profile.keyCommands[2+i]
    assert(binding.pressed == 123+i and binding.down == nil)
    assert(binding.combos[1].key == key and binding.combos[1].reformers[1] == "RShift")
end
