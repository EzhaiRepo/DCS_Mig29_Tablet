-- MiGTablet shell drawing: lock screen, app home bar, and the optional home screen
-- (HomeScreenPage.lua). Landscape canvas W x H = 23.4 x 16.6 cm (aspect 1.41).
-- Called once from page.lua with that page's element helpers.
return function(env)
 local element,add,node,root,W,H=env.element,env.add,env.node,env.root,env.W,env.H
 local base=env.script_path
 local Layout=dofile(base..'Shell/ShellLayout.lua')
 local api={add=add,W=W,H=H,A=H/W,Layout=Layout,node=node,element=element,add=add,base=base}

 local mats,fonts={},{}
 local function mat(c)
  local k=table.concat(c,',')
  if not mats[k] then mats[k]=MakeMaterial(nil,c) end
  return mats[k]
 end
 -- Faces: r regular, m medium, b bold, l light, t thin (DCS dxgui Roboto), a Amarillo (core bitmap font).
 local TTF={r='Roboto-Regular.ttf',m='Roboto-Medium.ttf',b='Roboto-Bold.ttf',l='Roboto-Light.ttf',t='Roboto-Thin.ttf'}
 local amarillo
 do
  local ok,def=pcall(dofile,base..'AmarilloFont.lua')
  if ok and type(def)=='table' then amarillo=def end
 end
 local function font(c,face,big)
  if face=='a' and not amarillo then face='b' end
  local k=(face or 'r')..(big and 'B' or '')..table.concat(c,',')
  if not fonts[k] then
   if face=='a' then fonts[k]=MakeFont(amarillo,c)
   else fonts[k]=MakeFont({class='ceUITTF',ttf=TTF[face or 'r'] or TTF.r,size=big and 102 or 51},c) end
  end
  return fonts[k]
 end
 local function gate(parent,param,lo,hi)
  return node(parent,0,0,{'MIGTAB_'..param},{{'parameter_in_range',0,lo,hi}})
 end
 -- Triangles in metres relative to the parent's top-left corner (y negative downwards).
 local function poly(parent,vertices,indices,c)
  local e=element('ceMeshPoly',parent,0,0)
  e.material=mat(c);e.vertices=vertices;e.indices=indices;e.primitivetype='triangles'
  add(e);return e
 end
 local function rect(parent,x0,y0,x1,y1,c)
  return poly(parent,{{x0*W,-y0*H},{x1*W,-y0*H},{x1*W,-y1*H},{x0*W,-y1*H}},{0,1,2,0,2,3},c)
 end
 -- Textured quad. uv = {u0,v0,u1,v1}, v=0 at the top of the image.
 local texMats={}
 local function tex(parent,x0,y0,x1,y1,file,uv,c,absolute)
  c=c or {255,255,255,255}
  local k=file..table.concat(c,',')
  if not texMats[k] then texMats[k]=MakeMaterial(absolute and file or base..'Shell/'..file,c) end
  uv=uv or {0,0,1,1}
  local e=element('ceTexPoly',parent,0,0)
  e.material=texMats[k]
  e.vertices={{x0*W,-y0*H},{x1*W,-y0*H},{x1*W,-y1*H},{x0*W,-y1*H}}
  e.indices={0,1,2,0,2,3}
  e.tex_coords={{uv[1],uv[2]},{uv[3],uv[2]},{uv[3],uv[4]},{uv[1],uv[4]}}
  add(e);return e
 end
 -- Rounded rectangle; radius in screen-height fractions so corners stay circular.
 local function round(parent,x0,y0,x1,y1,radius,c)
  local l,t,r,b=x0*W,-y0*H,x1*W,-y1*H
  local rad=math.min(radius*H,(r-l)/2,(t-b)/2)
  local v,idx={{(l+r)/2,(t+b)/2}},{}
  for _,k in ipairs({{r-rad,t-rad,0},{l+rad,t-rad,90},{l+rad,b+rad,180},{r-rad,b+rad,270}})do
   for i=0,8 do
    local a=math.rad(k[3]+i*11.25)
    v[#v+1]={k[1]+math.cos(a)*rad,k[2]+math.sin(a)*rad}
   end
  end
  local n=#v-1
  for i=1,n do idx[#idx+1]=0;idx[#idx+1]=i;idx[#idx+1]=i%n+1 end
  return poly(parent,v,idx,c)
 end
 -- Several filled circles in one element. Each circle: {x,y,radius} (x,y normalized, radius in H).
 local function discs(parent,list,c,segments)
  segments=segments or 24
  local v,idx={},{}
  for _,d in ipairs(list)do
   local cx,cy,rad=d[1]*W,-d[2]*H,d[3]*H
   local first=#v;v[#v+1]={cx,cy}
   for i=0,segments-1 do
    local a=i*2*math.pi/segments
    v[#v+1]={cx+math.cos(a)*rad,cy+math.sin(a)*rad}
   end
   for i=1,segments do
    idx[#idx+1]=first;idx[#idx+1]=first+i;idx[#idx+1]=first+i%segments+1
   end
  end
  return poly(parent,v,idx,c)
 end
 -- Line segments: points are consecutive pairs of normalized {x,y}.
 local function lines(parent,points,c,thickness)
  local e=element('ceSMultiLine',parent,0,0)
  e.material=mat(c);e.vertices={};e.indices={}
  for i,p in ipairs(points)do e.vertices[i]={p[1]*W,-p[2]*H};e.indices[i]=i-1 end
  e.thickness=thickness or 1.2;e.fuzziness=.5;e.draw_as_wire=false
  add(e);return e
 end
 local function loop(parent,points,c,thickness)
  local pairs_={}
  for i=1,#points do pairs_[#pairs_+1]=points[i];pairs_[#pairs_+1]=points[i%#points+1] end
  return lines(parent,pairs_,c,thickness)
 end
 local function circlePoints(x,y,radius,count)
  local pts={}
  for i=0,(count or 32)-1 do
   local a=i*2*math.pi/(count or 32)
   pts[#pts+1]={x+math.cos(a)*radius*H/W,y+math.sin(a)*radius}
  end
  return pts
 end
 -- Text; size is glyph height as a fraction of screen height.
 -- opts.shadow: alpha of a soft drop shadow (keeps white text readable on bright wallpaper).
 local function text(parent,x,y,value,c,size,alignment,param,face,opts)
  opts=opts or {}
  local function one(px,py,col)
   local e=element('ceStringPoly',parent,px,py)
   local h=size*H
   e.material=font(col,face,size>=.08);e.alignment=alignment or 'CenterCenter'
   if face=='a' and amarillo then
    -- Bitmap cells are square with blank side bearings; tighten to a 0.65*h advance.
    h=h*1.25;e.stringdefs={h,h,-h*.35,0}
   else e.stringdefs={h,h,0,0} end
   e.thickness=1.0;e.fuzziness=1.0
   if param then
    e.element_params={'MIGTAB_'..param};e.formats={'%s'};e.controllers={{'text_using_parameter',0,0}}
   else e.value=value end
   add(e);return e
  end
  if opts.shadow then
   local d=math.max(.0016,size*.02)
   one(x+d*H/W*.6,y+d,{0,0,0,opts.shadow})
  end
  return one(x,y,c)
 end
 local function dim(parent,x0,y0,x1,y1)
  local e=element('ceMeshPoly',parent,0,0)
  e.material=MakeMaterial(nil,{0,0,0,255})
  e.vertices={{x0*W,-y0*H},{x1*W,-y0*H},{x1*W,-y1*H},{x0*W,-y1*H}};e.indices={0,1,2,0,2,3}
  e.change_opacity=true;e.element_params={'MIGTAB_DIM'};e.controllers={{'opacity_using_parameter',0}}
  add(e);return e
 end

 local function wallpaper(parent, name, fallback)
  local custom='Wallpapers/'..name..'.dds'
  if io and io.open then
   local file=io.open(base..'Shell/'..custom,'rb')
   if file then
    local magic=file:read(4)
    file:close()
    if magic=='DDS ' then fallback=custom end
   end
  end
  return tex(parent,0,0,1,1,fallback)
 end
 api.wallpaper=wallpaper
 local C={white={255,255,255,255},soft={255,255,255,215},muted={235,238,245,190},ink={30,32,38,255},
  grey={110,114,124,255},glass={255,255,255,60},toast={22,24,32,232}}
 api.C=C
 for k,f in pairs({mat=mat,font=font,gate=gate,poly=poly,rect=rect,tex=tex,round=round,discs=discs,lines=lines,
  loop=loop,circlePoints=circlePoints,text=text,dim=dim})do api[k]=f end

 -- Status icons, right-aligned at the top edge: signal bars and battery.
 local function statusIcons(parent,c)
  local A=H/W
  local y=.036
  for i=0,3 do
   local h=.008+i*.0045
   round(parent,.880+i*.0085,y+.008-h,.880+i*.0085+.0052,y+.008,.002,c)
  end
  local bx=.925
  round(parent,bx,y-.0105,bx+.042*A*1.4,y+.0105,.006,{255,255,255,110})
  round(parent,bx+.003,y-.0075,bx+.042*A*1.4-.003,y+.0075,.004,c)
  round(parent,bx+.042*A*1.4+.0015,y-.004,bx+.042*A*1.4+.004,y+.004,.002,{255,255,255,140})
 end
 api.statusIcons=statusIcons
 -- Padlock: body and shackle; s is body height as a fraction of screen height.
 local function padlock(parent,x,y,s,c)
  local w=s*H/W*.95
  round(parent,x-w/2,y,x+w/2,y+s*.8,.004,c)
  -- Shackle: a thick U from two rings of points (filled band).
  local v,idx={},{}
  local ro,ri=w*.36,w*.22
  for i=0,12 do
   local a=math.pi*i/12
   local cx,cy=x*W,-(y-s*.02)*H
   v[#v+1]={cx+math.cos(a)*ro*W,cy+math.sin(a)*ro*W*1.1}
   v[#v+1]={cx+math.cos(a)*ri*W,cy+math.sin(a)*ri*W*1.1}
  end
  for i=0,11 do
   local a=i*2
   for _,j in ipairs({a,a+2,a+1,a+1,a+2,a+3})do idx[#idx+1]=j end
  end
  poly(parent,v,idx,c)
 end
 api.padlock=padlock

 -- Full-screen shell, shown for lock (1) and home (2), only while screen power is on.
 local shell=node(root,-.5,-.5,{'MIGTAB_SHELL_MODE','MIGTAB_ON'},{{'parameter_in_range',0,.9,7.1}--[[MUSIC HOOK was {'parameter_in_range',0,.9,6.1}]],{'parameter_in_range',1,.9,1.1}})

 -- Lock screen: soft colour-field wallpaper, centred large clock, home bar.
 local lock=gate(shell,'SHELL_MODE',.9,1.1)
 wallpaper(lock,'lock','ShellLockWall.dds')
 statusIcons(lock,C.white)
 padlock(lock,.5,.088,.026,C.soft)
 text(lock,.5,.31,nil,C.white,.17,'CenterCenter','SHELL_CLOCK','b',{shadow=22})
 text(lock,.5,.905,'Tap to open',C.soft,.028,'CenterCenter',nil,'r',{shadow=70})
 round(lock,.42,.952,.58,.964,.006,C.white)

 -- Home screen (optional component).
 local homeLayer=gate(shell,'SHELL_MODE',1.9,2.1)
 do
  local ok,draw=pcall(dofile,base..'Shell/HomeScreenPage.lua')
  if ok and type(draw)=='function' then draw(api,homeLayer) end
 end
 local toast=gate(homeLayer,'SHELL_TOAST_ON',.9,1.1)
 round(toast,.30,.69,.70,.755,.032,C.toast)
 text(toast,.50,.7225,nil,C.white,.03,'CenterCenter','SHELL_TOAST','r')
 dofile(base..'Shell/UniversalSettings.lua').draw(api,shell)
 do local ok,draw=pcall(dofile,base..'Shell/MusicPage.lua') -- MUSIC HOOK
  if ok and type(draw)=='function'then pcall(draw,api,gate(shell,'SHELL_MODE',6.9,7.1))end end -- MUSIC HOOK
 local browserOK,browserPage=pcall(dofile,require('lfs').writedir()..'Scripts/MiGTablet/BrowserBridge/BrowserClient.lua')
 if browserOK and type(browserPage)=='table'and browserPage.draw then browserPage.draw(api,shell)end
 dim(shell,0,0,1,1)

 -- App home bar.
 local button=node(root,-.5,-.5,{'MIGTAB_SHELL_BUTTON','MIGTAB_ON','MIGTAB_UI_EDITOR'},{{'parameter_in_range',0,.9,1.1},{'parameter_in_range',1,.9,1.1},{'parameter_in_range',2,-.1,.1}})
 round(button,.42,.974,.58,.986,.006,{255,255,255,230})
 local b=Layout.appButton
 dim(button,b.x0,b.y0,b.x1,b.y1)
end
