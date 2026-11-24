-- DCS resolves the Keyboard template before default.lua. Keep the installed
-- aircraft profile, including the tablet's bindings and the user's diff layer.
local profile = external_profile(folder .. "default.lua", folder)
table.insert(profile.keyCommands, {
    down = iCommandViewNightVisionGogglesOn,
    combos = {{key = "N", reformers = {"RShift"}}},
    name = _("Night vision goggles - toggle"),
    category = _("MiG Tablet Night Vision")
})
return profile
