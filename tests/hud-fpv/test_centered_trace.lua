-- Run from the repository root with Lua 5.1.
local device = "packs/HUD-FPV/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/FPV/FPVDevice.lua"
local function run(pitch,bank,climb,turn,trim,breakTime)
    local t, params, rows = 0, {}, {}
    function get_model_time() return t end
    function make_default_activity(period) assert(period == .01) end
    function get_param_handle(k)
        if not params[k] then
            params[k] = {v=0,get=function(self)return self.v end,set=function(self,v)self.v=v end}
        end
        return params[k]
    end
    function get_base_data()
        return {
            getSelfCoordinates=function() return 100*t,climb*t,turn*t*t end,
            getSelfVelocity=function() return 100,climb,2*turn*t end,
            getHeading=function()return 0 end,getPitch=function()return pitch end,
            getRoll=function()return bank end,getAngleOfAttack=function()return 0 end,
            getVerticalAcceleration=function()return 1 end
        }
    end
    log={INFO=1,write=function(_,_,s)if s:match('^centered ')then rows[#rows+1]=s end end}
    dofile(device)
    update()
    t=.04; update()
    if trim then SetCommand(3981,1);SetCommand(3984,1) end
    t=breakTime or .11;update()
    -- In flight the alignment keys move only the FPV; the ladder reference stays at +2 degrees.
    assert(math.abs(params.MIGTAB_LADDER_DATUM_Y.v-math.rad(2))<1e-9 and params.MIGTAB_LADDER_DATUM_X.v==0)
    if breakTime then assert(#rows==0);return end
    assert(#rows==1 and rows[1]:match('t=0.040'))
    local function pair(k)
        local r,u=rows[1]:match(k..'=([%d.+-]+),([%d.+-]+)')
        return tonumber(r),tonumber(u)
    end
    local right,up=pair('path_RU')
    -- At t=.04 the eastward derivative of turn*t^2 is .08*turn.
    local across=.08*turn
    local f=100*math.cos(pitch)+climb*math.sin(pitch)
    local vertical=climb*math.cos(pitch)-100*math.sin(pitch)
    assert(math.abs(right-math.deg(math.atan2(across*math.cos(bank)-vertical*math.sin(bank),f)))<.001)
    assert(math.abs(up-math.deg(math.atan2(vertical*math.cos(bank)+across*math.sin(bank),f)))<.001)
    local er,eu=pair('raw_error_RU')
    local hr,hu=pair('hud_error_RU')
    assert(math.abs(hr-er-.25)<.002 and math.abs(hu-eu-2)<.002)
    if trim then
        assert(math.abs(math.deg(params.MIGTAB_HUD_ORIGIN_X.v)-.5)<1e-8)
        assert(math.abs(math.deg(params.MIGTAB_HUD_ORIGIN.v)-2.25)<1e-8)
    end
end
run(0,0,0,0,true)
run(.2,0,20,0,false)
run(-.2,0,-20,0,false)
run(.1,.8,5,60,true)
run(.1,-.8,5,-60,false)
run(0,0,0,0,false,2)
print("HUD centered trace tests passed")
