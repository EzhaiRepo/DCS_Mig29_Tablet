local sensors = get_base_data()
-- 0.3.9.1: up to 100 updates a second (DCS calls a device at most once per simulation frame).
-- The marker follows the aircraft's instantaneous velocity, so it moves as smoothly as the
-- ladder, which the HUD page already draws from render-time Pitch and Roll controllers.
local period = 0.01
make_default_activity(period)
need_to_be_closed = false

local visible = get_param_handle("MIGTAB_FPV_VALID")
local horizontal = get_param_handle("MIGTAB_FPV_X")
local vertical = get_param_handle("MIGTAB_FPV_Y")
local lastTime, lastX, lastY, lastZ
local function finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local mode = get_param_handle("MIGTAB_HUD_TRUE")
local origin = get_param_handle("MIGTAB_HUD_ORIGIN")
local attitude = get_param_handle("MIGTAB_HUD_ATTITUDE")
local fineLadder = get_param_handle("MIGTAB_LADDER_FINE")
local aoa = get_param_handle("MIGTAB_HUD_ALPHA")
local loadFactor = get_param_handle("MIGTAB_HUD_LOAD")
local originX = get_param_handle("MIGTAB_HUD_ORIGIN_X")
local datumX = get_param_handle("MIGTAB_LADDER_DATUM_X")
local datumY = get_param_handle("MIGTAB_LADDER_DATUM_Y")
-- The MiG's baked HUD picture is mounted 2 degrees down. Its sight position is +2.
local datumRight, datumUp = 0, 2
local lateral, offset = 0.25, 2
local reference
local function record(message)
    if log and log.write then log.write("MIGTAB_FPV_TRACE", log.INFO, message) end
end

local function wheelLoaded(read)
    local value = read and read()
    return value == true or (finite(value) and value > 0.5)
end

local function onGround()
    return wheelLoaded(sensors.getWOW_LeftMainLandingGear)
        or wheelLoaded(sensors.getWOW_RightMainLandingGear)
end

local function applyOffsets()
    originX:set(math.rad(lateral))
    origin:set(math.rad(offset))
    datumX:set(math.rad(datumRight))
    datumY:set(math.rad(datumUp))
end

local settingsPath = lfs and lfs.writedir and io and io.open
    and (lfs.writedir().."Config/MiGTablet-HUD-alignment.txt")
local function restoreAlignment()
    local file = settingsPath and io.open(settingsPath, "r")
    if not file then return end
    -- Save whole settings in quarter-degree steps. An interrupted last entry
    -- can be skipped without losing the previous complete adjustment.
    for line in file:lines() do
        local x,y,fx,fy = line:match("^(%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+) end$")
        if x then
            x,y,fx,fy = tonumber(x),tonumber(y),tonumber(fx),tonumber(fy)
            if math.max(math.abs(x),math.abs(y),math.abs(fx),math.abs(fy)) <= 32 then
                datumRight,datumUp,lateral,offset = x/4,y/4,fx/4,fy/4
            end
        end
    end
    file:close()
end

local function saveAlignment()
    local file = settingsPath and io.open(settingsPath, "a")
    if file then
        local wrote = file:write(string.format("\n%d %d %d %d end\n",
            datumRight*4,datumUp*4,lateral*4,offset*4))
        local closed = file:close()
        if wrote and closed then return end
    end
    record("could not save HUD alignment to Saved Games")
end

local function alignment()
    return string.format("alignment_deg right=%+.2f up=%+.2f mode=%d datum_right=%+.2f datum_up=%+.2f",
        lateral,offset,mode:get(),datumRight,datumUp)
end
local function trim(value)
    return math.max(-8,math.min(8,value))
end
local nudges = {
    [3981] = {0,0.25}, [3982] = {0,-0.25},
    [3983] = {-0.25,0}, [3984] = {0.25,0},
}

-- 0.3.9.1: the key list binds global commands 10980-10984. Their saved bindings carry no
-- cockpit device number, so another add-on's device can no longer orphan them. The device
-- commands 3980-3984 still work for bindings saved by 0.3.9 and earlier.
local GLOBAL_OFFSET = 10980 - 3980
local self_device = type(GetSelf) == "function" and GetSelf()
if self_device and self_device.listen_command then
    for command = 3980, 3984 do self_device:listen_command(command + GLOBAL_OFFSET) end
end

mode:set(0)
restoreAlignment()
applyOffsets()
record("start 0.3.9.1 flight_test "..alignment())

