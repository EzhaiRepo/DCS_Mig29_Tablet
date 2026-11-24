-- DCS resolves the Keyboard template before default.lua. Keep the installed
-- aircraft profile, including the tablet's bindings and the user's diff layer.
local profile = external_profile(folder .. "default.lua", folder)
table.insert(profile.keyCommands, {
    down = iCommandViewNightVisionGogglesOn,
    combos = {{key = "N", reformers = {"RShift"}}},
    name = _("Night vision goggles - toggle"),
    category = _("MiG Tablet Night Vision")
})
table.insert(profile.keyCommands, {
    pressed = iCommandPlane_Helmet_Brightess_Up,
    combos = {{key = "=", reformers = {"RShift"}}},
    name = _("Night vision goggles - brightness up"),
    category = _("MiG Tablet Night Vision")
})
table.insert(profile.keyCommands, {
    pressed = iCommandPlane_Helmet_Brightess_Down,
    combos = {{key = "-", reformers = {"RShift"}}},
    name = _("Night vision goggles - brightness down"),
    category = _("MiG Tablet Night Vision")
})
return profile
