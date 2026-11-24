local sensors = get_base_data()
local period = 0.05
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
local pitchParam = get_param_handle("MIGTAB_HUD_PITCH")
local bankParam = get_param_handle("MIGTAB_HUD_BANK")
-- The ladder has a fixed optical datum. Manual alignment belongs to the FPV alone.
local datum = 2
get_param_handle("MIGTAB_LADDER_DATUM"):set(math.rad(datum))
local bars = {}
for mark = -90,90,5 do
    bars[mark] = get_param_handle("MIGTAB_BAR_"..tostring(mark+90))
end
local aoa = get_param_handle("MIGTAB_HUD_ALPHA")
local loadFactor = get_param_handle("MIGTAB_HUD_LOAD")
local offset = datum
local lateral = 0.25
local originX = get_param_handle("MIGTAB_HUD_ORIGIN_X")
originX:set(math.rad(lateral))
local reference
local function record(message)
    if log and log.write then log.write("MIGTAB_FPV_TRACE", log.INFO, message) end
end
local function alignment()
    return string.format("alignment_deg right=%+.2f up=%+.2f mode=%d", lateral, offset, mode:get())
end
mode:set(0)
origin:set(math.rad(offset))
record("start 0.3.4 flight_test "..alignment())
function SetCommand(command, value)
    if value ~= 1 then return end
    if command == 3980 then
        mode:set(1 - mode:get())
    elseif command == 3981 or command == 3982 then
        offset = math.max(-8, math.min(8, offset + (command == 3981 and 0.25 or -0.25)))
        origin:set(math.rad(offset))
    elseif command == 3983 or command == 3984 then
        lateral = math.max(-8, math.min(8, lateral + (command == 3984 and 0.25 or -0.25)))
        originX:set(math.rad(lateral))
    else
        return
    end
    record(string.format("adjust t=%.2f ", get_model_time())..alignment())
    if command ~= 3980 and print_message_to_user then
        print_message_to_user(string.format("FPV right %+.2f / up %+.2f deg", lateral, offset))
    end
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
        prefix = prefix..string.format(" pitch_deg=%.3f bank_deg=%.3f same_frame_path_deg=%.3f ladder_cmd_at_fpv_deg=%.3f nearest_bar_deg=%d",
            math.deg(r.pitch),math.deg(r.bank),r.path,r.ladder,r.nearest)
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
    local ladder = math.deg(pitch) + (rawU+offset-datum)*math.cos(bank) - (rawR+lateral)*math.sin(bank)
    local nearest = math.max(-90,math.min(90,5*math.floor(ladder/5+0.5)))
    reference = {path=pathAngle,ladder=ladder,nearest=nearest,time=now,x=x,y=y,z=z,yaw=-heading,pitch=pitch,bank=bank,parked=parked,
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
function update()
    local previousSample = pending
    pending = nil
    local now = get_model_time()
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
    -- Use a small relative angle for each bar, in the same units as the FPV.
    for mark = -90,90,5 do bars[mark]:set(math.rad(mark) - pitch) end
    local alpha, g = sensors.getAngleOfAttack(), sensors.getVerticalAcceleration()
    if finite(alpha) then aoa:set(math.deg(alpha)) end
    if finite(g) then loadFactor:set(g) end
    pitchParam:set(pitch)
    bankParam:set(bank)
    local dt = lastTime and now - lastTime
    local dx, dy, dz
    if dt then dx, dy, dz = x - lastX, y - lastY, z - lastZ end
    lastTime, lastX, lastY, lastZ = now, x, y, z
    if not dt or dt <= 0 or dt > 0.25 then reference = nil; visible:set(0); return end
    local speed = math.sqrt(dx*dx + dy*dy + dz*dz) / dt
    if speed > 1500 then reference = nil; visible:set(0); return end
    local heading = sensors.getHeading()
    if not (finite(heading) and finite(pitch) and finite(bank)) then reference = nil; visible:set(0); return end
    -- DCS world axes are north/up/east. The cockpit heading sensor increases westward.
    local ch, sh = math.cos(-heading), math.sin(-heading)
    local cp, sp = math.cos(pitch), math.sin(pitch)
    local cb, sb = math.cos(bank), math.sin(bank)
    if previousSample and speed >= 0.05 then logCentered(previousSample,now,x,y,z) end
    if speed < 0.05 then
        local function loaded(read)
            local value = read and read()
            return value == true or (type(value) == "number" and value > 0.5)
        end
        if not (loaded(sensors.getWOW_LeftMainLandingGear) or loaded(sensors.getWOW_RightMainLandingGear)) then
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
        pending = {time=now,x=x,y=y,z=z,dt=dt,dx=dx,dy=dy,dz=dz,ch=ch,sh=sh,cp=cp,sp=sp,cb=cb,sb=sb,
            pitch=math.deg(pitch),bank=math.deg(bank),rawR=rawR,rawU=rawU,hudR=rawR+lateral,hudU=rawU+offset}
        nextSample = now + 0.5
    end
    visible:set(1)
    sampleTrace(now,x,y,z,heading,pitch,bank,speed < 0.05,math.deg(math.atan2(dy,math.sqrt(dx*dx+dz*dz))))
end

function release()
    record("end 0.3.4 flight_test "..alignment())
    reference = nil
    visible:set(0)
end
reference = nil; visible:set(0)