function SetCommand(command, value)
    if command >= 3980 + GLOBAL_OFFSET and command <= 3984 + GLOBAL_OFFSET then
        command = command - GLOBAL_OFFSET  -- bound as "down" only: every call is a press
    elseif value ~= 1 then
        return
    end
    if command == 3980 then
        mode:set(1 - mode:get())
    else
        local nudge = nudges[command]
        if not nudge then return end
        local dx = trim(lateral+nudge[1]) - lateral
        local dy = trim(offset+nudge[2]) - offset
        local adjustDatum = mode:get() == 1 and onGround()
        if adjustDatum then
            -- Ground alignment moves the marker and ladder by the same amount.
            dx,dy = trim(datumRight+dx)-datumRight,trim(datumUp+dy)-datumUp
        end
        if dx == 0 and dy == 0 then return end
        lateral,offset = lateral+dx,offset+dy
        if adjustDatum then datumRight,datumUp = datumRight+dx,datumUp+dy end
        applyOffsets()
        saveAlignment()
        if print_message_to_user then
            local label,x,y = "FPV",lateral,offset
            if adjustDatum then label,x,y = "HUD horizon",datumRight,datumUp end
            print_message_to_user(string.format("%s right %+.2f / up %+.2f deg",label,x,y))
        end
    end
    record(string.format("adjust t=%.2f ", get_model_time())..alignment())
end
-- Pair a marker command with the displacement that actually follows it.
-- Both are compared in the original sample's cockpit orientation.
local function sampleTrace(now,x,y,z,heading,pitch,bank,parked,pathAngle)
    if reference and now-reference.time < 0.5 then return end
    if reference then
        local r = reference
        local north, height, east = x-r.x, y-r.y, z-r.z
        local distance = math.sqrt(north*north + east*east)
        local prefix = string.format("t=%.2f dt=%.2f mode=%d hud_RU_deg=%.3f,%.3f trim_RU_deg=%.2f,%.2f",
            r.time,now-r.time,r.mode,r.hudR,r.hudU,r.trimR,r.trimU)
        prefix = prefix..string.format(" pitch_deg=%.3f bank_deg=%.3f same_frame_path_deg=%.3f flight_path_from_raw_fpv_deg=%.3f ladder_at_fpv_deg=%.3f nearest_bar_deg=%d",
            math.deg(r.pitch),math.deg(r.bank),r.path,r.rawPath,r.ladder,r.nearest)
        if r.parked or distance*distance+height*height < 0.000625 then
            record(prefix.." path=undefined_or_parked")
        else
            local along = north*math.cos(r.yaw) + east*math.sin(r.yaw)
            local across = east*math.cos(r.yaw) - north*math.sin(r.yaw)
            local forward = along*math.cos(r.pitch) + height*math.sin(r.pitch)
            local upright = height*math.cos(r.pitch) - along*math.sin(r.pitch)
            local right = across*math.cos(r.bank) - upright*math.sin(r.bank)
            local up = across*math.sin(r.bank) + upright*math.cos(r.bank)
            local actualR,actualU = math.deg(math.atan2(right,forward)),math.deg(math.atan2(up,forward))
            record(prefix..string.format(" ground_track_grid_deg=%.3f climb_deg=%.3f path_body_RU_deg=%.3f,%.3f raw_minus_path_RU_deg=%.3f,%.3f",
                (math.deg(math.atan2(east,north))+360)%360,math.deg(math.atan2(height,distance)),
                actualR,actualU,r.rawR-actualR,r.rawU-actualU))
        end
    end
    local rawR,rawU = math.deg(horizontal:get()),math.deg(vertical:get())
    local right, up = math.tan(horizontal:get()), math.tan(vertical:get())
    local upright = up*math.cos(bank) - right*math.sin(bank)
    local height = (math.sin(pitch) + upright*math.cos(pitch)) / math.sqrt(1 + right*right + up*up)
    local rawPath = math.deg(math.asin(math.max(-1,math.min(1,height))))
    local ladder = math.deg(pitch) + (rawU+offset-datumUp)*math.cos(bank)
        - (rawR+lateral-datumRight)*math.sin(bank)
    local spacing = math.abs(pitch) <= math.rad(60) and 5 or 10
    local nearest = math.max(-90,math.min(90,spacing*math.floor(ladder/spacing+0.5)))
    reference = {path=pathAngle,rawPath=rawPath,ladder=ladder,nearest=nearest,time=now,x=x,y=y,z=z,yaw=-heading,pitch=pitch,bank=bank,parked=parked,
        mode=mode:get(),rawR=rawR,rawU=rawU,hudR=rawR+lateral,hudU=rawU+offset,trimR=lateral,trimU=offset}
end
-- Compare the commanded marker with a position derivative centered on its timestamp.
-- Use adjacent simulation ticks, including their actual (possibly unequal) durations.
local pending, nextSample = nil, 0
local function logCentered(sample, now, x, y, z)
    local after = now - sample.time
    local before = sample.dt
    local function velocity(previousDelta, nextDelta)
        return (after * previousDelta / before + before * nextDelta / after) / (before + after)
    end
    local north = velocity(sample.dx, x - sample.x)
    local east = velocity(sample.dz, z - sample.z)
    local height = velocity(sample.dy, y - sample.y)
    local along = north*sample.ch + east*sample.sh
    local across = east*sample.ch - north*sample.sh
    local forward = along*sample.cp + height*sample.sp
    if forward <= 0 then return end
    local upright = height*sample.cp - along*sample.sp
    local right = across*sample.cb - upright*sample.sb
    local up = upright*sample.cb + across*sample.sb
    local actualR = math.deg(math.atan2(right, forward))
    local actualU = math.deg(math.atan2(up, forward))
    record(string.format("centered t=%.3f pitch=%.3f bank=%.3f track=%.3f climb=%.3f "..
        "path_RU=%.3f,%.3f raw_RU=%.3f,%.3f hud_RU=%.3f,%.3f raw_error_RU=%.3f,%.3f hud_error_RU=%.3f,%.3f",
        sample.time, sample.pitch, sample.bank, (math.deg(math.atan2(east,north))+360)%360,
        math.deg(math.atan2(height, math.sqrt(north*north+east*east))), actualR,actualU,
        sample.rawR,sample.rawU,sample.hudR,sample.hudU,sample.rawR-actualR,sample.rawU-actualU,
        sample.hudR-actualR,sample.hudU-actualU))
