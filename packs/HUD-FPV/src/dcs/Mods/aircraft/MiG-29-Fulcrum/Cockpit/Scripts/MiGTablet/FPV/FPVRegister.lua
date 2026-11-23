-- Tools.lua loads before the creators table exists. Stock device_init publishes the
-- HUD index after assembling that table. Preserve its writer and restore it immediately.
if devices and devices.HUD and creators == nil and type(writeParameter) == "function" then
    local original = writeParameter
    function writeParameter(name, value)
        original(name, value)
        if name == "HUD_INDICATOR_INDEX" and creators then
            writeParameter = original
            local id = 0
            for _, existing in pairs(devices) do
                if type(existing) == "number" then id = math.max(id, existing) end
            end
            repeat id = id + 1 until not creators[id] and id ~= 101
            devices.MIGTABLET_FPV = id
            creators[id] = {"avLuaDevice", LockOn_Options.script_path.."MiGTablet/FPV/FPVDevice.lua"}
        end
    end
end
