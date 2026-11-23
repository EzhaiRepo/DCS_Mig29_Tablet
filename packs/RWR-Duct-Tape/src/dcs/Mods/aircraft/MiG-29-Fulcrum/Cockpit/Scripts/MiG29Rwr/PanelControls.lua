-- Original SPO-15 switches drive the replacement receiver, never the legacy unit.
local M={}
function M.initialPower(birth,nativePower,radarAltitude,trueAirspeed)
 local mode=tostring(birth or ''):upper()
 if mode:find('AIR',1,true)==1 or mode=='GROUND_HOT' then return true end
 if mode=='GROUND_COLD' then return false end
 return (tonumber(nativePower) or 0)>.5 or
  ((tonumber(radarAltitude) or 0)>10 and (tonumber(trueAirspeed) or 0)>50)
end
function M.new(commands,write,draw,hot)
 local self={power=hot and 1 or 0,search=1,volume=.65,night=1}
 local function clamp(v)return math.max(0,math.min(1,tonumber(v) or 0))end
 function self:publish()
  write('MIGRWR_SWITCH_POWER',self.power);write('MIGRWR_SEARCH',self.search);write('MIGRWR_VOLUME',self.volume)
  draw(189,self.power);draw(188,self.search);draw(187,self.volume);draw(186,self.night)
 end
 function self:command(c,v)
  local C=commands
  if c==C.L006LM_6_Power then self.power=v>.5 and 1 or 0
  elseif c==C.L006LM_6_Power_ITER then self.power=1-self.power
  elseif c==C.L006LM_6_Search then self.search=v>.5 and 1 or 0
  elseif c==C.L006LM_6_Search_ITER then self.search=1-self.search
  elseif c==C.L006LM_6_Volume then self.volume=clamp(v)
  elseif c==C.L006LM_6_Volume_ITER then self.volume=clamp(self.volume+v*.05)
  elseif c==C.L006LM_6_Volume_AXIS then self.volume=clamp((v+1)*.5)
  elseif c==C.L006LM_4_Night then self.night=clamp(v)
  elseif c==C.L006LM_4_Night_ITER then self.night=clamp(self.night+v*.05)
  elseif c==C.L006LM_4_Night_AXIS then self.night=clamp((v+1)*.5)
  elseif c==C.L006LM_4_Test_manual or c==C.L006LM_4_Test_auto then draw(185,v) end
  self:publish()
 end
 return self
end
return M
