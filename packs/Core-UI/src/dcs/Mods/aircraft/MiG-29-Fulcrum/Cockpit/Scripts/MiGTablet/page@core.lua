local Link16Symbols=dofile(LockOn_Options.script_path..'MiGTablet/Link16Symbols.lua')
dofile(LockOn_Options.common_script_path..'elements_defs.lua')
SetScale(METERS)
local L=dofile(LockOn_Options.script_path..'MiGTablet/Layout.lua')
local W,H=.2337126,.1662629
local serial=0
local FONT_SCALE=1
local MAP_FONT=false
local PANEL_FONT=false
local PANEL_BOLD=false
local SW,SH=W,H
local UI=dofile(LockOn_Options.script_path..'MiGTablet/UI055.lua')
local mapTerrain=dofile(LockOn_Options.script_path..'MiGTablet/MapTerrain.lua').load(LockOn_Options.script_path..'MiGTablet/')
local chartData=dofile(LockOn_Options.script_path..'MiGTablet/ChartOverlay.lua').load(LockOn_Options.script_path..'MiGTablet/',mapTerrain.name)
-- Shared stroke standard; no per-widget thickness overrides.
local STROKE_PIXELS=.85
local NAV_STROKE_PIXELS=1.45
local STROKE_METERS=.00012
local NAV_STROKE_METERS=.00020
local mats={}
-- One phosphor colour for all normal labels, numerals, lines and symbols.
-- Yellow/red are reserved for caution/threat states.
local colors={bg={3,6,11,255},card={3,6,11,255},panel={3,6,11,255},selected={3,6,11,255},
 line={21,132,12,255},white={21,132,12,255},muted={21,132,12,255},blue={21,132,12,255},cyan={21,132,12,255},
 green={21,132,12,255},amber={153,117,29,255},red={153,40,34,255},sky={3,6,11,255},earth={2,14,1,255},scrim={0,0,0,130},
 uiWhite={238,239,240,255},uiMuted={171,177,181,255},uiCyan={42,185,222,255},uiPanel={5.4,5.4,5.4,255},sliderHalo={42,185,222,95},toolsGlass={5,5,5,175},uiTab={10,11,12,255},uiSelected={89,92,94,255},uiHeader={235,236,240,255},uiGrid={42,53,61,255},keybed={211,215,219,255},key={249,249,248,255},ink={0,0,0,255},gray={88,94,101,255}}
colors.adiSky={12,59,106,255};colors.adiEarth={59,32,12,255};colors.adiWhite={153,153,153,255};colors.adiYellow={153,135,0,255}
colors.wpSelected={24,80,235,255}
colors.navDirectYellow={255,220,25,255};colors.navWeaponRed={255,48,38,255}
colors.recenterRed={230,30,28,255};colors.recenterLight={255,91,70,255}
colors.recenterSide={125,10,14,255};colors.recenterShadow={0,0,0,190}
colors.ownshipBlue={35,105,255,255};colors.ownshipOutline={205,225,255,255}
colors.chartLine={183,184,150,255}
colors.uiThreat={255,55,55,255};colors.coast={110,190,215,255}
colors.uiL16Yellow={230,200,40,255}
for k,c in pairs(colors)do mats[k]=MakeMaterial(nil,c)end
local smallFonts={}
colors.black={0,0,0,255}
for _,k in ipairs({'white','muted','blue','green','amber','red','cyan','black','ink','gray','uiWhite','uiMuted','uiCyan'}) do
    smallFonts[k]=MakeFont({class='ceUITTF',ttf='AnonymousPro-Regular.ttf',size=32},colors[k])
end
for _,k in ipairs({'uiWhite','uiMuted','uiCyan','ink','gray'})do smallFonts[k]=MakeFont({class='ceUITTF',ttf='Roboto-Bold.ttf',size=32},colors[k])end
smallFonts.uiL16Yellow=MakeFont({class='ceUITTF',ttf='AnonymousPro-Regular.ttf',size=32},colors.uiL16Yellow)
smallFonts.adiWhite=MakeFont({class='ceUITTF',ttf='AnonymousPro-Regular.ttf',size=32},colors.adiWhite)
smallFonts.uiThreat=MakeFont({class='ceUITTF',ttf='Roboto-Bold.ttf',size=32},colors.uiThreat)
smallFonts.uiData=MakeFont({class='ceUITTF',ttf='AnonymousPro-Bold.ttf',size=32},colors.green)
smallFonts.uiAdi=smallFonts.adiWhite
smallFonts.adiReadout=MakeFont({class='ceUITTF',ttf='Roboto-Regular.ttf',size=32},colors.uiWhite)
mats.adiBlack=MakeMaterial(nil,{0,0,0,255})
mats.adiMiddle=MakeMaterial(nil,{2.5,2.5,2.5,255})
smallFonts.compass=MakeFont({class='ceUITTF',ttf='AnonymousPro-Regular.ttf',size=32},{230,235,226,255})
mats.compass=MakeMaterial(nil,{230,235,226,255})
local panelFonts={}
local panelFontDefinition=dofile(LockOn_Options.script_path..'MiGTablet/AmarilloFont.lua')
for k,c in pairs(colors)do panelFonts[k]=MakeFont(panelFontDefinition,c)end
panelFonts.uiData=panelFonts.green
local boldFonts={}
local boldDefinition=dofile(LockOn_Options.script_path..'MiGTablet/AmarilloBold.lua')
for k,c in pairs(colors)do boldFonts[k]=MakeFont(boldDefinition,c)end
local function element(kind,parent,x,y)
    serial=serial+1
    -- DCS elements are write-only property proxies: getters may return strings,
    -- even immediately after assigning a Lua table. Build in ordinary Lua first.
    local e={_kind=kind,name='MIGTAB_UI_'..serial}
    e.init_pos={(x-.5)*W,(.5-y)*H,0}
    if parent then e.parent_element=parent.name;e.init_pos={x*W,-y*H,0} end
    e.collimated=false;e.use_mipfilter=true;e.additive_alpha=false
    -- Flat display layers use painter order, not competing cockpit depth values.
    e.z_enabled=false
    e.blend_mode=1 -- IBM_REGULAR; screen pixels must replace, not add to, cockpit colour.
    return e
end
local clipLevel
local foregroundLevel
local function add(e,lit)
    if clipLevel and e._kind~='ceSimple' and not e.h_clip_relation then
        e.h_clip_relation=h_clip_relations.COMPARE;e.level=clipLevel
    end
    if foregroundLevel and not e.h_clip_relation then e.h_clip_relation=h_clip_relations.NULL;e.level=foregroundLevel end
    local native=CreateElement(e._kind)
    for key,value in pairs(e) do if key~='_kind' then native[key]=value end end
    Add(native);return e
end
local function node(parent,x,y,params,controllers)
    local e=element('ceSimple',parent,x,y);e.element_params=params;e.controllers=controllers
    return add(e)
end
local root=node(nil,.5,.5,{'MIGTAB_HIDE'},{{'parameter_in_range',0,-.1,.1}})
local function rect(parent,x0,y0,x1,y1,color)
    local e=element('ceMeshPoly',parent,0,0);e.material=mats[color or 'card']
    local left,right,top,bottom=x0*W,x1*W,-y0*H,-y1*H
    e.vertices={{left,top},{right,top},{right,bottom},{left,bottom}}
    e.indices={0,1,2,0,2,3}
    e.primitivetype='triangles'
    add(e,color~='bg' and color~='card' and color~='panel' and color~='selected')
    if color=='card' or color=='panel' or color=='selected' then
        local border=element('ceSMultiLine',parent,0,0)
        border.material=mats[color=='selected' and 'green' or 'line']
        border.vertices=e.vertices;border.indices={0,1,1,2,2,3,3,0}
        border.thickness=STROKE_PIXELS;border.fuzziness=.5;border.draw_as_wire=false
        add(border,true)
    end
    return e
