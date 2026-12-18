dofile(LockOn_Options.script_path..'devices.lua')
dofile(LockOn_Options.script_path..'command_defs.lua')
local base=LockOn_Options.script_path..'MiGTablet/'
local Route=dofile(base..'Route.lua')
local link16=dofile(base..'Link16Picture.lua').new()
local Link16Raw=dofile(base..'Link16Raw.lua')
local AirDefense=dofile(base..'AirDefense.lua')
local adTarget=dofile(base..'ADTargeting.lua').new()
adTarget.stationDisplay=dofile(base..'StationDisplay.lua')
adTarget.navigation=dofile(base..'NavigationLines.lua')
adTarget.cruiseAPI=dofile(base..'CruiseProfile.lua')
adTarget.cruise=adTarget.cruiseAPI.new()
adTarget.airportNotice=dofile(base..'AirportNotice.lua').new()
local adDisplayed={}
local function markerEvent(action, selected, received)
 if log and log.write then
  log.write('MIGTABLET',log.INFO,string.format('map %s selected=%s received=%s',
   action,tostring(selected or '-'),tostring(received or '-')))
 end
end
local MirrorControls=dofile(base..'MirrorControls.lua')
local MapCamera=dofile(base..'MapCamera.lua')
local MapGesture=dofile(base..'MapGesture.lua')
local pointerReader
if package and package.loadlib then pointerReader=package.loadlib(lfs.writedir()..'Scripts/MiGTablet/MiGTabletPointer.dll','luaopen_MiGTabletPointer') end
local function pointer()
 if not pointerReader then return nil end
 local ok,x,y,down,w,h=pcall(pointerReader)
 if ok and type(x)=='number'and type(y)=='number'then return {x=x,y=y,down=down,w=w,h=h}end
end
adTarget.chartGeometry=dofile(base..'MapTerrain.lua').load(base)
adTarget.airports=adTarget.chartGeometry.airports
local ChartOverlay=dofile(base..'ChartOverlay.lua')
local chartData=ChartOverlay.load(base,adTarget.chartGeometry.name)
local AirportInfo=dofile(base..'AirportInfo.lua')
local airportCatalog=dofile(base..'AirportCatalog.lua')[adTarget.chartGeometry.name]or {}
local airportSelection,airportOwner
local airportPage,airportPageCount=1,1
adTarget.fabEstimate=dofile(base..'FABEnvelope.lua')
adTarget.link16Symbols=dofile(base..'Link16Symbols.lua')
local link16Frame
local nextLink16Diagnostic=0
local L=dofile(base..'Layout.lua')
local ReceiverContacts=dofile(base..'ReceiverContacts.lua')
adTarget.rwrSource=dofile(base..'RwrSource.lua')
adTarget.modernRwr=devices.MODERN_RWR_RECEIVER~=nil
local Spo15=dofile(base..'Spo15.lua')
local WeaponEnvelope=dofile(base..'WeaponEnvelope.lua')
local Bombing=dofile(base..'Bombing.lua')
local MapProjection=dofile(base..'MapProjection.lua')
local Coordinates=dofile(base..'Coordinates.lua')
local audio=dofile(base..'Audio.lua').new(create_sound_host)
local Threats=dofile(base..'HARMThreats.lua')
local ThreatUI=dofile(base..'HARMThreatUI.lua')
local threatUI=ThreatUI.new(Threats)
local dev=GetSelf()
local sensors=get_base_data()
make_default_activity(1/30)
need_to_be_closed=false
local H={}
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<math.huge end
local function put(k,v)
    -- Keep text parameters typed as strings even for blank/unused slots.
    if type(v)=='string' and v=='' then v=' ' end
    -- Parameter storage may coerce numeric-looking strings into doubles.
    -- Never pass a numeric parameter to the native %s renderer (e.g. WP "1").
    if type(v)=='string' and tonumber(v)~=nil then v=v..string.char(194,160) end
    k='MIGTAB_'..k
    if not H[k] then H[k]=get_param_handle(k) end
    H[k]:set(v)
end
-- Initialize strings before the first render update. A numeric default passed
-- to the native %s formatter can dereference an invalid pointer and crash DCS.
for _,key in ipairs({'CLOCK','STATUS','RECEIPT','FLIGHT','STEER','WPN','TARGET','TARGETPOS',
    'MODE','EMITTER','RWRDATA','DLZ','MAPSCALE','NETSTATE','SYS','EDITTITLE','RWRSTATE','STOREL','STORER','COUNTL','COUNTR',
    'LATDISPLAY','LONDISPLAY','ELEVDISPLAY','HEADING','AOA','GLOAD','WPDISTANCE','FLTNAV','BRIGHTTEXT','RELEASE_HINT','EDITERROR'}) do put(key,'') end
put('AIRSPEED',0);put('ALTITUDE',0);put('WPCOURSE',0);put('WPAVAILABLE',0);put('VERTICALSPEED',0)
for i=1,3 do put('EDIT'..i,'') end
for side=1,2 do for row=1,5 do put('WP'..side..'_'..row,'');put('WPCOORD'..side..'_'..row,'') end end
for i=1,64 do put('MAPLABEL'..i,'') end
for i=1,16 do put('RWRLABEL'..i,'');put('RWRNUMBER'..i,0) end
for i=1,32 do put('NETLABEL'..i,'');put('NETMEMBER'..i,'');put('NETALT'..i,'');put('NETSTYLE'..i,0);put('NETDONOR'..i,0);put('NETNUMBER'..i,0) end
for i=1,2 do put('RPMTEXT'..i,'') end
for i=1,5 do put('SYSTEMVALUE'..i,'') end
for _,k in ipairs({'THREAT_CODE_TEXT','THREAT_MATCH','THREAT_ERROR','HARM_THREAT_LABEL'})do put(k,' ')end
put('THREAT_OPEN',0)
for _,k in ipairs({'UI_MAPLABEL','UI_STATUS','UI_DELETE','UI_EDITTITLE','UI_CONFIRM_TEXT'})do put(k,' ')end
put('AD_DETAIL',' ');put('XFER_LABEL','XFER');put('AD_FOCUS',0)
put('AD_STATUS','PPT / STARTING');put('AD_LEVEL',0)
for i=1,64 do put('AD_LABEL'..i,' ');put('AD_SHOW'..i,0)end
put('UI_MAPLABEL','MAP ON')
put('UI_EDITOR',0);put('UI_MAPON',1);put('UI_TOOLS',0);put('UI_CONFIRM',0)
put('ON',0)
put('HIDE',0)
put('CRUISE_PAGE',0);put('CRUISE_NAME','CRUISE MISSILE')
put('CRUISE_HEIGHT','LOW');put('CRUISE_TERMINAL','DIRECT');put('CRUISE_HINT','SELECT STATION')
put('SETTINGS_AXES',0)
for i=1,15 do put('AIRPORT_LINE'..i,' ')end
put('UI_TESTMODE',0);put('UI_LINK16',1);put('UI_LINK16LABEL','LINK16 ON');put('AIRPORT_NOTICE',0);put('AIRPORT_NOTICE_SLIDE',0);put('AIRPORT_OPEN',0);put('AIRPORT_PAGE','1 / 1')
put('BRIGHT',.50);put('DIM',1-(.50^1.8613531161467862));put('BRIGHTTEXT','50 %');put('BRIGHT_AXIS',.50);put('MAP_BRIGHT_STEP',4);put('MAP_DIM',.80);put('MAPBRIGHT',.20);put('MAPBRIGHTTEXT','20 %');put('UI_OVERLAY',1);put('UI_OVERLAYLABEL','CHART OVERLAY ON')
put('OWN_EDGE',0);put('OWN_VISIBLE',1)
for i=1,48 do put('CHART_TEXT'..i,' ');put('CHART_SHOW'..i,0)end
local route=Route.new()
local editingSide=1
local pages={2,1}
adTarget.displayHold=dofile(base..'DisplayControl.lua').new()
adTarget.terminated=false
adTarget.displayPointer=pointer
adTarget.shellPreferences=adTarget.shellPreferences or {}
local SnapshotData=dofile(base..'SnapshotData.lua')
local UI=dofile(base..'UI055.lua')
local ui={mapOn=true,tools=false,confirm=nil,keyStart=nil,keyReady=false,compass=true,keyClosing=nil}
local offsets={0,0}
local visible,power,bright,settings=true,true,.50,false
-- MiGTablet shell (lock/home screens). Optional modules: a missing or failing
-- module disables only the shell and leaves the tablet unchanged.
local shell
local function shellCall(name,...)
    if not shell then return end
    local ok,a,b=pcall(shell[name],shell,...)
    if ok then return a,b end
    shell=nil;put('SHELL_MODE',0);put('SHELL_BUTTON',0)
    if log and log.write then log.write('MIGTABLET',log.INFO,'SHELL disabled: '..tostring(a)) end
end
do
    local ok,mod=pcall(dofile,base..'Shell/Shell.lua')
    if ok and type(mod)=='table' and mod.new then
        local made,s=pcall(mod.new,put,base,{features={camera=true}})
        if made then shell=s elseif log and log.write then log.write('MIGTABLET',log.INFO,'SHELL disabled: '..tostring(s)) end
    elseif log and log.write then log.write('MIGTABLET',log.INFO,'SHELL not loaded: '..tostring(mod)) end
end
-- update() already uses Lua 5.1's maximum of 60 upvalues; it reaches the shell
-- through this global instead of a new upvalue.
MiGTabletShellCall=shellCall
local hideKeyDown=false
local nextVisibilityLog=0
local sliderReferences={}
local lastAxesOn
ui.mapBright=.20
ui.chartOverlay=true
ui.link16=true
ui.testMode=false
local gestureTime=0
local volume=.5
adTarget.displayShell=shell
adTarget.shellPreferences={volume=volume,brightness=bright,pointer=pointer}
if shell then shell.preferences=adTarget.shellPreferences end
put('VOLUMETEXT','50 %')
local scale=40
local mode='SP'
local emitter,armedDelete,held,modal=nil,nil,nil,nil
local now,lastWrite,nextState,nextRoute=0,-1,0,0
local snapshot={}
local iamLastTarget,iamRevision=nil,0
local function shortWeapon(name)
    local clean=tostring(name or ''):upper():gsub('[^%w]','')
    if clean:find('JDAMER',1,true) then return 'JDAM-ER' end
    if clean:find('FABUMBK',1,true) then return 'FAB-UMBK' end
    if clean:find('STORMSHADOW',1,true) then return 'SCALP' end
    local gbu=clean:match('GBU(%d+)')
    if gbu then return 'GBU-'..gbu end
    if clean:find('AGM88',1,true) then return 'AGM-88' end
    if clean:find('AGM84E',1,true) or clean:find('SLAM',1,true) then return 'SLAM' end
    return 'N/A'
