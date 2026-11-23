local L=dofile(LockOn_Options.script_path..'MiGTablet/Layout.lua')
for idx=1,L.cols*L.rows do
    elements[string.format('MIGTAB_TOUCH_%03d',idx)]={
        class={class_type.BTN},hint=_('MiG Tablet touchscreen'),device=devices.TABLET,
        action={3001},arg={974},arg_value={idx/L.touchEncoding},arg_lim={{0,1}},
        use_release_message={true},use_OBB=true,
        -- follows the tablet when it is hidden (arg 970 moves it 20 m away), so hidden
        -- touch zones no longer catch clicks meant for the panel behind it
        updatable=true,
    }
    local y=(math.floor((idx-1)/L.cols)+.5)/L.rows
    if y>=L.waypoints.top and y<L.waypoints.top+5*L.waypoints.step then
        local e=elements[string.format('MIGTAB_TOUCH_%03d',idx)]
        e.class={class_type.BTN,class_type.BTN,class_type.LEV}
        e.action={3001,3001,(idx-1)%L.cols<L.cols/2 and 3008 or 3009}
        e.arg={974,974,975};e.arg_value={idx/L.touchEncoding,idx/L.touchEncoding,.1}
        e.arg_lim={{0,1},{0,1},{0,1}};e.relative={false,false,true};e.gain={1,1,.1}
        e.use_release_message={true,true,false}
    end
end

-- Same native continuous movable-lever contract used by shipped aircraft.
for axisIndex,axis in ipairs({{'MIGTAB_VOLUME',3006,972},{'MIGTAB_BRIGHT',3007,973}}) do
    elements[axis[1]]={class={class_type.MOVABLE_LEV},hint=_('MiG Tablet slider - drag'),
        device=devices.TABLET,action={axis[2]},arg={axis[3]},arg_value={1},arg_lim={{0,1}},
        relative={false},gain={1},updatable=true,use_OBB=true,cycle=false,
        side={{BOX_SIDE_X_top,BOX_SIDE_X_bottom,BOX_SIDE_Z_top,BOX_SIDE_Z_bottom}}}
end

-- Slider rows: retain normal left-click touch; right drag uses continuous axis.
for idx=1,L.cols*L.rows do
 local x=((idx-1)%L.cols+.5)/L.cols;local y=(math.floor((idx-1)/L.cols)+.5)/L.rows
 local command=y>=.275 and y<=.340 and 3006 or(y>=.415 and y<=.480 and 3007 or nil)
 if command and x>=.60 and x<=.95 then
  local e=elements[string.format('MIGTAB_TOUCH_%03d',idx)]
  e.class={class_type.BTN,class_type.MOVABLE_LEV};e.action={3001,command}
  e.arg={974,command==3006 and 972 or 973};e.arg_value={idx/L.touchEncoding,1}
  e.arg_lim={{0,1},{0,1}};e.relative={false,false};e.gain={1,1}
  e.use_release_message={true,false};e.updatable=true
 end
end
