-- The module loads fonts from materials, then Tools, before creating its devices.
-- Arm the registration callback only in that cockpit bootstrap sequence.
if not devices or not devices.HUD or creators or MainPanel then return end

local loadScript = dofile
local toolsPath = LockOn_Options.script_path .. "Tools.lua"
function dofile(path)
    dofile = loadScript
    local result = loadScript(path)
    if path ~= toolsPath or type(writeParameter) ~= "function" then return result end

    local previousWriter = writeParameter
    local function registerOnHud(name, value)
        previousWriter(name, value)
        if name ~= "HUD_INDICATOR_INDEX" or not creators then return end
        -- Another add-on can restore its own one-shot writer during the call above.
        if writeParameter == registerOnHud then writeParameter = previousWriter end
        if devices.HELMET_DEVICE then return end
        local id = 0
        for _, existing in pairs(devices) do
            if type(existing) == "number" then id = math.max(id, existing) end
        end
        repeat id = id + 1 until id ~= 101 and not creators[id]
        devices.HELMET_DEVICE = id
        creators[id] = {"avNightVisionGogglesV2"}
    end
    writeParameter = registerOnHud
    return result
end
