local M={}
local MODES={app=0,lock=1,home=2,settings=3,black=4,browser=6}
MODES.music=7 -- MUSIC HOOK
function M.new(put,base,options)
 options=options or {}
 local Layout=dofile(base..'Shell/ShellLayout.lua')
 local Settings=dofile(base..'Shell/UniversalSettings.lua')
 local Music -- MUSIC HOOK
 do local ok,mod=pcall(dofile,base..'Shell/Music.lua') -- MUSIC HOOK
  if ok and type(mod)=='table' and mod.new then local made,m=pcall(mod.new,put,base);if made then Music=m end end end -- MUSIC HOOK
 local home
 local good,hm=pcall(dofile,base..'Shell/HomeScreen.lua')
 if good and type(hm)=='table'and hm.new then home=hm.new()end
 local browser
 local ok,bm=pcall(dofile,require('lfs').writedir()..'Scripts/MiGTablet/BrowserBridge/BrowserClient.lua')
 if ok and type(bm)=='table'and bm.new then browser=bm.new(put)end
 local self={mode='lock',home=home,features=options.features or {},now=0,toastUntil=0,lastVisible=true,press=nil,lockOnHide=options.lockOnHide==true}
 function self:shutdown(permanent)
  self.press=nil;self.drag=nil;self.terminated=permanent or false
  if Music and Music.stop then pcall(Music.stop,Music)end
  if browser and browser.shutdown then pcall(browser.shutdown,browser,permanent)end
  put('SHELL_BUTTON',0);put('WEB_ON',0);put('MUSIC_ON',0)
 end
 function self:setMode(mode)
  if self.terminated then return end
  if mode=='black'then self:shutdown(false)end
  if mode=='home'and not home then mode='app'end
  self.drag=nil;self.confirm=false;put("SHELL_CONFIRM_BLACKOUT",0);self.mode=mode
  put('SHELL_MODE',MODES[mode]or 0);put('SHELL_HOME',home and 1 or 0)
 end
 function self:toast(message,seconds)
  put('SHELL_TOAST',message);put('SHELL_TOAST_ON',1);self.toastUntil=self.now+(seconds or 2.5)
 end
 function self:covering()return self.mode~='app'end
 function self:blocks(command,value)
  if Music and command==3001 and not(value and value>0)then pcall(Music.release,Music)end -- MUSIC HOOK
  if command==3001 and not(value and value>0)then self.press=nil;self.drag=nil;return false end
  return self.mode~='app'and command>=3006 and command<=3009
 end
 local function clamp(v,lo)return math.max(lo,math.min(1,v))end
 function self:capture(x,y,context)
  if self.terminated then return true end
  context=context or {}
  if self.mode=="app"and context.keypad then return false end
  if Music and self.mode=='music'then -- MUSIC HOOK
   if Layout.inside(Layout.appButton,x,y)then pcall(Music.release,Music);self:setMode(home and 'home'or 'lock');return true end
   local ok,result=pcall(Music.capture,Music,x,y,self.now)
   if not ok then self:setMode(home and 'home'or 'lock');self:toast('Music input error; reopen to retry');if log and log.write then log.write('MIGTABLET_MUSIC',log.ERROR,tostring(result))end
   elseif result=='home'then self:setMode(home and 'home'or 'lock')end -- MUSIC HOOK
   return true -- MUSIC HOOK
  end -- MUSIC HOOK
  local p=self.press
  if p and p.x==x and p.y==y and self.now-p.seen<Layout.repeatGap then p.seen=self.now;return p.consumed end
  p={x=x,y=y,seen=self.now,consumed=true};self.press=p
  if self.mode=='lock'then
   if Layout.inside(Layout.unlock,x,y)then self:setMode(home and 'home'or 'app')end
   return true
  elseif self.mode=='home'then
   local intent=home and home:tap(x,y,self.features)
   if intent=='music'then if Music then self:setMode('music')else self:toast('Music is not installed')end;return true end -- MUSIC HOOK
   if intent=='app'then self:setMode('app')
   elseif intent=='settings'then self:setMode('settings')
   elseif intent=='camera'then self:setMode('app');return true,'camera'
   elseif intent=='browser'or intent=='pcplay'then
    if browser and browser.setVolume then browser:setVolume(self.preferences and self.preferences.volume or .5)end
    if browser and browser:open(intent=='pcplay'and 'promo'or 'home')then self:setMode('browser')else self:toast('Browser not installed')end
   elseif intent=='lock'then self:setMode('lock')
   elseif type(intent)=='table'and intent.toast then self:toast(intent.toast)end
   return true
  elseif self.mode=='black'then
   if Layout.inside(Settings.wake,x,y)then self:setMode('lock')end
   return true
  elseif self.mode=='settings'then
   if self.confirm then
    if Layout.inside(Settings.yes,x,y)then self:setMode('black')
    elseif Layout.inside(Settings.no,x,y)then self.confirm=false;put('SHELL_CONFIRM_BLACKOUT',0)end
    return true
   end
   if Layout.inside(Settings.zero,x,y)then self.confirm=true;put('SHELL_CONFIRM_BLACKOUT',1);return true end
   if Layout.inside(Settings.close,x,y)or Layout.inside(Layout.appButton,x,y)then self:setMode(home and 'home'or 'lock');return true end
   for _,s in ipairs({Settings.volume,Settings.brightness})do
    if Layout.inside(s,x,y)and self.preferences then
     local v=clamp((x-s.x0)/(s.x1-s.x0),s.key=='brightness'and .05 or 0)
     self.preferences[s.key..'Request']=v
     local mouse=self.preferences.pointer and self.preferences.pointer()
     if mouse and mouse.down==1 then self.drag={spec=s,start=mouse,value=v}end
     return true
    end
   end
   return true
  elseif self.mode=='browser'then
   if browser and browser:capture(x,y)=='close'then self:setMode(home and 'home'or 'lock')end
   return true
  end
  if Layout.inside(Layout.appButton,x,y)then self:setMode(home and 'home'or 'lock');return true,context.overlay and 'closeCamera'or nil end
  p.consumed=false;return false
 end
 function self:update(visible,power,clock,now,context)
  if self.terminated or self.mode=='black'then return end
  self.now=now or self.now
  if Music then local ok,error=pcall(Music.update,Music,self.now,self.mode=='music'and visible and power,power,self.preferences)
   if not ok then self:setMode(home and 'home'or 'lock');self:toast('Music error; reopen to retry');if log and log.write then log.write('MIGTABLET_MUSIC',log.ERROR,tostring(error))end end end -- MUSIC HOOK
  if browser and browser.setVolume and self.preferences then browser:setVolume(self.preferences.volume)end
  if browser then browser:update(self.mode=='browser'and visible and power,self.now)end
  if self.drag then
   local pref=self.preferences;local mouse=pref and pref.pointer and pref.pointer()
   if self.mode~='settings'or not visible or not power or not mouse or mouse.down~=1 then self.drag=nil
   else
    local g=self.drag
    pref[g.spec.key..'Request']=clamp(g.value+(mouse.x-g.start.x)/math.max(1,mouse.w)*2/(g.spec.x1-g.spec.x0),g.spec.key=='brightness'and .05 or 0)
   end
  end
  if self.lockOnHide and self.lastVisible and not visible then self:setMode('lock')end
  self.lastVisible=visible
  local seconds=math.floor(tonumber(clock)or 0)%86400
  put('SHELL_CLOCK',string.format('%02d:%02d',math.floor(seconds/3600),math.floor(seconds/60)%60))
  put('SHELL_BUTTON',self.mode=='app'and not(context and context.keypad)and 1 or 0);put('SHELL_FEATURE_CAMERA',self.features.camera and 1 or 0)
  if self.toastUntil>0 and(self.now>=self.toastUntil or self.mode~='home')then self.toastUntil=0;put('SHELL_TOAST_ON',0)end
 end
 put('SHELL_CLOCK','00:00');put('SHELL_TOAST',' ');put('SHELL_TOAST_ON',0);put('SHELL_BUTTON',0);put('SHELL_FEATURE_CAMERA',0)
 self:setMode(options.startMode or 'lock');return self
end
return M
