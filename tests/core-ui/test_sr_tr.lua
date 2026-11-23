-- Ported from Claude's SR/TR test (Core UI 0.6.28). Run from the repository root:
--   python -I tools/setup_files.py     (once: unchanged base modules come from the setup EXE)
--   python -I tools/run_lua_tests.py
local PACK='packs/Core-UI/src/'
local SRC=PACK..'dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/'
local SG=PACK..'sg/Scripts/MiGTablet/'
local SETUP='.setup/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/'
do local f=io.open(SETUP..'ADTargeting.lua','rb');if not f then print('SKIP needs .setup/ (run tools/setup_files.py)');return end;f:close()end
local pass,fail=0,0
local function check(name,cond,extra)
 if cond then pass=pass+1;print('PASS '..name)else fail=fail+1;print('FAIL '..name..(extra~=nil and ('  '..tostring(extra))or''))end
end
local Threats=dofile(SRC..'HARMThreats.lua')
local Resolver=dofile(SG..'HARMThreatResolver.lua')
local NewAD=dofile(SRC..'AirDefense.lua')
local OldAD=dofile(SETUP..'AirDefense.lua') -- the setup's copy is the pre-SR/TR base

-- unit name, ADCatalog label/radius as exported today, expected code, label, symbol, ring
local scope={
 {'p-19 s-125 sr','SA-2/3/5 P19 Flat Face SR ',0, 122,'SA-2/3 SR FLAT FACE','2S',nil},
 {'SNR_75V','SA-2 S-75 Fan Song TR',0,            126,'SA-2 TR FAN SONG','2T',43000},
 {'snr s-125 tr','SA-3 S-125 Low Blow TR',0,       123,'SA-3 TR LOW BLOW','3T',18000},
 {'RPC_5N62V','SA-5 S-200 Square Pair TR',0,       129,'SA-5 TR SQUARE PAIR','5T',255000},
 {'RLS_19J6','SA-5 S-200 ST-68U Tin Shield',0,     130,'SA-5 SR TIN SHIELD','5S',255000},
 {'P14_SR',"SA-5 S-200 P-14 'Tall king' ",0,       136,'SA-5 SR TALL KING','5S',255000},
 {'Kub 1S91 str','SA-6 Kub Straight Flush STR',0,  108,'SA-6 STR STRAIGHT FLUSH','6',25000},
 {'S-300PS 40B6MD sr','SA-10 S-300 Grumble Clam She',0,103,'SA-10 SR CLAM SHELL','10S',120000},
 {'S-300PS 64H6E sr','SA-10 S-300 Grumble Big Bird',0, 104,'SA-10 SR BIG BIRD','10S',120000},
 {'S-300PS 40B6MD sr_19J6','SA-10 S-300 Grumble Tin Shie',0,130,'SA-10 SR TIN SHIELD','10S',120000},
 {'S-300PS 40B6M tr','SA-10 S-300 Grumble Flap Lid',0, 110,'SA-10 TR FLAP LID','10T',120000},
 {'S-300PS 5H63C 30H6_tr','SA-10 S-300 Grumble Flap Lid',0,110,'SA-10 TR FLAP LID','10T',120000},
 {'SA-11 Buk SR 9S18M1','SA-11 Buk Gadfly Snow Drift ',0,107,'SA-11 SR SNOW DRIFT','11S',50000},
 {'SA-11 Buk LN 9A310M1','SA-11 Buk Gadfly Fire Dome T',50000,115,'SA-11 LN FIRE DOME','11L',50000},
}
-- units outside the request: must look exactly as with the base AirDefense.lua
local others={
 {'Tor 9A331','SA-15 Tor Gauntlet',12000},{'CHAP_TorM2','SA-15 Tor M2 Gauntlet [CH]',16000},
 {'2S6 Tunguska','SA-19 Tunguska Grison ',8000},{'CHAP_PantsirS1','SA-22 Pantsir-S1 Greyhound [',20000},
 {'Osa 9A33 ln','SA-8 Osa Gecko TEL',10300},{'ZSU-23-4 Shilka','ZSU-23-4 Shilka Gun Dish',2500},
 {'Patriot str','Patriot STR',0},{'Hawk tr','Hawk TR (AN/MPQ-46)',0},{'Gepard','Gepard',4000},
 {'1L13 EWR','EWR 1L13',0},{'RD_75','SA-2 S-75 RD-75 Amazonka RF',0},
}
local sites,i={},0
local function site(u)i=i+1;sites[#sites+1]={id='export:'..i,unit=u[1],label=u[2],radius=u[3],x=i,z=i,source='export_snapshot'};return 'export:'..i end
local idOf={}
for _,u in ipairs(scope)do idOf[u[1]]=site(u)end
for _,u in ipairs(others)do idOf[u[1]]=site(u)end
local snap={time=10,ownID=7,exportAD={source='export_snapshot',ownID=7,time=10,status='READY',sites=sites}}
local function index(list)local by={};for _,s in ipairs(list)do by[s.unit]=s end;return by end
local new=index((NewAD.update(snap,10,Threats,0,0)))
local old=index((OldAD.update(snap,10,Threats,0,0)))

for _,u in ipairs(scope)do
 local s=new[u[1]]
 check(u[1]..': on map + HARM-selectable',s and s.harmSelectable==true)
 check(u[1]..': code '..u[4],Threats.byName[Threats.normal(u[1])]==u[4])
 check(u[1]..': label "'..u[5]..'"',s and s.label==u[5],s and s.label)
 check(u[1]..': symbol '..u[6],s and s.symbol==u[6],s and s.symbol)
 check(u[1]..': ring '..tostring(u[7]),s and s.radius==u[7],s and s.radius)
end
for _,u in ipairs(others)do
 local a,b=new[u[1]],old[u[1]]
 local same=a and b and a.label==b.label and a.symbol==b.symbol and a.radius==b.radius and a.harmSelectable==b.harmSelectable
 check(u[1]..': display unchanged ('..tostring(b and b.symbol)..')',same,a and (a.label..'/'..a.symbol))
end

-- mission side: exact types of live units, including load-time IDs
local world={}
local types={['p-19 s-125 sr']={101,75},['RLS_19J6']={101,331},['P14_SR']={101,332},['S-300PS 40B6MD sr_19J6']={101,333},
 ['S-300PS 5H63C 30H6_tr']={101,334},['SNR_75V']={101,313},['S-300PS 40B6MD sr']={101,5},['SA-11 Buk SR 9S18M1']={101,18}}
for name,t in pairs(types)do world[#world+1]={Name=name,Type={level1=2,level2=16,level3=t[1],level4=t[2]}}end
local r=Resolver.new(Threats,function(n)if n=='LoIsObjectExportAllowed'then return true end;if n=='LoGetWorldObjects'then return world end end)
local out=r:tick()
local function has(code,id)for _,t in ipairs(out[code]or{})do if t[4]==id then return true end end end
check('resolver: P-19 (122) type 75',has(122,75))
check('resolver: Tin Shield 130 holds both SA-5 and SA-10 Tin Shield types',has(130,331)and has(130,333))
check('resolver: Tall King (136) load-time type',has(136,332))
check('resolver: Flap Lid B joins 110',has(110,334))

-- XFER + release gate (unchanged ADTargeting / HARMRelease)
local AD=dofile(SETUP..'ADTargeting.lua')
local Release=dofile(SETUP..'HARMRelease.lua')
local stores={[3]={name='AGM-88C',count=2}}
for _,name in ipairs({'p-19 s-125 sr','RLS_19J6','P14_SR','S-300PS 40B6MD sr_19J6','S-300PS 5H63C 30H6_tr','SNR_75V','S-300PS 40B6MD sr'})do
 local t=AD.new();t:sync({ownID=7,stores=stores},'PB_WP',5,3)
 t:tap(new[name],1,0,0,5,nil)
 local ok,msg=t:transfer(3,{stores=stores},function()return 50 end,Threats)
 check('XFER '..name..' -> "'..tostring(msg)..'"',ok and msg:find(new[name].label,1,true)~=nil,msg)
 local code=t.plans[3]and t.plans[3].code;local list=out[code]or{}
 local p={HARM_PB=1,HARM_SP=0,TARGET_STAMP=99.9,TARGET_REV=1,TARGET_STATION=3,TARGET_VALID=1,TARGET_X=1,TARGET_Y=2,TARGET_Z=3,
  HARM_THREAT_CODE=code,HARM_THREAT_COUNT=#list,HARM_THREAT_READY=#list>0 and 1 or 0}
 for k=1,5 do for l=1,4 do p['HARM_THREAT_'..k..'_'..l]=(list[k]or{})[l]or 0 end end
 local rel=Release.new({run_pb_filtered=function()return 'harm_pb_threat_filter_call_completed',1,1,true,false end},
  {mode='launch',allowPB=true},function(k)return p[k]end,function()return 100 end,function()end)
 local okr,res=pcall(rel.run,rel,2,{CLSID='{MIG29M_AGM88}'})
 check('release gate passes for '..name..' (code '..tostring(code)..')',okr,res)
end
-- manual code entry accepts the new codes
local UI=dofile(SETUP..'HARMThreatUI.lua')
for _,c in ipairs({'122','130','136'})do local ui=UI.new(Threats);ui.draft=c;ui:key('ENTER');check('manual code '..c..' accepted',ui.code==tonumber(c),ui.error)end
print(string.format('\n%d passed, %d failed',pass,fail))
