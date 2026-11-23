-- Captures only fixed local paths before mission sandbox sanitization.
return function(root,open,loadlib)
 local self={}
 local function nativeStop(path,entry,browser)
  local f=open(path,'rb');if not f then return end;f:close()
  pcall(function()
   local loader=loadlib(path,entry);local api=loader and loader()
   if type(api)~='table'then return end
   if browser and api.event then api.event(8,0,0,'0')end
   if api.stop then api.stop()end
  end)
 end
 function self:start(world,timer)
  if self.handler or not(world and world.event and world.addEventHandler and timer)then return end
  local h={}
  function h:onEvent(e)
   if e.id~=world.event.S_EVENT_EJECTION or not e.initiator then return end
   local f=open(root..'control.txt','r');if not f then return end
   local fields={};for v in (f:read('*l')or''):gmatch('%S+')do fields[#fields+1]=v end;f:close()
   local owner=tonumber(fields[15]);local ok,id=pcall(function()return e.initiator.id_ or e.initiator:getID()end)
   if not ok or not owner or owner<=0 or id~=owner then return end
   local stop=open(root..'tablet-stop.txt','w');if stop then stop:write('ejection');stop:close()end
   local quit=open(root..'BrowserBridge/Helper/stop-companion','w');if quit then quit:write('ejection');quit:close()end
   nativeStop(root..'BrowserBridge/MiGTabletBrowserBridge.dll','luaopen_MiGTabletBrowserBridge',true)
   nativeStop(root..'MiGTabletMusic.dll','luaopen_MiGTabletMusic',false)
   if world.removeEventHandler then pcall(world.removeEventHandler,self)end
  end
  self.handler=h;world.addEventHandler(h)
 end
 return self
end
