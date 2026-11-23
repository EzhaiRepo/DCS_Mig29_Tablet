-- Fixed-path bridge loaded before normal mission sandbox sanitization.
do
    local root=lfs.writedir()..'Scripts/MiGTablet/'
    local native
    local ok,result=pcall(function()
        local loader,err=package.loadlib(root..'MiGTabletNative.dll','luaopen_MiGTabletNative')
        if not loader then error(err) end
        return loader()
    end)
    if ok and type(result)=='table' then native=result;MiGTabletNative=native end
    local cruiseNative
    local cruiseOK,cruiseResult=pcall(function()
        return assert(package.loadlib(root..'MiGTabletCruise.dll','luaopen_MiGTabletCruise'))()
    end)
    if cruiseOK and type(cruiseResult)=='table'then cruiseNative=cruiseResult end
    local CruiseProfile=assert(loadfile(root..'CruiseProfile.lua'))()
    local CruiseBridge=assert(loadfile(root..'CruiseBridge.lua'))()
    local open=io.open
    local lifecycleChunk=loadfile(root..'TabletLifecycle.lua')
    local lifecycle=lifecycleChunk and lifecycleChunk()(root,open,package.loadlib)
    local files={
        control=function()
            local f=open(root..'control.txt','r')
            if not f then return nil end
            local line=f:read('*l');f:close();return line
        end,
        receipt=function(message)
            local f=open(root..'receipt.txt','w')
            if f then f:write(message);f:close() end
        end,
        shots=function(count)
            local f=open(root..'shots.txt','w')
            if f then f:write(tostring(count));f:close() end
        end,
        network=function(value)
            local function encode(v)
                if type(v)=='string' then return string.format('%q',v) end
                if type(v)=='number' then return tostring(v) end
                if type(v)=='boolean' then return tostring(v) end
                if type(v)~='table' then return 'nil' end
                local parts={}
                for k,x in pairs(v) do parts[#parts+1]='['..encode(k)..']='..encode(x) end
                return '{'..table.concat(parts,',')..'}'
            end
            local f=open(root..'network.lua','w')
            if f then f:write('return '..encode(value));f:close() end
        end,
    }
    local chunk=loadfile(root..'MissionBridge.lua')
    local initializer=chunk and chunk()
    local linkChunk=loadfile(root..'Datalink.lua')
    local Link=linkChunk and linkChunk()
    MiGTabletStart=function()
        if lifecycle then lifecycle:start(world,timer)end
        return initializer and initializer(native,files,Link,cruiseNative,CruiseProfile,CruiseBridge) or false
    end
    if timer and timer.scheduleFunction and timer.getTime then
        pcall(function()
            timer.scheduleFunction(function(_,time)
                local ready=MiGTabletStart()
                return not ready and time+1 or nil
            end,nil,timer.getTime()+.1)
        end)
    end
end
