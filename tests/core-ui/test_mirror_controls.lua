local path='packs/Core-UI/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/MirrorControls.lua'
local controls=dofile(path)
devices={CPT_MECH=1}
cpt_mech_commands={CenterMirrorRotHor=100,CenterMirrorRotVer=101}
local recorded,command,value,arg
function get_cockpit_draw_argument_value(n) arg=n; return value end
function GetDevice(id)
    assert(id==devices.CPT_MECH)
    return {performClickableAction=function(_,c,v) command,recorded=c,v end}
end
for _,test in ipairs({
    {.10,692,100,0,-.1},{.30,692,100,.98,1},
    {.48,693,101,-.98,-1},{.65,693,101,0,.1}
}) do
    value=test[4]
    controls.adjust(assert(controls.hit(test[1],.84)))
    assert(arg==test[2] and command==test[3] and recorded==test[5])
end
assert(controls.hit(.85,.84).label=='FLIP IMAGE')
assert(not controls.hit(.5,.98))
