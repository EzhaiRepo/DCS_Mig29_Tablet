-- Ported from Claude's harm-threats test (Core UI 0.6.27). Run from the repository root:
--   python -I tools/setup_files.py     (once: unchanged base modules come from the setup EXE)
--   python -I tools/run_lua_tests.py
local PACK='packs/Core-UI/src/'
local SRC=PACK..'dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/'
local SG=PACK..'sg/Scripts/MiGTablet/'
local SETUP='.setup/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/'
do local f=io.open(SETUP..'ADTargeting.lua','rb');if not f then print('SKIP needs .setup/ (run tools/setup_files.py)');return end;f:close()end
local pass,fail=0,0
local function check(name,cond,extra)
 if cond then pass=pass+1;print('PASS '..name)else fail=fail+1;print('FAIL '..name..(extra and ('  '..tostring(extra))or''))end
end
local Threats=dofile(SRC..'HARMThreats.lua')
local Resolver=dofile(SG..'HARMThreatResolver.lua')

-- Mock DCS export: name-by-type lookup never matches (as observed in game); world objects carry real Type.
local world={
 [1]={Name='SNR_75V',Type={level1=2,level2=16,level3=101,level4=350}},
 [2]={Name='CHAP_TorM2',Type={level1=2,level2=16,level3=102,level4=412}},
 [3]={Name='2S6 Tunguska',Type={level1=2,level2=16,level3=103,level4=29}},
 [4]={Name='snr s-125 tr',Type={level1=2,level2=16,level3=101,level4=73}},
 [5]={Name='SA-11 Buk LN 9A310M1',Type={level1=2,level2=16,level3=102,level4=19}},
 [6]={Name='CHAP_PantsirS1',Type={level1=2,level2=16,level3=103,level4=401}},
 [7]={Name='RPC_5N62V',Type={level1=2,level2=16,level3=101,level4=380}},
 [8]={Name='ZSU-23-4 Shilka',Type={level1=2,level2=16,level3=105,level4=30}},   -- not in catalog
 [9]={Name='SNR_75V',Type={level1=2,level2=16,level3=27,level4=351}},           -- wrong class: rejected
 [10]={Name='Kub 1S91 str',Type={level1=2,level2=16,level3=101,level4=21}},
}
local calls=0
local function api(name,...)
 if name=='LoIsObjectExportAllowed'then return true end -- single player: export allowed (#8)
 if name=='LoGetWorldObjects'then calls=calls+1;return world end
 if name=='LoGetNameByType'then return nil end
end
local r=Resolver.new(Threats,api)
local out=r:tick()
check('one world scan on first tick',calls==1)
local function has(code,c3,id)for _,t in ipairs(out[code]or{})do if t[1]==2 and t[2]==16 and t[3]==c3 and t[4]==id then return true end end end
check('SA-2 126 resolved from world',has(126,101,350))
check('SA-15 Tor M2 132 resolved',has(132,102,412))
check('SA-19 Tunguska 120 resolved',has(120,103,29))
check('SA-3 123 resolved',has(123,101,73))
check('SA-11 LN 115 resolved',has(115,102,19))
check('SA-22 134 resolved',has(134,103,401))
check('SA-5 129 resolved',has(129,101,380))
check('wrong class rejected',not has(126,27,351) and #(out[126]or{})==1)
check('non-catalog unit ignored',out[0]==nil)
check('world type listed first (Kub)',out[108] and out[108][1][3]==101 and out[108][1][4]==21)
for i=2,50 do out=r:tick()end
check('no rescan before 50 samples',calls==1,calls)
world[11]={Name='CHAP_TorM2',Type={level1=2,level2=16,level3=102,level4=413}}
out=r:tick()
check('rescan on sample 51 picks up new unit',calls==2 and has(132,102,413),calls)
for code,list in pairs(out)do check('code '..code..' at most 5 types',#list<=5,#list)end
-- name lookup path still works when DCS answers it
local r2=Resolver.new(Threats,function(n,a,b,c,d)if n=='LoIsObjectExportAllowed'then return true end;if n=='LoGetNameByType'and d==29 then return '2S6 Tunguska'end end)
local o2=r2:tick()
check('seed lookup still resolves Tunguska 29',o2[120]and #o2[120]>=1)
-- export blocked / no objects: no error
local r3=Resolver.new(Threats,function()return nil end)
check('no world data -> empty, no error',next(r3:tick())==nil)

-- Map selection (unchanged AirDefense.lua) with the new catalog
local AirDefense=dofile(SRC..'AirDefense.lua')
local snap={time=10,ownID=7,exportAD={source='export_snapshot',ownID=7,time=10,status='READY',sites={
 {id='export:2',unit='CHAP_TorM2',label='SA-15 Tor M2 Gauntlet [CH]',radius=16000,x=1,z=1,source='export_snapshot'},
 {id='export:3',unit='2S6 Tunguska',label='SA-19 Tunguska Grison ',radius=8000,x=2,z=2,source='export_snapshot'},
 {id='export:8',unit='ZSU-23-4 Shilka',label='ZSU-23-4 Shilka Gun Dish',radius=2500,x=3,z=3,source='export_snapshot'},
 {id='export:4',unit='Tor 9A331',label='SA-15 Tor Gauntlet',radius=12000,x=4,z=4,source='export_snapshot'},
}}}
local sites=AirDefense.update(snap,10,Threats,0,0)
local by={};for _,s in ipairs(sites)do by[s.unit]=s end
check('Tor M2 HARM-selectable',by['CHAP_TorM2']and by['CHAP_TorM2'].harmSelectable==true)
check('Tunguska HARM-selectable',by['2S6 Tunguska']and by['2S6 Tunguska'].harmSelectable==true)
check('stock Tor still selectable',by['Tor 9A331']and by['Tor 9A331'].harmSelectable==true)
check('Shilka still not selectable',by['ZSU-23-4 Shilka']and by['ZSU-23-4 Shilka'].harmSelectable==false)
check('Tor M2 symbol unchanged (15)',by['CHAP_TorM2'].symbol=='15',by['CHAP_TorM2'].symbol)
check('Tunguska symbol unchanged (19)',by['2S6 Tunguska'].symbol=='19',by['2S6 Tunguska'].symbol)
check('Tor M2 ring unchanged',by['CHAP_TorM2'].radius==16000)

-- XFER (unchanged ADTargeting.lua)
local AD=dofile(SETUP..'ADTargeting.lua')
local t=AD.new()
local stores={[3]={name='AGM-88C',count=1},[5]={name='AGM-88C',count=1}}
t:sync({ownID=7,stores=stores},'PB_WP',5,3)
t:tap(by['2S6 Tunguska'],1,0,0,5,nil)
local ok,msg=t:transfer(3,{stores=stores},function()return 100 end,Threats)
check('XFER Tunguska to STA 3',ok and t.plans[3].code==120,msg)
t:tap(by['CHAP_TorM2'],5,.5,.5,5,nil)
ok,msg=t:transfer(5,{stores=stores},function()return 100 end,Threats)
check('XFER Tor M2 to STA 5',ok and t.plans[5].code==132,msg)

-- Release gate (unchanged HARMRelease.lua) with params built like device.lua does
local Release=dofile(SETUP..'HARMRelease.lua')
local function releaseWith(code)
 local types=out[code]or{}
 local p={HARM_PB=1,HARM_SP=0,TARGET_STAMP=99.9,TARGET_REV=3,TARGET_STATION=3,TARGET_VALID=1,TARGET_X=1,TARGET_Y=2,TARGET_Z=3,
  HARM_THREAT_CODE=code,HARM_THREAT_COUNT=#types,HARM_THREAT_READY=#types>0 and 1 or 0}
 for i=1,5 do for l=1,4 do p['HARM_THREAT_'..i..'_'..l]=(types[i]or{})[l]or 0 end end
 local seen
 local native={run_pb_filtered=function(...)seen={...};return 'harm_pb_threat_filter_call_completed',1,1,true,false end}
 local rel=Release.new(native,{mode='launch',allowPB=true},function(k)return p[k]end,function()return 100 end,function()end)
 local okr,res=pcall(rel.run,rel,2,{CLSID='{MIG29M_AGM88}'})
 return okr,res,seen
end
for _,code in ipairs({126,123,129,134,115,120,132})do
 local okr,res,args=releaseWith(code)
 check('release passes threat gate for code '..code,okr and args and args[7]==#out[code],res)
end
print(string.format('\n%d passed, %d failed',pass,fail))
