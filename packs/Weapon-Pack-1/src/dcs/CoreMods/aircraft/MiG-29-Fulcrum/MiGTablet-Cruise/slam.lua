-- Mod-owned SLAM using the same controllable simulation scheme as Storm Shadow.
-- Preserve the stock AGM-84E visual and the saved-mission loadout CLSID.
local function copy(t)
 if type(t)~='table' then return t end
 local r={};for k,v in pairs(t)do r[k]=copy(v)end;return r
end
assert(type(AGM_84H)=='table','MiGTablet SLAM: AGM_84H donor unavailable')
local w=copy(AGM_84H)
for _,key in ipairs({'ws_type','Name','_unique_resource_name','_file','_origin'})do w[key]=nil end
local function configure(t)
 t.name='MIGTAB_SLAM_V01';t.user_name='AGM-84E SLAM';t.display_name_short='SLAM'
 t.model='agm-84e';t.mass=628;t.M=628
 t.wsTypeOfWeapon={wsType_Weapon,wsType_Missile,wsType_AS_Missile,WSTYPE_PLACEHOLDER}
 t.shape_table_data={{name=t.name,file=t.model,life=1,fire={0,1},username=t.user_name,index=WSTYPE_PLACEHOLDER}}
 assert(t.controller and t.fm and t.cruise_autopilot and t.control_block and t.final_autopilot,'MiGTablet SLAM: incompatible donor')
 t.controller.march_start=1
 t.fm.mass=628;t.fm.L=4.38;t.fm.shapeName=t.model
 -- Stock SLAM has fixed wings: no donor wing opening or changing wing area.
 t.fm.Sw=(t.fm.Sw or 1.2)+(t.fm.addDeplSw or .6);t.fm.addDeplSw=0
 t.fm.wingsDeplDelay=0;t.fm.wingsDeplProcTime=.1
 t.fm.release_rnd=0;t.fm.release_rnd_x=0
 t.encyclopediaAnimation=nil
 t.control_block.default_cruise_height=50
 t.final_autopilot.useJumpByDefault=0
end
configure(w);if w.client then configure(w.client)end;if w.server then configure(w.server)end
declare_weapon(w)
declare_loadout({CLSID='{MIG29M_SLAM}',displayName=w.user_name,Picture='agm84e.png',
 category=CAT_BOMBS,attribute={wsType_Weapon,wsType_Bomb,wsType_Container,WSTYPE_PLACEHOLDER},
 wsTypeOfWeapon=w.wsTypeOfWeapon,Count=1,Weight_Empty=60,Weight=688,Cx_pil=.0025,
 ejectVelocity=2,ejectDirection={0,-1,0},JettisonSubmunitionOnly=true,
 Elements={{ShapeName='bdz_umk2b',IsAdapter=true},{ShapeName='agm-84e',connector_name='Point Pilon'}}})
