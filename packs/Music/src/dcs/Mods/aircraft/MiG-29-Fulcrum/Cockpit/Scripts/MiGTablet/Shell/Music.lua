-- MiGTablet Music: device-side player logic. MP3 only, from Saved Games/DCS/Scripts/MiGTablet/Music/.
-- Playback runs in MiGTabletMusic.dll (Windows MCI on its own worker thread); this file only keeps
-- state, handles touch and publishes a few MIGTAB_MUSIC_* parameters when they change.
local M={}

local function loadNative(path,entry)
 if not (package and package.loadlib) then return nil end
 local f=package.loadlib(path,entry)
 if not f then return nil end
 local ok,mod=pcall(f)
 if ok then return mod end
end

local function clock(ms)
 local s=math.floor((tonumber(ms) or 0)/1000+.5)
 return string.format('%02d:%02d',math.floor(s/60),s%60)
end
-- Trim UTF-8 text to a display width (ASCII = 1, wide/CJK = 2), adding an ellipsis. DCS text is not clipped.
local function fit(s,width)
 s=tostring(s or '')
 local out,used,i=nil,0,1
 local n=#s
 while i<=n do
  local c=s:byte(i)
  local len=c<0x80 and 1 or (c>=0xF0 and 4 or (c>=0xE0 and 3 or (c>=0xC0 and 2 or 1)))
  local w=len>=3 and 2 or 1
  if used+w>width then return s:sub(1,i-1)..'\226\128\166' end
  used=used+w;i=i+len
 end
 return s
end
M.fit=fit

local function short(ms)
 local s=math.floor((tonumber(ms) or 0)/1000+.5)
 return string.format('%d:%02d',math.floor(s/60),s%60)
end

