-- Map guidance uses the same projection and viewport clip as the route legs.
local M={}
local function finite(v)return type(v)=='number'and v==v and math.abs(v)<math.huge end
function M.speed(ias)
    local knots=finite(ias)and math.max(0,ias*1.943844)or 0
    return knots<40 and 0 or knots
end
function M.publish(put,clip,project,x,z,originX,originZ,waypoint,weaponTarget)
    local ox,oy=project(x-originX,z-originZ)
    local function segment(prefix,point)
        local ax,ay,bx,by
        if point and finite(point.x)and finite(point.z)then
            local tx,ty=project(point.x-originX,point.z-originZ)
            if finite(ox)and finite(oy)and finite(tx)and finite(ty)and (tx-ox)^2+(ty-oy)^2>1e-14 then ax,ay,bx,by=clip(ox,oy,tx,ty)end
        end
        put(prefix..'_ON',ax and 1 or 0)
        put(prefix..'_AX',ax or 0);put(prefix..'_AY',ay or 0)
        put(prefix..'_BX',bx or 0);put(prefix..'_BY',by or 0)
    end
    segment('NAV_WP',waypoint)
    segment('NAV_WEAPON',weaponTarget)
end
return M
