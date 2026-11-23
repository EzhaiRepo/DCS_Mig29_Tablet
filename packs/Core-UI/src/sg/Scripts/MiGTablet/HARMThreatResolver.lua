-- Resolve real wsTypes using the running game's own data. Never guess IDs.
-- harm-threats 0.1.0: also reads the exact Type of every unit in the mission (LoGetWorldObjects).
-- Name lookup by ID never matched SA-2/3/5/11/22 or Tor M2 (load-time IDs), so release always
-- failed for those sites. Types read from live units are listed first, lookup results after.
local M={};M.__index=M
local CLASSES={[101]=true,[102]=true,[103]=true,[105]=true}
local WORLD_PERIOD=50 -- export samples (0.1 s each): rescan mission units every ~5 s
function M.new(catalog,api)
 local queue,seen={},{}
 for _,e in ipairs(catalog.entries)do for _,seed in ipairs(e.seeds)do for _,c in ipairs({101,102,103,105})do
  local k=c..'/'..seed;if not seen[k]then queue[#queue+1]={2,16,c,seed};seen[k]=true end
 end end end
 return setmetatable({catalog=catalog,api=api,types={},world={},queue=queue,next=1,scan=1,cls=1,samples=0},M)
end
local function valid(typ)
 if type(typ)~='table'then return nil end
 typ={typ[1]or typ.level1,typ[2]or typ.level2,typ[3]or typ.level3,typ[4]or typ.level4}
 if typ[1]~=2 or typ[2]~=16 or not CLASSES[typ[3]]then return nil end
 local id=typ[4];if type(id)~='number'or id<1 or id>65535 or id%1~=0 then return nil end
 return typ
end
local function add(list,typ)
 for _,t in ipairs(list)do if t[3]==typ[3]and t[4]==typ[4]then return end end
 if #list<5 then list[#list+1]={typ[1],typ[2],typ[3],typ[4]}end
end
function M:observe(name,typ)
 local code=self.catalog.byName[self.catalog.normal(name)]
 typ=code and valid(typ)
 if not typ then return end
 local list=self.types[code]or{};self.types[code]=list;add(list,typ)
end
-- Exact type of a live mission unit, matched by its exact catalog name.
function M:observeWorld(name,typ)
 local code=self.catalog.byName[self.catalog.normal(name)]
 typ=code and valid(typ)
 if not typ then return end
 local list=self.world[code]or{};self.world[code]=list;add(list,typ)
end
function M:scanWorld()
 -- Core UI 0.6.29.2: respect the server's export setting, like ExportAD.lua does.
 -- When object export is blocked, forget what was read before and read nothing.
 if self.api('LoIsObjectExportAllowed')~=true then self.world={};return end
 local objects=self.api('LoGetWorldObjects','units')
 if type(objects)~='table'then return end
 for _,o in pairs(objects)do if type(o)=='table'then self:observeWorld(o.Name,o.Type)end end
end
function M:tick()
 if self.samples%WORLD_PERIOD==0 then pcall(self.scanWorld,self)end
 self.samples=self.samples+1
 -- Bounded work: at most 64 lookups per export sample. Legacy IDs are only
 -- lookup candidates and are accepted solely if the returned exact name matches.
 for _=1,64 do
  local t=self.queue[self.next]
  if t then self.next=self.next+1
  elseif self.scan<=4096 then
   t={2,16,({101,102,103,105})[self.cls],self.scan}
   self.cls=self.cls+1;if self.cls>4 then self.cls=1;self.scan=self.scan+1 end
  else break end
  local name=self.api('LoGetNameByType',t[1],t[2],t[3],t[4]);if type(name)=='string'then self:observe(name,t)end
 end
 local out={}
 for code,list in pairs(self.world)do local merged={};for _,t in ipairs(list)do add(merged,t)end;out[code]=merged end
 for code,list in pairs(self.types)do local merged=out[code]or{};for _,t in ipairs(list)do add(merged,t)end;out[code]=merged end
 return out
end
return M
