-- Core UI 0.6.29.3 / 0.6.37.2 (#28): after an inner-pylon (tablet) weapon is released, R-73 / R-60 / R-60M must
-- fire again. Cuts the new code out of both device.lua copies and runs it against the #28 situations.
-- Run: python -I tools/run_lua_tests.py
local pass,fail=0,0
local function check(n,c,e)if c then pass=pass+1;print('PASS '..n)else fail=fail+1;print('FAIL '..n..(e and ('  '..tostring(e))or''))end end
local DIR='packs/Core-UI/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/'
local function read(name)local f=assert(io.open(DIR..name,'rb'));local s=f:read('*a');f:close();return s end
local HARM={name='AGM-88 HARM',count=1}
local blocks={}
for _,name in ipairs({'device@core.lua','device.lua'})do
 local src=read(name)
 print('-- '..name)
 check(name..': compiles',loadstring(src,'='..name)~=nil,select(2,loadstring(src,'='..name)))
 -- 1. trigger routing --------------------------------------------------------------------------
 local s=src:find('local function backendRelease(',1,true)
 local e=s and src:find('\nend\n',s,true)
 check(name..': backendRelease present',s and e)
 local fnText=src:sub(s,e+4)
 local env={devices={TABLET_WEAPONS=42},type=type,tonumber=tonumber}
 local chunk=assert(loadstring(fnText..' return backendRelease','=backendRelease'));setfenv(chunk,env)
 local route=chunk()
 local function snap(stores,native)return{stores=stores,currentStation=native}end
 check(name..': #28 case: STA 5 empty and still selected, R-73 selected -> stock trigger',
  route(snap({[3]=HARM},1),5,false)==false)
 check(name..': #28 case: STA 5 empty, aircraft still on STA 5 -> stock trigger',
  route(snap({[3]=HARM},5),5,false)==false)
 check(name..': selected tablet station still loaded -> tablet backend',route(snap({[5]=HARM},5),5,false)==true)
 check(name..': deselected, aircraft on an R-73 station -> stock trigger',route(snap({[3]=HARM},1),0,true)==false)
 check(name..': deselected, aircraft still on a loaded tablet station -> backend (no stock release)',
  route(snap({[3]=HARM},3),0,true)==true)
 check(name..': tablet station empty, aircraft on the other loaded tablet station -> backend',
  route(snap({[3]=HARM},3),5,false)==true)
 check(name..': tablet never used -> stock trigger (unchanged)',route(snap({[3]=HARM},3),0,false)==false)
 check(name..': nothing loaded -> stock trigger',route(snap({},1),0,false)==false)
 check(name..': no export data, deselected -> backend (unchanged)',route({},0,true)==true)
 check(name..': no export data, not deselected -> stock (unchanged)',route({},5,false)==false)
 env.devices={}
 check(name..': no tablet weapons device -> stock trigger',route(snap({[5]=HARM},5),5,false)==false)
 check(name..': releaseCommand uses it',
  src:find("releaseDestination=backendRelease(snapshot,priority,",1,true)~=nil)
 check(name..': old always-backend-after-deselect rule is gone',
  src:find("MIGTAB_DESELECTED'):get())==1 then releaseDestination=true",1,true)==nil)
 check(name..': open input / hidden tablet only holds back tablet weapons',
  src:find("or not power or not visible)\n            and backendRelease(snapshot,",1,true)~=nil)
-- (tapping an emptied station off is Codex's StationDisplay.tap, tested in test_station_display.lua)
 -- 2. drop the emptied station ------------------------------------------------------------------
 local a=src:find('    %-%- Core UI 0%.6%.29%.3 %(#28%): drop the tablet station')
 local b=a and src:find('\n    local chosenStore',a,true)
 check(name..': empty-station block present',a and b)
 local block=src:sub(a,b)
 blocks[name]=fnText..block
 local sent
 local w={devices={TABLET_WEAPONS=42},type=type,adTarget={}}
 w.dispatch_action=function(dev,cmd,val)sent={dev,cmd,val}end
 local run=assert(loadstring(block,'=emptyWatch'));setfenv(run,w)
 local function step(chosen,stores)
  w.chosen=chosen;w.snapshot=stores=='stale' and {} or {stores=stores};sent=nil;run();return sent
 end
 check(name..': loaded station: nothing sent',step(5,{[5]=HARM,[3]=HARM})==nil)
 check(name..': first snapshot without it: still waits',step(5,{[3]=HARM})==nil)
 local r=step(5,{[3]=HARM})
 check(name..': second snapshot without it: STA 5 deselected',r and r[1]==42 and r[2]==3401 and r[3]==0)
 check(name..': status says so',w.status=='STATION 5 EMPTY / DESELECTED',w.status)
 check(name..': sent only once',step(5,{[3]=HARM})==nil)
 w.adTarget={}
 step(3,{[3]=HARM});step(3,{});
 local same=w.snapshot;sent=nil;run()
 check(name..': the same snapshot counts once',sent==nil)
 w.adTarget={}
 step(3,{[3]=HARM});step(3,{});step(3,{[3]=HARM})
 check(name..': a one-snapshot dropout does not deselect',step(3,{})==nil)
 w.adTarget={}
 step(5,{[5]=HARM});step(5,'stale')
 check(name..': stale data does not count',step(5,{})==nil)
 r=step(5,{})
 check(name..': ...then two fresh snapshots do',r and r[3]==0)
 w.adTarget={}
 step(5,{});step(5,{})
 check(name..': station never seen loaded (store the export does not list): left alone',step(5,{})==nil)
end
check('both copies carry the same new code',blocks['device@core.lua']==blocks['device.lua'])
print(pass..' passed, '..fail..' failed')
