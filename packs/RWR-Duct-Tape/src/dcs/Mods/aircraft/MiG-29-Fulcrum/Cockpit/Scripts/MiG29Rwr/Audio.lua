-- Standalone RWR audio on the pilot headphone bus.
local M={}
local function report(message)
 if log and log.write then log.write('MIG29RWR',log.INFO,'RWR_AUDIO '..message) end
end
function M.new(create,hostName)
 local self={sounds={},seen={},nextLock=0,launching=false}
 if type(create)=='function' then
  local ok,host=pcall(create,hostName or 'MIGRWR_RWR','HEADPHONES',0,0,0)
  if ok and host then report('host_ready HEADPHONES');self.host=host;for _,k in ipairs({'New','Lock','Launch'}) do
   local good,s=pcall(host.create_sound,host,'MiG29Rwr/RWR/'..k)
   if good and s then self.sounds[k]=s;report('handle_ready '..k)
   else report('handle_failed '..k..' '..tostring(s)) end
  end end
 end
 local failures={}
 local function call(s,method,...)
  if not s or type(s[method])~='function' then return false end
  local ok,error=pcall(s[method],s,...)
  if not ok and not failures[method] then failures[method]=true;report('api_error '..method..' '..tostring(error)) end
  return ok
 end
 local function play(name,method,gain)
  call(self.sounds[name],'update',1,gain)
  local accepted=call(self.sounds[name],method)
  if accepted then call(self.sounds[name],'update',1,gain) end
  report('play_request '..name..' accepted='..tostring(accepted)..' volume='..string.format('%.2f',gain))
 end
 function self:update(now,contacts,on,gain)
  local knob=math.max(0,math.min(1,gain or 0))
  -- Audio taper: preserve full volume and mute, expand the useful quiet range.
  gain=on and knob*knob or 0
  local applied=true
  for _,s in pairs(self.sounds) do applied=call(s,'update',1,gain) and applied end
  local bucket=math.floor(gain*100+.5)
  if bucket~=self.lastGain then
   self.lastGain=bucket
   report(string.format('gain knob=%.2f applied=%.3f update_ok=%s',knob,gain,tostring(applied)))
  end
  local seen,launch,lock,new={},false,false,false
  for _,t in ipairs(contacts or {}) do
   local id=t.id or t.source
   if id then seen[id]=true;if not self.seen[id] then new=true end end
   launch=launch or t.signal=='missile_radio_guided'
   lock=lock or t.signal=='lock'
  end
  self.seen=gain>0 and seen or {}
  if gain==0 then for _,s in pairs(self.sounds) do call(s,'stop') end;self.launching=false;return end
  if launch then
   call(self.sounds.New,'stop');call(self.sounds.Lock,'stop')
   if not self.launching then play('Launch','play_continue',gain);self.launching=true end
  else
   if self.launching then call(self.sounds.Launch,'stop');self.launching=false end
   if lock and now>=self.nextLock then play('Lock','play_once',gain);self.nextLock=now+2.2
   elseif new and not lock then play('New','play_once',gain) end
  end
 end
 return self
end
return M
