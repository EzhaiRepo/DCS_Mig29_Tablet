local mod=dofile('packs/Core-UI/src/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/SnapshotData.lua')
local data=mod.parse([[return {schema=2, payloads={{text="line\nnext",received=3.75e2}}, [42]=false, ["quote"]="\034", [true]='yes';} ]])
assert(data.schema==2 and data.payloads[1].received==375 and data.payloads[1].text=="line\nnext")
assert(data[42]==false and data.quote=='"' and data[true]=='yes')
for _,input in ipairs({'','return {schema=','return {} extra','return {f()}','return {x=1+2}','return {1e999}','return {'..string.rep('{',45)..string.rep('}',46)}) do
    assert(not pcall(mod.parse,input), 'unexpected valid snapshot')
end
assert(mod.parse('return {}'))
