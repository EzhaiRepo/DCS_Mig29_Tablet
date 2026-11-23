-- MiGTablet home screen: launcher layout and tap handling.
-- Pure Lua: read by Shell.lua (device) and HomeScreenPage.lua (drawing), so both share one geometry.
-- Normalized screen coordinates, origin top-left. Icon sizes are fractions of screen height;
-- A converts a height fraction to a width fraction on the 23.4 x 16.6 cm landscape canvas.
local M={}
M.A=.1662629/.2337126
-- Atlas cells in HomeIcons.dds (4 x 2 grid of 104 px).
M.cells={app=0,settings=1,camera=2,camera_off=3,browser=4,pcplay=5,lock=6,search=7}
M.row={y=.53,size=.125,x0=.09,step=.135,labelGap=.032}
M.dock={x0=.275,y0=.81,x1=.725,y1=.945,y=.8775,size=.10,x=.328,step=.086}
M.search={x0=.47,y0=.115,x1=.93,y1=.19}
-- intent: what Shell.lua does on tap. feature: needs that installer component.
local apps={
 {id='app',label='MiGTablet'},
 {id='settings',label='Settings'},
 {id='camera',label='Camera',feature='camera'},
 {id='browser',label='Browser',unavailable=true},
 {id='pcplay',label='PC Play',unavailable=true},
 {id='lock',label='Lock'},
 {id='music',label='Music'}, -- MUSIC HOOK
}
M.tiles={}
for i,a in ipairs(apps)do
 M.tiles[#M.tiles+1]={id=a.id,label=a.label,feature=a.feature,unavailable=a.unavailable,
  x=M.row.x0+(i-1)*M.row.step,y=M.row.y,size=M.row.size,labelled=true}
end
for i,id in ipairs({'app','settings','camera','pcplay','lock'})do
 for _,a in ipairs(apps)do if a.id==id then
  M.tiles[#M.tiles+1]={id=a.id,label=a.label,feature=a.feature,unavailable=a.unavailable,
   x=M.dock.x+(i-1)*M.dock.step,y=M.dock.y,size=M.dock.size,dock=true}
 end end
end
M.tiles[#M.tiles+1]={id='search',label='Search',unavailable=true,bar=true}
-- Icon square (drawing).
for _,t in ipairs(M.tiles)do if t.id=='music'then t.texture='MusicIcon.dds'end end -- MUSIC HOOK
function M.icon(t)
 local hw,hh=t.size*M.A/2,t.size/2
 return t.x-hw,t.y-hh,t.x+hw,t.y+hh
end
-- Touch rectangle: icon plus its label, a little wider than the icon.
function M.rect(t)
 if t.bar then local s=M.search;return s.x0,s.y0,s.x1,s.y1 end
 local x0,y0,x1,y1=M.icon(t)
 local pad=t.dock and .006 or .012
 if t.labelled then y1=y1+M.row.labelGap+.03 end
 return x0-pad,y0-.01,x1+pad,y1+.005
end
function M.hit(x,y)
 for _,t in ipairs(M.tiles)do
  local x0,y0,x1,y1=M.rect(t)
  if x>=x0 and x<=x1 and y>=y0 and y<=y1 then return t end
 end
end
function M.new()
 local self={}
 -- Returns an intent string, a {toast=...} table, or nil for empty space.
 function self:tap(x,y,features)
  local t=M.hit(x,y)
  if not t then return nil end
  if t.unavailable then return {toast=t.label:upper()..' is not available yet'} end
  if t.feature and not (features and features[t.feature]) then
   return {toast='Install the '..t.label:lower()..' component first'}
  end
  return t.id
 end
 return self
end
return M