end
local velocitySource
function update()
    local now = get_model_time()
    -- 0.3.9.1: a second call in the same simulation tick changes nothing. Keep the marker
    -- (0.3.9 hid it for one update when that happened) and the pending trace sample.
    if lastTime and now == lastTime then return end
    local previousSample = pending
    pending = nil
    local x, y, z = sensors.getSelfCoordinates()
    if not (finite(now) and finite(x) and finite(y) and finite(z)) then
        lastTime = nil
        reference = nil; visible:set(0)
        return
    end
    local pitch, bank = sensors.getPitch(), sensors.getRoll()
    if not (finite(pitch) and finite(bank)) then
        attitude:set(0)
        reference = nil; visible:set(0)
        lastTime = nil
        return
    end
    attitude:set(1)
    fineLadder:set(math.abs(pitch) <= math.rad(60) and 1 or 0)
    local alpha, g = sensors.getAngleOfAttack(), sensors.getVerticalAcceleration()
    if finite(alpha) then aoa:set(math.deg(alpha)) end
    if finite(g) then loadFactor:set(g) end
    local dt = lastTime and now - lastTime
    local px, py, pz
    if dt then px, py, pz = x - lastX, y - lastY, z - lastZ end
    lastTime, lastX, lastY, lastZ = now, x, y, z
    if not dt or dt <= 0 or dt > 0.25 then reference = nil; visible:set(0); return end
    -- 0.3.9.1: the marker direction is the aircraft's velocity at this tick (world north, up,
    -- east, like the coordinates). The position step since the last update (px, py, pz) is
    -- kept for the trace, which checks the marker against the distance actually travelled.
    local dx, dy, dz
    if sensors.getSelfVelocity then dx, dy, dz = sensors.getSelfVelocity() end
    local source = "velocity"
    if not (finite(dx) and finite(dy) and finite(dz)) then
        dx, dy, dz, source = px/dt, py/dt, pz/dt, "position_step"
    end
    if source ~= velocitySource then
        velocitySource = source
        record("fpv_source "..source)
    end
    local speed = math.sqrt(dx*dx + dy*dy + dz*dz)
    if speed > 1500 then reference = nil; visible:set(0); return end
    local heading = sensors.getHeading()
    if not (finite(heading) and finite(pitch) and finite(bank)) then reference = nil; visible:set(0); return end
    -- DCS world axes are north/up/east. The cockpit heading sensor increases westward.
    local ch, sh = math.cos(-heading), math.sin(-heading)
    local cp, sp = math.cos(pitch), math.sin(pitch)
    local cb, sb = math.cos(bank), math.sin(bank)
    if previousSample and speed >= 0.05 then logCentered(previousSample,now,x,y,z) end
    if speed < 0.05 then
        if not onGround() then
            reference = nil; visible:set(0)
            return
        end
        dx, dy, dz = ch, 0, sh
    end
    local along = dx*ch + dz*sh
    local across = dz*ch - dx*sh
    local forward = along*cp + dy*sp
    if forward <= 0 then reference = nil; visible:set(0); return end
    local upright = dy*cp - along*sp
    local right = across*cb - upright*sb
    local up = upright*cb + across*sb
    -- Angular displacement from the flight reference line, in radians.
    horizontal:set(math.atan2(right, forward))
    vertical:set(math.atan2(up, forward))
    if speed >= 0.05 and (now >= nextSample or now < nextSample - 0.5) then
        local rawR, rawU = math.deg(horizontal:get()), math.deg(vertical:get())
        pending = {time=now,x=x,y=y,z=z,dt=dt,dx=px,dy=py,dz=pz,ch=ch,sh=sh,cp=cp,sp=sp,cb=cb,sb=sb,
            pitch=math.deg(pitch),bank=math.deg(bank),rawR=rawR,rawU=rawU,hudR=rawR+lateral,hudU=rawU+offset}
        nextSample = now + 0.5
    end
    visible:set(1)
    sampleTrace(now,x,y,z,heading,pitch,bank,speed < 0.05,math.deg(math.atan2(dy,math.sqrt(dx*dx+dz*dz))))
end

function release()
    record("end 0.3.9.1 flight_test "..alignment())
    reference = nil
    visible:set(0)
end
reference = nil; visible:set(0)
