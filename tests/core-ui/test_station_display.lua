local display = dofile('packs/Core-UI/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/StationDisplay.lua')
local fields = {}
local function draw(frame, selected)
    return display.update(frame, selected, function(name) return name end,
        function(key, value) fields[key] = value end)
end

local frame = {currentStation=5, stores={[3]={name='L', count=1}, [5]={name='R', count=2}}}
assert(display.tap(5, 0, frame.stores) == 5)
assert(draw(frame, 5) == nil and fields.RIGHT_SELECTED == 1 and fields.LEFT_SELECTED == 0)
frame.stores[5].count = 1
assert(draw(frame, 5) == nil and fields.COUNTR == 'QTY 1' and fields.RIGHT_SELECTED == 1)
frame.currentStation, frame.stores[5] = 6, nil
assert(display.tap(5, 5, frame.stores) == 0)
assert(display.tap(5, 5, nil) == 0)
assert(display.tap(5, 0, frame.stores) == nil)
assert(draw(frame, 5) == 5 and fields.STORER == 'EMPTY' and fields.RIGHT_SELECTED == 0)
assert(fields.STOREL == 'L' and fields.COUNTL == 'QTY 1' and fields.LEFT_SELECTED == 0)
assert(draw(frame, 3) == nil and fields.LEFT_SELECTED == 1 and fields.STORER == 'N/A')
frame.stores[3].count = 0
assert(display.tap(3, 0, frame.stores) == nil)
assert(draw(frame, 3) == 3 and fields.STOREL == 'EMPTY' and fields.COUNTL == ' ')
assert(draw({stores={}, currentStation=0}, 3) == 3)
assert(draw({stores={}}, 3) == nil and fields.STOREL == 'N/A' and fields.LEFT_SELECTED == 0)
assert(draw({}, 5) == nil and fields.STORER == 'N/A' and fields.RIGHT_SELECTED == 0)
assert(draw({stores={[3]={name='L'}}}, 3) == nil and fields.STOREL == 'N/A')
assert(draw(frame, 0) == nil and fields.LEFT_SELECTED == 0 and fields.RIGHT_SELECTED == 0)
for _, device in ipairs({'device.lua','device@core.lua'}) do
    local path = 'packs/Core-UI/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/'
    local f = assert(io.open(path .. device))
    local source = f:read('*a')
    f:close()
    local handler = assert(source:match('(local station=u<%.5 and 3 or 5.-)\n%s*return\n'))
    local commands = {}
    local env = setmetatable({
        u=.75, snapshot=frame, devices={TABLET_WEAPONS=17}, adTarget={stationDisplay=display},
        get_param_handle=function() return {get=function() return 5 end} end,
        dispatch_action=function(id, command, value) commands[#commands+1]={id,command,value} end
    }, {__index=_G})
    setfenv(assert(loadstring(handler)),env)()
    assert(#commands == 1 and commands[1][1] == 17 and commands[1][2] == 3401 and commands[1][3] == 0)
end
