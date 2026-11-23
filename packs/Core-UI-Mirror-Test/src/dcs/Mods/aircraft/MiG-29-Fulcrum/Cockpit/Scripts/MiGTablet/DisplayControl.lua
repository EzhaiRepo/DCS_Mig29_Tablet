local M={}
function M.new()
 local self={}
 function self:press(now,p)
  if not self.held then self.held={time=now,pointer=p}end
 end
 function self:release()self.held=nil end
 function self:update(now,visible,power,p)
  local h=self.held
  if not h then return false end
  if not visible or not power or now<h.time then self:release();return false end
  if p then
   if p.down~=1 then self:release();return false end
   if h.pointer and ((p.x-h.pointer.x)^2+(p.y-h.pointer.y)^2)>144 then self:release();return false end
  end
  if not h.fired and now-h.time>=10 then h.fired=true;return true end
  return false
 end
 return self
end
return M