function M.new(put,base,options)
 options=options or {}
 local L=dofile(base..'Shell/MusicLayout.lua')
 local fs=lfs
 if not fs and require then local ok,m=pcall(require,'lfs');if ok then fs=m end end
 local root=options.root or (fs and fs.writedir and fs.writedir()..'Scripts/MiGTablet/') or ''
 local folder=root..'Music/'
 pcall(function() if fs and fs.mkdir then fs.mkdir(folder) end end)
 local dll=options.dll or loadNative(root..'MiGTabletMusic.dll','luaopen_MiGTabletMusic')
 local pointerRead=options.pointer
 if pointerRead==nil then
  local f=package and package.loadlib and package.loadlib(root..'MiGTabletPointer.dll','luaopen_MiGTabletPointer')
  pointerRead=f or false
 end
 local shared  -- shell.preferences.pointer from device.lua (preferred: one shared mouse snapshot)
 local function pointer()
  if shared then
   local ok,m=pcall(shared)
   if ok and type(m)=='table' and type(m.x)=='number' and (m.w or 0)>0 and (m.h or 0)>0 then return m end
  end
  if not pointerRead then return nil end
  local ok,x,y,down,w,h=pcall(pointerRead)
  if ok and type(x)=='number' and type(y)=='number' and (w or 0)>0 and (h or 0)>0 then return {x=x,y=y,down=down,w=w,h=h} end
 end

 local self={tracks={},cur=nil,state=0,pos=0,len=0,shuffle=false,rep=false,volume=.5,muted=false,
  offset=0,down=nil,now=0,nextPoll=0,seekPreview=nil,wasPowered=true}
 local cache={}
 local function set(k,v) if cache[k]~=v then cache[k]=v;put('MUSIC_'..k,v) end end

 local function publishList()
  local n=#self.tracks
  local maxOff=math.max(0,n-L.rows)
  self.offset=math.max(0,math.min(maxOff,self.offset))
  for i=1,L.rows do
   local t=self.tracks[self.offset+i]
   set('R'..i..'_ON',t and 1 or 0)
   set('R'..i..'_NUM',t and string.format('%02d',self.offset+i) or ' ')
   set('R'..i..'_NAME',t and fit(t.name,24) or ' ')
   set('R'..i..'_FMT',t and t.format or ' ')
   set('R'..i..'_DUR',t and (t.ms>0 and short(t.ms) or '--:--') or ' ')
   set('R'..i..'_CUR',(t and self.offset+i==self.cur) and 1 or 0)
  end
  set('COUNT',n==1 and '1 track' or (n..' tracks'))
  set('RANGE',n==0 and 'No .mp3 files yet' or
   (n<=L.rows and (n..' of '..n) or string.format('%d\226\128\147%d of %d  \194\183  drag to scroll',self.offset+1,math.min(n,self.offset+L.rows),n)))
  set('THUMB_ON',n>L.rows and 1 or 0)
  set('SCROLL',maxOff>0 and self.offset/maxOff or 0)
 end

 local function publishNow()
  local t=self.cur and self.tracks[self.cur]
  set('HAS',t and 1 or 0)
  set('TITLE',t and fit(t.name,26) or 'Nothing playing')
  set('FILE',t and fit(t.file,58) or 'Pick a track from the list')
  set('INDEX',t and string.format('%02d / %02d  \194\183  LOCAL FILE',self.cur,#self.tracks) or 'LOCAL FILES')
  local len=self.len>0 and self.len or (t and t.ms or 0)
  local pos=self.seekPreview and self.seekPreview*len or self.pos
  set('T_POS',clock(pos));set('T_LEN',clock(len))
  set('PROGRESS',len>0 and math.max(0,math.min(1,pos/len)) or 0)
  set('PLAYING',self.state==1 and 1 or 0)
  set('SHUFFLE',self.shuffle and 1 or 0);set('REPEAT',self.rep and 1 or 0)
  local v=self.muted and 0 or self.volume
  set('VOLUME',v);set('VOL_TEXT',string.format('%d%%',math.floor(v*100+.5)));set('MUTED',self.muted and 1 or 0)
  -- Footer: left = hint or problem; right ("Playing locally") is gated on MUSIC_LIVE.
  local status='Add MP3, WAV or M4A files, then tap Rescan.'
  if not dll then status='Music player not installed (MiGTabletMusic.dll missing)'
  elseif self.state==4 then status='Opening audio...'
  elseif self.state==3 then status=self.error or 'Could not play this file' end
  set('STATUS',status)
  set('LIVE',self.state==1 and 1 or 0)
 end

 local function applyVolume() if dll then pcall(dll.volume,self.muted and 0 or self.volume) end end

 function self:rescan(cachedOnly)
  local keep=self.cur and self.tracks[self.cur] and self.tracks[self.cur].file
  local list={}
  if dll then local ok,r;if cachedOnly then ok,r=pcall(dll.scan)else ok,r=pcall(dll.scan,folder)end;if ok and type(r)=='table' then list=r end end
  self.tracks={}
  for i,t in ipairs(list) do self.tracks[i]={name=tostring(t.name),file=tostring(t.file),ms=tonumber(t.ms) or 0,format=tostring(t.file):match('%.([^%.]+)$'):upper()} end
  self.cur=nil
  for i,t in ipairs(self.tracks) do if t.file==keep then self.cur=i end end
  if keep and not self.cur and dll then pcall(dll.stop);self.state=0 end
  publishList();publishNow()
 end

 function self:play(i,startMs)
  local t=self.tracks[i]
  if not (t and dll) then return end
  self.cur=i;self.pos=startMs or 0;self.len=t.ms
  local ok,started=pcall(dll.play,folder..t.file,startMs or 0)
  self.state=(ok and started) and 4 or 3
  self.pendingUntil=self.now
  -- Keep the playing row on screen.
  if i<=self.offset then self.offset=i-1 elseif i>self.offset+L.rows then self.offset=i-L.rows end
  publishList();publishNow()
 end

 local function nextIndex(step)
  local n=#self.tracks
  if n==0 then return nil end
  if not self.cur then return 1 end
  if self.shuffle and n>1 and step>0 then
   local j=self.cur
   while j==self.cur do j=math.random(1,n) end
   return j
  end
  local j=self.cur+step
  if j>n then return self.rep and 1 or nil end
  if j<1 then return self.rep and n or 1 end
  return j
 end

 function self:togglePlay()
  if not dll then return end
  self.pendingUntil=self.now+.5
  if self.state==1 then pcall(dll.pause);self.state=2
  elseif self.state==2 then pcall(dll.resume);self.state=1
  else self:play(self.cur or 1,0) return end
  publishNow()
 end
 function self:stop() if dll then pcall(dll.stop) end;self.state=0;self.pos=0;publishNow() end
 function self:next() local j=nextIndex(1);if j then self:play(j,0) else self:stop() end end
 function self:prev()
  if self.cur and self.pos>3000 then self:play(self.cur,0) return end
  local j=nextIndex(-1);if j then self:play(j,0) end
 end
 local function seekTo(f)
  local len=self.len>0 and self.len or (self.cur and self.tracks[self.cur] and self.tracks[self.cur].ms or 0)
  if not (dll and self.cur and len>0) then return end
  local ms=math.floor(math.max(0,math.min(1,f))*len)
  if self.state==0 or self.state==3 then self:play(self.cur,ms) return end
  pcall(dll.seek,ms);self.pos=ms;publishNow()
 end
 local function fraction(r,x) return math.max(0,math.min(1,(x-r.x0)/(r.x1-r.x0))) end
 local function setVolume(v) self.volume=math.max(0,math.min(1,v));self.muted=false;applyVolume();publishNow() end

 -- Touch: the first capture after a release is a press; later captures before the release are drags.
 function self:capture(x,y,now)
  self.now=now or self.now
  local d=self.down
  if d then
   d.x,d.y=x,y
   self:drag(x,y)
   return true
  end
  d={x0=x,y0=y,x=x,y=y,t=self.now,ptr=pointer(),offset=self.offset,moved=false}
  self.down=d
  if L.inside(L.home,x,y) or L.inside(L.homeBar,x,y) then self.down=nil;return 'home' end
  if L.inside(L.stop,x,y) then self:stop();d.target='button';return true end
  if L.inside(L.rescan,x,y) then self:rescan();d.target='button';return true end
  if L.inside(L.seek.hit,x,y) then d.target='seek';d.startF=fraction(L.seek,x);self.seekPreview=d.startF;publishNow();return true end
  if L.inside(L.volume.hit,x,y) then d.target='volume';d.startF=fraction(L.volume,x);setVolume(d.startF);return true end
  if L.inside(L.mute,x,y) then self.muted=not self.muted;applyVolume();publishNow();d.target='button';return true end
  local b=L.buttonAt(x,y)
  if b then
   d.target='button'
   if b=='play' then self:togglePlay()
   elseif b=='next' then self:next()
   elseif b=='prev' then self:prev()
   elseif b=='shuffle' then self.shuffle=not self.shuffle;publishNow()
   elseif b=='repeat' then self.rep=not self.rep;publishNow() end
   return true
  end
  local row=L.rowAt(x,y)
  if row then d.target='list';d.row=row;return true end
  d.target='none'
  return true
 end

 function self:drag(x,y)
  local d=self.down
  if not d then return end
  if d.target=='seek' then self.seekPreview=fraction(L.seek,x);publishNow()
  elseif d.target=='volume' then setVolume(fraction(L.volume,x))
  elseif d.target=='list' then
   local rows=math.floor((y-d.y0)/L.rowStep+.5)
   if rows~=0 then d.moved=true end
   local before=self.offset
   self.offset=d.offset-rows
   publishList()
   if self.offset~=before then d.moved=true end
  end
 end

 function self:release()
  local d=self.down
  self.down=nil
  if not d then return end
  if d.target=='seek' and self.seekPreview then local f=self.seekPreview;self.seekPreview=nil;seekTo(f)
  elseif d.target=='list' and not d.moved and d.row then
   local i=self.offset+d.row
   if self.tracks[i] then self:play(i,0) end
  end
 end

 -- Called every tablet frame. active = the music screen is showing; powered = tablet power;
 -- prefs = shell.preferences (shared pointer). Music keeps its own volume: tablet/DCS volume is untouched.
 function self:update(now,active,powered,prefs)
  self.now=now or self.now
  if prefs and type(prefs.pointer)=='function' then shared=prefs.pointer end
  if self.wasPowered and powered==false and self.state==1 and dll then pcall(dll.pause);self.state=2;publishNow() end
  self.wasPowered=powered~=false
  -- Pointer-based dragging, as the tablet's own sliders do (touch messages may not repeat while moving).
  local d=self.down
  if d and not active then self.down=nil;self.seekPreview=nil
  elseif d and active then
   local m=pointer()
   if m and m.down==0 and self.now-d.t>.06 then self:release()
   elseif m and m.down==1 and d.ptr and(d.target=='seek'or d.target=='volume'or d.target=='list')then
    local dx=(m.x-d.ptr.x)/m.w*L.pointerGain;local dy=(m.y-d.ptr.y)/m.h*L.pointerGain
    if math.abs(dx)>.004 or math.abs(dy)>.004 then self:drag(d.x0+dx,d.y0+dy)end
   end
  end
  if dll and self.now>=self.nextPoll then
   self.nextPoll=self.now+.25
   local ok,state,pos,len,ended,serial,err,scanSerial=pcall(dll.status)
   if ok and scanSerial and scanSerial~=(self.scanSerial or 0)then self.scanSerial=scanSerial;self:rescan(true)end
   if ok and type(state)=='number' and state>=0 then
    -- The worker applies commands a moment later: keep the local state until it has caught up.
    local pending=self.now<(self.pendingUntil or 0)
    if state==3 then self.state=3;self.error=tostring(err or 'Audio playback failed');if log and log.write and self.lastError~=self.error then log.write('MIGTABLET_MUSIC',log.ERROR,self.error);self.lastError=self.error end
    elseif not (pending and state~=self.state) then self.state=state end
    self.pos=pos or 0
    if (len or 0)>0 then self.len=len;local t=self.cur and self.tracks[self.cur];if t and t.ms~=len then t.ms=len;publishList()end end
    if ended then self:next() return end
   end
   publishNow()
  end
 end

 math.randomseed(os and os.time and os.time() or 1)
 applyVolume()
 self:rescan()
 return self
end
return M