end
local function text(parent,x,y,value,color,size,param,alignment,numeric)
    local e=element('ceStringPoly',parent,x,y)
    e.use_mipfilter=true
    e.material=(PANEL_FONT and (PANEL_BOLD and boldFonts or panelFonts) or smallFonts)[color or 'white'];e.alignment=alignment or 'CenterCenter'
    -- C-130J HDD native condense and negative spacing, from HDD/common_defs.lua.
    local requested=size or .003
    local small=requested<=.0025
    local h=small and .00595 or (requested<=.0032 and .0062333333 or (requested<=.0038 and .006875 or .0077916667))
    h=h*FONT_SCALE
    h=h*.98;e.stringdefs={h,h,0,0}
    if MAP_FONT or color=='ink'or color=='gray'or(color and color:sub(1,2)=='ui')then h=requested*FONT_SCALE*1.6;e.stringdefs={h,h,0,0}end
    if false then
        -- HDD negative spacing leaves a half-spacing tail at the last glyph.
        -- Compensate its optical centre (including the atlas's glyph bearing).
        e.init_pos[1]=e.init_pos[1]-h*.21875
        e.init_pos[2]=e.init_pos[2]-h*.015625
    end
    if color=='uiAdi'then
        e.stringdefs={h,h,0,0}
        if param=='AIRSPEED'or param=='ALTITUDE'then
            -- Fit the available blackbox, reserving four speed / six altitude digits.
            local fitted=math.min(H*.12,W*.088/(param=='AIRSPEED'and 3 or 5));e.stringdefs={fitted,fitted,0,0}
        end
    end
    if PANEL_FONT then
        -- Bitmap glyphs advance by the cell width; remove the blank side bearings.
        -- Square cells preserve aspect. Explicit tracking makes advance 0.65*h.
        local ph=e.stringdefs[1]*1.10
        if param and param:match('^AIRPORT_LINE')then ph=math.min(ph,(.975-.575)*SW/(33*.65+.35))end
        e.stringdefs={ph,ph,-ph*.35,0}
    end
    if param=='XFER_LABEL'then local ph=.006875*(.5/.74)*.98*1.10;e.stringdefs={ph,ph,-ph*.35,0}end
    e.thickness=1.0;e.fuzziness=1.0
    if param then
        e.element_params={'MIGTAB_'..param};e.formats={numeric and (type(numeric)=='string' and numeric or '%.0f') or '%s'}
        e.controllers={{'text_using_parameter',0,0}}
    else e.value=value end
    if MAP_FONT then
        for _,offset in ipairs({{-.00013,0},{.00013,0},{0,-.00013},{0,.00013}})do
            local shadow={};for k,v in pairs(e)do shadow[k]=v end
            serial=serial+1;shadow.name='MIGTAB_TEXT_SHADOW_'..serial
            shadow.material=smallFonts.ink
            shadow.init_pos={e.init_pos[1]+offset[1],e.init_pos[2]+offset[2],e.init_pos[3]}
            add(shadow,true)
        end
    end
    return add(e,true)
end
local function line(parent,vertices,color,width)
    local e=element('ceSMultiLine',parent,0,0);e.material=mats[color or 'line']
    e.vertices={};e.indices={}
    e.thickness=MAP_FONT and (width=='navigation' and 1.5 or .8) or (width=='navigation' and NAV_STROKE_PIXELS or STROKE_PIXELS)
    e.fuzziness=.5;e.draw_as_wire=false
    for i=1,#vertices,2 do
        local a,b=vertices[i],vertices[i+1]
        local ax,ay,bx,by=a[1]*W,-a[2]*H,b[1]*W,-b[2]*H
        local dx,dy=bx-ax,by-ay
        local length=math.sqrt(dx*dx+dy*dy)
        if length>0 then
            local first=#e.vertices
            e.vertices[#e.vertices+1]={ax,ay};e.vertices[#e.vertices+1]={bx,by}
            e.indices[#e.indices+1]=first;e.indices[#e.indices+1]=first+1
        end
    end
    return add(e,true)
end
local function circle(parent,x,y,rx,ry,color,width)
    local pts={}
    for i=0,127 do
        local a,b=i*math.pi/64,(i+1)*math.pi/64
        pts[#pts+1]={x+math.sin(a)*rx,y+math.cos(a)*ry}
        pts[#pts+1]={x+math.sin(b)*rx,y+math.cos(b)*ry}
    end
    return line(parent,pts,color,width or .00036)
end
local function diskMask(parent,radius,level)
    local e=element('ceMeshPoly',parent,0,0)
    e.material=mats.white;e.blend_mode=0;e.h_clip_relation=h_clip_relations.REWRITE_LEVEL;e.level=level
    e.vertices={{0,0}};e.indices={}
    for i=0,127 do
        local a=i*math.pi/64;e.vertices[#e.vertices+1]={math.sin(a)*radius*W,math.cos(a)*radius*W}
    end
    for i=1,128 do
        e.indices[#e.indices+1]=0;e.indices[#e.indices+1]=i;e.indices[#e.indices+1]=i%128+1
    end
    return add(e)
end
local function mapMask(parent,level)
    local m=L.map
    local e=element('ceMeshPoly',parent,0,0)
    e.material=mats.white;e.blend_mode=0;e.h_clip_relation=h_clip_relations.REWRITE_LEVEL;e.level=level
    e.vertices={{m.x0*W,-m.y0*H},{m.x1*W,-m.y0*H},{m.x1*W,-m.y1*H},{m.x0*W,-m.y1*H}}
    e.indices={0,1,2,0,2,3};return add(e)
end
local function button(parent,x0,y0,x1,y1,label)
    rect(parent,x0,y0,x1,y1,'card')
    local x,y=(x0+x1)/2,(y0+y1)/2
    if label=='<' or label=='>' then
        local sign=label=='>' and 1 or -1
        line(parent,{{x-sign*.006,y-.010},{x+sign*.006,y},{x+sign*.006,y},{x-sign*.006,y+.010}},'green',.00055)
    else text(parent,x,y,label,'blue',.0028) end
end

local canvas=node(root,-.5,-.5)
FONT_SCALE=.55
rect(canvas,0,0,1,1,'bg')
rect(canvas,.56,0,1,1,'uiPanel')
local powered=node(canvas,0,0,{'MIGTAB_ON'},{{'parameter_in_range',0,.9,1.1}})
local function gateFor(parent,params,controllers)return node(parent,0,0,params,controllers)end
local normal=gateFor(powered,{'MIGTAB_SETUP'},{{'parameter_in_range',0,-.1,.1}})
local function drawPage(label,gate,side)
        if label=='WPN' then
            local function card(x0,y0,x1,y1,fill)
                rect(gate,x0/2048,y0/1430,x1/2048,y1/1430,'line')
                rect(gate,(x0+2)/2048,(y0+2)/1430,(x1-2)/2048,(y1-2)/1430,fill or 'card')
            end
            for j,field in ipairs({'STOREL','STORER'}) do
                local x=28+(j-1)*490
                card(x,174,x+474,319,'panel')
                local parameter='MIGTAB_'..(j==1 and 'LEFT_SELECTED' or 'RIGHT_SELECTED')
                for state=0,1 do
                    local row=node(gate,0,0,{parameter},{{'parameter_in_range',0,state-.1,state+.1}})
                    if state==1 then rect(row,x/2048,174/1430,(x+474)/2048,319/1430,'green') end
                    local colour=state==1 and 'black' or 'green'
                    text(row,(x+22)/2048,204/1430,j==1 and 'STA 3 / L' or 'STA 5 / R',colour,.0023,nil,'LeftCenter')
                    text(row,(x+22)/2048,264/1430,'',colour,.0037,field,'LeftCenter')
                    text(row,(x+340)/2048,285/1430,'',colour,.0019,j==1 and 'COUNTL' or 'COUNTR')
                end
            end
            local bombs=node(gate,0,0,{'MIGTAB_HARM','MIGTAB_CRUISE_PAGE'},{{'parameter_in_range',0,-.1,.1},{'parameter_in_range',1,-.1,.1}})
            local inRange=node(bombs,0,0,{'MIGTAB_IN_RANGE'},{{'parameter_in_range',0,.9,1.1}})
            rect(inRange,704/2048,348/1430,984/2048,390/1430,'selected')
            text(inRange,844/2048,369/1430,'IN RNG','green',.0023)
            line(bombs,{{30/2048,493/1430},{993/2048,493/1430}},'line',.00022)
            text(bombs,.25,447/1430,'','cyan',.0033,'TARGET')
            for row,field in ipairs({'LATDISPLAY','LONDISPLAY'}) do
                local y=row==1 and 540 or 700
                text(bombs,36/2048,y/1430,row==1 and 'LAT' or 'LON','muted',.0023,nil,'LeftCenter')
                text(bombs,57/2048,(y+65)/1430,'','white',.004,field,'LeftCenter')
                line(bombs,{{30/2048,(y+118)/1430},{994/2048,(y+118)/1430}},'line',.00022)
            end
            text(bombs,36/2048,905/1430,'TGT ELEV','muted',.0023,nil,'LeftCenter')
            text(bombs,36/2048,959/1430,'','white',.0037,'ELEVDISPLAY','LeftCenter')
            rect(bombs,30/2048,1054/1430,.245,1162/1430,'selected')
            text(bombs,.13,1108/1430,'TGT DATA','blue',.0034)
            local slam=node(gate,0,0,{'MIGTAB_CRUISE_PAGE'},{{'parameter_in_range',0,.9,1.1}})
            text(slam,.25,.265,'','cyan',.0035,'CRUISE_NAME')
            text(slam,.035,.315,'TARGET','muted',.0025,nil,'LeftCenter')
            text(slam,.465,.315,'','green',.0027,'TARGET','RightCenter')
            text(slam,.035,.365,'LAT','muted',.0023,nil,'LeftCenter')
            text(slam,.465,.365,'','white',.0028,'LATDISPLAY','RightCenter')
            text(slam,.035,.410,'LON','muted',.0023,nil,'LeftCenter')
            text(slam,.465,.410,'','white',.0028,'LONDISPLAY','RightCenter')
            text(slam,.035,.455,'ELEV','muted',.0023,nil,'LeftCenter')
            text(slam,.465,.455,'','white',.0028,'ELEVDISPLAY','RightCenter')
            button(slam,.035,.50,.24,.58,'TARGET DATA')
            text(slam,.355,.52,'','green',.0022,'DLZ_MIN_TEXT')
            text(slam,.355,.565,'','green',.0022,'DLZ_MAX_TEXT')
            line(slam,{{.035,.60},{.465,.60}},'line',.00022)
            text(slam,.035,.6325,'CRUISE','green',.0025,nil,'LeftCenter')
            rect(slam,.265,.605,.465,.660,'card')
            text(slam,.365,.6325,'','green',.0028,'CRUISE_HEIGHT')
            text(slam,.035,.7025,'TERMINAL','green',.0025,nil,'LeftCenter')
            rect(slam,.265,.675,.465,.730,'card')
            text(slam,.365,.7025,'','green',.0028,'CRUISE_TERMINAL')
            text(slam,.14,.775,'','muted',.0021,'CRUISE_HINT')
            local harm=node(gate,0,0,{'MIGTAB_HARM','MIGTAB_CRUISE_PAGE'},{{'parameter_in_range',0,.9,1.1},{'parameter_in_range',1,-.1,.1}})
            text(harm,.25,.285,'','cyan',.0030,'DLZ_LABEL')
            text(harm,.25,.325,'','muted',.0022,'DLZ')
            text(harm,.135,.535,'','green',.0021,'DLZ_MIN_TEXT')
            text(harm,.365,.535,'','green',.0021,'DLZ_MAX_TEXT')
            button(harm,.035,.36,.24,.49,'SP');button(harm,.26,.36,.465,.49,'PB WP')
            for selected=0,1 do
                local active=node(harm,0,0,{'MIGTAB_SP'},{{'parameter_in_range',0,selected-.1,selected+.1}})
                local x=selected==1 and .035 or .26
                rect(active,x,.475,x+.205,.485,'blue')
            end
            local sp=node(harm,0,0,{'MIGTAB_SP'},{{'parameter_in_range',0,.9,1.1}})
            button(sp,.035,.58,.24,.69,'PREV');button(sp,.26,.58,.465,.69,'NEXT')
            local pb=node(harm,0,0,{'MIGTAB_SP'},{{'parameter_in_range',0,-.1,.1}})
            button(pb,.26,.515,.465,.565,'THREAT CODE')
            text(pb,.25,.73,'','green',.0022,'HARM_THREAT_LABEL')
            text(gate,989/2048,1210/1430,'','cyan',.0022,'RELEASE_HINT','RightCenter')
        elseif label=='WP' then
            for row=1,5 do
                local rowRoot=node(gate,0,0,{'MIGTAB_WPROW'..side..'_'..row},{{'parameter_in_range',0,.9,1.1}})
                local y=L.waypoints.top+(row-1)*L.waypoints.step
                local bottom=y+L.waypoints.height
                rect(rowRoot,.018,y,.365,bottom,'panel')
                local parameter='MIGTAB_WPSEL'..side..'_'..row
                for state=0,1 do
                    local cell=node(rowRoot,0,0,{parameter},{{'parameter_in_range',0,state-.1,state+.1}})
                    if state==1 then rect(cell,.018,y,.365,bottom,'green') end
                    text(cell,.032,y+L.waypoints.height/2,'',state==1 and 'black' or 'green',.0027,'WP'..side..'_'..row,'LeftCenter')
                end
                button(rowRoot,.375,y,.482,bottom,'DATA')
            end
            button(gate,.018,.78,.13,.85,'PG UP');button(gate,.135,.78,.247,.85,'PREV');button(gate,.252,.78,.364,.85,'NEXT');button(gate,.369,.78,.482,.85,'PG DN')
        elseif label=='FLT' then
            local attitude=node(gate,.25,.49)
            local function adiMask(level)
                local e=element('ceMeshPoly',attitude,0,0)
                e.material=mats.white;e.blend_mode=0;e.h_clip_relation=h_clip_relations.REWRITE_LEVEL;e.level=level
                e.vertices={{-.118*W,.30*H},{.118*W,.30*H},{.118*W,-.30*H},{-.118*W,-.30*H}}
                e.indices={0,1,2,0,2,3};add(e)
            end
            adiMask(8);clipLevel=8
            rect(attitude,-.118,-.30,.118,.30,'adiSky')
            local roll=node(attitude,0,0,{'MIGTAB_ADIROLL'},{{'rotate_using_parameter',0,1}})
            local pitch=node(roll,0,0,{'MIGTAB_ADIPITCH'},{{'move_up_down_using_parameter',0,H*(.009/(52/1430/5))}})
            rect(pitch,-1,0,1,2,'adiEarth')
            line(pitch,{{-.5,0},{.5,0}},'adiWhite')
            for deg=-90,90,5 do if deg~=0 then
                local y=-deg*.009
                local major=deg%10==0
                local outer=major and .065 or .04
                if deg>0 then
                    line(pitch,{{-outer,y},{-.012,y},{.012,y},{outer,y}},'adiWhite')
                else
                    for x=-outer,outer-.009,.018 do
                        if math.abs(x)>.012 then line(pitch,{{x,y},{x+.009,y}},'adiWhite')end
                    end
                end
                if major then
                    text(pitch,-.085,y,tostring(math.abs(deg)),'adiWhite',.0022)
                    text(pitch,.085,y,tostring(math.abs(deg)),'adiWhite',.0022)
                end
            end end
            clipLevel=nil;adiMask(0)
            line(attitude,{{-.045,0},{-.013,0},{-.013,0},{-.006,.012},{-.006,.012},{0,0},{0,0},{.006,.012},{.006,.012},{.013,0},{.013,0},{.045,0}},'adiYellow')
            for _,angle in ipairs({-60,-45,-30,-20,-10,0,10,20,30,45,60})do
                local r=.075;local a=math.rad(angle)
                line(attitude,{{math.sin(a)*r,-math.cos(a)*r*W/H},{math.sin(a)*(r+.007),-math.cos(a)*(r+.007)*W/H}},'adiWhite')
            end
            line(attitude,{{0,-.25},{-.004,-.23},{-.004,-.23},{.004,-.23},{.004,-.23},{0,-.25}},'adiYellow')
            -- Fixed three-row side columns match the supplied reference.
            local function readout(x0,x1,y0,y1,param,chars,format,fill)
                rect(gate,x0,y0,x1,y1,fill)
                local e=element('ceStringPoly',gate,(x0+x1)/2,(y0+y1)/2)
                e.material=panelFonts.uiWhite;e.alignment='CenterCenter'
                local h=math.min(H*.085,(x1-x0)*W*.87/(chars*.65))
                e.stringdefs={h,h,-h*.35,0};e.element_params={'MIGTAB_'..param}
                e.formats={format};e.controllers={{'text_using_parameter',0,0}}
                add(e,true)
            end
            readout(.005,.132,.19,.40,'HEADING',7,'HDG %s','adiBlack')
            readout(.005,.132,.40,.58,'AIRSPEED',4,'%.0f','adiMiddle')
            readout(.005,.132,.58,.79,'ADI_AOA',9,'%s','adiBlack')
            readout(.368,.495,.19,.40,'VERTICALSPEED',10,'%+.0f FPM','adiBlack')
            readout(.368,.495,.40,.58,'ALTITUDE',6,'%.0f','adiMiddle')
            readout(.368,.495,.58,.79,'GLOAD',7,'%s','adiBlack')
        elseif label=='SYS' then
            local function section(y,labelText)
                local half=math.min(.20,#labelText*.0075)
                line(gate,{{.018,y},{.25-half,y},{.25+half,y},{.482,y}},'green')
                text(gate,.25,y,labelText,'green',.0028)
            end
            text(gate,.25,.18,'SYSTEM STATUS','green',.0032)
            section(.245,'ENGINE')
            text(gate,.29,.295,'L','green',.0025)
            text(gate,.43,.295,'R','green',.0025)
            text(gate,.025,.35,'RPM %','green',.0025,nil,'LeftCenter')
            text(gate,.29,.35,'','white',.0032,'RPM1',nil,'%.1f')
            text(gate,.43,.35,'','white',.0032,'RPM2',nil,'%.1f')
            text(gate,.025,.41,'EGT C','green',.0025,nil,'LeftCenter')
            text(gate,.47,.41,'','white',.0032,'SYSTEMVALUE5','RightCenter')
            section(.48,'FUEL QUANTITY')
            text(gate,.025,.54,'TOTAL','green',.0025,nil,'LeftCenter')
            text(gate,.47,.54,'','white',.0032,'SYSTEMVALUE1','RightCenter')
            section(.61,'CONFIG')
            for i,item in ipairs({{'AB1','AB L'},{'AB2','AB R'},{'GEAR','GEAR'},{'FLAP','FLAP'},{'SPDBRK','SPD BRK'}}) do
                local col=(i-1)%2;local row=math.floor((i-1)/2)
                local x,y=.025+col*.245,.65+row*.065
                rect(gate,x,y,x+.21,y+.05,'card')
                local unlit=node(gate,0,0,{'MIGTAB_'..item[1]},{{'parameter_in_range',0,-1.1,.1}})
                text(unlit,x+.105,y+.025,item[2],'muted',.0025)
                local lit=node(gate,0,0,{'MIGTAB_'..item[1]},{{'parameter_in_range',0,.9,1.1}})
                rect(lit,x,y,x+.21,y+.05,'green')
                text(lit,x+.105,y+.025,item[2],'black',.0025)
            end
        elseif label=='RWR' then
            local scope=node(gate,.25,L.rwr.centerY)
            for _,r in ipairs({.0441,.0784,.1078}) do circle(scope,0,0,r,r*W/H,'line') end
            line(scope,{{0,-.30},{0,-.26},{0,.26},{0,.30},{-.1078,0},{-.098,0},{.098,0},{.1078,0}},'muted')
            line(scope,{{-.008,0},{.008,0},{0,-.008*W/H},{0,.008*W/H}},'green')
            for idx=1,16 do
                local track=node(scope,0,0,{'MIGTAB_RWR'..idx,'MIGTAB_RWRX'..idx,'MIGTAB_RWRY'..idx},
                    {{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,W*.5},
                    {'move_up_down_using_parameter',2,H}})
                for level,color in ipairs({'green','amber','red'}) do
                    local severity=node(track,0,0,{'MIGTAB_RWRLEVEL'..idx},{{'parameter_in_range',0,level-.1,level+.1}})
                    local numeric=node(severity,0,0,{'MIGTAB_RWRISNUM'..idx},{{'parameter_in_range',0,.9,1.1}})
                    text(numeric,0,0,'',color,.0045,'RWRNUMBER'..idx,nil,true)
                    local word=node(severity,0,0,{'MIGTAB_RWRISNUM'..idx},{{'parameter_in_range',0,-.1,.1}})
                    text(word,0,0,'',color,.0045,'RWRLABEL'..idx)
                end
                local box=node(track,0,0,{'MIGTAB_RWRSEL'..idx},{{'parameter_in_range',0,.9,1.1}})
                line(box,{{-.022,-.03},{.022,-.03},{.022,-.03},{.022,.03},{.022,.03},{-.022,.03},{-.022,.03},{-.022,-.03}},'green')
            end
            text(gate,.25,.80,'','amber',.0028,'RWRSTATE')
        elseif label=='MAP' then
            -- Background is separate; MAP OFF never removes navigation overlays.
            mapMask(gate,9);clipLevel=9

            -- Fixed ownship anchor at the exact center of the map rectangle.
            -- Waypoints and tracks are expressed relative to ownship in device.lua.
            local map=node(gate,.25,L.map.centerY)
            local chartGate=node(map,0,0,{'MIGTAB_UI_MAPON','MIGTAB_CHART_READY'},{{'parameter_in_range',0,.9,1.1},{'parameter_in_range',1,.9,1.1}})
            local chartOrigin=node(chartGate,0,0,{'MIGTAB_CHART_X','MIGTAB_CHART_Y'},{{'move_left_right_using_parameter',0,W*.5},{'move_up_down_using_parameter',1,H}})
            local chartRotation=node(chartOrigin,0,0,{'MIGTAB_CHART_ROT'},{{'rotate_using_parameter',0,1}})
            local geometry=mapTerrain
            local textures={}
            for _,range in ipairs({1000/1852,5,10,20,40,80,160,320})do
                local level=range<=40 and 0 or range<=80 and 1 or range<=160 and 2 or 3
                local zoom=node(chartRotation,0,0,{'MIGTAB_CHART_SCALE'},{{'parameter_in_range',0,range-.01,range+.01}})
                for _,tile in ipairs(geometry.tiles)do if tile.level==level then
                    local texturePath=(tile.textureRoot or mapTerrain.textureRoot)..tile.file
                    local vertices={}
                    for _,p in ipairs(tile.vertices)do vertices[#vertices+1]={p[2]/(range*1852)*L.map.xFactor*W*.5,p[1]/(range*1852)*L.map.yFactor*H}end
                    textures[texturePath]=textures[texturePath]or {}
                    -- Opaque tint prevents double-blending where detail overlaps the overview.
                    -- Only one brightness variant is visible; source texture files are shared.
                    for step=1,20 do
                        local tint=step/20
                        if not textures[texturePath][step]then
                            local c=tile.satellite and {255*tint,255*tint,255*tint,255}or {45*tint,65*tint,53*tint,255}
                            textures[texturePath][step]=MakeMaterial(LockOn_Options.script_path..'MiGTablet/'..texturePath,c)
                        end
                        local e=element('ceTexPoly',zoom,0,0);e.material=textures[texturePath][step]
                        e.element_params={'MIGTAB_MAP_BRIGHT_STEP'};e.controllers={{'parameter_in_range',0,step-.1,step+.1}}
                        e.vertices=vertices;e.indices=tile.indices;e.tex_coords=tile.uv
                        add(e,true)
                    end
                end end
            end
            -- Keep chart and navigation on the original working map stencil (9).
            local overlay=node(map,0,0,{'MIGTAB_UI_OVERLAY'},{{'parameter_in_range',0,.9,1.1}})
            local borderOrigin=node(overlay,0,0,{'MIGTAB_CHART_X','MIGTAB_CHART_Y'},{{'move_left_right_using_parameter',0,W*.5},{'move_up_down_using_parameter',1,H}})
            local borderRotation=node(borderOrigin,0,0,{'MIGTAB_CHART_ROT'},{{'rotate_using_parameter',0,1}})
            for _,range in ipairs({1000/1852,5,10,20,40,80,160,320})do
                local zoom=node(borderRotation,0,0,{'MIGTAB_CHART_SCALE'},{{'parameter_in_range',0,range-.01,range+.01}})
                local e=element('ceSMultiLine',zoom,0,0);e.material=mats.chartLine;e.vertices={};e.indices={};e.thickness=.85;e.fuzziness=.5
                for i,p in ipairs(chartData.borders or {})do
                    e.vertices[i]={(p[2]-mapTerrain.centerZ)/(range*1852)*L.map.xFactor*W*.5,(p[1]-mapTerrain.centerX)/(range*1852)*L.map.yFactor*H};e.indices[i]=i-1
                end
                if #e.vertices>0 then add(e,true)end
                local coast=element('ceSMultiLine',zoom,0,0);coast.material=mats.coast;coast.vertices={};coast.indices={};coast.thickness=1.2;coast.fuzziness=.5
                for i,p in ipairs(chartData.coast or {})do coast.vertices[i]={(p[2]-mapTerrain.centerZ)/(range*1852)*L.map.xFactor*W*.5,(p[1]-mapTerrain.centerX)/(range*1852)*L.map.yFactor*H};coast.indices[i]=i-1 end
                if #coast.vertices>0 then add(coast,true)end
            end
            for i=1,48 do
                local label=node(overlay,0,0,{'MIGTAB_CHART_SHOW'..i,'MIGTAB_CHART_LABELX'..i,'MIGTAB_CHART_LABELY'..i},{{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,W*.5},{'move_up_down_using_parameter',2,H}})
                local town=node(label,0,0,{'MIGTAB_CHART_KIND'..i},{{'parameter_in_range',0,.9,1.1}})
                circle(town,0,0,.0018,.0018*W/H,'uiMuted')
                local peak=node(label,0,0,{'MIGTAB_CHART_KIND'..i},{{'parameter_in_range',0,1.9,2.1}})
                line(peak,{{0,-.005},{-.004,.003},{-.004,.003},{.004,.003},{.004,.003},{0,-.005}},'uiWhite')
                text(label,.006,0,'','uiWhite',.0017,'CHART_TEXT'..i,'LeftCenter')
            end
            text(gate,.025,.15,'','uiWhite',.0024,'MAPSCALE','LeftCenter')
            local target=node(map,0,0,{'MIGTAB_MAP_TARGET','MIGTAB_MAP_TARGET_X','MIGTAB_MAP_TARGET_Y'},
                {{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,W*.5},{'move_up_down_using_parameter',2,H}})
            line(target,{{0,-.012},{.009,0},{.009,0},{0,.012},{0,.012},{-.009,0},{-.009,0},{0,-.012}},'cyan')
            for _,radius in ipairs({'DLZ_RMIN','DLZ_RMAX'}) do
                local ring=element('ceSimpleLineObject',target,0,0)
                ring.material=mats.cyan;ring.width=STROKE_METERS;ring.vertices={}
                ring.element_params={'MIGTAB_DLZ_READY','MIGTAB_'..radius}
                ring.controllers={{'parameter_in_range',0,.9,1.1}}
                if radius=='DLZ_RMIN' then ring.controllers[#ring.controllers+1]={'parameter_in_range',1,.000001,1000} end
                for point=0,96 do
                    local angle=point*2*math.pi/96
                    ring.vertices[#ring.vertices+1]={0,0}
                    ring.controllers[#ring.controllers+1]={'line_object_set_point_using_parameters',point,1,1,
                        math.cos(angle)*W*.5,math.sin(angle)*W*.5}
                end
                add(ring,true)
            end
            -- Geographic sites and projected nominal engagement envelopes.
            for idx=1,64 do
                local threat=node(map,0,0,{'MIGTAB_AD_SHOW'..idx,'MIGTAB_AD_X'..idx,'MIGTAB_AD_Y'..idx},
                    {{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,W*.5},{'move_up_down_using_parameter',2,H}})
                local selected=node(threat,0,0,{'MIGTAB_AD_SELECTED'..idx},{{'parameter_in_range',0,.9,1.1}})
                line(selected,{{-.013,-.018},{.013,-.018},{.013,-.018},{.013,.024},{.013,.024},{-.013,.024},{-.013,.024},{-.013,-.018}},'cyan')
                for severity=1,2 do
                    local mark=node(threat,0,0,{'MIGTAB_AD_LEVEL'..idx},{{'parameter_in_range',0,severity-.1,severity+.1}})
                    local color=severity==1 and 'amber' or 'red'
                    -- HAD-style type glyph is the geographic anchor.
                    text(mark,0,0,'','uiThreat',.0036,'AD_LABEL'..idx)
                    local ring=element('ceSimpleLineObject',mark,0,0)
                    ring.material=mats[color];ring.width=STROKE_METERS;ring.vertices={}
                    ring.element_params={'MIGTAB_AD_RING'..idx}
                    ring.controllers={{'parameter_in_range',0,.9,1.1}}
                    for point=0,64 do
                        ring.vertices[#ring.vertices+1]={0,0}
                        ring.element_params[#ring.element_params+1]='MIGTAB_AD_RX'..idx..'_'..point
                        ring.element_params[#ring.element_params+1]='MIGTAB_AD_RY'..idx..'_'..point
                        ring.controllers[#ring.controllers+1]={'line_object_set_point_using_parameters',point,point*2+1,point*2+2,W*.5,H}
                    end
                    add(ring,true)
                end
            end
            for i,p in ipairs(mapTerrain.airports)do
                local airport=node(map,0,0,{'MIGTAB_APT_ON'..i,'MIGTAB_APT_X'..i,'MIGTAB_APT_Y'..i},{{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,W*.5},{'move_up_down_using_parameter',2,H}})
                local runway=node(airport,0,0,{'MIGTAB_APT_ANGLE'..i},{{'rotate_using_parameter',0,-1}})
                circle(airport,0,0,.0055,.0055*W/H,'uiCyan','navigation')
                line(runway,{{0,-.010*W/H},{0,.010*W/H}},'uiCyan','navigation')
                text(airport,-.012,0,p.label,'uiWhite',.0026,nil,'RightCenter')
            end
            local compassGate=node(map,0,0)
            local compass=node(compassGate,0,0,{'MIGTAB_UI_COMPASS'},{{'parameter_in_range',0,.9,1.1}})
            for mark=0,71 do
                local anchor=node(compass,0,0,{'MIGTAB_COMPASSX'..mark,'MIGTAB_COMPASSY'..mark},
                    {{'move_left_right_using_parameter',0,W},{'move_up_down_using_parameter',1,H}})
                if mark%6==0 then
                    local cardinal=({[0]='N',[18]='E',[36]='S',[54]='W'})[mark]
                    text(anchor,0,0,cardinal or string.format('%02d',mark/2),'compass',.0034)
                else
                    local dot=element('ceMeshPoly',anchor,0,0);dot.material=mats.compass
                    local r=.00025;dot.vertices={{0,0}};dot.indices={}
                    for i=0,11 do local a=i*math.pi/6;dot.vertices[#dot.vertices+1]={r*math.cos(a),r*math.sin(a)}end
                    for i=1,12 do dot.indices[#dot.indices+1]=0;dot.indices[#dot.indices+1]=i;dot.indices[#dot.indices+1]=i%12+1 end
                    add(dot,true)
                end
            end
            -- Direct navigation and designation lines, behind the ownship marker.
            for _,spec in ipairs({{'NAV_WP','navDirectYellow'},{'NAV_WEAPON','navWeaponRed'}})do
                local prefix,color=spec[1],spec[2]
                local direct=element('ceSimpleLineObject',map,0,0)
                direct.name=direct.name..'_DIRECT_'..prefix
                direct.material=mats[color];direct.width=NAV_STROKE_METERS*1.2
                direct.vertices={{0,0},{0,0}}
                direct.element_params={'MIGTAB_'..prefix..'_ON','MIGTAB_'..prefix..'_AX','MIGTAB_'..prefix..'_AY','MIGTAB_'..prefix..'_BX','MIGTAB_'..prefix..'_BY'}
                direct.controllers={{'parameter_in_range',0,.9,1.1},
                    {'line_object_set_point_using_parameters',0,1,2,W*.5,H},
                    {'line_object_set_point_using_parameters',1,3,4,W*.5,H}}
                add(direct,true)
            end
            local ownAnchor=node(map,0,0,{'MIGTAB_MAP_OWN_X','MIGTAB_MAP_OWN_Y'},{{'move_left_right_using_parameter',0,W*.5},{'move_up_down_using_parameter',1,H}})
            local ownship=node(ownAnchor,0,0,{'MIGTAB_MAPHDG','MIGTAB_OWN_VISIBLE'},{{'rotate_using_parameter',0,-1},{'parameter_in_range',1,.9,1.1}})
            local ownFill=element('ceMeshPoly',ownship,0,0);ownFill.material=mats.ownshipBlue
            ownFill.vertices={{0*W,0.0182*H},{-0.0042*W,0.0035*H},{-0.0168*W,-0.0042*H},{-0.0049*W,-0.0021*H},{-0.0049*W,-0.0126*H},{-0.0091*W,-0.0161*H},{0*W,-0.0133*H},{0.0091*W,-0.0161*H},{0.0049*W,-0.0126*H},{0.0049*W,-0.0021*H},{0.0168*W,-0.0042*H},{0.0042*W,0.0035*H}}
            ownFill.indices={11,1,0,11,2,1,11,3,2,11,4,3,4,6,5,11,6,4,6,8,7,11,8,6,11,9,8,9,11,10};add(ownFill,true)
            line(ownship,{{0,-0.018200},{-0.004200,-0.003500},{-0.004200,-0.003500},{-0.016800,0.004200},
                {-0.016800,0.004200},{-0.004900,0.002100},{-0.004900,0.002100},{-0.004900,0.012600},
                {-0.004900,0.012600},{-0.009100,0.016100},{-0.009100,0.016100},{0,0.013300},
                {0,0.013300},{0.009100,0.016100},{0.009100,0.016100},{0.004900,0.012600},
                {0.004900,0.012600},{0.004900,0.002100},{0.004900,0.002100},{0.016800,0.004200},
                {0.016800,0.004200},{0.004200,-0.003500},{0.004200,-0.003500},{0,-0.018200}},'ownshipOutline','navigation')
            for idx=1,L.maxWP do
                local wp=node(map,0,0,{'MIGTAB_MAPWP'..idx,'MIGTAB_MAPX'..idx,'MIGTAB_MAPY'..idx},
                    {{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,W*.5},
                    {'move_up_down_using_parameter',2,H}})
                circle(wp,0,0,.006,.006*W/H,'blue')
                local selected=node(wp,0,0,{'MIGTAB_MAPSELECTED'..idx},{{'parameter_in_range',0,.9,1.1}})
                local dot=element('ceMeshPoly',selected,0,0);dot.material=mats.wpSelected;dot.vertices={{0,0}};dot.indices={}
                for k=0,31 do local a=k*math.pi/16;dot.vertices[#dot.vertices+1]={math.cos(a)*.006*W,math.sin(a)*.006*W}end
                for k=1,32 do dot.indices[#dot.indices+1]=0;dot.indices[#dot.indices+1]=k;dot.indices[#dot.indices+1]=k%32+1 end
                add(dot,true)
                local labelRoot=node(wp,0,0,{'MIGTAB_MAPLABELVIS'..idx},{{'parameter_in_range',0,.9,1.1}})
                text(labelRoot,.025,-.025,'','white',.0024,'MAPLABEL'..idx)
                local leg=element('ceSimpleLineObject',map,0,0)
                leg.material=mats.blue;leg.width=NAV_STROKE_METERS;leg.vertices={{0,0},{0,.001}}
                leg.element_params={'MIGTAB_LEG'..idx,'MIGTAB_LEGX'..idx,'MIGTAB_LEGY'..idx,
                    'MIGTAB_NEXTX'..idx,'MIGTAB_NEXTY'..idx}
                leg.controllers={{'parameter_in_range',0,.9,1.1},
                    {'line_object_set_point_using_parameters',0,1,2,W*.5,H},
                    {'line_object_set_point_using_parameters',1,3,4,W*.5,H}}
                add(leg,true)
            end
            local link16Gate=node(map,0,0,{'MIGTAB_UI_LINK16'},{{'parameter_in_range',0,.9,1.1}})
            for idx=1,32 do
                local contact=node(link16Gate,0,0,{'MIGTAB_NET'..idx,'MIGTAB_NETX'..idx,'MIGTAB_NETY'..idx,'MIGTAB_NETFLASH'..idx},
                    {{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,W*.5},
                    {'move_up_down_using_parameter',2,H},{'parameter_in_range',3,.9,1.1}})
                for style,spec in ipairs(Link16Symbols.styles)do
                    local symbol=node(contact,0,0,{'MIGTAB_NETSTYLE'..idx},{{'parameter_in_range',0,style-.1,style+.1}})
                    local points={}
                    for _,p in ipairs(Link16Symbols.segments(spec.shape))do points[#points+1]={p[1]*.009,p[2]*.009*W/H}end
                    line(symbol,points,spec.color)
                    text(symbol,0,0,'',spec.color,.0023,'NETMEMBER'..idx)
                    text(symbol,0,.021,'',spec.color,.0021,'NETALT'..idx)
                    local course=node(symbol,0,0,{'MIGTAB_NETCOURSE'..idx,'MIGTAB_NETHASCOURSE'..idx},{{'rotate_using_parameter',0,-1},{'parameter_in_range',1,.9,1.1}})
                    line(course,{{0,0},{0,-.034}},spec.color)
                    local donor=node(symbol,0,0,{'MIGTAB_NETDONOR'..idx},{{'parameter_in_range',0,.9,1.1}})
                    circle(donor,0,0,.0015,.0015*W/H,spec.color)
                    local tag=node(symbol,0,0,{'MIGTAB_NETLABELVIS'..idx,'MIGTAB_NETLABELX'..idx,'MIGTAB_NETLABELY'..idx},{{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,W},{'move_up_down_using_parameter',2,H}})
                    text(tag,0,0,'',spec.color,.0023,'NETLABEL'..idx,'LeftCenter')
                end
            end
            local bombCue=node(gate,0,0,{'MIGTAB_HARM'},{{'parameter_in_range',0,-.1,.1}})
            text(bombCue,.25,.745,'','muted',.0021,'DLZ')
            text(bombCue,.25,.79,'','uiCyan',.0021,'DLZ_LABEL')
            clipLevel=nil;mapMask(gate,0)

        end
end
-- Original tactical map remains a live, independently drawn layer.
local grid=gateFor(powered,{'MIGTAB_UI_MAPON','MIGTAB_CHART_READY'},{{'parameter_in_range',0,.9,1.1},{'parameter_in_range',1,-.1,.1}})
for col=0,14 do local x=col*.04;line(grid,{{x,.075},{x,.935}},'uiGrid')end
for row=0,12 do local y=.075+row*.0716;line(grid,{{0,y},{.56,y}},'uiGrid')end
local diagnostics=gateFor(powered,{'MIGTAB_UI_TESTMODE'},{{'parameter_in_range',0,.9,1.1}})
text(diagnostics,.018,.84,'','uiWhite',.0021,'AD_DETAIL','LeftCenter')
text(diagnostics,.018,.865,'','amber',.0025,'AD_STATUS','LeftCenter')
text(diagnostics,.07,.89,'','uiWhite',.0018,'MAP_TERRAIN','LeftCenter')
text(diagnostics,.07,.91,'','uiCyan',.0022,'NETSTATE','LeftCenter')
local function viewport(view)
 local anchor=node(powered,view.x,view.y-.13*view.h/.74)
 W,H=SW*view.w*2,SH*view.h/.74
 FONT_SCALE=math.min(view.w*2,view.h/.74)
 return anchor
end
do
 local savedM,savedF={},{}
 for _,k in ipairs({'line','white','green','muted','blue','cyan'})do savedM[k]=mats[k];savedF[k]=smallFonts[k];mats[k]=mats[k=='muted'and 'uiMuted'or'uiCyan'];smallFonts[k]=smallFonts[k=='muted'and 'uiMuted'or'uiWhite']end
 local anchor=viewport(UI.map);MAP_FONT=true;drawPage('MAP',anchor,1);MAP_FONT=false
 for k,v in pairs(savedM)do mats[k]=v;smallFonts[k]=savedF[k]end
end
W,H=SW,SH;FONT_SCALE=.55
local function pane(view,choices,editorState)
 PANEL_FONT=true
 local holder=normal
 if editorState then holder=gateFor(normal,{'MIGTAB_'..editorState},{{'parameter_in_range',0,-.1,.1}})end
 local anchor=node(holder,view.x,view.y-.13*view.h/.74)
 W,H=SW*view.w*2,SH*view.h/.74;FONT_SCALE=math.min(view.w*2,view.h/.74)
 for _,entry in ipairs(choices)do
  local g=gateFor(anchor,{'MIGTAB_PAGE'..view.side},{{'parameter_in_range',0,entry[1]-.1,entry[1]+.1}})
  rect(g,0,.13,.5,.87,'bg')
  drawPage(entry[2],g,view.side)
 end
 W,H=SW,SH;FONT_SCALE=.55;PANEL_FONT=false
end
pane(UI.upper,{{5,'WP'},{6,'FLT'},{2,'RWR'}},'UI_EDITWP')
pane(UI.lower,{{1,'WPN'},{4,'SYS'}},'UI_EDITWPN')
-- This surface stays available while screen power is off.
rect(canvas,0,0,1,.04,'uiTab')
text(canvas,.018,.02,'','uiWhite',.0042,'CLOCK','LeftCenter')
-- Decorative powered-tablet battery: fixed charge icon, no invented battery telemetry.
line(canvas,{{.963,.01},{.987,.01},{.987,.01},{.987,.031},{.987,.031},{.963,.031},{.963,.031},{.963,.01}},'uiWhite')
rect(canvas,.987,.016,.990,.025,'uiWhite')
rect(canvas,.966,.013,.984,.028,'uiWhite')
line(canvas,{{.978,.012},{.971,.022},{.978,.022},{.973,.030}},'ink','navigation')
text(diagnostics,.012,.963,'MiG / FIELD TERMINAL','uiMuted',.0022,nil,'LeftCenter')
text(diagnostics,.54,.963,'','uiCyan',.0022,'UI_STATUS','RightCenter')
text(powered,.54,.917,'','uiWhite',.0064,'WPDISTANCE','RightCenter')
local editor=gateFor(canvas,{'MIGTAB_UI_EDITOR'},{{'parameter_in_range',0,.9,2.1}})
local coord=gateFor(editor,{'MIGTAB_UI_EDITOR'},{{'parameter_in_range',0,.9,1.1}})
local threat=gateFor(editor,{'MIGTAB_UI_EDITOR'},{{'parameter_in_range',0,1.9,2.1}})
local wpCoord=gateFor(coord,{'MIGTAB_UI_EDITWP'},{{'parameter_in_range',0,.9,1.1}})
local weaponCoord=gateFor(coord,{'MIGTAB_UI_EDITWPN'},{{'parameter_in_range',0,.9,1.1}})
PANEL_FONT=true
for _,entry in ipairs({{wpCoord,0},{weaponCoord,.43}})do
 local parent,dy=entry[1],entry[2]
 rect(parent,.56,.08+dy,1,(dy>0 and .96 or .40),'bg')
 text(parent,.58,.105+dy,'','uiCyan',.0038,'UI_EDITTITLE','LeftCenter')
 text(parent,.58,(dy>0 and .95 or .405),'','amber',.0025,'EDITERROR','LeftCenter')
 for _,r in ipairs(UI.controls)do if r.group=='coordinate'then
  local y=.08+(r.y0-.08)*(dy>0 and 1.45 or 1)+dy
  line(parent,{{r.x0,y},{r.x1,y}},'green')
  text(parent,r.x0+.005,y+.018,r.label,'uiData',.004,nil,'LeftCenter')
  text(parent,r.x0+.005,y+.057,'','uiData',.0065,'EDIT'..r.id:sub(-1),'LeftCenter')
 end end
end
rect(threat,0.56000000,.455,1.00000000,.955,'uiPanel')
text(threat,0.58200000,.49,'HARM THREAT CODE','uiCyan',.0025,nil,'LeftCenter')
text(threat,0.58200000,.56,'','uiWhite',.003,'THREAT_CODE_TEXT','LeftCenter')
text(threat,0.58200000,.64,'','uiCyan',.0022,'THREAT_MATCH','LeftCenter')
text(threat,0.58200000,.72,'','amber',.002,'THREAT_ERROR','LeftCenter')
text(threat,0.58200000,.82,'TYPE FILTER ONLY / NO IFF','uiMuted',.002,nil,'LeftCenter')
PANEL_FONT=false
local function screenMask(level)
 local e=element('ceMeshPoly',editor,0,0)
 e.material=mats.white;e.blend_mode=0;e.h_clip_relation=h_clip_relations.REWRITE_LEVEL;e.level=level
 e.vertices={{0,0},{SW,0},{SW,-SH},{0,-SH}};e.indices={0,1,2,0,2,3};add(e)
end
screenMask(12)
local keypad=node(editor,0,0,{'MIGTAB_UI_KEYOFFSET'},{{'move_left_right_using_parameter',0,-SW}})
clipLevel=12
rect(keypad,.015,.58,.512,.989,'keybed')
clipLevel=nil
local settings=gateFor(canvas,{'MIGTAB_SETUP'},{{'parameter_in_range',0,.9,1.1}})
rect(settings,0.56000000,.071,1.00000000,1,'uiPanel')
text(settings,0.58933333,.11,'SETTINGS','uiWhite',.003,nil,'LeftCenter')
text(settings,0.58933333,.23,'ALERT VOLUME','uiWhite',.0035,nil,'LeftCenter')
text(settings,0.78000000,.263,'','uiWhite',.0035,'VOLUMETEXT')
text(settings,0.58933333,.37,'SCREEN BRIGHTNESS','uiWhite',.0035,nil,'LeftCenter')
text(settings,0.78000000,.403,'','uiWhite',.0035,'BRIGHTTEXT')
text(settings,.58933333,.51,'MAP BRIGHTNESS','uiWhite',.0035,nil,'LeftCenter')
text(settings,.78,.543,'','uiWhite',.0035,'MAPBRIGHTTEXT')
for _,spec in ipairs({{'VOLUME',.3075,'VOL'},{'BRIGHT',.4475,'BRT'},{'MAPBRIGHT',.5875,'MAP'}})do
 local y=spec[2];local x0,x1=.60,.95
 line(settings,{{x0,y},{x1,y}},'uiMuted')
 local fill=element('ceSimpleLineObject',settings,0,0)
 fill.material=mats.uiCyan;fill.width=.00030;fill.vertices={{x0*SW,-y*SH},{x0*SW,-y*SH}}
 fill.element_params={'MIGTAB_'..spec[1]}
 fill.controllers={{'line_object_set_point_using_parameters',1,0,0,(x1-x0)*SW,0}}
 -- Dynamic endpoint is relative to a translated parent, so x0 is not lost.
 local track=node(settings,x0,y)
 fill.parent_element=track.name;fill.vertices={{0,0},{0,0}};add(fill,true)
 local thumb=node(settings,x0,y,{'MIGTAB_'..spec[1]},{{'move_left_right_using_parameter',0,(x1-x0)*SW}})
 local function disc(radius,color)
  local e=element('ceMeshPoly',thumb,0,0);e.material=mats[color];e.vertices={{0,0}};e.indices={}
  for i=0,40 do local a=i*math.pi/20;e.vertices[#e.vertices+1]={math.cos(a)*radius*SW,math.sin(a)*radius*SW}end
  for i=1,40 do e.indices[#e.indices+1]=0;e.indices[#e.indices+1]=i;e.indices[#e.indices+1]=i+1 end
  add(e,true)
 end
 disc(.013,'sliderHalo');disc(.005,'uiCyan')
 local pressed=gateFor(thumb,{'MIGTAB_UI_SLIDER_'..spec[3]},{{'parameter_in_range',0,.9,1.1}})
 circle(pressed,0,0,.013,.013*SW/SH,'uiCyan')
end
local function drawCamera(parent,x,y,width)
 local material=MakeMaterial('mirrors1',{255,255,255,255})
 local w=width*SW
 local h=w/3
 for original=0,1 do
  local layer=gateFor(parent,{'MIGTAB_TEST_CAM_ORIG'},{{'parameter_in_range',0,original-.1,original+.1}})
  local e=element('ceTexPoly',layer,x,y)
  e.material=material
  e.vertices={{0,0},{w,0},{w,-h},{0,-h}}
  e.indices={0,1,2,0,2,3}
  e.tex_coords=original==0 and {{1,0},{0,0},{0,1},{1,1}} or {{0,0},{1,0},{1,1},{0,1}}
  add(e)
 end
end
do
 local function cameraGate(parent,name,state)
  return gateFor(parent,{'MIGTAB_'..name},{{'parameter_in_range',0,state-.1,state+.1}})
 end
 local closed=cameraGate(settings,'TEST_CAM',0)
 local opened=cameraGate(settings,'TEST_CAM',1)
 for _,item in ipairs({{closed,'OPEN CAMERA'},{opened,'CLOSE CAMERA'}}) do
  rect(item[1],.03,.13,.26,.20,'uiPanel')
  text(item[1],.145,.165,item[2],'uiWhite',.0026)
 end
 rect(opened,.29,.13,.53,.20,'uiPanel')
 text(opened,.41,.165,'FLIP IMAGE','uiWhite',.0026)
 drawCamera(opened,.03,.30,.50)
end
local tools=gateFor(canvas,{'MIGTAB_UI_TOOLS','MIGTAB_ON','MIGTAB_SETUP'},{{'parameter_in_range',0,.9,1.1},{'parameter_in_range',1,.9,1.1},{'parameter_in_range',2,-.1,.1}})
-- Spaced translucent tool buttons; no enclosing opaque grid.
local confirm=gateFor(canvas,{'MIGTAB_UI_CONFIRM'},{{'parameter_in_range',0,.9,1.1}})
-- Original vertical zoom pill; no imported icon/shape asset.
local zoom=gateFor(canvas,{'MIGTAB_UI_EDITOR','MIGTAB_UI_CONFIRM'},{{'parameter_in_range',0,-.1,.1},{'parameter_in_range',1,-.1,.1}})
do
 local e=element('ceMeshPoly',zoom,0,0);e.material=MakeMaterial(nil,{10,10,10,225});e.vertices={};e.indices={}
 local pts={};local rx=.016;local ry=rx*SW/SH
 for j=0,24 do local a=math.rad(180+j*180/24);pts[#pts+1]={.031+rx*math.cos(a),.16+ry+ry*math.sin(a)}end
 for j=0,24 do local a=math.rad(j*180/24);pts[#pts+1]={.031+rx*math.cos(a),.29-ry+ry*math.sin(a)}end
 for i,pt in ipairs(pts)do e.vertices[i]={pt[1]*SW,-pt[2]*SH}end
 for i=1,#pts-2 do e.indices[#e.indices+1]=0;e.indices[#e.indices+1]=i;e.indices[#e.indices+1]=i+1 end
 add(e,true)
 local segments,shadow={},{}
 for i,pt in ipairs(pts)do
  local nextpt=pts[i%#pts+1];segments[#segments+1]=pt;segments[#segments+1]=nextpt
  shadow[#shadow+1]={pt[1]+.001,pt[2]+.002};shadow[#shadow+1]={nextpt[1]+.001,nextpt[2]+.002}
 end
 line(zoom,shadow,'ink','navigation');line(zoom,segments,'uiWhite')
 line(zoom,{{.016,.225},{.046,.225}},'uiWhite')
 line(zoom,{{.024,.192},{.038,.192},{.031,.182},{.031,.202},{.024,.257},{.038,.257}},'uiWhite')
end
foregroundLevel=20
local edge=node(powered,0,0,{'MIGTAB_OWN_EDGE','MIGTAB_OWN_EDGE_X','MIGTAB_OWN_EDGE_Y'},{{'parameter_in_range',0,.9,1.1},{'move_left_right_using_parameter',1,SW},{'move_up_down_using_parameter',2,-SH}})
local edgeRotate=node(edge,0,0,{'MIGTAB_OWN_EDGE_ANGLE'},{{'rotate_using_parameter',0,-1}})
line(edgeRotate,{{0,-.014},{-.008,.009},{-.008,.009},{.008,.009},{.008,.009},{0,-.014}},'uiCyan','navigation')
foregroundLevel=20
local tabs=normal
local weaponButtons=gateFor(normal,{'MIGTAB_PAGE2','MIGTAB_UI_EDITOR'},{{'parameter_in_range',0,.9,1.1},{'parameter_in_range',1,-.1,.1}})
local deleteWP=gateFor(wpCoord,{'MIGTAB_EDITREORDER'},{{'parameter_in_range',0,.9,1.1}})
local groups={wpdelete=deleteWP,weapon=weaponButtons,always=canvas,normal=tabs,tools=tools,editor=editor,coordinate=coord,keypad=keypad,settings=settings,confirm=confirm}
for _,c in ipairs(UI.controls)do if c.group~='confirm'and c.group~='coordinate'and c.group~='unused'and c.id:sub(1,7)~='SLIDER_'and c.id~='RECENTER'then
 clipLevel=c.group=='keypad'and 12 or nil
 local parent=groups[c.group]
 local fill=c.group=='tools'and 'toolsGlass'or c.group=='keypad'and 'key'or(c.group=='coordinate'and 'uiTab'or(c.group=='confirm'and 'uiPanel'or'uiTab'))
 local ink=c.id=='WP_DELETE'and 'uiCyan'or c.group=='keypad'and 'ink'or(c.group=='coordinate'and 'uiWhite'or'uiWhite')
 if c.id=='XFER'then fill='card';ink='green' end
 if c.id=='RECENTER'then parent=normal end
 if c.id=='ZOOM_IN'or c.id=='ZOOM_OUT'then parent=zoom else rect(parent,c.x0,c.y0,c.x1,c.y1,fill)end
 if c.id=='TESTMODE'then
  local active=gateFor(parent,{'MIGTAB_UI_TESTMODE'},{{'parameter_in_range',0,.9,1.1}})
  rect(active,c.x0,c.y0,c.x1,c.y1,'uiSelected')
  line(active,{{c.x0,c.y1},{c.x1,c.y1}},'uiCyan')
 end
 if c.id=='RECENTER'then
  local cx,cy=(c.x0+c.x1)/2,(c.y0+c.y1)/2
  line(parent,{{cx,cy-.018},{cx-.011,cy+.016},{cx-.011,cy+.016},{cx,cy+.008},{cx,cy+.008},{cx+.011,cy+.016},{cx+.011,cy+.016},{cx,cy-.018}},'uiCyan','navigation')
 end
 if c.id=='WP_DELETE'then line(parent,{{c.x0+.012,c.y0+.01},{c.x1-.012,c.y1-.01},{c.x0+.012,c.y1-.01},{c.x1-.012,c.y0+.01}},'green')end
 PANEL_FONT=c.id=='TOOLS' or c.group=='tools' or (c.x0>=.56 and (c.group=='normal' or c.group=='weapon' or c.group=='wpdelete'))
 PANEL_BOLD=c.id=='WP' or c.id=='FLT' or c.id=='RWR' or c.id=='SYS' or c.id=='WPN' or c.id=='TOOLS'
 local label=(c.id=='WP_DELETE'or c.id=='XFER'or c.id=='MAP'or c.id=='ZOOM_IN'or c.id=='ZOOM_OUT'or c.group=='coordinate')and ''or c.label
 text(parent,(c.x0+c.x1)/2,(c.y0+c.y1)/2-(c.group=='keypad'and .008 or 0),label,ink,c.group=='keypad'and (c.label:len()>2 and .0042 or .0065) or .0035,c.id=='LINK16'and 'UI_LINK16LABEL'or c.id=='MAP'and 'UI_MAPLABEL'or(c.id=='COMPASS'and 'UI_COMPASSLABEL'or(c.id=='OVERLAY'and 'UI_OVERLAYLABEL'or(c.id=='XFER'and 'XFER_LABEL'or nil))))
 if c.group=='coordinate'then
  text(parent,c.x0+.006,c.y0+.020,c.label,'uiMuted',.0019,nil,'LeftCenter')
  text(parent,c.x0+.006,c.y0+.050,'','uiWhite',.0024,'EDIT'..c.id:sub(-1),'LeftCenter')
 end
 if c.group=='keypad'and(c.label=='2'or c.label=='4'or c.label=='6'or c.label=='8')then
  local labels={['2']='N',['4']='W',['6']='E',['8']='S'}
  text(parent,(c.x0+c.x1)/2,c.y1-.012,labels[c.label],'ink',.0042)
 end
end
end
PANEL_FONT=false;PANEL_BOLD=false
clipLevel=nil;screenMask(0)
PANEL_FONT=true;PANEL_BOLD=true
for _,spec in ipairs({{'WP','PAGE1',5},{'FLT','PAGE1',6},{'RWR','PAGE1',2},{'SYS','PAGE2',4},{'WPN','PAGE2',1}})do
 for _,c in ipairs(UI.controls)do if c.id==spec[1]then
  local active=gateFor(tabs,{'MIGTAB_'..spec[2]},{{'parameter_in_range',0,spec[3]-.1,spec[3]+.1}})
  rect(active,c.x0,c.y0,c.x1,c.y1,'uiSelected')
  text(active,(c.x0+c.x1)/2,(c.y0+c.y1)/2,c.label,'ink',.0035)
  rect(active,c.x0,c.y1-.003,c.x1,c.y1,'uiCyan')
 end end
end

PANEL_BOLD=false
-- Airport information replaces the entire lower-right panel (panel 3).
foregroundLevel=21
local airportPanel=gateFor(normal,{'MIGTAB_AIRPORT_OPEN','MIGTAB_PAGE1','MIGTAB_PAGE2'},{{'parameter_in_range',0,.9,1.1},{'parameter_in_range',1,4.9,5.1},{'parameter_in_range',2,3.9,4.1}})
rect(airportPanel,.56,.42,1,.955,'uiPanel')
line(airportPanel,{{.56,.473},{1,.473}},'uiCyan')
text(airportPanel,.575,.446,'AIRPORT INFORMATION','uiCyan',.0045,nil,'LeftCenter')
text(airportPanel,.975,.446,'X','uiWhite',.005)
for i=1,10 do text(airportPanel,.575,.492+(i-1)*.034,'','uiWhite',.0045,'AIRPORT_LINE'..i,'LeftCenter')end
rect(airportPanel,.60,.833,.96,.883,'uiTab')
text(airportPanel,.78,.858,'ADD WAYPOINT HERE','uiCyan',.0042)
text(airportPanel,.61,.927,'PREV','uiCyan',.0045)
text(airportPanel,.78,.927,'','uiWhite',.0035,'AIRPORT_PAGE')
text(airportPanel,.94,.927,'NEXT','uiCyan',.0045)
PANEL_FONT=false
foregroundLevel=22


rect(confirm,0,.04,1,1,'scrim')
rect(confirm,.20,.35,.80,.65,'uiPanel')
text(confirm,.2235,.409,'','uiCyan',.0052,'UI_CONFIRM_TEXT','LeftCenter')
line(confirm,{{.20,.465},{.80,.465}},'uiCyan')
text(confirm,.2235,.505,'','uiMuted',.0047,'UI_DELETE','LeftCenter')
for _,c in ipairs(UI.controls)do if c.group=='confirm'then
 rect(confirm,c.x0,c.y0,c.x1,c.y1,'uiPanel')
 text(confirm,(c.x0+c.x1)/2,(c.y0+c.y1)/2,c.label,'uiWhite',.007)
end end
-- Composite dimmer preserves layer colors; no per-layer alpha mixing.
clipLevel=nil
local dim=element('ceMeshPoly',canvas,0,0)
dim.material=MakeMaterial(nil,{0,0,0,255});dim.vertices={{0,0},{SW,0},{SW,-SH},{0,-SH}};dim.indices={0,1,2,0,2,3}
dim.change_opacity=true;dim.element_params={'MIGTAB_DIM'};dim.controllers={{'opacity_using_parameter',0}};add(dim)

-- Final foreground pass: recenter stays above imagery, chart, panels and scrims.
foregroundLevel=30;clipLevel=nil
for _,c in ipairs(UI.controls)do if c.id=='RECENTER'then
 rect(powered,c.x0,c.y0,c.x1,c.y1,'uiPanel')
 local cx,cy=(c.x0+c.x1)/2,(c.y0+c.y1)/2
 local function arrow(color,dx,dy,indices,tag)
  local e=element('ceMeshPoly',powered,cx+dx,cy+dy)
  e.name=e.name..'_RECENTER_'..tag;e.material=mats[color]
  e.vertices={{0,.018*H},{-.011*W,-.016*H},{0,-.008*H},{.011*W,-.016*H}}
  e.indices=indices;add(e)
 end
 arrow('recenterShadow',.0025,.004,{0,1,2,0,2,3},'SHADOW')
 arrow('recenterSide',.001,.002,{0,1,2,0,2,3},'SIDE')
 arrow('recenterRed',0,0,{0,1,2,0,2,3},'FACE')
 arrow('recenterLight',0,0,{0,1,2},'BEVEL')
end end

-- Final root sibling, outside the complete canvas subtree (including header).
-- Stencil level is not a z-order; parenting must also put this after the canvas.
foregroundLevel=31;clipLevel=nil
local airportNotice=node(root,-.5,-.5,{'MIGTAB_AIRPORT_NOTICE','MIGTAB_AIRPORT_NOTICE_SLIDE','MIGTAB_ON'},{{'parameter_in_range',0,.9,1.1},{'move_up_down_using_parameter',1,.08*SH},{'parameter_in_range',2,.9,1.1}})
rect(airportNotice,.24,.006,.76,.078,'uiPanel')
line(airportNotice,{{.24,.078},{.76,.078}},'uiCyan')
text(airportNotice,.50,.027,'Flip to WAYPOINT and FLTCTL','uiWhite',.0045)
text(airportNotice,.50,.057,'to select airport.','uiWhite',.0045)


-- Draw ahead of the shell so its home bar stays accessible.
do
 local camera=node(root,-.5,-.5,{'MIGTAB_HOME_CAMERA','MIGTAB_ON'},{{'parameter_in_range',0,.9,1.1},{'parameter_in_range',1,.9,1.1}})
 rect(camera,0,0,1,1,'uiPanel')
 text(camera,.5,.08,'CENTER MIRROR','uiWhite',.004)
 drawCamera(camera,.05,.20,.90)
 text(camera,.5,.70,'Blank image? Enable Toggle Mirrors in DCS.','uiWhite',.0028)
 local controls=dofile(LockOn_Options.script_path..'MiGTablet/MirrorControls.lua')
 for _,button in ipairs(controls.buttons) do
  rect(camera,button.x0,controls.top,button.x1,controls.bottom,'uiPanel')
  text(camera,(button.x0+button.x1)/2,.84,button.label,'uiWhite',.003)
 end
end

-- MiGTablet shell overlay: lock screen and optional home screen (Tablet lock screen component).
-- A missing or failing module leaves the page above unchanged.
do
 local ok,draw=pcall(dofile,LockOn_Options.script_path..'MiGTablet/Shell/ShellPage.lua')
 if ok and type(draw)=='function' then
  clipLevel=nil;foregroundLevel=45
  pcall(draw,{root=root,element=element,add=add,node=node,W=SW,H=SH,script_path=LockOn_Options.script_path..'MiGTablet/'})
  clipLevel=nil
 end
end
