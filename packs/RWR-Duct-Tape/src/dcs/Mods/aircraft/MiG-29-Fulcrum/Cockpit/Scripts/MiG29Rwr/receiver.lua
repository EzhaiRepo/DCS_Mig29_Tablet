-- Dedicated native receiver, following the F4 modernization architecture.
dofile(LockOn_Options.common_script_path..'wsTypes_SAM.lua')
dofile(LockOn_Options.common_script_path..'wsTypes_Airplane.lua')
dofile(LockOn_Options.common_script_path..'wsTypes_Ship.lua')
dofile(LockOn_Options.common_script_path..'wsTypes_Missile.lua')
MaxThreats=16
EmitterLiveTime=7
EmitterSoundTime=.5
LaunchSoundDelay=15
DefaultType=100
RWR_detection_coeff=.85
-- Use the real avSimpleElectricSystem bus, as in F15EX. A writable display
-- parameter by itself is not evidence that the receiver is electrically on.
eyes={}
for i,angle in ipairs({45,-45,135,-135}) do
    eyes[i]={position={x=i<=2 and 7.5 or -8,y=i<=2 and 0 or 1,z=(i%2==1 and 1 or -1)*(i<=2 and .6 or 2)},orientation={azimuth=math.rad(angle),elevation=0},field_of_view=math.rad(120)}
end
eyes[5]={position={x=0,y=1,z=0},orientation={azimuth=0,elevation=math.rad(90)},field_of_view=math.rad(120)}
eyes[6]={position={x=0,y=-1,z=0},orientation={azimuth=0,elevation=math.rad(-90)},field_of_view=math.rad(120)}
local receiver=GetSelf()
make_default_activity(.05)
local nextLog=0
local busReadyAt
local commanded=false
local function power()
    local time=get_model_time and get_model_time() or 0
    local volts=tonumber(get_param_handle('MIGRWR_RWR_BUS_VOLTAGE'):get()) or 0
    if volts>90 then busReadyAt=busReadyAt or time else busReadyAt=nil end
    local switch=tonumber(get_param_handle('MIGRWR_SWITCH_POWER'):get()) or 0
    local desired=busReadyAt~=nil and time-busReadyAt>=.5 and switch>.5
    if desired~=commanded then receiver:set_power(desired);commanded=desired end
    local ok,on=pcall(receiver.get_power,receiver)
    local powered=ok and (on==true or (type(on)=='number' and on>0))
    get_param_handle('MIGRWR_RWR_POWERED'):set(powered and 1 or 0)
    if time>=nextLog then
        nextLog=time+2
        local raw=0
        for i=1,16 do
            local signal=tonumber(get_param_handle(string.format('RWR_CONTACT_%02d_SIGNAL',i)):get()) or 0
            local strength=tonumber(get_param_handle(string.format('RWR_CONTACT_%02d_POWER',i)):get()) or 0
            if signal>0 or strength>0 then raw=raw+1 end
        end
        if log and log.write then log.write('MIG29RWR',log.INFO,'RWR power='..tostring(powered)..' raw_slots='..raw..
            ' ac='..tostring(get_param_handle('MIGRWR_RWR_BUS_VOLTAGE'):get())) end
    end
end
function post_initialize() receiver:set_power(false);commanded=false;busReadyAt=nil;power() end
function update() power() end
need_to_be_closed=false
