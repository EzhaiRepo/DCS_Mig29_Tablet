local base = '.setup/dcs/Mods/aircraft/MiG-29-Fulcrum/Cockpit/Scripts/MiGTablet/'
local file = io.open(base .. 'Shell/Shell.lua')
if not file then print('SKIP needs .setup/'); return end
file:close()
package.loaded.lfs = {writedir=function() return './' end}
local home = dofile(base .. 'Shell/HomeScreen.lua')
for _,suffix in ipairs({'','@music','@browser','@browser+music'}) do
    local shell = dofile(base .. 'Shell/Shell' .. suffix .. '.lua').new(function() end,base,{features={camera=true}})
    for _,tile in ipairs(home.tiles) do
        if tile.id=='camera' then
            shell:setMode('home')
            local x0,y0,x1,y1=home.rect(tile)
            local used,intent=shell:capture((x0+x1)/2,(y0+y1)/2,{})
            assert(used and intent=='camera' and shell.mode=='app')
            used,intent=shell:capture(.5,.98,{overlay=true})
            assert(used and intent=='closeCamera' and shell.mode=='home')
        end
    end
end
