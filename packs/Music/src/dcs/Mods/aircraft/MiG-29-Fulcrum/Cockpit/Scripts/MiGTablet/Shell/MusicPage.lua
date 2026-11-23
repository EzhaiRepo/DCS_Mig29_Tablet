-- MiGTablet Music: screen drawing. Called once by ShellPage.lua with its helper API and a layer
-- gated on SHELL_MODE = 7. Everything is created here once; at run time only MIGTAB_MUSIC_*
-- parameters change (text, visibility gates, slider positions), so the screen costs almost nothing.
return function(api,layer)
 local L=dofile(api.base..'Shell/MusicLayout.lua')
 local W,H,A=api.W,api.H,api.A
 local text,round,rect,tex,gate,lines,poly,discs=api.text,api.round,api.rect,api.tex,api.gate,api.lines,api.poly,api.discs
 local node,element,add=api.node,api.element,api.add
 local WHITE={255,255,255,255}
 local MUTED={232,226,244,170}
 local FAINT={232,226,244,115}
 local CORAL={255,122,92,255}
 local PINK={226,46,110,255}
 local MID={240,84,100,255}
 local ACCENT_TEXT={255,160,130,255}
 local GLASS={255,255,255,20}
 local GLASS_HI={255,255,255,34}

 -- Track names may be Japanese/Chinese: DCS's DroidSansFallback has the CJK glyphs Roboto lacks.
 local cjkFonts={}
 local function cjk(parent,x,y,c,size,alignment,param,value)
  local k=table.concat(c,',')..(size>=.04 and 'B' or '')
  if not cjkFonts[k] then cjkFonts[k]=MakeFont({class='ceUITTF',ttf='DroidSansFallback.ttf',size=size>=.04 and 102 or 51},c) end
  local e=element('ceStringPoly',parent,x,y)
  local h=size*H
  e.material=cjkFonts[k];e.alignment=alignment or 'LeftCenter';e.stringdefs={h,h,0,0}
  e.thickness=1.0;e.fuzziness=1.0
  if param then e.element_params={'MIGTAB_'..param};e.formats={'%s'};e.controllers={{'text_using_parameter',0,0}}
  else e.value=value end
  add(e);return e
 end
 local function on(parent,param,value) return gate(parent,param,value-.1,value+.1) end
 local function button(x0,y0,x1,y1,label,fill)
  round(layer,x0,y0,x1,y1,.018,fill or GLASS_HI)
  text(layer,(x0+x1)/2,(y0+y1)/2,label,WHITE,.02,'CenterCenter',nil,'m')
 end
 -- Slider: track, fill line and knob, driven by one 0..1 parameter (same pattern as the tablet settings).
 local function slider(x0,x1,y,param,knob)
  round(layer,x0,y-.0045,x1,y+.0045,.0045,{255,255,255,46})
  local track=node(layer,x0,y)
  local fill=element('ceSimpleLineObject',track,0,0)
  fill.material=api.mat(MID);fill.width=.0011;fill.vertices={{0,0},{0,0}}
  fill.element_params={'MIGTAB_'..param}
  fill.controllers={{'line_object_set_point_using_parameters',1,0,0,(x1-x0)*W,0}}
  add(fill)
  local thumb=node(layer,x0,y,{'MIGTAB_'..param},{{'move_left_right_using_parameter',0,(x1-x0)*W}})
  discs(thumb,{{0,0,knob}},WHITE,20)
 end
 local function tri(parent,pts,c)
  local v={}
  for i,p in ipairs(pts) do v[i]={p[1]*W,-p[2]*H} end
  return poly(parent,v,{0,1,2},c)
 end
 local function bar(parent,x0,y0,x1,y1,c) return rect(parent,x0,y0,x1,y1,c) end

 -- Background: blurred dusk art (static texture, drawn once).
 tex(layer,0,0,1,1,'MusicWall.dds')

 -- Top bar: no aircraft name, no signal/battery marks.
 text(layer,.028,.05,'Music',WHITE,.028,'LeftCenter',nil,'m')
 round(layer,.135,.03,.245,.068,.019,GLASS_HI)
 text(layer,.19,.049,'MP3 / WAV / M4A',MUTED,.0132,'CenterCenter',nil,'m')
 text(layer,.685,.05,nil,MUTED,.0185,'CenterCenter','SHELL_CLOCK','r')
 button(L.stop.x0,L.stop.y0,L.stop.x1,L.stop.y1,'Stop')
 round(layer,L.home.x0,L.home.y0,L.home.x1,L.home.y1,.018,MID)
 text(layer,.897,.0515,'Home',WHITE,.02,'CenterCenter',nil,'m')
 local ax,ay,s=.936,.0515,.011
 lines(layer,{{ax-s*A,ay},{ax+s*A,ay},{ax+s*A*.3,ay-s*.7},{ax+s*A,ay},{ax+s*A*.3,ay+s*.7},{ax+s*A,ay}},WHITE,1.6)
 rect(layer,.024,.109,.976,.111,{255,255,255,30})

 -- Library panel.
 round(layer,.024,.138,.326,.885,.026,GLASS)
 text(layer,.045,.177,'Your music',WHITE,.0225,'LeftCenter',nil,'m')
 text(layer,.045,.218,nil,FAINT,.0145,'LeftCenter','MUSIC_COUNT','r')
 button(L.rescan.x0,L.rescan.y0,L.rescan.x1,L.rescan.y1,'Rescan')
 for i=1,L.rows do
  local y=L.rowY(i)
  local row=on(layer,'MUSIC_R'..i..'_ON',1)
  for _,current in ipairs({false,true}) do
   local p=on(row,'MUSIC_R'..i..'_CUR',current and 1 or 0)
   if current then
    round(p,.036,y-.036,.308,y+.044,.016,{255,122,92,46})
    round(p,.036,y-.026,.0405,y+.034,.002,MID)
   end
   text(p,.048,y+.004,nil,current and ACCENT_TEXT or FAINT,.016,'LeftCenter','MUSIC_R'..i..'_NUM','r')
   cjk(p,.08,y-.008,current and ACCENT_TEXT or {255,255,255,230},.018,'LeftCenter','MUSIC_R'..i..'_NAME')
   text(p,.3,y+.004,nil,FAINT,.0145,'RightCenter','MUSIC_R'..i..'_DUR','r')
  end
  text(row,.08,y+.024,nil,FAINT,.0112,'LeftCenter','MUSIC_R'..i..'_FMT','r')
 end
 local sc=L.scroll
 local thumbArea=on(layer,'MUSIC_THUMB_ON',1)
 round(thumbArea,sc.x-.002,sc.y0,sc.x+.002,sc.y1,.002,{255,255,255,25})
 local thumb=node(thumbArea,0,0,{'MIGTAB_MUSIC_SCROLL'},{{'move_up_down_using_parameter',0,-(sc.y1-sc.y0-sc.thumb)*H}})
 round(thumb,sc.x-.002,sc.y0,sc.x+.002,sc.y0+sc.thumb,.002,{255,255,255,90})
 text(layer,.045,.816,nil,FAINT,.014,'LeftCenter','MUSIC_RANGE','r')
 text(layer,.045,.854,'Music/',FAINT,.014,'LeftCenter',nil,'r')

 -- Now playing.
 tex(layer,.356,.142,.356+.105*A,.247,'MusicIcon.dds')
 text(layer,.447,.171,'NOW PLAYING',ACCENT_TEXT,.014,'LeftCenter',nil,'b')
 text(layer,.447,.207,nil,MUTED,.0145,'LeftCenter','MUSIC_INDEX','r')
 cjk(layer,.359,.322,WHITE,.0475,'LeftCenter','MUSIC_TITLE')
 cjk(layer,.361,.386,MUTED,.018,'LeftCenter','MUSIC_FILE')
 text(layer,.361,.457,nil,{255,255,255,220},.016,'LeftCenter','MUSIC_T_POS','r')
 text(layer,.958,.457,nil,MUTED,.016,'RightCenter','MUSIC_T_LEN','r')
 slider(L.seek.x0,L.seek.x1,L.seek.y,'MUSIC_PROGRESS',.012)
 text(layer,.661,.551,'Drag to seek',FAINT,.0125,'CenterCenter',nil,'r')

 -- Transport controls.
 local cy=L.controlY
 local function shuffle(parent,x,c)
  local h,w=.045,.045*1.2*A
  local x0,x1,t,b=x-w/2,x+w/2,cy-h*.35,cy+h*.35
  lines(parent,{{x0,b},{x-w*.1,b},{x-w*.1,b},{x+w*.15,t},{x+w*.15,t},{x1-h*.15*A,t},
   {x0,t},{x-w*.1,t},{x-w*.1,t},{x+w*.15,b},{x+w*.15,b},{x1-h*.15*A,b}},c,2.0)
  for _,yy in ipairs({t,b}) do tri(parent,{{x1,yy},{x1-h*.3*A,yy-h*.22},{x1-h*.3*A,yy+h*.22}},c) end
 end
 local function rep(parent,x,c)
  local h,w=.045,.045*1.2*A
  local x0,x1,t,b=x-w/2,x+w/2,cy-h*.32,cy+h*.32
  lines(parent,{{x0,b-h*.05},{x0,t},{x0,t},{x1-h*.18*A,t},{x1,t+h*.05},{x1,b},{x1,b},{x0+h*.18*A,b}},c,2.0)
  tri(parent,{{x1,t},{x1-h*.26*A,t-h*.2},{x1-h*.26*A,t+h*.2}},c)
  tri(parent,{{x0,b},{x0+h*.26*A,b-h*.2},{x0+h*.26*A,b+h*.2}},c)
 end
 local function skip(x,dir)
  local h=.05;local w=h*.72*A;local b=h*.14*A
  local tip,back=x+dir*w/2,x-dir*w/2
  tri(layer,{{back,cy-h/2},{tip,cy},{back,cy+h/2}},WHITE)
  local bx0,bx1=math.min(tip,tip+dir*b),math.max(tip,tip+dir*b)
  bar(layer,bx0,cy-h/2,bx1,cy+h/2,WHITE)
 end
 local B={} for _,b in ipairs(L.buttons) do B[b.id]=b end
 for v,c in pairs({[0]={255,255,255,150},[1]=CORAL}) do shuffle(on(layer,'MUSIC_SHUFFLE',v),B.shuffle.x,c) end
 skip(B.prev.x,-1);skip(B.next.x,1)
 for v,c in pairs({[0]={255,255,255,150},[1]=CORAL}) do rep(on(layer,'MUSIC_REPEAT',v),B['repeat'].x,c) end
 local px,r=B.play.x,B.play.r*.94
 discs(layer,{{px,cy+.012,r*1.18}},{226,46,110,60},32)
 discs(layer,{{px,cy,r}},MID,40)
 local playing=on(layer,'MUSIC_PLAYING',1)
 local bw,bh=r*.2*A,r*.8
 round(playing,px-r*.2*A-bw/2,cy-bh/2,px-r*.2*A+bw/2,cy+bh/2,.003,WHITE)
 round(playing,px+r*.2*A-bw/2,cy-bh/2,px+r*.2*A+bw/2,cy+bh/2,.003,WHITE)
 local paused=on(layer,'MUSIC_PLAYING',0)
 tri(paused,{{px-r*.28*A,cy-r*.45},{px+r*.48*A,cy},{px-r*.28*A,cy+r*.45}},WHITE)

 -- Volume.
 rect(layer,.361,.732,.958,.734,{255,255,255,30})
 text(layer,.361,.783,'Volume',{255,255,255,225},.0185,'LeftCenter',nil,'r')
 text(layer,.958,.783,nil,ACCENT_TEXT,.0185,'RightCenter','MUSIC_VOL_TEXT','m')
 local sx,sy,sh=.378,L.volume.y,.04
 poly(layer,{{(sx-sh*.45*A)*W,-(sy-sh*.18)*H},{(sx-sh*.2*A)*W,-(sy-sh*.18)*H},{(sx+sh*.1*A)*W,-(sy-sh*.45)*H},
  {(sx+sh*.1*A)*W,-(sy+sh*.45)*H},{(sx-sh*.2*A)*W,-(sy+sh*.18)*H},{(sx-sh*.45*A)*W,-(sy+sh*.18)*H}},
  {0,1,4,0,4,5,1,2,3,1,3,4},{255,255,255,170})
 local wave=on(layer,'MUSIC_MUTED',0)
 local arc={}
 for i=0,8 do local a=math.rad(-45+i*11.25);arc[#arc+1]={sx+sh*.1*A+math.cos(a)*sh*.32*A,sy+math.sin(a)*sh*.32} end
 local seg={} for i=1,#arc-1 do seg[#seg+1]=arc[i];seg[#seg+1]=arc[i+1] end
 lines(wave,seg,{255,255,255,170},1.6)
 local muted=on(layer,'MUSIC_MUTED',1)
 lines(muted,{{sx+sh*.2*A,sy-sh*.2},{sx+sh*.45*A,sy+sh*.2},{sx+sh*.45*A,sy-sh*.2},{sx+sh*.2*A,sy+sh*.2}},CORAL,1.6)
 slider(L.volume.x0,L.volume.x1,L.volume.y,'MUSIC_VOLUME',.011)

 -- Footer.
 text(layer,.028,.935,nil,FAINT,.0145,'LeftCenter','MUSIC_STATUS','r')
 discs(on(layer,'MUSIC_LIVE',1),{{.832,.934,.005}},CORAL,12)
 text(on(layer,'MUSIC_LIVE',1),.845,.934,'Playing locally',MUTED,.0145,'LeftCenter',nil,'r')
 round(layer,.42,.974,.58,.986,.006,{255,255,255,230})
end
