local base=LockOn_Options.script_path..'MiG29Rwr/'
dofile(LockOn_Options.script_path..'devices.lua')
dofile(LockOn_Options.script_path..'command_defs.lua')
local Contacts=dofile(base..'ReceiverContacts.lua')
local Audio=dofile(base..'Audio.lua')
local audio
local handles={}
local function param(n) if not handles[n] then handles[n]=get_param_handle(n) end;return handles[n] end
local function put(n,v) param('MIGRWR_'..n):set(v) end
local function argument(n)
 local ok,v=pcall(get_cockpit_draw_argument_value,n)
 return ok and type(v)=='number' and math.max(0,math.min(1,v)) or 0
end
local birth=LockOn_Options.init_conditions and LockOn_Options.init_conditions.birth_place
local PanelControls=dofile(base..'PanelControls.lua')
local panel=PanelControls.new(ase_commands,
 function(n,v)param(n):set(v)end,
 function(n,v)if type(set_cockpit_draw_argument_value)=='function' then set_cockpit_draw_argument_value(n,v) end end,
 PanelControls.initialPower(birth,0,0,0))
for i=1,16 do put('LABEL'..i,' ');put('NUMBER'..i,0);put('ACTIVE'..i,0) end
put('STATE','RWR OFF');put('SUMMARY','SRCH 0');put('ON',0);put('BRIGHT',0);put('OPERATING',0)
put('SEARCH_TEXT','SEARCH');put('SEARCH_VISIBLE',0)
local nextDiagnostic,lastDiagnostic=0,nil
make_default_activity(.05)
need_to_be_closed=false
function update()
 panel:publish()
 local powered=param('MIGRWR_RWR_POWERED'):get()>.5 and panel.power>.5
 local detected=powered and Contacts.read(function(i,f) return param(string.format('RWR_CONTACT_%02d_%s',i,f)):get() end) or {}
 local contacts={}
 for _,t in ipairs(detected) do if panel.search>.5 or t.level>=2 then contacts[#contacts+1]=t end end
 put('SUMMARY',(panel.search>.5 and 'SRCH ' or 'LOCK ')..#contacts)
 local display=param('MIGRWR_HDD_POWER'):get()>.5
 put('ON',display and 1 or 0);put('BRIGHT',1) -- Original HDD bake stage owns CRT brightness
 put('OPERATING',powered and 1 or 0);put('SEARCH_VISIBLE',powered and panel.search>.5 and 1 or 0)
 put('STATE',powered and 'RWR' or 'RWR OFF')
 local now=get_model_time()
 for i=1,16 do
  local t=contacts[i];local level=t and t.level or 0
  local radius=level==3 and .28 or (level==2 and .52 or .78)
  put('ACTIVE'..i,t and 1 or 0)
  put('X'..i,t and math.sin(t.azimuth)*radius or 0)
  put('Y'..i,t and math.cos(t.azimuth)*radius or 0)
  put('LEVEL'..i,level);put('FLASH'..i,level==3 and math.floor(now*4)%2 or 1)
  local number=t and tonumber(t.label)
  put('NUMERIC'..i,number and 1 or 0);put('NUMBER'..i,number or 0)
  put('LABEL'..i,t and not number and t.label or ' ')
 end
 if audio then audio:update(now,contacts,powered,panel.volume) end
 local details={}
 for _,t in ipairs(detected) do details[#details+1]=tostring(t.label)..':'..tostring(t.signal) end
 local diagnostic=string.format('RWR_DISPLAY power=%s received=%d shown=%d search=%d crt=%.2f threats=%s',
  tostring(powered),#detected,#contacts,panel.search,argument(530),table.concat(details,','))
 if diagnostic~=lastDiagnostic or now>=nextDiagnostic then
  lastDiagnostic=diagnostic;nextDiagnostic=now+5
  if log and log.write then log.write('MIG29RWR',log.INFO,diagnostic) end
 end
end
function SetCommand(command,value)
 panel:command(command,value)
 -- Keyboard toggle must update the clickable switch's own animation/state too.
 if command==ase_commands.L006LM_6_Power_ITER then
  GetSelf():performClickableAction(ase_commands.L006LM_6_Power,panel.power)
 elseif command==ase_commands.L006LM_6_Search_ITER then
  GetSelf():performClickableAction(ase_commands.L006LM_6_Search,panel.search)
 elseif command==ase_commands.L006LM_6_Volume_ITER or command==ase_commands.L006LM_6_Volume_AXIS then
  GetSelf():performClickableAction(ase_commands.L006LM_6_Volume,panel.volume)
 end
end
function post_initialize()
 -- Some mission starts omit birth_place; recover native hot-start or airborne state once.
 local nativePower=argument(189)
 local sensors=type(get_base_data)=='function' and get_base_data() or nil
 local function sensor(name)
  if not sensors or type(sensors[name])~='function' then return 0 end
  local ok,v=pcall(sensors[name],sensors);return ok and tonumber(v) or 0
 end
 panel.power=PanelControls.initialPower(birth,nativePower,sensor('getRadarAltitude'),sensor('getTrueAirSpeed')) and 1 or 0
 -- No controls are routed to the old device. Shut its power/audio before regular updates.
 local legacy=GetDevice(devices.L006LM)
 legacy:performClickableAction(ase_commands.L006LM_6_Power,0)
 legacy:performClickableAction(ase_commands.L006LM_6_Volume,0)
 -- Initialize the replacement device's clickable state AFTER disabling legacy.
 -- A draw-argument write alone does not initialize the native clickable animation.
 GetSelf():performClickableAction(ase_commands.L006LM_6_Power,panel.power)
 GetSelf():performClickableAction(ase_commands.L006LM_6_Search,panel.search)
 GetSelf():performClickableAction(ase_commands.L006LM_6_Volume,panel.volume)
 audio=Audio.new(create_sound_host,'MIGRWR_HDD')
 if log and log.write then log.write('MIG29RWR',log.INFO,'RWR_START birth='..tostring(birth)..' power='..panel.power) end
 panel:publish();update()
end
