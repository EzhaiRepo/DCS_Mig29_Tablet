-- Ported from Claude's Core UI 0.6.29.1 airport-tap test. Checks the copy of device.lua the installer
-- actually installs (device@core.lua) in every Core UI folder. Run: python -I tools/run_lua_tests.py
local pass,fail=0,0
local function check(n,c,e)if c then pass=pass+1;print('PASS '..n)else fail=fail+1;print('FAIL '..n..(e and ('  '..tostring(e))or''))end end
for _,PACKDIR in ipairs({'packs/Core-UI','packs/Core-UI-Mirror-Test'})do
local path=PACKDIR..'/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/device@core.lua'
local f=io.open(path,'rb')
if f then
local src=f:read('*a');f:close()
print('-- '..path)
check('whole device.lua compiles',loadstring(src,'=device.lua')~=nil,select(2,loadstring(src,'=device.lua')))
-- cut the ported tap block: from the 0.6.29 marker comment to just before "airportSelection=nil" that follows it
local s=src:find('%-%- Core UI 0%.6%.29%(%.1%)',1)
local e=s and src:find('\n  airportSelection=nil',s,true)
check('ported block present',s and e)
local block=src:sub(s,e)
-- mock world: airport 1 "SAD" and waypoint 1 at the same map point (.30,.40); airport 2 "KUTAISI" elsewhere
local params={MIGTAB_APT_ON1=1,MIGTAB_APT_X1=.30,MIGTAB_APT_Y1=.40,MIGTAB_APT_ON2=1,MIGTAB_APT_X2=.20,MIGTAB_APT_Y2=.70,
 MIGTAB_MAPWP1=1,MIGTAB_MAPX1=.30,MIGTAB_MAPY1=.40}
local env={}
env.get_param_handle=function(n)return{get=function()return params[n]or 0 end}end
env.UI={map={x=0,y=.075,w=.56,h=.86},mapPosition=function(px,py)return px,py end}
env.tonumber=tonumber;env.ipairs=ipairs;env.math=math
env.get_model_time=function()return 1 end
local function run(x,y,pages)
 local st={pages=pages or{1,1},selectedWP=nil,airport=nil,notice=false,status=nil}
 env.x,env.y=x,y
 env.airportSelection,env.status,env.airportPage,env.airportOwner=nil,nil,nil,nil
 env.pages=st.pages
 env.snapshot={ownID=7}
 env.route={points={{id=1}},select=function(_,i)st.selectedWP=i end}
 env.adTarget={airports={{label='SAD'},{label='KUTAISI'}},airportNotice={trigger=function()st.notice=true end}}
 env.ui={}
 env.writeCommand=function()end
 local fn=assert(loadstring('return function() '..block..' return "fallthrough" end','=block'))
 setfenv(fn,env)
 local inner=fn();setfenv(inner,env)
 local r=inner()
 st.airport=env.airportSelection;st.status=env.status;st.result=r
 return st
end
-- label "SAD": RightCenter text ending at x = .30 - .012*.56*2 = .28656, width .039
local lx=.30-.012*.56*2-.0195
local t=run(lx,.40)
check('tap on "SAD" name opens airport info (airport 1)',t.airport==1 and t.status=='AIRPORT INFORMATION' and t.selectedWP==nil,tostring(t.airport)..' '..tostring(t.status)..' wp '..tostring(t.selectedWP))
check('name tap switches to the airport page',t.pages[1]==5 and t.pages[2]==4)
t=run(.30,.40)
check('tap on the shared marker selects WP 1',t.selectedWP==1 and t.status=='WAYPOINT SELECTED' and t.airport==nil,tostring(t.selectedWP)..' '..tostring(t.status))
t=run(.20,.70,{1,1})
check('tap on airport 2 marker from another tab opens its airport info',t.airport==2 and t.status=='AIRPORT INFORMATION' and t.pages[1]==5 and t.pages[2]==4 and not t.notice,tostring(t.airport)..' '..tostring(t.status))
t=run(.20,.70,{5,4})
check('tap on airport 2 marker on the airport page selects it',t.airport==2)
do -- second tap on the same marker while it is selected clears it (unchanged)
 env.airportSelection=2;env.x,env.y=.20,.70;env.pages={5,4};env.snapshot={ownID=7}
 env.route={points={{id=1}},select=function()end};env.adTarget={airports={{label='SAD'},{label='KUTAISI'}},airportNotice={trigger=function()end}}
 local fn=assert(loadstring('return function() '..block..' return "fallthrough" end','=block'));setfenv(fn,env);local inner=fn();setfenv(inner,env);inner()
 check('second tap on a selected marker clears the selection',env.airportSelection==nil)
end
-- "KUTAISI" (7 chars, width .091) ends at .20-.01344 = .18656; tap its middle
local kx=.20-.012*.56*2-.0455
t=run(kx,.70,{1,1})
check('tap on "KUTAISI" name from another page opens its airport info (airport 2)',t.airport==2 and t.status=='AIRPORT INFORMATION' and t.pages[1]==5 and t.pages[2]==4,tostring(t.airport)..' '..tostring(t.status))
t=run(kx,.70,{5,4})
check('tap on "KUTAISI" name on the airport page opens airport 2',t.airport==2 and t.status=='AIRPORT INFORMATION')
t=run(.20-.012*.56*2-.085,.70,{1,1})
check('tap on the first letters of "KUTAISI" also opens airport 2',t.airport==2,tostring(t.airport))
t=run(.45,.20)
check('tap on empty map falls through',t.result=='fallthrough' and t.airport==nil and t.selectedWP==nil)
end
end
print(string.format('\n%d passed, %d failed',pass,fail))
