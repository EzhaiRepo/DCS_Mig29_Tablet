-- Same compact black/cyan visual language as the navigation app's Settings.
local M={}
M.close={x0=.78,y0=.11,x1=.94,y1=.18}
M.volume={x0=.16,y0=.32,x1=.84,y1=.44,y=.38,param='VOLUME',key='volume'}
M.brightness={x0=.16,y0=.56,x1=.84,y1=.68,y=.62,param='BRIGHT',key='brightness'}
M.zero={x0=.16,y0=.77,x1=.84,y1=.84}
M.yes={x0=.32,y0=.57,x1=.48,y1=.66};M.no={x0=.52,y0=.57,x1=.68,y1=.66}
M.wake={x0=.31,y0=.91,x1=.69,y1=1}
function M.draw(api,parent)
 local page=api.gate(parent,'SHELL_MODE',2.9,3.1)
 local ink,muted,cyan={238,239,240,255},{171,177,181,255},{42,185,222,255}
 api.rect(page,0,0,1,1,{5,5,5,255})
 api.rect(page,.04,.075,.96,.88,{8,8,8,255})
 api.text(page,.08,.145,'SETTINGS',ink,.033,'LeftCenter',nil,'b')
 local c=M.close
 api.rect(page,c.x0,c.y0,c.x1,c.y1,{18,20,21,255})
 api.text(page,.86,.145,'CLOSE',ink,.028,'CenterCenter',nil,'b')
 for _,s in ipairs({M.volume,M.brightness})do
  api.text(page,s.x0,s.y-.105,s.key=='volume'and 'VOLUME'or 'SCREEN BRIGHTNESS',ink,.032,'LeftCenter',nil,'b')
  api.text(page,.5,s.y-.046,nil,ink,.025,'CenterCenter',s.param..'TEXT','b')
  api.rect(page,s.x0,s.y-.0018,s.x1,s.y+.0018,muted)
  local origin=api.node(page,s.x0,s.y)
  local fill=api.element('ceSimpleLineObject',origin,0,0)
  fill.material=api.mat(cyan);fill.width=.00035;fill.vertices={{0,0},{0,0}}
  fill.element_params={'MIGTAB_'..s.param}
  fill.controllers={{'line_object_set_point_using_parameters',1,0,0,(s.x1-s.x0)*api.W,0}}
  api.add(fill)
  local thumb=api.node(page,s.x0,s.y,{'MIGTAB_'..s.param},{{'move_left_right_using_parameter',0,(s.x1-s.x0)*api.W}})
  local v,idx={{0,0}},{}
  for i=0,32 do local a=i*math.pi/16;v[#v+1]={math.cos(a)*.014*api.H,math.sin(a)*.014*api.H}end
  for i=1,32 do idx[#idx+1]=0;idx[#idx+1]=i;idx[#idx+1]=i+1 end
  local disc=api.element('ceMeshPoly',thumb,0,0);disc.material=api.mat({42,185,222,160});disc.vertices=v;disc.indices=idx;api.add(disc)
 end
 local z=M.zero;api.rect(page,z.x0,z.y0,z.x1,z.y1,{18,20,21,255})
 api.text(page,.5,.805,'ZERODICE',ink,.028,'CenterCenter',nil,'b')
 local confirm=api.gate(page,'SHELL_CONFIRM_BLACKOUT',.9,1.1)
 api.rect(confirm,0,0,1,1,{5,5,5,255})
 api.text(confirm,.5,.38,'Black out the screen?',ink,.04,'CenterCenter',nil,'b')
 api.text(confirm,.5,.46,'Tap the bottom edge to wake.',muted,.026,'CenterCenter',nil,'r')
 for _,item in ipairs({{M.yes,'YES'},{M.no,'NO'}})do local b=item[1];api.rect(confirm,b.x0,b.y0,b.x1,b.y1,{18,20,21,255});api.text(confirm,(b.x0+b.x1)/2,.615,item[2],ink,.03,'CenterCenter',nil,'b')end
 local black=api.gate(parent,'SHELL_MODE',3.9,4.1);api.rect(black,0,0,1,1,{0,0,0,255})
 api.round(page,.42,.974,.58,.986,.006,{255,255,255,230})
end
return M
