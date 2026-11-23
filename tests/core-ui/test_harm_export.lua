-- Issue #8: the HARM resolver must not read mission units when the server blocks object export.
-- Run from the repository root: python -I tools/run_lua_tests.py
local SRC='packs/Core-UI/src/sg/Scripts/MiGTablet/'
local pass,fail=0,0
local function check(n,c,e)if c then pass=pass+1;print('PASS '..n)else fail=fail+1;print('FAIL '..n..(e and ('  '..tostring(e))or''))end end
local Resolver=dofile(SRC..'HARMThreatResolver.lua')
local catalog={entries={},byName={['snr_75v']=126},normal=function(s)return string.lower(tostring(s))end}
local allowed,calls=true,0
local function api(fn,...)
 if fn=='LoIsObjectExportAllowed' then return allowed end
 if fn=='LoGetWorldObjects' then calls=calls+1;return{[1]={Name='SNR_75V',Type={level1=2,level2=16,level3=101,level4=350}}}end
 return nil
end
local r=Resolver.new(catalog,api)
local out=r:tick()
check('export allowed: live unit type is used',out[126]and out[126][1]and out[126][1][4]==350,out[126])
allowed=false;calls=0
r.samples=0
out=r:tick()
check('export blocked: no world objects are read',calls==0,calls)
check('export blocked: previously read units are forgotten',out[126]==nil)
allowed=nil;r.samples=0;out=r:tick()
check('export state unknown (nil): treated as blocked',calls==0 and out[126]==nil)
allowed=true;r.samples=0;out=r:tick()
check('export allowed again: units come back',out[126]and out[126][1][4]==350)
print(string.format('%d passed, %d failed',pass,fail))
