-- MiGTablet home screen drawing (launcher style). Called by ShellPage.lua with its helper API.
-- Geometry comes from HomeScreen.lua, the same table used for touch tests.
return function(api,parent)
 local Home=dofile(api.base..'Shell/HomeScreen.lua')
 local C,A=api.C,api.A
 local text,round,tex,gate=api.text,api.round,api.tex,api.gate
 local ICONS='HomeIcons.dds'
 local function cellUV(cell,half)
  local u0,v0=(cell%4)/4,math.floor(cell/4)/2
  if half=='left' then return {u0,v0,u0+.125,v0+.5} end
  if half=='right' then return {u0+.125,v0,u0+.25,v0+.5} end
  return {u0,v0,u0+.25,v0+.5}
 end

 -- Wallpaper and status bar.
 api.wallpaper(parent,'home','HomeWall.dds')
 text(parent,.03,.036,nil,C.soft,.028,'LeftCenter','SHELL_CLOCK','m',{shadow=60})
 api.statusIcons(parent,C.white)

 -- Clock widget (top left).
 text(parent,.05,.20,nil,C.white,.12,'LeftCenter','SHELL_CLOCK','l',{shadow=35})

 -- Search bar.
 local s=Home.search
 round(parent,s.x0,s.y0,s.x1,s.y1,.04,{246,247,250,238})
 local sy=(s.y0+s.y1)/2;local gs=.085
 tex(parent,s.x0+.012,sy-gs/2,s.x0+.012+gs*A*.5,sy+gs/2,ICONS,cellUV(Home.cells.search,'left'))
 text(parent,s.x0+.055,sy,'Search',C.grey,.03,'LeftCenter',nil,'r')
 tex(parent,s.x1-.045,sy-gs/2,s.x1-.045+gs*A*.5,sy+gs/2,ICONS,cellUV(Home.cells.search,'right'))

 -- Dock glass.
 local d=Home.dock
 round(parent,d.x0,d.y0,d.x1,d.y1,.05,{255,255,255,52})

 -- App icons. Camera has two looks, chosen by whether its component is installed.
 for _,t in ipairs(Home.tiles)do
  if not t.bar then
   local x0,y0,x1,y1=Home.icon(t)
   local states=t.feature and {{1,false},{0,true}} or {{nil,false}}
   for _,st in ipairs(states)do
    local p=parent
    if st[1]~=nil then p=gate(parent,'SHELL_FEATURE_CAMERA',st[1]-.1,st[1]+.1)end
    local off=st[2]
    local cell=Home.cells[(t.id=='camera' and off) and 'camera_off' or t.id]
    if t.texture then tex(p,x0,y0,x1,y1,t.texture)else -- MUSIC HOOK
    tex(p,x0,y0,x1,y1,ICONS,cellUV(cell))
    end -- MUSIC HOOK
    if t.labelled and t.id=='pcplay' then
     local cy=y1+Home.row.labelGap
     local halfHeight=.017
     local halfWidth=halfHeight*A*128/24
     tex(p,t.x-halfWidth,cy-halfHeight,t.x+halfWidth,cy+halfHeight,'PCPlayCaption.dds')
    elseif t.labelled then
     text(p,t.x,y1+Home.row.labelGap,t.label,off and C.muted or C.white,.025,'CenterCenter',nil,'r',{shadow=90})
    end
   end
  end
 end
end
