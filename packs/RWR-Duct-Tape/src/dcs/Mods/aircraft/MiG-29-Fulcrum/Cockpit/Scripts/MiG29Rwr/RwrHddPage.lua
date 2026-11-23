-- HDD-mounted threat scope. Radius encodes urgency, never target distance.
dofile(LockOn_Options.common_script_path..'elements_defs.lua')
SetScale(MILLYRADIANS)
-- Native HDD TAC canvas uses the stock 5/7 angular scale.
local canvasScale=math.rad(5)*1000*(5/7)/.035
local radius=.035
-- Full native HDD phosphor intensity; the CRT stage still owns dimming.
local green={150,255,150,255}
local material=MakeMaterial(nil,green)
local font=MakeFont(dofile(LockOn_Options.script_path..'MiG29Rwr/HddFont.lua'),green)
local threatFont=MakeFont(dofile(LockOn_Options.script_path..'MiG29Rwr/ThreatFont.lua'),green)
local serial=0
local function add(kind,fields,lit)
 serial=serial+1
 fields.name=fields.name or ('MIGRWR_HDD_'..serial)
 fields.collimated=false;fields.z_enabled=false;fields.additive_alpha=true
 fields.blend_mode=2 -- IBM_REGULAR_ADDITIVE_ALPHA: preserve thin CRT stroke coverage.
 if kind~='ceSimple' and not fields.h_clip_relation then fields.h_clip_relation=h_clip_relations.COMPARE;fields.level=3 end
 if fields.vertices then for _,v in ipairs(fields.vertices) do v[1]=v[1]*canvasScale;v[2]=v[2]*canvasScale end end
 if fields.init_pos then fields.init_pos[1]=fields.init_pos[1]*canvasScale;fields.init_pos[2]=fields.init_pos[2]*canvasScale end
 -- Bitmap font metrics remain in display metres, unlike milliradian mesh coordinates.
 if fields.stringdefs then for i=1,4 do fields.stringdefs[i]=fields.stringdefs[i]*canvasScale/1000 end end
 for _,c in ipairs(fields.controllers or {}) do
  -- Generic movement controllers use render-space units; unlike vertices,
  -- their coefficients are not converted by SetScale(MILLYRADIANS).
  if c[1]=='move_left_right_using_parameter' or c[1]=='move_up_down_using_parameter' then c[3]=c[3]*canvasScale/1000 end
 end
 if lit then
  fields.element_params=fields.element_params or {};fields.controllers=fields.controllers or {}
  local index=#fields.element_params
  fields.element_params[index+1]='MIGRWR_BRIGHT'
  fields.controllers[#fields.controllers+1]={'opacity_using_parameter',index}
  fields.change_opacity=true
 end
 local e=CreateElement(kind)
 for k,v in pairs(fields) do e[k]=v end
 Add(e);return fields.name
end
-- Use only the stock HD_BASE level-3 stencil. Do not mutate the shared HDD stencil.
-- Geometry and text anchors stay inset from its edges.
local screen=add('ceSimple',{element_params={'MIGRWR_ON'},controllers={{'parameter_in_range',0,.5,1.5}}})
local root=add('ceSimple',{parent_element=screen,element_params={'MIGRWR_OPERATING'},controllers={{'parameter_in_range',0,.5,1.5}}})
local function lines(parent,points)
 local verts,indices={},{}
 for i=1,#points,2 do
  local a,b=points[i],points[i+1];local dx,dy=b[1]-a[1],b[2]-a[2]
  local length=math.sqrt(dx*dx+dy*dy);local x,y=-dy/length*.00020,dx/length*.00020
  local n=#verts
  verts[n+1]={a[1]+x,a[2]+y};verts[n+2]={b[1]+x,b[2]+y}
  verts[n+3]={b[1]-x,b[2]-y};verts[n+4]={a[1]-x,a[2]-y}
  for _,j in ipairs({0,1,2,0,2,3}) do indices[#indices+1]=n+j end
 end
 add('ceMeshPoly',{parent_element=parent,material=material,vertices=verts,indices=indices,primitivetype='triangles'},true)
end
for _,r in ipairs({.33,.66,1}) do
 local points={}
 for i=0,95 do
  local a,b=i*math.pi/48,(i+1)*math.pi/48
  points[#points+1]={math.sin(a)*r*radius,math.cos(a)*r*radius}
  points[#points+1]={math.sin(b)*r*radius,math.cos(b)*r*radius}
 end
 lines(root,points)
end
lines(screen,{{-.002,0},{.002,0},{0,-.002},{0,.002}})
lines(root,{
 {0,.035},{0,.038},{-.035,0},{-.038,0},{.035,0},{.038,0},{0,-.035},{0,-.038}})
local function label(parent,param,numeric,y,x,alignment,threat)
 add('ceStringPoly',{parent_element=parent,init_pos={x or 0,y or 0,0},material=threat and threatFont or font,use_mipfilter=true,
  alignment=alignment or 'CenterCenter',stringdefs=threat and {.0058*1.2,.0052*1.2,0,0} or {.0058,.0052,-.0023,0},
  element_params={param},formats={numeric and '%.0f' or '%s'},controllers={{'text_using_parameter',0,0}}},true)
end
local search=add('ceSimple',{parent_element=root,element_params={'MIGRWR_SEARCH_VISIBLE'},controllers={{'parameter_in_range',0,.5,1.5}}})
label(search,'MIGRWR_SEARCH_TEXT',false,-.033,.039,'RightCenter')
for i=1,16 do
 local track=add('ceSimple',{parent_element=root,
  element_params={'MIGRWR_ACTIVE'..i,'MIGRWR_X'..i,'MIGRWR_Y'..i,'MIGRWR_FLASH'..i},
  controllers={{'parameter_in_range',0,.5,1.5},{'move_left_right_using_parameter',1,radius},
   {'move_up_down_using_parameter',2,radius},{'parameter_in_range',3,.5,1.5}}})
 local word=add('ceSimple',{parent_element=track,element_params={'MIGRWR_NUMERIC'..i},controllers={{'parameter_in_range',0,-.1,.1}}})
 local number=add('ceSimple',{parent_element=track,element_params={'MIGRWR_NUMERIC'..i},controllers={{'parameter_in_range',0,.9,1.1}}})
 label(word,'MIGRWR_LABEL'..i,false,nil,nil,nil,true);label(number,'MIGRWR_NUMBER'..i,true,nil,nil,nil,true)
 local lock=add('ceSimple',{parent_element=track,element_params={'MIGRWR_LEVEL'..i},controllers={{'parameter_in_range',0,1.9,3.1}}})
 -- Two full glyph cells plus padding, still inside the stock HDD safe area.
 lines(lock,{{-.0075,-.0045},{.0075,-.0045},{.0075,-.0045},{.0075,.0045},
  {.0075,.0045},{-.0075,.0045},{-.0075,.0045},{-.0075,-.0045}})
end