end
local network={tracks={}}
local releasePending=false
local releaseLatched=false
local shotCount=0
local releaseDestination
local writeCommand
-- Core UI 0.6.29.3 (#28): which system a trigger press goes to. The tablet backend only while a tablet
-- weapon is there for it to release; everything else (R-73, R-60, R-60M, gun) goes to the stock trigger.
-- Backend when the tablet's selected station (3/5) still holds a tablet weapon, or when the tablet has
-- been used (a station selected or deselected) and the aircraft's own selected station holds one: the
-- stock trigger must never release a tablet weapon. Without export data it behaves as before 0.6.29.3.
-- Before 0.6.29.3 an emptied tablet station, or any deselect, kept every trigger press on the backend.
local function backendRelease(snap,priority,deselected)
    if not devices.TABLET_WEAPONS then return false end
    local stores=type(snap)=='table' and snap.stores
    if type(stores)~='table' then return deselected end
    if priority>0 and stores[priority]~=nil then return true end
    if priority>0 or deselected then
        local native=tonumber(snap.currentStation)
        return native~=nil and stores[native]~=nil
    end
    return false
end
local function releaseCommand(value)
    if value>0 and writeCommand then writeCommand() end
    local priority=tonumber(get_param_handle('MIGTAB_PRIORITY'):get()) or 0
    if value>0 then releaseDestination=backendRelease(snapshot,priority,tonumber(get_param_handle('MIGTAB_DESELECTED'):get())==1) end
    local useBackend=releaseDestination
    if value<=0 then releaseDestination=nil end
    if useBackend and type(dispatch_action)=='function' then
        dispatch_action(devices.TABLET_WEAPONS,3402,value)
        return
    end
    -- Route HOTAS input through the simulator's device command dispatcher.
    -- performClickableAction is intended for cockpit click actions.
    if type(dispatch_action)=='function' then
        dispatch_action(devices.HOTAS,hotas_commands.WEAPON_TRIGGER,value)
    else
        GetDevice(devices.HOTAS):SetCommand(hotas_commands.WEAPON_TRIGGER,value)
    end
end
local root=lfs.writedir()..'Scripts/MiGTablet/'
local status='INITIALIZING'
local receipt=''
local terrain
do local ok,t=pcall(require,'terrain'); if ok then terrain=t end end
local caucasus=adTarget.chartGeometry.name=='Caucasus'
if type(get_terrain_related_data)=='function' then
    local ok,name=pcall(get_terrain_related_data,'name')
    if ok and name then caucasus=name=='Caucasus' end
end
local function sensor(name)
    if not sensors[name] then return 0 end
    local ok,value=pcall(sensors[name])
    return ok and finite(value) and value or 0
end
local function height(x,z)
    if not terrain or not terrain.GetHeight then return nil end
    local ok,value=pcall(terrain.GetHeight,x,z)
    return ok and finite(value) and value or nil
end
local function selectedHarmPlan()
 local station=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
 local store=(snapshot.stores or {})[station]
 if store and shortWeapon(store.name)=='AGM-88'then return adTarget.plans[station],true end
 return nil,false
end
local function groundTarget()
 local plan,isHarm=selectedHarmPlan()
 if isHarm then return mode=='PB_WP'and plan or nil end
 local station=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
 if adTarget.plans[station]then return adTarget.plans[station]end
 if route.manual then return route:bombTarget(height)end
 return nil
end
local function transferWaypoint()
 local w=route.points[route.selected]
 if not w then status='SELECT WAYPOINT';return end
 local elevation=height(w.x,w.z)
 if not finite(elevation)then status='TERRAIN UNAVAILABLE';return end
 local station=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
 local _,isHarm=selectedHarmPlan()
 if isHarm and mode=='PB_WP'then
  adTarget:waypoint(station,snapshot,w,elevation,threatUI.code)
 else
  adTarget.plans[station]=nil
  route:setManualTarget({x=w.x,z=w.z,alt=elevation,alt_type='BARO',sourceWP=w.id})
 end
 status='WP '..w.id..' TRANSFERRED'
end
writeCommand=function()
    local p=groundTarget()
    local w=p
    local wp=p and p.y
    local f=io.open(root..'control.txt','w')
    if not f then return end
    local chart=scale<=10 and 2 or (caucasus and (scale<=40 and 3 or 6) or (scale<=40 and 4 or (scale<=80 and 5 or 6)))
    local nativeChart=tonumber(get_param_handle('MIGTAB_MAP_CHART'..math.min(scale,160)):get())
    if nativeChart and nativeChart>0 then chart=nativeChart end
    local mapUnits=tonumber(get_param_handle('MIGTAB_MAP_UNITS_PER_METER'):get()) or 0
    f:write(string.format('%.3f %s %.3f %.3f %.3f %d %.3f %.3f %.3f %d %d %.1f %d %.12f %d',
        now,mode,p and p.x or 0,p and p.y or 0,p and p.z or 0,p and 1 or 0,
        w and w.x or 0,wp or 0,w and w.z or 0,emitter or 0,wp~=nil and 1 or 0,scale,chart,mapUnits,tonumber(snapshot.ownID) or 0))
    local h3,t3,h5,t5=adTarget.cruise:fields()
    local station=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
    local store=(snapshot.stores or {})[station]
    local family=store and tostring(store.name):upper():gsub('[^%w]','')or ''
    family=family:find('STORMSHADOW',1,true)and 'STORM'or(adTarget.cruiseAPI.isCruise(family)and 'SLAM'or 'NONE')
    f:write(string.format(' CP1 %d %d %d %d %d %s\n',h3,t3,h5,t5,station,family))
    f:close()
end
local function geo(w)
    if type(lo_to_geo_coords)=='function' then
        local ok,lat,lon=pcall(lo_to_geo_coords,w.x,w.z)
        if type(lat)=='table' then local t=lat;lat,lon=t.lat,t.lon end
        if ok and finite(lon) and finite(lat) then return lat,lon end
    end
end
function adTarget:ownEdge(ox,oy)
    local osx,osy=UI.mapPosition(ox,oy)
    local ex,ey,ea,outside=MapCamera.edge(osx,osy)
    put('OWN_EDGE',outside and 1 or 0);put('OWN_VISIBLE',outside and 0 or 1)
    put('OWN_EDGE_X',ex);put('OWN_EDGE_Y',ey);put('OWN_EDGE_ANGLE',ea)
end
function adTarget:camera(mapOriginX,mapOriginZ,heading,mapDelta)
    local labels=ui.chartOverlay and ChartOverlay.visible(chartData,function(px,pz)return mapDelta(px-mapOriginX,pz-mapOriginZ)end,scale)or {}
    for i=1,48 do local p=labels[i]
        put('CHART_SHOW'..i,p and 1 or 0);put('CHART_TEXT'..i,p and p.label or ' ')
        put('CHART_LABELX'..i,p and p.x or 0);put('CHART_LABELY'..i,p and p.y or 0);put('CHART_KIND'..i,p and p.kind or 0)
    end
    for i,p in ipairs(self.airports)do
        local px,py=mapDelta(p.x-mapOriginX,p.z-mapOriginZ)
        put('APT_X'..i,px);put('APT_Y'..i,py);put('APT_ON'..i,self.chartGeometry.supported and 1 or 0)
        local dx,dy=mapDelta(math.cos(p.heading),math.sin(p.heading))
        -- Physical screen aspect correction yields a constant-size runway stroke.
        local angle=math.atan2(dx*.2337126*.56,dy*.1662629*.86/.74)
        put('APT_ANGLE'..i,angle)
    end
    local sx,sy=UI.mapPosition(0,0)
    local ax,ay=mapDelta(1,0);ax,ay=UI.mapPosition(ax,ay)
    local bx,by=mapDelta(0,1);bx,by=UI.mapPosition(bx,by)
    adTarget.mapView={x=mapOriginX,z=mapOriginZ,sx=sx,sy=sy,ax=ax-sx,ay=ay-sy,bx=bx-sx,by=by-sy}
    local cx,cy=mapDelta(adTarget.chartGeometry.centerX-mapOriginX,adTarget.chartGeometry.centerZ-mapOriginZ)
    put('MAP_TERRAIN',self.chartGeometry.label);put('CHART_X',cx);put('CHART_Y',cy);put('CHART_ROT',heading);put('CHART_SCALE',scale)
    -- Static mesh is already in DCS theatre coordinates. Custom projection must be implemented before enabling it.
    put('CHART_READY',self.chartGeometry.supported and not MapProjection.valid(snapshot.mapProjection) and 1 or 0)
end
function adTarget:updateAirport(now)
    local shown,slide=self.airportNotice:tick(now)
    put('AIRPORT_NOTICE',shown and 1 or 0);put('AIRPORT_NOTICE_SLIDE',slide)
    if airportOwner~=snapshot.ownID then airportSelection=nil;airportOwner=snapshot.ownID end
    if pages[1]~=5 or pages[2]~=4 then airportSelection=nil end
    local airport=airportSelection and airportCatalog[airportSelection]
    put('AIRPORT_OPEN',airport and not settings and not modal and not ui.confirm and not ui.tools and 1 or 0)
    if airport then
     local resolved=AirportInfo.resolve(airport,snapshot.airportTerrain,snapshot.airportMission,adTarget.chartGeometry.name,snapshot.ownID,now)
     local lat,lon=geo(airport);local lines=AirportInfo.lines(resolved,lat,lon)
     airportPageCount=math.max(1,math.ceil(#lines/10));airportPage=math.min(airportPage,airportPageCount)
     put('AIRPORT_PAGE',airportPage..' / '..airportPageCount)
     for i=1,10 do put('AIRPORT_LINE'..i,lines[(airportPage-1)*10+i]or ' ')end
    end
end
local function openEditor(index,weapon,adding)
    if weapon then pages[2]=1;editingSide=2 else pages[1]=5;editingSide=1 end
    local w;if weapon then w=route.manual else w=route.points[index]end
    local lat,lon
    if w then lat,lon=geo(w) end
    settings=false
    modal={side=editingSide,index=index,weapon=weapon,adding=adding,field=1,
        values={Coordinates.input(lat,'lat'),Coordinates.input(lon,'lon'),
            w and tostring(math.floor(Coordinates.feet(weapon and groundTarget() and groundTarget().y or w.alt)+.5)) or ''},fresh=true}
end
local function saveEditor()
    local lat,lon,alt=Coordinates.parse(modal.values[1],'lat'),Coordinates.parse(modal.values[2],'lon'),tonumber(modal.values[3])
    if finite(alt) then alt=Coordinates.meters(alt) end
    if not finite(lat) or not finite(lon) or not finite(alt) or math.abs(lat)>90 or math.abs(lon)>180 or alt < -500 or alt>20000 then
        status='CHECK LAT / LON / ALT';modal.error=status;return
    end
    if type(geo_to_lo_coords)~='function' then status='GEO CONVERSION UNAVAILABLE';modal.error=status;return end
    local ok,x,z=pcall(geo_to_lo_coords,lat,lon)
    if type(x)=='table' then local t=x;x,z=t.x,t.z or t.y end
    if not ok or not finite(x) or not finite(z) then status='GEO CONVERSION FAILED';modal.error=status;return end
    if modal.weapon and (math.abs(x)>10000000 or math.abs(z)>10000000) then
        status='TARGET OUTSIDE MAP';modal.error=status;return
    end
    local p={x=x,z=z,alt=alt,alt_type='BARO'}
    if modal.weapon then
        adTarget.plans[tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0]=nil
        route:setManualTarget(p)
    elseif modal.adding then
        if #route.points>=L.maxWP then status='WAYPOINT LIMIT';modal.error=status;return end
        route:select(route:add(p))
        offsets[modal.side]=math.max(0,#route.points-5)
    else route:edit(modal.index,p) end
    modal=nil; status='TARGET UPDATED';writeCommand()
end
local function legacyClick(x,y,long)
    if not visible then return end
    if L.hit(x,y,.42,.95,.58,.995) then if not modal then settings=not settings end return end
    if settings then
        if L.hit(x,y,1416/2048,797/1430,1504/2048,861/1430) then settings=false
        elseif L.hit(x,y,538/2048,970/1430,629/2048,1057/1430) then volume=math.max(0,volume-.05)
        elseif L.hit(x,y,1414/2048,970/1430,1505/2048,1057/1430) then volume=math.min(1,volume+.05)
        elseif L.hit(x,y,671/2048,970/1430,1370/2048,1057/1430) then volume=math.max(0,math.min(1,(x*2048-671)/699))
        elseif L.hit(x,y,538/2048,1201/1430,629/2048,1288/1430) then bright=math.max(.10,bright-.05)
        elseif L.hit(x,y,1414/2048,1201/1430,1505/2048,1288/1430) then bright=math.min(1,bright+.05)
        elseif L.hit(x,y,671/2048,1201/1430,1370/2048,1288/1430) then bright=math.max(.10,math.min(1,(x*2048-671)/699))
        elseif L.hit(x,y,843/2048,1320/1430,1205/2048,1385/1430) then power=not power end
        return
    end
    if not power then return end
    if threatUI.open then
        local side=x<.5 and 1 or 2
        if side==threatUI.side then threatUI:click((x-(side-1)*.5)*2,y)end
        return
    end
    if modal then
        local side=x<.5 and 1 or 2
        if side~=modal.side then
            if y<.13 then pages[side]=(pages[side]+(x% .5<.1 and -2 or 0))%6+1 end
            return
        end
        x=(x-(modal.side-1)*.5)*2
        local hit=L.editorHit(x,y)
        if not hit then return end
        if hit.id=='close' then modal=nil;return end
        if hit.id=='order_up' or hit.id=='order_down' then
            if modal.index and not modal.weapon and not modal.adding then
                modal.index=route:move(modal.index,hit.id=='order_up' and -1 or 1) or modal.index
            end
            return
        end
        if hit.field then
            modal.field=hit.field
            modal.fresh=true;return
        end
        local key=hit.id
        if key=='ENTER' then saveEditor()
        elseif key then
            local v=modal.values[modal.field]
            if modal.field<3 then
                local nextValue,errorText=Coordinates.key(v,modal.field==1 and 'lat' or 'lon',key,modal.fresh)
                if nextValue==nil then modal.error=errorText;return end
                modal.values[modal.field]=nextValue;modal.fresh=false;modal.error=nil;return
            end
            if key=='DEL' then v=v:sub(1,-2)
            elseif key=='CLR' then v=''
            elseif key=='-' then v=v:sub(1,1)=='-' and v:sub(2) or '-'..v
            else if modal.fresh then v='' end if #v<13 then v=v..key end end
            modal.values[modal.field]=v;modal.fresh=false
        end
        return
    end
    local side=x<.5 and 1 or 2
    editingSide=side
    local u=(x-(side-1)*.5)*2
    local function hit(x0,y0,x1,y1) return L.hit(u,y,x0*2,y0,x1*2,y1) end
    if hit(24/2048,61/1430,116/2048,135/1430) or hit(908/2048,61/1430,1000/2048,135/1430) then
        if u<.5 then pages[side]=(pages[side]-2)%6+1
        else pages[side]=pages[side]%6+1 end
        armedDelete=nil;return
    end
    for i=1,6 do
        if hit((i-1)/12+.005,.885,i/12-.005,.935) then pages[side]=i;return end
    end
    local page=L.pages[pages[side]]
    if page=='MAP' then
        if hit(.025,.835,.235,.88) or hit(.265,.835,.475,.88) then scale=math.max(5,math.min(320,scale*(u<.5 and .5 or 2))) end
    elseif page=='WP' then
        if hit(.018,.78,.482,.85)then
            if u<.26 then offsets[side]=math.max(0,offsets[side]-5)
            elseif u>.738 then offsets[side]=math.min(math.max(0,#route.points-5),offsets[side]+5)
            elseif #route.points>0 then
                route:select(math.max(1,math.min(#route.points,(route.selected or 1)+(u<.494 and -1 or 1))))
                offsets[side]=math.max(0,math.min(math.max(0,#route.points-5),route.selected-1))
            end
        else
            local idx=offsets[side]+math.floor((y-L.waypoints.top)/L.waypoints.step)+1
            local rowY=L.waypoints.top+(idx-offsets[side]-1)*L.waypoints.step
            if idx>offsets[side] and idx<=offsets[side]+L.waypoints.rows and route.points[idx] then
                if hit(.375,rowY,.482,rowY+L.waypoints.height) then openEditor(idx,false,false)
                elseif hit(.018,rowY,.365,rowY+L.waypoints.height) then route:select(idx);armedDelete=nil end
            end
        end
    elseif page=='WPN' then
        if hit(28/2048,174/1430,502/2048,319/1430) or hit(518/2048,174/1430,992/2048,319/1430) then
            local station=u<.5 and 3 or 5
            if devices.TABLET_WEAPONS then
                local selected=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
                local choice=adTarget.stationDisplay.tap(station,selected,snapshot.stores)
                if choice~=nil then dispatch_action(devices.TABLET_WEAPONS,3401,choice) end
            end
            return
        end
        if tonumber(get_param_handle('MIGTAB_CRUISE_PAGE'):get())==1 then
            if hit(.035,.50,.24,.58) then openEditor(nil,true,false)
            else
                local station=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
                local store=(snapshot.stores or {})[station]
                if store and (store.count or 0)>0 and adTarget.cruiseAPI.isCruise(store.name)then
                    if hit(.265,.605,.465,.660)then adTarget.cruise:cycle(station,'height')
                    elseif hit(.265,.675,.465,.730)then adTarget.cruise:cycle(station,'terminal')end
                    writeCommand()
                else status='SELECT CRUISE STATION' end
            end
            return
        end
        if snapshot.harm then
            if hit(.035,.36,.24,.49) or hit(.26,.36,.465,.49) then mode=u<.5 and 'SP' or 'PB_WP'
            elseif hit(.26,.515,.465,.565) and mode=='PB_WP' then threatUI:show(side)
            elseif (hit(.035,.58,.24,.69) or hit(.26,.58,.465,.69)) and mode=='SP' then
                local threats={}
                for _,t in ipairs(snapshot.threats or {}) do if t.id and t.id>0 then threats[#threats+1]=t end end
                if #threats>0 then
                    local index=1
                    for i,t in ipairs(threats) do if t.id==emitter then index=i end end
                    index=(index+(u<.5 and -2 or 0))%#threats+1;emitter=threats[index].id
                end
            end
        else
            if hit(30/2048,1054/1430,993/2048,1162/1430) then openEditor(nil,true,false)
            elseif hit(30/2048,401/1430,993/2048,493/1430) then status='USE XFER WP' end
        end
    elseif page=='RWR' and snapshot.harm then
        local best,bestd
        for _,t in ipairs(snapshot.threats or {}) do
            local rx,ry=L.threat(t)
            local tx=.5+rx
            local ty=L.rwr.centerY-ry
            local distance=(tx-u)^2+(ty-y)^2
            if t.id and t.id>0 and (not bestd or distance<bestd) then best,bestd=t,distance end
        end
        if best and bestd<.04 then emitter=best.id;mode='SP' end
    end
    writeCommand()
end

-- UI 0.5 adapter: geometry changes only; native release backend is untouched.
local function uiState()
 return {canDelete=modal and modal.index~=nil and not modal.adding and not modal.weapon,weaponPage=pages[2]==1,confirm=ui.confirm~=nil,settings=settings,weapon=modal and modal.weapon,editor=modal and 'coordinate'or(threatUI.open and 'threat'or nil),tools=ui.tools,power=power}
end
local function editorKey(key)
 if threatUI.open then
  threatUI:key(key)
  if key=='ENTER'and not threatUI.open then local plan=selectedHarmPlan();if plan then plan.code=threatUI.code end end
  return
 end
 if not modal then return end
 local id=key=='close'and 'close'or key
 for _,r in ipairs(L.editorControls)do if r.id==id then
  legacyClick((modal.side-1)*.5+(r.x0+r.x1)*.25,(r.y0+r.y1)/2,false);return
 end end
end
local function closeEditor()
 if not ui.keyClosing then
  ui.keyClosing=get_model_time()
  ui.closeFrom=tonumber(get_param_handle('MIGTAB_UI_KEYOFFSET'):get())or 0
  ui.keyReady=false
 end
end
local function deletePrompt()
 local w=route.points[route.selected]
 if w then ui.confirm=w;ui.tools=false end
end
local function click(x,y,long)
 if not visible then return end
 local s=uiState()
 if airportSelection and pages[1]==5 and pages[2]==4 and not settings and not s.editor and not s.confirm and not ui.tools and (x<.56 or x>1 or y<.42 or y>.955)then
  airportSelection=nil;held=nil;writeCommand();return
 end
 if airportSelection and pages[1]==5 and pages[2]==4 and not settings and not s.editor and not s.confirm and not ui.tools and x>=.56 and x<=1 and y>=.42 and y<=.955 then
  if y>=.833 and y<=.883 and x>=.60 and x<=.96 then
   local airport=airportCatalog[airportSelection]
   if #route.points>=L.maxWP then status='WAYPOINT LIMIT'
   elseif airport and finite(airport.x)and finite(airport.z)then
    local elevation=height(airport.x,airport.z)
    if finite(elevation)then
     local idx=route:add({x=airport.x,z=airport.z,alt=elevation,alt_type='BARO',name=airport.name or airport.label or 'AIRPORT'})
     if idx then route.loaded=true;route:select(idx);offsets[1]=math.max(0,idx-5);adTarget.selected=nil;airportSelection=nil;status='AIRPORT WAYPOINT ADDED'end
    else status='TERRAIN HEIGHT UNAVAILABLE'end
   else status='AIRPORT POSITION UNAVAILABLE'end
   held=nil;writeCommand();return
  end
  if y<.473 and x>=.94 then airportSelection=nil elseif y>=.89 then airportPage=math.max(1,math.min(airportPageCount,airportPage+(x<.78 and -1 or 1)))end;held=nil;return
 end
 -- Confirmation gets input priority even when an editor is still animating.
 if s.confirm and (x<.20 or x>.80 or y<.35 or y>.65)then
  ui.confirm=nil;held=nil;writeCommand();return
 end
 if settings and y>=.13 and y<=.20 then
  if x>=.03 and x<=.26 then ui.mirrorOpen=not ui.mirrorOpen;held=nil;return end
  if ui.mirrorOpen and x>=.29 and x<=.53 then ui.mirrorOriginal=not ui.mirrorOriginal;held=nil;return end
 end
 if settings and x<.56 and y>=.075 then settings=false;held=nil;writeCommand();return end
 if s.editor and not s.confirm and not ui.keyReady then return end
 local action=UI.hit(x,y,s)
 if action then
  if action=='WP_UP'or action=='WP_DOWN'then
   if modal and modal.index and not modal.weapon and not modal.adding then modal.index=route:move(modal.index,action=='WP_UP'and -1 or 1)or modal.index end
  elseif action=='WP_DELETE'then
   if modal and modal.index and not modal.weapon and not modal.adding then ui.confirm=route.points[modal.index];ui.tools=false end
  elseif action=='DELETE_NO'then ui.confirm=nil
  elseif action=='DELETE_YES'then
   if ui.confirm and ui.confirm.kind=='add' then
    local p=ui.confirm.point
    if #route.points>=L.maxWP then status='WAYPOINT LIMIT'
    else
     local elevation=height(p.x,p.z)
     if finite(elevation)then
      local idx=route:add({x=p.x,z=p.z,alt=elevation,alt_type='BARO'})
      if idx then route.loaded=true;route:select(idx);offsets[1]=math.max(0,idx-5);adTarget.selected=nil;status='WAYPOINT ADDED' end
     else status='TERRAIN HEIGHT UNAVAILABLE' end
    end
    ui.confirm=nil;writeCommand();return
   end
   for i,w in ipairs(route.points)do if w==ui.confirm then route:delete(i);break end end
   modal=nil;ui.confirm=nil;offsets[1]=math.min(offsets[1],math.max(0,#route.points-5))
  elseif action=='MAP'then ui.mapOn=not ui.mapOn
  elseif action=='TESTMODE' then ui.testMode=not ui.testMode
  elseif action=='LINK16' then ui.link16=not ui.link16
  elseif action=='OVERLAY'then ui.chartOverlay=not ui.chartOverlay
  elseif action=='RECENTER'then adTarget.pan=nil;adTarget.velocity=nil;adTarget.focus=nil;adTarget.lastTap=nil;held=nil;status='OWNSHIP CENTERED'
  elseif action=='ZOOM_IN'then if adTarget.focus then scale=adTarget.savedScale;adTarget.focus=nil;adTarget.lastTap=nil end;scale=math.max(5,scale*.5)
  elseif action=='ZOOM_OUT'then if adTarget.focus then scale=adTarget.savedScale;adTarget.focus=nil;adTarget.lastTap=nil end;scale=math.min(320,scale*2)
  elseif action=='TOOLS'then ui.tools=not ui.tools
  elseif action=='SETUP'or action=='BOTTOM_SETUP'then settings=not settings;ui.tools=false
  elseif action=='SETUP_CLOSE'then settings=false
  elseif action=='SLIDER_VOL'or action=='SLIDER_BRT'or action=='SLIDER_MAP'then
   local amount=math.max(0,math.min(1,(x-.60)/.35))
   if action=='SLIDER_VOL'then volume=amount;ui.slider='VOL' elseif action=='SLIDER_MAP'then ui.mapBright=math.max(.05,amount);ui.slider='MAP' else bright=math.max(.10,amount);ui.slider='BRT'end
   ui.sliderTime=get_model_time()
  elseif action=='VOL_MINUS'then volume=math.max(0,volume-.05)
  elseif action=='VOL_PLUS'then volume=math.min(1,volume+.05)
  elseif action=='BRT_MINUS'then bright=math.max(.10,bright-.05)
  elseif action=='BRT_PLUS'then bright=math.min(1,bright+.05)
  elseif action=='COMPASS'then ui.compass=not ui.compass
  elseif action=='WP'then pages[1]=5
  elseif action=='FLT'then pages[1]=6
  elseif action=='RWR'then pages[1]=2
  elseif action=='SYS'then pages[2]=4
  elseif action=='WPN'then pages[2]=1
  elseif action=='LIST_UP'then offsets[1]=math.max(0,offsets[1]-1)
  elseif action=='LIST_DOWN'then offsets[1]=math.min(math.max(0,#route.points-5),offsets[1]+1)
  elseif action=='CLOSE'or action=='CLOSE_KEY'then closeEditor()
  elseif action:sub(1,4)=='KEY_'then editorKey(action:sub(5))
  elseif action:sub(1,5)=='FIELD'then editorKey('field'..action:sub(6))
  elseif action=='TOOL_1'then if route.points[route.selected]then editingSide=1;openEditor(route.selected,false,false)end;ui.tools=false
  elseif action=='CANCEL_AD_SELECT'then adTarget.selected=nil;adTarget.lastTap=nil;ui.tools=false;status='AD SELECTION CANCELLED'
  elseif action=='TOOL_2'then editingSide=1;openEditor(nil,false,true);ui.tools=false
  elseif action=='TOOL_3'or action=='XFER'then
   scale=adTarget:sync(snapshot,mode,scale,tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0)
   if adTarget.selected then
    local station=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
    local selected=adTarget.selected.id
    local ok,message=adTarget:transfer(station,snapshot,height,Threats)
    local saved=adTarget.plans[station]
    local received=ok and saved and saved.sourceAD
    markerEvent(ok and received==selected and "xfer received" or "xfer incomplete",selected,received)
    status=message
    if ok and received~=selected then status='TRANSFER INCOMPLETE' end
   else transferWaypoint()end
   ui.tools=false
  elseif action=='TOOL_4'then if route.points[route.selected]then openEditor(route.selected,false,false)end;ui.tools=false
  elseif action=='TOOL_5'or action=='TOOL_6'then if route.selected then route.selected=route:move(route.selected,action=='TOOL_5'and -1 or 1)or route.selected end
  end
  writeCommand();return
 end
 if s.confirm then return end
 if ui.tools then ui.tools=false;writeCommand();return end
 if s.editor then
  -- Consume outside tap: never pass it to map/station/toolbar underneath.
  local k=UI.keypad
  local onKeys=x>=k.x0 and x<=k.x1 and y>=k.y0 and y<=k.y1
  local y0=s.weapon and .51 or(s.editor=='threat'and .455 or .08)
  local y1=s.weapon and .96 or(s.editor=='threat'and .955 or .415)
  if not onKeys and not(x>=.56 and y>=y0 and y<=y1)then closeEditor()end
  return
 end
 if s.confirm then return end
 if not power then return end
 if x<.56 and y>=UI.map.y and y<=UI.map.y+UI.map.h then
  scale=adTarget:sync(snapshot,mode,scale,tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0)
  -- Core UI 0.6.29(.1): the airport NAME has its own touch area and opens airport information
  -- directly (also when a waypoint sits on the airport); the marker itself still selects the waypoint.
  local airportIcon,iconDist=nil,.030^2
  local airportLabel,labelDist=nil,math.huge
  for i,p in ipairs(adTarget.airports)do
   if tonumber(get_param_handle('MIGTAB_APT_ON'..i):get())==1 then
    local px,py=UI.mapPosition(tonumber(get_param_handle('MIGTAB_APT_X'..i):get())or 0,tonumber(get_param_handle('MIGTAB_APT_Y'..i):get())or 0)
    local dx,dy=x-px,y-py
    local d=(dx*1.405681)^2+dy^2
    if d<iconDist then airportIcon,iconDist=i,d end
    -- RightCenter text ends .012 map units to the left of the airport icon.
    local right=px-.012*UI.map.w*2
    local width=.013*#(p.label or '')
    if width>0 and x<=right+.002 and x>=right-width-.002 and math.abs(dy)<=.013 then
     local score=dy^2+((x-right+width*.5)*.35)^2
     if score<labelDist then airportLabel,labelDist=i,score end
    end
   end
  end
  if airportLabel then
   pages[1],pages[2]=5,4
   airportPage,airportSelection,airportOwner=1,airportLabel,snapshot.ownID
   adTarget.lastTap=nil;status='AIRPORT INFORMATION';writeCommand();return
  end
  local best,bestD=nil,.026^2
  for i,w in ipairs(route.points)do
   if tonumber(get_param_handle('MIGTAB_MAPWP'..i):get())==1 then
    local px,py=UI.mapPosition(tonumber(get_param_handle('MIGTAB_MAPX'..i):get())or 0,tonumber(get_param_handle('MIGTAB_MAPY'..i):get())or 0)
    local dx,dy=(x-px)*1.405681,y-py;local ds=dx*dx+dy*dy
    if ds<bestD then best,bestD=i,ds end
   end
  end
  if best then adTarget.selected=nil;route:select(best);ui.tools=false;status='WAYPOINT SELECTED';airportSelection=nil;adTarget.lastTap=nil;writeCommand();return end
  if airportIcon then
   -- 0.6.29.1: the marker also opens airport information from any tab (it used to only show a notice).
   -- On the airport page a second tap on the same marker still clears the selection.
   if pages[1]~=5 or pages[2]~=4 then
    pages[1],pages[2]=5,4
    airportPage,airportSelection,airportOwner=1,airportIcon,snapshot.ownID
   else
    airportPage=1;airportSelection=airportSelection~=airportIcon and airportIcon or nil
   end
   status='AIRPORT INFORMATION'
   adTarget.lastTap=nil;writeCommand();return
  end
  airportSelection=nil
  local site,siteD=nil,.026^2
  if adTarget.enabled then for i,t in ipairs(adDisplayed)do
   local px,py=UI.mapPosition(tonumber(get_param_handle('MIGTAB_AD_X'..i):get())or 0,tonumber(get_param_handle('MIGTAB_AD_Y'..i):get())or 0)
   local d=((x-px)*1.405681)^2+(y-py)^2
   if d<siteD then site,siteD=t,d end
  end end
  local previousMarker=adTarget.selected and adTarget.selected.id
  local consumed,newScale=adTarget:tap(site,get_model_time(),x,y,scale,MapCamera.pick(adTarget.mapView,x,y))
  local currentMarker=adTarget.selected and adTarget.selected.id
  if previousMarker~=currentMarker then markerEvent("selection",currentMarker) end
  if newScale~=scale then adTarget.pan=nil;adTarget.velocity=nil end;scale=newScale
  if consumed then ui.tools=false;status=adTarget.focus and (scale<1 and 'MAP FOCUS / 1 KM' or 'MAP FOCUS / 5 NM') or (adTarget.selected and 'AD SELECTED / PRESS XFER' or 'AD SELECTION CANCELLED');writeCommand();return end

 else
  local view=y<.42 and UI.upper or UI.lower
  local lx,ly=UI.toLegacy(view,x,y)
  if lx then
   legacyClick(lx,ly,false)
  end
 end
 writeCommand()
end

adTarget.cancelTouch=function()
    held=nil
    local s=adTarget.displayShell;if s then s.drag=nil;s.press=nil end
end
adTarget.suspend=function()
    releaseCommand(0);releasePending=false;releaseLatched=false;held=nil
end
function SetCommand(command,value)
    if adTarget.terminated then return end
    if adTarget.displayShell and adTarget.displayShell.mode=='black'and command~=3001 then return end
    if command==3001 then
        if value>0 then
            local idx=math.floor(value*L.touchEncoding+.5)-1
            if idx>=0 and idx<L.cols*L.rows then adTarget.displayHold:press(get_model_time(),pointer())end
        else adTarget.displayHold:release()end
    end
    if shellCall('blocks',command,value) then return end
    if command==3002 then
        -- A held/repeated binding must toggle once, never blink the model.
        if value>0 and not hideKeyDown then
            visible=not visible;put('HIDE',visible and 0 or 1)
            if log and log.write then log.write('MIGTABLET',log.INFO,'VISIBILITY user='..tostring(visible)) end
        end
        hideKeyDown=value>0
    elseif command==3006 or command==3007 then
        if visible and settings and not modal and finite(value) then
            if command==3006 then volume=math.max(0,math.min(1,value))
            else bright=math.max(.10,math.min(1,value)) end
            put('VOLUME',volume);put('BRIGHT',bright)
            ui.slider=command==3006 and 'VOL'or 'BRT';ui.sliderTime=get_model_time()
        end
    elseif command==3008 or command==3009 then
        local side=command==3008 and 1 or 2
        if visible and power and not settings and not modal and pages[side]==5 and value~=0 then
            offsets[side]=math.max(0,math.min(math.max(0,#route.points-5),offsets[side]+(value>0 and -1 or 1)))
        end
    elseif command==3003 and value>0 then pages[1]=pages[1]==5 and 6 or(pages[1]==6 and 2 or 5)
    elseif command==3004 and value>0 then pages[2]=pages[2]==1 and 4 or 1
    elseif command==3005 then
        -- 0.6.29.3 (#28): an open tablet input, or a hidden or switched-off tablet, only holds back tablet
        -- weapons. A press for the stock weapons (R-73, R-60, R-60M, gun) always goes through.
        if value>0 and (ui.confirm or modal or threatUI.open or settings or not power or not visible)
            and backendRelease(snapshot,tonumber(get_param_handle('MIGTAB_PRIORITY'):get()) or 0,
                tonumber(get_param_handle('MIGTAB_DESELECTED'):get())==1) then
            status='CLOSE INPUT BEFORE RELEASE';return end
        -- Keep the original station selection and release command, with a single pulse.
        if value>0 and not releaseLatched then
            if snapshot.station then
                pcall(function() GetDevice(devices.WP):performClickableAction(weapons_commands.Burst_Mode_Knob,0) end)
            end
            writeCommand()
            releaseCommand(1)
            if log and log.write then log.write('MIGTABLET',log.INFO,'RELEASE PRESS forwarded; selected='..tostring(snapshot.station)..'; weapon='..tostring(snapshot.weapon)) end
            releasePending=snapshot.station~=nil;releaseLatched=true
        elseif value<=0 then
            releaseCommand(0)
            releasePending=false;releaseLatched=false
        end
    elseif command==3001 then
        if value>0 then
            local idx=math.floor(value*L.touchEncoding+.5)-1
            if idx>=0 and idx<L.cols*L.rows then
                local x,y=(idx%L.cols+.5)/L.cols,(math.floor(idx/L.cols)+.5)/L.rows
                do
                    local used,intent=shellCall('capture',x,y,{overlay=ui.homeCamera,keypad=not ui.homeCamera and (modal~=nil or threatUI.open or ui.keyClosing~=nil)})
                    if used then
                        held=nil;adTarget.velocity=nil
                        if intent=='camera' and visible and power then
                            ui.homeCamera=true
                            settings=false
                        elseif intent=='closeCamera' then
                            ui.homeCamera=false
                        end
                        if intent=='settings' and power then settings=true;ui.tools=false end
                        return
                    end
                end
                if ui.homeCamera then
                    local button=MirrorControls.hit(x,y)
                    if button and not held then
                        if button.command then
                            MirrorControls.adjust(button)
                        else
                            ui.mirrorOriginal=not ui.mirrorOriginal
                        end
                    end
                    held={x=x,y=y,fired=true,time=get_model_time()}
                    return
                end
                -- Repeated down messages must not restart the three-second timer.
                if held then
                    if not ui.confirm and not held.fired then return end
                    if held.x==x and held.y==y then return end
                    held=nil
                end
                local state=uiState()
                adTarget.velocity=nil
                local onMap=visible and power and not state.editor and not state.confirm
                    and not settings and not ui.tools and not UI.hit(x,y,state)
                    and x>=UI.map.x and x<UI.map.x+UI.map.w and y>=UI.map.y and y<=UI.map.y+UI.map.h
                local point=onMap and MapCamera.pick(adTarget.mapView,x,y)or nil
                local action=UI.hit(x,y,state)
                local slider=action and action:match('^SLIDER_(.+)$')
                held={x=x,y=y,time=get_model_time(),fired=not point,point=point,pointer=(point or slider)and pointer(),view=point and adTarget.mapView,slider=slider}
                held.sliderStart=slider=='VOL'and volume or(slider=='BRT'and bright or ui.mapBright)
                -- Preserve original press-time taps/double-clicks; hold/drag adds behavior later.
                click(x,y,false)
            end
        elseif held then
            held=nil
        end
    end
end
for _,c in ipairs({3001,3002,3003,3004,3005,3006,3007,3008,3009}) do dev:listen_command(c) end
function post_initialize()
    put('HIDE',0)
put('CRUISE_PAGE',0);put('CRUISE_NAME','CRUISE MISSILE');put('BRIGHT',bright)
    route:load(get_mission_route or function() return nil end)
    status=route.loaded and 'READY' or 'WAITING FOR MISSION ROUTE'
end
local function ftime(t)
    t=math.floor(t)%86400
    return string.format('%02d:%02d:%02d',math.floor(t/3600),math.floor(t/60)%60,t%60)
end
local function updateMapGesture()
    local dt=math.max(0,math.min(.1,now-gestureTime));gestureTime=now
    if held and held.slider and settings then
        local m=pointer()
        if m and m.down==1 and held.pointer then
            local value=math.max(held.slider=='VOL'and 0 or(held.slider=='BRT'and .10 or .05),math.min(1,held.sliderStart+(m.x-held.pointer.x)/m.w*2/.35))
            if held.slider=='VOL'then volume=value elseif held.slider=='BRT'then bright=value else ui.mapBright=value end
            ui.slider=held.slider;ui.sliderTime=now
        elseif m and m.down==0 then held=nil end
        return
    end
    if not held and adTarget.pan and adTarget.velocity then
        if not visible or not power or settings or modal or ui.confirm then adTarget.velocity=nil
        else
            local v=adTarget.velocity;local fade=math.exp(-7*dt)
            adTarget.pan.x=adTarget.pan.x+v.x*(1-fade)/7
            adTarget.pan.z=adTarget.pan.z+v.z*(1-fade)/7
            v.x=v.x*fade;v.z=v.z*fade
            if math.abs(v.x)+math.abs(v.z)<scale*1852*.002 then adTarget.velocity=nil end
        end
    end
    -- DCS can omit the release message after a popup replaces the pressed area.
    -- Retire completed presses independently so they cannot swallow new clicks.
    if held and held.fired and not held.moved then
        local m=pointer()
        if m and m.down==0 then held=nil end
    end
    if held and held.point and (not held.fired or held.moved)then
        if not visible or not power or settings or modal or threatUI.open or ui.confirm or ui.tools then held=nil
        else
            local m=pointer()
            if held.pointer and not m then held=nil
            elseif m and m.down==0 then
                held=nil
            elseif m then
                local focus=MapGesture.motion(held,m,scale)
                if held.moved then held.fired=true end
                if focus then
                    local previous=held.lastFocus or {x=held.view.x,z=held.view.z}
                    local elapsed=math.max(.016,now-(held.lastMove or held.time))
                    adTarget.velocity={x=(focus.x-previous.x)/elapsed,z=(focus.z-previous.z)/elapsed}
                    held.lastFocus=focus;held.lastMove=now
                    adTarget.pan=focus;adTarget.lastTap=nil;status='MAP PAN'
                end
            end
        end
    end
    if held and not held.fired then
        if not visible or not power or settings or modal or threatUI.open or ui.confirm or ui.tools or now<held.time then
            held.fired=true
        elseif now-held.time>=3 then
            ui.confirm={kind='add',point=held.point};ui.tools=false;held=nil
        end
    end
end
adTarget.nextStopCheck=0
do local f=io.open(root..'tablet-stop.txt','w');if f then f:close()end end
function update()
    local tick=get_model_time()
    if not adTarget.terminated and tick>=adTarget.nextStopCheck then
        adTarget.nextStopCheck=tick+.2
        local f=io.open(root..'tablet-stop.txt','r')
        if f then local reason=f:read('*l');f:close();if reason=='ejection'then
            adTarget.terminated=true;visible=false;power=false;adTarget.displayHold:release();adTarget.suspend()
            if adTarget.displayShell and adTarget.displayShell.shutdown then adTarget.displayShell:shutdown(true)end
            put('ON',0);put('HIDE',1)
        end end
    end
    if adTarget.terminated then return end
    if adTarget.displayHold:update(tick,visible,power,adTarget.displayPointer())then
        adTarget.cancelTouch()
        bright=.5;adTarget.shellPreferences.brightness=.5;adTarget.shellPreferences.brightnessRequest=nil
        put('BRIGHT',.5);put('DIM',1-(.5^1.8613531161467862));put('BRIGHTTEXT','50 %');put('BRIGHT_AXIS',.5)
    end
    if adTarget.shellPreferences.volumeRequest~=nil then
        volume=math.max(0,math.min(1,adTarget.shellPreferences.volumeRequest));adTarget.shellPreferences.volumeRequest=nil
    end
    if adTarget.shellPreferences.brightnessRequest~=nil then
        bright=math.max(.05,math.min(1,adTarget.shellPreferences.brightnessRequest));adTarget.shellPreferences.brightnessRequest=nil
    end
    adTarget.shellPreferences.volume=volume;adTarget.shellPreferences.brightness=bright
    MiGTabletShellCall('update',visible,power,type(get_absolute_model_time)=='function' and get_absolute_model_time() or get_model_time(),get_model_time(),{overlay=ui.homeCamera,keypad=not ui.homeCamera and (modal~=nil or threatUI.open or ui.keyClosing~=nil)})
    if adTarget.displayShell and adTarget.displayShell.mode=='black'then
        if not adTarget.suspended then adTarget.suspend();adTarget.suspended=true end
        put('ON',visible and power and 1 or 0);return
    end
    adTarget.suspended=false
    now=get_model_time()
    local shotFile=io.open(root..'shots.txt','r')
    if shotFile then
        local count=tonumber(shotFile:read('*l')) or 0;shotFile:close()
        if releasePending and count>shotCount then
            releaseCommand(0)
            releasePending=false
        end
        shotCount=count
        put('WORLD_SHOTS',count)
    end
    updateMapGesture()
    if not route.loaded and now>=nextRoute then
        route:load(get_mission_route or function() return nil end);nextRoute=now+1
        if route.loaded then status='READY' end
    end
    if now>=nextState then
        local ok,s=pcall(SnapshotData.read,root..'runtime.lua')
        if ok and type(s)=='table' and math.abs(now-(s.time or -100))<2 then snapshot=s else snapshot={} end
        local f=io.open(root..'receipt.txt','r')
        if f then receipt=f:read('*l') or '';f:close() end
        nextState=now+.2
        local newest
        for slot=0,1 do
            local okL16,frame=pcall(SnapshotData.read,root..'link16.'..slot..'.lua')
            if okL16 and type(frame)=='table' and frame.ownID==snapshot.ownID and finite(frame.time)
              and finite(frame.sequence) and (not newest or frame.time>newest.time or (frame.time==newest.time and frame.sequence>newest.sequence)) then newest=frame end
        end
        link16Frame=Link16Raw.convert(newest,geo_to_lo_coords)
        local okAD,plannedAD=pcall(SnapshotData.read,root..'planned-ad.lua')
        snapshot.plannedAD=okAD and plannedAD or nil
        local okNet,net=pcall(SnapshotData.read,root..'network.lua')
        if okNet and type(net)=='table' and math.abs(now-(net.time or -100))<3 then network=net
        else network={tracks={}} end
        if not snapshot.rwrAvailable and network.rwrAvailable then
            snapshot.threats=network.threats or {}
            snapshot.rwrAvailable=true
        end
    end
    -- Legacy network.lua remains available only for its separate RWR fallback.
    adTarget:updateAirport(now)
    network.tracks=link16:update(link16Frame,now,snapshot.ownID)
    local okPosition,x,alt,z=pcall(sensors.getSelfCoordinates)
    if not okPosition then x,alt,z=0,0,0 end
    x,alt,z=x or 0,alt or 0,z or 0
    scale=adTarget:sync(snapshot,mode,scale,tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0)
    local center=adTarget.pan or adTarget.focus
    local mapOriginX=center and center.x or x
    local mapOriginZ=center and center.z or z
    put('AD_FOCUS',adTarget.focus and 1 or 0)
    local heading=(2*math.pi-sensor('getHeading'))%(2*math.pi)
    local function mapDelta(north,east)
        local horizontal,vertical=MapProjection.headingUp(snapshot.mapProjection,north,east,heading)
        return horizontal/(scale*1852)*L.map.xFactor,vertical/(scale*1852)*L.map.yFactor
    end
    adTarget:camera(mapOriginX,mapOriginZ,heading,mapDelta)
    local function mapHeading(h)
        return MapProjection.heading(snapshot.mapProjection,h)-MapProjection.heading(snapshot.mapProjection,heading)
    end
    -- HDD-style compass data uses the same heading-up transform as tracks.
    for mark=0,71 do
        local a=math.rad(mark*5)
        local hx,hy=MapProjection.headingUp(nil,math.cos(a),math.sin(a),heading)
        put('COMPASSX'..mark,hx*.235);put('COMPASSY'..mark,hy*.235*.2337126/.1662629)
        put('COMPASSANGLE'..mark,math.atan2(hx,hy))
    end
    local chosen=tonumber(get_param_handle('MIGTAB_PRIORITY'):get()) or 0
    -- Core UI 0.6.29.3 (#28): drop the tablet station once its last weapon is gone (released or
    -- jettisoned), so an empty station no longer stays selected. Fresh export data only: the weapon
    -- must have been seen on the selected station, then be missing in two snapshots in a row.
    do
        local w=adTarget.emptyWatch or {};adTarget.emptyWatch=w
        if w.snapshot~=snapshot then
            w.snapshot=snapshot
            local stores=snapshot.stores
            if chosen<=0 then w.station=nil
            elseif type(stores)=='table' then
                if stores[chosen] then w.station,w.missing=chosen,0
                elseif w.station==chosen then
                    w.missing=(w.missing or 0)+1
                    if w.missing>=2 and devices.TABLET_WEAPONS and type(dispatch_action)=='function' then
                        w.station=nil
                        dispatch_action(devices.TABLET_WEAPONS,3401,0)
                        status='STATION '..chosen..' EMPTY / DESELECTED'
                        if log and log.write then log.write('MIGTABLET',log.INFO,'STATION '..chosen..' empty: deselected') end
                    end
                end
            end
        end
    end
    local chosenStore=(snapshot.stores or {})[chosen]
    put('CCRP',chosenStore and shortWeapon(chosenStore.name):find('GBU',1,true) and 1 or 0)
    for level=1,4 do put('WSTYPE'..level,chosenStore and chosenStore.wsType and chosenStore.wsType[level] or 0) end
    if chosenStore then snapshot.harm=shortWeapon(chosenStore.name)=='AGM-88' end
    local wp=route.points[route.selected]
    -- avSimpleRWR publishes the same native slots used by the F4 modernization.
    local detected=ReceiverContacts.read(function(slot,field)
        return get_param_handle(string.format('RWR_CONTACT_%02d_%s',slot,field)):get()
    end)
    adTarget.rwrSource.apply(snapshot,adTarget.modernRwr,
        get_param_handle('MIGRWR_RWR_POWERED'):get()>.5,
        get_param_handle('MIGRWR_SEARCH'):get()>.5,detected)
    if adTarget.modernRwr and emitter and not adTarget.rwrSource.selected(snapshot,emitter) then emitter=nil end
    if not snapshot.nativeRwrAvailable and #detected>0 then
        snapshot.threats=detected;snapshot.rwrAvailable=true
        snapshot.launch=false;snapshot.lock=false
        for _,t in ipairs(detected) do
            if t.signal=='missile_radio_guided' then snapshot.launch=true end
            if t.signal=='lock' then snapshot.lock=true end
        end
    end
    if not snapshot.nativeRwrStatus and #(snapshot.threats or {})==0 and type(get_cockpit_draw_argument_value)=='function' then
        local original=Spo15.read(get_cockpit_draw_argument_value)
        if #original>0 then
            snapshot.threats=original;snapshot.rwrAvailable=true;snapshot.lock=false
            for _,contact in ipairs(original) do if contact.signal=='lock' then snapshot.lock=true end end
        end
    end
    if snapshot.nativeRwrAvailable then put('RWR_POWERED',snapshot.nativeRwrPowered and 1 or 0) end
    for _,threat in ipairs(snapshot.threats or {}) do
        local label=tostring(threat.label or '')
        local number=tonumber(label)
        if label=='' or #label>3 or (number and (number<0 or number>999 or number%1~=0)) then
            threat.label=ReceiverContacts.label(label)
        else threat.label=label:upper() end
    end
    local ad,statusAD,levelAD=AirDefense.update(snapshot,now,Threats,mapOriginX,mapOriginZ)
    adDisplayed=ad
    local ox,oy=mapDelta(x-mapOriginX,z-mapOriginZ)
    put('MAP_OWN_X',ox);put('MAP_OWN_Y',oy)
    adTarget:ownEdge(ox,oy)
    local selected=adTarget.selected
    local station=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
    put('XFER_LABEL','XFER')
    local slat,slon
    if selected then slat,slon=geo(selected)end
    put('AD_DETAIL',selected and ('PREPLANNED '..selected.label..' / '..Coordinates.dmm(slat,'lat')..' '..Coordinates.dmm(slon,'lon')..string.format(' / %.1f NM',math.sqrt((selected.x-x)^2+(selected.z-z)^2)/1852))or ' ')
    put('AD_STATUS',statusAD);put('AD_LEVEL',levelAD)
    for i=1,64 do
        local t=ad[i]
        put('AD_SHOW'..i,t and 1 or 0)
        put('AD_SELECTED'..i,t and adTarget.selected and t.id==adTarget.selected.id and 1 or 0)
        local ax,ay=mapDelta(t and t.x-mapOriginX or 0,t and t.z-mapOriginZ or 0)
        put('AD_X'..i,ax);put('AD_Y'..i,ay)
        local inside=t and t.radius and (t.x-x)^2+(t.z-z)^2<=t.radius^2
        put('AD_LEVEL'..i,t and (inside and 2 or 1) or 0)
        put('AD_RING'..i,t and t.radius and 1 or 0)
        put('AD_LABEL'..i,t and (t.symbol or 'U') or ' ')
        -- Project each perimeter point through the same transform as the site.
        -- Performance: a ring is a circle, so it only changes with radius and zoom. Recalculate it then,
        -- and every 30 minutes. (A custom map projection would turn it into a heading-dependent ellipse.)
        if t and t.radius then
            local rings=adTarget.ringCache or {};adTarget.ringCache=rings
            local c=rings[i]
            if not c or c.radius~=t.radius or c.scale~=scale or now<c.time or now-c.time>=1800
                or MapProjection.valid(snapshot.mapProjection) then
                rings[i]={radius=t.radius,scale=scale,time=now}
                for point=0,64 do
                    local a=point*2*math.pi/64
                    local rx,ry=mapDelta(math.cos(a)*t.radius,math.sin(a)*t.radius)
                    put('AD_RX'..i..'_'..point,rx);put('AD_RY'..i..'_'..point,ry)
                end
            end
        end
    end
    local bearing=wp and math.atan2(wp.z-z,wp.x-x)%(2*math.pi) or 0
    local distance=wp and math.sqrt((wp.x-x)^2+(wp.z-z)^2)/1852 or 0
    local correction=(math.deg(bearing-heading)+180)%360-180
    put('CLOCK',ftime(type(get_absolute_model_time)=='function' and get_absolute_model_time() or now))
    if not (settings and visible and power) then ui.mirrorOpen=false end
    if not visible or not power or not adTarget.displayShell or adTarget.displayShell.mode~='app' then ui.homeCamera=false end
    put('HOME_CAMERA',ui.homeCamera and 1 or 0)
    put('TEST_CAM',ui.mirrorOpen and 1 or 0);put('TEST_CAM_ORIG',ui.mirrorOriginal and 1 or 0)
    put('BRIGHT',bright);put('DIM',1-(bright^1.8613531161467862));put('ON',visible and power and 1 or 0);put('SETUP',settings and 1 or 0)
    put('HIDE',visible and 0 or 1)
    local axesOn=false -- old model slider bounds no longer match this layout
    put('SETTINGS_AXES',axesOn and 1 or 0)
    put('VOLUME_AXIS',volume);put('BRIGHT_AXIS',bright)
    if lastAxesOn~=axesOn and type(get_clickable_element_reference)=='function' then
        for _,name in ipairs({'MIGTAB_VOLUME','MIGTAB_BRIGHT'}) do
            if not sliderReferences[name] then
                local ok,ref=pcall(get_clickable_element_reference,name)
                if ok then sliderReferences[name]=ref end
            end
            local ref=sliderReferences[name]
            if ref and type(ref.hide)=='function' then pcall(ref.hide,ref,not axesOn) end
        end
        lastAxesOn=axesOn
    end
    if now>=nextVisibilityLog then
        nextVisibilityLog=now+5
        local argument='unavailable'
        if type(get_cockpit_draw_argument_value)=='function' then
            local ok,v=pcall(get_cockpit_draw_argument_value,970);if ok then argument=tostring(v) end
        end
        if log and log.write then log.write('MIGTABLET',log.INFO,'VISIBILITY requested='..tostring(visible)..' arg970='..argument) end
    end
    put('BRIGHTTEXT',string.format('%.0f %%',bright*100))
    put('VOLUME',volume);put('VOLUMETEXT',string.format('%.0f %%',volume*100))
    put('THREAT_OPEN',threatUI.open and 1 or 0);put('THREAT_OFFSET',threatUI.side-1)
    put('THREAT_CODE_TEXT','CODE '..(threatUI.draft~='' and threatUI.draft or '---'))
    local draftEntry=Threats.get(tonumber(threatUI.draft))
    put('THREAT_MATCH',draftEntry and draftEntry.label or 'ENTER SUPPORTED CODE')
    put('THREAT_ERROR',threatUI.error)
    local stationPlan=selectedHarmPlan()
    local effectiveCode=stationPlan and stationPlan.code or threatUI.code
    local threatTypes=(snapshot.harmThreatTypes or {})[effectiveCode] or {}
    local threatEntry=Threats.get(effectiveCode)
    put('HARM_THREAT_LABEL',threatEntry and ('CODE '..effectiveCode..(#threatTypes>0 and ' / TYPE READY' or ' / RESOLVING')) or 'PB: SET THREAT CODE')
    put('HARM_THREAT_CODE',effectiveCode);put('HARM_THREAT_COUNT',#threatTypes)
    put('HARM_THREAT_READY',not threatUI.open and threatEntry and #threatTypes>0 and 1 or 0)
    for i=1,5 do for level=1,4 do put('HARM_THREAT_'..i..'_'..level,(threatTypes[i] or {})[level] or 0)end end
    put('MODAL',modal and 1 or 0)
    put('EDITFIELD',modal and modal.field or 0)
    put('EDITERROR',modal and modal.error or ' ')
    put('EDITOFFSET',modal and modal.side-1 or 0)
    put('EDITREORDER',modal and modal.index and not modal.weapon and not modal.adding and 1 or 0)
    for side=1,2 do put('EDITING'..side,((modal and modal.side==side)or(threatUI.open and threatUI.side==side))and 1 or 0)end
    put('STATUS',status);put('RECEIPT',receipt:sub(1,72))
    put('ADIROLL',sensor('getRoll'))
    -- A stencil clips sky, earth and ladder to the fixed attitude circle.
    put('ADIPITCH',-math.max(-.65,math.min(.65,math.deg(sensor('getPitch'))*52/1430/5)))
    put('HEADING',string.format('%03d',math.deg(heading)))
    local ias=snapshot.airdata and snapshot.airdata.ias_mps
    if not finite(ias) or ias<0 then ias=sensor('getIndicatedAirSpeed') end
    put('AIRSPEED',adTarget.navigation.speed(ias))
    put('VERTICALSPEED',sensor('getVerticalVelocity')*196.8504)
    put('ALTITUDE',alt*3.28084)
    put('AOA',string.format('A%.1f',math.deg(sensor('getAngleOfAttack'))))
    put('ADI_AOA',string.format('AOA %.1f',math.deg(sensor('getAngleOfAttack'))))
    put('GLOAD',string.format('%.1f G',sensor('getVerticalAcceleration')))
    put('WPDISTANCE',wp and string.format('WP %s / %.1f NM',tostring(wp.id),distance)or 'NO WAYPOINT')
    put('FLTNAV',wp and ('WP '..wp.id) or 'NO WAYPOINT')
    put('FLIGHT',string.format('HDG %03d   IAS %03d KT\nALT %05d FT   AOA %.1f\nM %.2f   V/S %+05d FPM',
        math.deg(heading),ias*1.943844,alt*3.28084,
        math.deg(sensor('getAngleOfAttack')),sensor('getMachNumber'),sensor('getVerticalVelocity')*196.8504))
    put('WPCOURSE',math.floor(math.deg(bearing)+.5)%360)
    put('WPAVAILABLE',wp and 1 or 0)
    put('WPN',snapshot.weapon or 'NO ADDED WEAPON')
    put('HARM',snapshot.harm and 1 or 0)
    local selectedStation=tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0
    local emptyStation=adTarget.stationDisplay.update(snapshot,selectedStation,shortWeapon,put)
    local mismatch=emptyStation and (emptyStation..' native='..tostring(snapshot.currentStation or 'unknown'))
    if mismatch~=adTarget.emptyStationReport then
        adTarget.emptyStationReport=mismatch
        if mismatch and log and log.write then log.write('MIGTABLET',log.INFO,'TABLET EMPTY selection='..mismatch) end
    end
    local selectedStore=(snapshot.stores or {})[selectedStation]
    local cruiseNames={SLAM='AGM-84E SLAM',SCALP='SCALP'}
    local function cruiseName(store)
        if not store or (store.count or 0)<1 then return nil end
        return cruiseNames[shortWeapon(store.name)]
    end
    local cruiseTitle=cruiseName(selectedStore)
    if not selectedStore then
        for _,station in ipairs({3,5})do
            local title=cruiseName((snapshot.stores or {})[station])
            if title then
                if cruiseTitle and cruiseTitle~=title then cruiseTitle='CRUISE MISSILE';break end
                cruiseTitle=title
            end
        end
    end
    put('CRUISE_PAGE',cruiseTitle and 1 or 0)
    put('CRUISE_NAME',cruiseTitle or 'CRUISE MISSILE')
    local profile=adTarget.cruise:get(selectedStation)
    local editable=profile and cruiseName(selectedStore)
    put('CRUISE_HEIGHT',editable and adTarget.cruiseAPI.labels[profile.height]or '--')
    put('CRUISE_TERMINAL',editable and adTarget.cruiseAPI.terminals[profile.terminal+1]or '--')
    put('CRUISE_HINT',editable and ('STA '..selectedStation..' / '..adTarget.cruiseAPI.height(profile.height,shortWeapon(selectedStore.name)=='SLAM'and 'SLAM'or 'STORM')..' M')or 'SELECT STATION')
    put('LAUNCH',snapshot.launch and math.floor(now*4)%2 or 0)
    audio:update(now,snapshot.threats,visible and power and not adTarget.modernRwr,volume)
    put('RWRSTATE',(tonumber(get_param_handle('MIGTAB_RWR_POWERED'):get()) or 0)>.5 and ' ' or 'RWR OFF')
    put('TARGET',route.manual and (route.manual.sourceWP and ('XFER WP '..route.manual.sourceWP)or'PP / MAN')or'NO TARGET / XFER WP')
    local plan,isHarm=selectedHarmPlan()
    local target=route.manual;if isHarm then target=plan
    else
        target=adTarget.plans[tonumber(get_param_handle('MIGTAB_PRIORITY'):get())or 0]or target
        if target and target.sourceAD then put('TARGET','PPT '..target.label)end
    end
    if isHarm then put('TARGET',plan and (plan.sourceAD and ('PPT '..plan.label)or('XFER WP '..tostring(plan.sourceWP)))or 'NO TARGET / XFER')end
    local lat,lon
    if target then lat,lon=geo(target) end
    adTarget.navigation.publish(put,L.clipLeg,mapDelta,x,z,mapOriginX,mapOriginZ,wp,target)
    local point=groundTarget()
    local priority=tonumber(get_param_handle('MIGTAB_PRIORITY'):get()) or 0
    local releaseState=tostring(get_param_handle('MIGTAB_RELEASE_STATUS'):get() or ''):gsub('^%s+','')
    local hints={master_safe='MASTER ARM SAFE',weapon_power_off='WEAPON POWER OFF',
        target_not_ready='SET TARGET',no_station='SELECT STATION',station_deselected='SELECT STATION',empty_station='STATION EMPTY',
        no_project_weapon='NO ADDED WEAPON',single_release_confirmed='RELEASED',
        waiting_for_weapon_event='VERIFYING SEPARATION',weapon_event_missing='RELEASE NOT VERIFIED',
        waiting_for_release='WAITING FOR RELEASE',release_pending='WAITING FOR RELEASE',
        station_requested=' ',ready=' '}
    local backendReady=tonumber(get_param_handle('MIGTAB_BACKEND_READY'):get())==1
    put('RELEASE_HINT',devices.TABLET_WEAPONS and not backendReady and 'WEAPONS UNAVAILABLE' or
        (releaseState:find('harm_pb_SET_THREAT_CODE_OR_WAIT_FOR_TYPE',1,true) and 'DATA INCOMPLETE') or
        (releaseState:find('launch_error:',1,true) and 'RELEASE ERROR') or
        hints[releaseState] or ' ')
    local owned=type(snapshot.ownID)=='number' and snapshot.ownID>0
    put('TARGET_VALID',(priority==3 or priority==5) and owned and (snapshot.harm and ((mode=='SP' and emitter~=nil and emitter>0) or (mode=='PB_WP' and point~=nil)) or (not snapshot.harm and point~=nil)) and 1 or 0)
    put('TARGET_STATION',priority)
    put('TARGETPOS',lat and lon and string.format('LAT %+.5f   LON %+.5f\nELEV %.0f FT MSL',lat,lon,Coordinates.feet(point and point.y or 0)) or 'NO TARGET COORDINATES')
    put('LATDISPLAY',Coordinates.dmm(lat,'lat'));put('LONDISPLAY',Coordinates.dmm(lon,'lon'))
    put('ELEVDISPLAY',point and string.format('%.0f FT MSL',Coordinates.feet(point.y)) or 'Not set')
    put('MODE',mode=='SP' and 'SP  /  EMITTER' or 'PB WP  /  WAYPOINT')
    put('SP',mode=='SP' and 1 or 0)
    local selectedSignal
    if not snapshot.nativeRwrStatus and #(snapshot.threats or {})==0 and type(get_cockpit_draw_argument_value)=='function' then
        local original=Spo15.read(get_cockpit_draw_argument_value)
        if #original>0 then
            snapshot.threats=original;snapshot.rwrAvailable=true;snapshot.lock=false
            for _,contact in ipairs(original) do if contact.signal=='lock' then snapshot.lock=true end end
        end
    end
    if snapshot.nativeRwrAvailable then put('RWR_POWERED',snapshot.nativeRwrPowered and 1 or 0) end
    for _,threat in ipairs(snapshot.threats or {}) do if threat.id==emitter then selectedSignal=threat.label end end
    put('EMITTER',emitter and (selectedSignal and ('SIGNAL / '..selectedSignal) or 'SIGNAL MEMORY') or
        ((#(snapshot.threats or {})==0) and 'No signal sources' or 'Select source'))
    put('RWRDATA',snapshot.rwrAvailable and ('EMIT '..#(snapshot.threats or {})) or
        ((tonumber(get_param_handle('MIGTAB_RWR_POWERED'):get()) or 0)>.5 and 'NO EMIT' or 'RWR OFF'))
    put('NATIVE_STATION',tonumber(snapshot.currentStation) or 0)
    local impact=point
    if snapshot.harm then
        if mode=='PB_WP' then impact=point
        else impact=snapshot.selectedEmitter and snapshot.selectedEmitter.id==emitter and snapshot.selectedEmitter or nil end
    end
    local targetDistance=impact and math.sqrt((impact.x-x)^2+(impact.z-z)^2) or 0
    put('TARGET_RANGE',targetDistance)
    put('TARGET_GROUND_Y',impact and impact.y or 0)
    -- v0.4: publish complete coordinate state to the local native release backend.
    put('TARGET_X',impact and impact.x or 0);put('TARGET_Y',impact and impact.y or 0);put('TARGET_Z',impact and impact.z or 0)
    local targetKey=impact and string.format('%.3f/%.3f/%.3f',impact.x,impact.y,impact.z) or ''
    if targetKey~=iamLastTarget then iamLastTarget=targetKey;iamRevision=iamRevision+1 end
    put('TARGET_REV',iamRevision);put('TARGET_STAMP',now)
    -- Only the explicitly selected emitter currently present in the RWR list.
    local emitterListed=false
    for _,contact in ipairs(snapshot.threats or {}) do
        if finite(contact.id) and contact.id==emitter then emitterListed=true;break end
    end
    local emitterPoint=impact and impact.id==emitter and finite(impact.x) and finite(impact.y) and finite(impact.z)
    if adTarget.modernRwr then emitterPoint=emitterPoint and adTarget.rwrSource.identity(snapshot,emitter,impact) end
    put('HARM_SP',snapshot.harm and mode=='SP' and 1 or 0)
    put('HARM_PB',snapshot.harm and mode=='PB_WP' and 1 or 0)
    put('HARM_EMITTER_ID',finite(emitter) and emitter or 0)
    put('HARM_EMITTER_VALID',snapshot.harm and mode=='SP' and emitterListed and emitterPoint and snapshot.nativeRwrPowered~=false and 1 or 0)
    put('HARM_EMITTER_STAMP',tonumber(snapshot.time) or -100)


    local envelope=tonumber(get_param_handle('MIGTAB_DLZ_AVAILABLE'):get())==1 and
        WeaponEnvelope.current(tonumber(get_param_handle('MIGTAB_DLZ_MIN'):get()),tonumber(get_param_handle('MIGTAB_DLZ_MAX'):get()),
          tonumber(get_param_handle('MIGTAB_DLZ_STATION'):get()),tonumber(get_param_handle('MIGTAB_DLZ_REV'):get()),
          tonumber(get_param_handle('MIGTAB_DLZ_STAMP'):get()),tonumber(get_param_handle('MIGTAB_PRIORITY'):get()),iamRevision,now)or nil
    envelope=impact and WeaponEnvelope.ground(envelope,alt-impact.y) or nil
    local bomb
    if impact and tonumber(get_param_handle('MIGTAB_BOMB_AVAILABLE'):get())==1 and tonumber(get_param_handle('MIGTAB_BOMB_STATION'):get())==tonumber(get_param_handle('MIGTAB_PRIORITY'):get()) and tonumber(get_param_handle('MIGTAB_BOMB_REV'):get())==iamRevision then
        local solution={}
        for _,field in ipairs({'x','z','range','time','vx','vz'}) do solution[field]=tonumber(get_param_handle('MIGTAB_BOMB_'..field:upper()):get()) or 0 end
        bomb=Bombing.cue(solution,impact,1/30)
    end
    if not envelope and not bomb and impact and chosenStore and shortWeapon(chosenStore.name)=='FAB-UMBK'then envelope=adTarget.fabEstimate.read(alt,alt-impact.y,sensor('getMachNumber'))end
    local envelopeReady=(envelope~=nil or bomb~=nil) and impact~=nil
    put('DLZ_READY',envelopeReady and 1 or 0)
    put('DLZ_MIN_TEXT',envelope and string.format('MIN %.1f NM',envelope.minimum/1852)or 'MIN --')
    put('DLZ_MAX_TEXT',envelope and string.format('MAX %.1f NM',envelope.maximum/1852)or 'MAX --')

    put('DLZ_RMIN',envelope and impact and envelope.minimum/(scale*1852)*L.map.xFactor or 0)
    put('DLZ_RMAX',envelopeReady and (bomb and bomb.range or envelope.maximum)/(scale*1852)*L.map.xFactor or 0)
    put('MAP_TARGET',impact and 1 or 0)
    local targetX,targetY=mapDelta(impact and impact.x-mapOriginX or 0,impact and impact.z-mapOriginZ or 0)
    put('MAP_TARGET_X',targetX);put('MAP_TARGET_Y',targetY)
    local inRange=bomb and bomb.inRange or (not bomb and envelopeReady and WeaponEnvelope.contains(envelope,targetDistance))
    put('IN_RANGE',inRange and 1 or 0)
    put('DLZ_LABEL',envelope and envelope.source=='FAB_EST_TABLE'and 'FAB-UMBK / EST' or isHarm and envelopeReady and ('HARM / '..(inRange and 'IN RNG' or 'OUT OF RNG'))or (chosenStore and shortWeapon(chosenStore.name)=='FAB-UMBK' and bomb and 'FAB-UMBK / RELEASE CUE' or ''))
    put('DLZ',envelope and envelope.source=='FAB_EST_TABLE'and('EST '..(inRange and 'IN RNG'or'OUT OF RNG'))or not chosenStore and '' or bomb and (inRange and 'IN RNG' or string.format('TTR %+.1f S',bomb.timeToRelease)) or
        (envelopeReady and (inRange and 'IN RNG' or 'OUT OF RNG') or 'NO SOLN'))
    put('MAPSCALE',scale<1 and '1 KM' or (tostring(scale)..' NM'))
    local hx,hy=MapProjection.project(snapshot.mapProjection,math.cos(heading),math.sin(heading))
    put('MAPROTATION',math.atan2(hx,hy))
    put('MAPHDG',0)
    put('NETSTATE',link16.status)
    put('SYS',string.format('FUEL %.0f KG\nRPM L %.0f %%   R %.0f %%\nHYD / ELEC: NO DATA',sensor('getTotalFuelWeight'),sensor('getEngineLeftRPM'),sensor('getEngineRightRPM')))
    for i,getter in ipairs({'getEngineLeftRPM','getEngineRightRPM'}) do
        local key=i==1 and 'left' or 'right'
        local rpm=snapshot.engine and snapshot.engine.RPM and snapshot.engine.RPM[key] or sensor(getter)
        put('RPM'..i,rpm);put('RPMTEXT'..i,string.format('%.1f %%',rpm))
    end
    -- The FC export currently returns fractional fuel, not kilograms, and zero
    -- hydraulic placeholders. Use the native cockpit fuel gauge calibration.
    local fuel
    if type(get_cockpit_draw_argument_value)=='function' then
        local ok,v=pcall(get_cockpit_draw_argument_value,22)
        if ok and finite(v) and v>=0 and v<=1 then fuel=v*7000 end
    end
    put('SYSTEMVALUE1',fuel and string.format('%.0f KG',fuel) or 'N/A')
    put('SYSTEMVALUE3','N/A')
    local temperature=snapshot.engine and snapshot.engine.Temperature
    put('SYSTEMVALUE5',type(temperature)=='table' and finite(temperature.left) and finite(temperature.right) and
        string.format('%.0f / %.0f',temperature.left,temperature.right) or 'N/A')
    for i,getter in ipairs({'getEngineLeftAfterburnerOn','getEngineRightAfterburnerOn'}) do
        local value=snapshot.afterburner and snapshot.afterburner[i==1 and 'left' or 'right']
        if value==nil and type(sensors[getter])=='function' then
            local ok,v=pcall(sensors[getter]);if ok then value=v end
        end
        put('AB'..i,(value==true or (finite(value) and value>0)) and 1 or 0)
    end
    local mech=snapshot.mechanization or {}
    for _,field in ipairs({{'GEAR','gear'},{'FLAP','flaps'},{'SPDBRK','speedbrakes'}}) do
        local v=mech[field[2]] and mech[field[2]].value
        put(field[1],finite(v) and (v>.02 and 1 or 0) or -1)
    end
    for side=1,2 do
        put('PAGE'..side,pages[side])
        for row=1,5 do
            local idx=offsets[side]+row;local w=route.points[idx]
            local name=w and tostring(w.name or ''):gsub('[^%w%s%-_]',''):sub(1,14) or ''
            put('WP'..side..'_'..row,w and ('WP '..w.id..(name~='' and name~=('WP '..w.id) and (' / '..name) or '')) or '')
            local lat,lon;if w then lat,lon=geo(w) end
            put('WPCOORD'..side..'_'..row,lat and lon and (Coordinates.dmm(lat,'lat')..' '..Coordinates.dmm(lon,'lon')) or ' ')
            put('WPSEL'..side..'_'..row,w and idx==route.selected and 1 or 0)
            put('WPROW'..side..'_'..row,w and 1 or 0)
        end
    end
    local n=math.min(#route.points,L.maxWP)
    for i=1,L.maxWP do
        local w=route.points[i]
        local mx,my=mapDelta(w and w.x-mapOriginX or 0,w and w.z-mapOriginZ or 0)
        local shown=w and math.abs(mx)<.5 and math.abs(my)<.37
        put('MAPWP'..i,shown and 1 or 0);put('MAPX'..i,mx);put('MAPY'..i,my)
        put('MAPLABEL'..i,w and ('WP '..w.id) or '')
        put('MAPSELECTED'..i,w and i==route.selected and 1 or 0)
        local labelVisible=shown
        if w and i~=route.selected then
            for j,other in ipairs(route.points) do
                if j~=i and (j==route.selected or j<i) then
                    local dx,dy=mapDelta(other.x-w.x,other.z-w.z)
                    if dx*dx+dy*dy<.065^2 then labelVisible=false;break end
                end
            end
        end
        put('MAPLABELVIS'..i,labelVisible and 1 or 0)
        local nextw=route.points[i+1]
        local vx,vy=mapDelta(nextw and nextw.x-w.x or 0,nextw and nextw.z-w.z or 0)
        local ax,ay,bx,by
        if w and nextw then ax,ay,bx,by=L.clipLeg(mx,my,mx+vx,my+vy) end
        put('LEG'..i,ax and 1 or 0)
        put('LEGX'..i,ax or 0);put('LEGY'..i,ay or 0)
        put('NEXTX'..i,bx or 0);put('NEXTY'..i,by or 0)
    end
    for i=1,16 do
        local t=(snapshot.threats or {})[i]
        local rx,ry,level=0,0,0;if t then rx,ry,level=L.threat(t) end
        put('RWR'..i,t and 1 or 0)
        put('RWRX'..i,rx);put('RWRY'..i,ry)
        put('RWRLABEL'..i,t and tostring(t.label or t.id or '?') or '')
        local number=t and tonumber(t.label)
        put('RWRISNUM'..i,number and 1 or 0);put('RWRNUMBER'..i,number or 0)
        put('RWRSEL'..i,t and snapshot.harm and mode=='SP' and finite(emitter) and emitter>0 and finite(t.id) and t.id>0 and t.id==emitter and 1 or 0)
        put('RWRLEVEL'..i,level)
    end
    local drawnLink16=0
    for i=1,32 do
        local contact=network.tracks[i]
        local symbol=adTarget.link16Symbols.select(contact)
        put('NETSTYLE'..i,symbol.style)
        put('NETMEMBER'..i,symbol.member)
        put('NETDONOR'..i,symbol.donor and 1 or 0)
        put('NETALT'..i,symbol.altitude)

        local nx,ny=mapDelta(contact and contact.x-mapOriginX or 0,contact and contact.z-mapOriginZ or 0)
        local shown=contact and contact.kind~='GROUND' and math.abs(nx)<.5 and math.abs(ny)<.37
        if shown then drawnLink16=drawnLink16+1 end
        put('NET'..i,shown and 1 or 0)
        put('NETX'..i,nx);put('NETY'..i,ny)
        put('NETLABEL'..i,contact and (tostring(contact.displayName or contact.track or '')..' '..(contact.kind=='PPLI'and 'P'or 'S')..(contact.coast and ' COAST'or '')) or '')
        put('NETNUMBER'..i,contact and tonumber(contact.number) or 0)
        local labelVisible=shown
        local lx,ly=nx*.5+.014,ny+.018
        -- Fixed text offset avoids labels jumping sides as the aircraft moves.
        if lx+.10>.25 or ly+.018>.37 then labelVisible=false end
        if math.abs(lx)<.055 and math.abs(ly)<.045 then labelVisible=false end
        for _,w in ipairs(route.points) do
            local wx,wy=mapDelta(w.x-mapOriginX,w.z-mapOriginZ)
            if math.abs(lx-(wx*.5+.025))<.095 and math.abs(ly-(wy+.025))<.045 then labelVisible=false;break end
        end
        for j=1,i-1 do
            local other=network.tracks[j]
            if other then
                local ox,oy=mapDelta(other.x-mapOriginX,other.z-mapOriginZ)
                if math.abs(nx*.5-ox*.5)<.105 and math.abs(ny-oy)<.045 then labelVisible=false;break end
            end
        end
        put('NETLABELX'..i,.014)
        put('NETLABELY'..i,.018)
        put('NETLABELVIS'..i,labelVisible and 1 or 0)
        put('NETFLASH'..i,contact and contact.coast and (math.floor(now*2)%2)or 1)
        put('NETFRIEND'..i,contact and contact.friendly==true and 1 or 0)
        put('NETHOSTILE'..i,contact and contact.hostile==true and 1 or 0)
        put('NETUNKNOWN'..i,contact and not contact.friendly and not contact.hostile and 1 or 0)
        put('NETHASCOURSE'..i,contact and finite(contact.course) and 1 or 0)
        put('NETCOURSE'..i,contact and finite(contact.course) and mapHeading(contact.course) or 0)
        put('NETPPLI'..i,contact and contact.source=='PPLI' and 1 or 0)
    end
    if now>=nextLink16Diagnostic then
        nextLink16Diagnostic=now+1
        local f=io.open(root..'link16-display.txt','w')
        if f then f:write('time='..tostring(now)..'\nstatus='..link16.status..'\ntracks='..#network.tracks..'\nin_map_bounds='..drawnLink16..'\n');f:close()end
    end
    if modal then
        put('EDITTITLE',modal.weapon and 'TGT DATA' or (modal.adding and 'ADD STPT' or 'STPT DATA'))
        for i=1,3 do
            local value=modal.values[i]
            if i<3 then
                put('EDIT'..i,Coordinates.entry(value,i==1 and 'lat' or 'lon'))
            else put('EDIT'..i,value..' FT MSL') end
        end
    end
    if now-lastWrite>.2 then writeCommand();lastWrite=now end
    put('MAP_BRIGHT_STEP',math.max(1,math.min(20,math.floor(ui.mapBright*20+.5))));put('MAP_DIM',1-ui.mapBright);put('MAPBRIGHT',ui.mapBright);put('MAPBRIGHTTEXT',string.format('%.0f %%',ui.mapBright*100))
    put('UI_TESTMODE',ui.testMode and 1 or 0)
    put('UI_LINK16',ui.link16 and 1 or 0);put('UI_LINK16LABEL',ui.link16 and 'LINK16 ON'or 'LINK16 OFF')
    put('UI_OVERLAY',ui.chartOverlay and 1 or 0);put('UI_OVERLAYLABEL',ui.chartOverlay and 'CHART OVERLAY ON'or 'CHART OVERLAY OFF')
    put('UI_SLIDER_MAP',ui.slider=='MAP'and get_model_time()-(ui.sliderTime or 0)<.25 and 1 or 0)
    put('UI_MAPON',ui.mapOn and 1 or 0);put('UI_MAPLABEL',ui.mapOn and 'MAP ON' or 'MAP OFF')
    put('UI_TOOLS',ui.tools and 1 or 0);put('UI_CONFIRM',ui.confirm and 1 or 0)
    put('UI_SLIDER_VOL',ui.slider=='VOL'and get_model_time()-(ui.sliderTime or 0)<.25 and 1 or 0)
    put('UI_SLIDER_BRT',ui.slider=='BRT'and get_model_time()-(ui.sliderTime or 0)<.25 and 1 or 0)
    put('UI_COMPASS',ui.compass and 1 or 0)
    put('UI_COMPASSLABEL',ui.compass and 'COMPASS ON'or'COMPASS OFF')
    local editing=modal~=nil or threatUI.open
    if editing then
        if ui.keyClosing then
            local t=math.max(0,math.min(1,(get_model_time()-ui.keyClosing)/.20))
            put('UI_KEYOFFSET',ui.closeFrom+(.53-ui.closeFrom)*t*t)
            ui.keyReady=false
            if t>=1 then editorKey('close');ui.keyClosing=nil;ui.keyStart=nil end
        else
            if not ui.keyStart then ui.keyStart=get_model_time()end
            local t=math.max(0,math.min(1,(get_model_time()-ui.keyStart)/.24))
            put('UI_KEYOFFSET',.53*(1-t)^3);ui.keyReady=t>=1
        end
    else ui.keyStart=nil;ui.keyClosing=nil;ui.keyReady=false;put('UI_KEYOFFSET',.53)end
    put('UI_EDITOR',modal and 1 or(threatUI.open and 2 or 0))
    put('UI_EDITWP',modal and not modal.weapon and 1 or 0)
    put('UI_EDITWPN',(modal and modal.weapon or threatUI.open)and 1 or 0)
    put('UI_EDITTITLE',threatUI.open and 'HARM THREAT CODE'or(modal and(modal.weapon and 'TARGET DATA'or'WAYPOINT DATA')or' '))
    put('UI_CONFIRM_TEXT',ui.confirm and ui.confirm.kind=='add' and 'do you wish to add a new waypoint?' or 'do you wish to delete this waypoint?')
    put('UI_DELETE',ui.confirm and (ui.confirm.kind=='add' and 'APPEND TO ROUTE' or ('WP '..ui.confirm.id))or' ')
    put('UI_STATUS',ui.confirm and (ui.confirm.kind=='add' and 'CONFIRM ADD' or 'CONFIRM DELETE')or status)

end
