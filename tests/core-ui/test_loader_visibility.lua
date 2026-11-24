local module={}
local seen
local context={
    lfs={writedir=function()return '' end},type=type,assert=assert,pcall=pcall,
    io={},package={loadlib=function()return function()return module end end},
    loadfile=function(path)
        if path:match('MissionBridge.lua$') then
            return function()return function(native)seen=native;return true end end
        end
        return function()return function()end end
    end
}
local loader=assert(loadfile('packs/Core-UI/src/sg/Scripts/MiGTablet/MissionNativeLoader.lua'))
setfenv(loader,context)
loader()
assert(context.MiGTabletNative==nil)
assert(context.MiGTabletStart() and seen==module)
