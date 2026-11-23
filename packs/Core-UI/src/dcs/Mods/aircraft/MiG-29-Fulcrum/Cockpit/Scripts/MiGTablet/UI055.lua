-- Original control geometry. References inform layout only; no ATAK assets.
local M={}
M.map={x=0,y=.075,w=.56,h=.86,legacyTop=.13,legacyHeight=.74}
M.upper={x=.56,y=.08,w=.44,h=.32,side=1}
M.lower={x=.56,y=.455,w=.44,h=.50,side=2}
M.lowerCompact={x=.56,y=.455,w=.44,h=.285,side=2}
M.controls={}
local function c(id,label,x,y,w,h,group)
 M.controls[#M.controls+1]={id=id,label=label,x0=x,y0=y,x1=x+w,y1=y+h,group=group or 'always'}
end
c('MAP','MAP ON / OFF',.60,.69,.35,.045,'settings')
c('ZOOM_IN','+',.015,.16,.032,.065);c('ZOOM_OUT','-',.015,.225,.032,.065)
c('TOOLS','TOOLS',.60,.004,.09,.032)
c('SETUP','SETTINGS',.435,.004,.12,.032)
c('WP','WAYPOINT',.705,.045,.095,.03,'normal')
c('FLT','ADI / FLT',.803,.045,.095,.03,'normal')
c('RWR','RWR',.901,.045,.094,.03,'normal')

c('SYS','FLTCTL (SYS)',.705,.42,.142,.03,'normal')
c('WPN','WEAPON',.851,.42,.144,.03,'normal')
c('TOOL_2','ADD WP',.51,.085,.175,.060,'tools')
c('CANCEL_AD_SELECT','CANCEL AD SELECT',.51,.153,.175,.060,'tools')
c('CLOSE','CNCL',.606,.958,.087,.036,'keypad')
for i,label in ipairs({'LATITUDE','LONGITUDE','ELEVATION FT'})do c('FIELD'..i,label,.715,.135+(i-1)*.08,.27,.070,'coordinate')end
for row,keys in ipairs({{'1','2','3'},{'4','5','6'},{'7','8','9'},{'DEL','0','ENTER'}})do
 for col,key in ipairs(keys)do c('KEY_'..key,key=='ENTER'and 'ENT'or key,.42+(col-1)*.093,.725+(row-1)*.057,.087,.052,'keypad')end
end
c('KEY_.','.',.42,.958,.087,.036,'keypad')
c('KEY_CLR','CLR',.513,.958,.087,.036,'keypad')

c('SETUP_CLOSE','CLOSE',.90,.085,.09,.045,'settings')
c('VOL_MINUS','-',.72,.29,.06,.055,'settings');c('VOL_PLUS','+',.92,.29,.06,.055,'settings')
c('BRT_MINUS','-',.72,.43,.06,.055,'settings');c('BRT_PLUS','+',.92,.43,.06,.055,'settings')
c('COMPASS','COMPASS ON / OFF',.72,.75,.26,.045,'settings')
c('WP_UP','MOVE UP',.80,.084,.065,.04,'wpdelete')
c('WP_DOWN','MOVE DOWN',.87,.084,.065,.04,'wpdelete')
c('WP_DELETE','X',.94,.083,.045,.045,'wpdelete')
c('DELETE_YES','YES',.20,.565,.30,.085,'confirm')
c('DELETE_NO','NO',.50,.565,.30,.085,'confirm')
-- One geometry source for rendering and touch hit tests.
for _,r in ipairs(M.controls)do
 if r.x0>=.70 then
  r.x0=.56+(r.x0-.70)*(.44/.30);r.x1=.56+(r.x1-.70)*(.44/.30)
 end
 if r.id=='TOOLS'then r.x0=.45;r.x1=.55;r.y0=.042;r.y1=.072 end
 if r.group=='tools'then r.x0=r.x0*.78;r.x1=r.x1*.78 end
 if r.group=='keypad'then
  r.x0=.015+(r.x0-.415)*1.75;r.x1=.015+(r.x1-.415)*1.75
  r.y0=.58+(r.y0-.718)*1.45;r.y1=.58+(r.y1-.718)*1.45
 end
 if r.group=='coordinate'then
  local n=tonumber(r.id:sub(-1));r.y0=.14+(n-1)*.085;r.y1=r.y0+.08
 end
 if r.id=='VOL_MINUS'or r.id=='BRT_MINUS'then r.group='unused' end
 if r.id=='VOL_PLUS'or r.id=='BRT_PLUS'then r.group='unused' end
end
c('SLIDER_VOL','',.60,.275,.35,.065,'settings')
c('SLIDER_BRT','',.60,.415,.35,.065,'settings')
c('SLIDER_MAP','',.60,.555,.35,.065,'settings')
c('OVERLAY','CHART OVERLAY ON / OFF',.60,.82,.35,.045,'settings')
c('LINK16','LINK16 ON / OFF',.60,.88,.35,.045,'settings')
c('TESTMODE','*',.94,.945,.04,.04,'settings')
-- Settings toggles share one geometry, including touch bounds.
for _,r in ipairs(M.controls)do
 local row=({MAP=0,COMPASS=1,OVERLAY=2,LINK16=3})[r.id]
 if row then r.x0=.60;r.x1=.95;r.y0=.69+row*.065;r.y1=r.y0+.045 end
end
c('RECENTER','',.016,.872,.040,.053,'normal')
c('XFER','XFER WP',.79,.455+(1054/1430-.13)*.5/.74,.19,(1162-1054)/1430*.5/.74,'weapon')
M.keypad={x0=.015,y0=.58,x1=.512,y1=.989}
function M.groupVisible(group,s)
 if s.confirm then return group=='confirm' end
 if s.settings then return group=='settings' or group=='always' end
 if s.editor then
  if group=='wpdelete'then return s.canDelete==true end
  return group=='editor'or group=='keypad'or(group=='coordinate'and s.editor=='coordinate')
 end
 return (group=='weapon'and s.weaponPage)or group=='always'or(s.power~=false and(group=='normal'or(group=='tools'and s.tools)))
end
function M.fieldRect(r,s)
 if r.group~='coordinate' then return r end
 local dy=s and s.weapon and .43 or 0
 return {id=r.id,x0=r.x0,x1=r.x1,y0=.08+(r.y0-.08)*(s and s.weapon and 1.45 or 1)+dy,y1=.08+(r.y1-.08)*(s and s.weapon and 1.45 or 1)+dy}
end
function M.hit(x,y,s)
 for _,r in ipairs(M.controls)do
  local box=M.fieldRect(r,s)
  if M.groupVisible(r.group,s)and x>=box.x0 and x<=box.x1 and y>=box.y0 and y<=box.y1 then return r.id end
 end
end
function M.toLegacy(view,x,y)
 if x<view.x or x>view.x+view.w or y<view.y or y>view.y+view.h then return nil end
 return ((view.side or 1)-1)*.5+(x-view.x)/view.w*.5,.13+(y-view.y)/view.h*.74
end
function M.mapPosition(px,py)
 return M.map.x+M.map.w*.5+px*M.map.w,
        M.map.y+( .48-.13)/.74*M.map.h-py*M.map.h/.74
end
return M
