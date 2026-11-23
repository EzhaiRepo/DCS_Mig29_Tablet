local PITCH, ROLL, TOGGLE = 3988, 3989, 3990
local dt = 0.02
local sensors = get_base_data()
local pitch, roll = 0, 0
local pitchSeen, rollSeen, held, active = false, false, false, false
local feedback = false
local standbyReason
local pitchCorrection, rollCorrection, ticks = 0, 0, 0
local rollBias = 0
local rollCenter, rollRelease = 0.03, 0.05

local function clamp(x, low, high)
    return math.max(low, math.min(high, x))
end

local function logEvent(text)
    if log and log.write then log.write("MIGTABLET_FBW", log.INFO, text) end
end

local voiceHost, lastVoice
local voices = {}
local function playVoice(word)
    voiceHost = voiceHost or create_sound_host("MIGTABLET_FBW_VOICE", "HEADPHONES", 0, 0, 0)
    voices[word] = voices[word] or voiceHost:create_sound("MiGTablet/FBW/" .. word)
    if lastVoice then lastVoice:stop() end
    lastVoice = voices[word]
    lastVoice:play_once()
end

local function announceMode(word)
    local ok, err = pcall(playVoice, word)
    if not ok then logEvent("Voice " .. word .. " failed: " .. tostring(err)) end
end

local function report(text)
    logEvent(text)
    if show_message_to_user then pcall(show_message_to_user, "MiG Tablet FBW: " .. text, 3) end
end

local function sensor(name)
    local ok, v = pcall(sensors[name])
    if ok and type(v) == "number" and v == v and math.abs(v) < math.huge then return v end
end

local function axis(v)
    -- The X-56 track shows about 2.5% offset near center. Blend continuously to full travel.
    local magnitude = math.max(0, math.abs(v) - 0.03) / 0.97
    return v < 0 and -magnitude or magnitude
end

local function assisted(raw, correction)
    local base = axis(raw)
    local authority = math.max(0, 1 - 4 * math.abs(base))
    return clamp(base + correction * authority, -1, 1)
end

local function sendPitch()
    dispatch_action(nil, 2001, feedback and assisted(pitch, pitchCorrection) or pitch)
end

-- Inside the existing center dead zone apply the full drift correction.
-- Taper it across the next 2% of stick travel so small hand movements blend out smoothly.
local function rollOutput()
    if not feedback then return roll end
    local weight = clamp((rollRelease - math.abs(roll)) / (rollRelease - rollCenter), 0, 1)
    return clamp(axis(roll) + weight * rollCorrection, -1, 1)
end

local function resetRoll()
    rollBias, rollCorrection = 0, 0
end

local function updateRoll(rate)
    if math.abs(roll) >= rollRelease then
        resetRoll()
        return
    end
    local limit = 0.12
    local braking = -0.35 * rate
    if math.abs(roll) <= rollCenter then
        -- Remember enough counter-stick to cancel a steady bias. Limit buildup on fast rolls.
        local change = -clamp(rate, -0.20, 0.20) * 0.20 * dt
        local combined = braking + rollBias
        if (change > 0 and combined < limit) or (change < 0 and combined > -limit) then
            rollBias = clamp(rollBias + change, -limit, limit)
        end
    end
    local target = clamp(braking + rollBias, -limit, limit)
    rollCorrection = rollCorrection + clamp(target - rollCorrection, -0.30 * dt, 0.30 * dt)
end

local function sendRoll()
    dispatch_action(nil, 2002, rollOutput())
end

-- Drive the simulated module's own spring-loaded HOTAS hat. A release ends
-- the switch press; it does not send the module's trim-reset command.
local trimCommands, trimDevice
local heldTrim, holdTicks, cooldown = nil, 0, 0
local trimFault = false
local trimAxes = {
    pitch = {positive="AFT", negative="FWD", direction=0, dwell=0, net=0},
    roll = {positive="RIGHT", negative="LEFT", direction=0, dwell=0, net=0}
}
local lastTrimAxis = "roll"
local pathReference, pathAngle, pathError
local pitchReleased = true
local function clearPath()
    pathReference, pathAngle, pathError = nil, nil, nil
end

local function followPath()
    if not pitchReleased then
        clearPath()
        return
    end
    local vertical, speed = sensor("getVerticalVelocity"), sensor("getTrueAirSpeed")
    if not vertical or not speed or speed <= 0 or math.abs(vertical) > speed then
        clearPath()
        return
    end
    pathAngle = math.deg(math.asin(vertical / speed))
    if not pathReference then
        pathReference = pathAngle
        logEvent(string.format("pitch released: path reference %.2f deg", pathReference))
    end
    pathError = pathReference - pathAngle
end
local function initTrim()
    dofile(LockOn_Options.script_path .. "devices.lua")
    dofile(LockOn_Options.script_path .. "command_defs.lua")
    trimCommands = {
        AFT={assert(hotas_commands.TRIM_BUTTON_AFT), -1},
        FWD={assert(hotas_commands.TRIM_BUTTON_FWD), 1},
        LEFT={assert(hotas_commands.TRIM_BUTTON_LEFT), -1},
        RIGHT={assert(hotas_commands.TRIM_BUTTON_RIGHT), 1}
    }
    trimDevice = assert(GetDevice(devices.HOTAS))
end

local function releaseHat()
    if not heldTrim then return true end
    local command = trimCommands[heldTrim][1]
    local ok = pcall(trimDevice.performClickableAction, trimDevice, command, 0)
    if ok then
        logEvent("trim release " .. heldTrim)
        heldTrim, holdTicks = nil, 0
    elseif not trimFault then
        logEvent("trim release failed; retrying")
        trimFault = true
    end
    return ok
end

local function clearTrimDemand()
    for _, state in pairs(trimAxes) do state.direction, state.dwell = 0, 0 end
end

local function observeTrim(state, direction)
    if direction ~= state.direction then state.direction, state.dwell = direction, 0 end
    if direction ~= 0 then state.dwell = math.min(75, state.dwell + 1) end
end

local function trimDirection(value, threshold)
    if value > threshold then return 1 end
    if value < -threshold then return -1 end
    return 0
end

local assistClock = 0
local function updateTrim(rate)
    if cooldown > 0 then cooldown = cooldown - 1 end
    if heldTrim then
        holdTicks = holdTicks - 1
        if holdTicks <= 0 or trimFault then releaseHat() end
        return
    end
    if trimFault then return end
    -- Pause the hat during a deliberate input or a rapid change of bank.
    if not pitchReleased or math.abs(roll) > rollCenter or math.abs(rate) > 0.12 then
        clearTrimDemand()
        return
    end
    observeTrim(trimAxes.pitch, pathError and trimDirection(pathError, 0.60) or 0)
    local rollDir = trimDirection(rollBias, 0.01)
    -- Do not add trim when the aircraft is already rolling back appreciably.
    if rollDir * rate > 0.015 then rollDir = 0 end
    observeTrim(trimAxes.roll, rollDir)
    if cooldown > 0 then return end
    local first = lastTrimAxis == "pitch" and "roll" or "pitch"
    for _, name in ipairs({first, lastTrimAxis}) do
        local state = trimAxes[name]
        local net = state.net + state.direction
        state.recent = state.recent or {}
        while state.recent[1] and assistClock - state.recent[1] >= 1000 do
            table.remove(state.recent, 1)
        end
        if state.dwell >= 75 and #state.recent < 4 then
            if not trimDevice then
                local ok, err = pcall(initTrim)
                if not ok then
                    logEvent("trim unavailable: " .. tostring(err))
                    trimFault = true
                    return
                end
            end
            local word = state.direction > 0 and state.positive or state.negative
            local cmd = trimCommands[word]
            heldTrim, holdTicks = word, 6
            local ok, err = pcall(trimDevice.performClickableAction, trimDevice, cmd[1], cmd[2])
            if not ok then
                logEvent("trim press failed: " .. tostring(err))
                trimFault = true
                releaseHat()
                return
            end
            table.insert(state.recent, assistClock)
            state.net, state.dwell = net, 0
            lastTrimAxis, cooldown = name, 100
            logEvent("trim press " .. word .. " net pulses=" .. tostring(net))
            return
        end
    end
end

local function direct(reason)
    releaseHat()
    clearTrimDemand()
    clearPath()
    active, feedback, standbyReason = false, false, nil
    pitchCorrection, ticks = 0, 0
    resetRoll()
    if pitchSeen then sendPitch() end
    if rollSeen then sendRoll() end
    report(reason)
end

-- Keep ten seconds of Direct samples in memory for comparison at the next engagement.
local sampleCount, nextSlot = 20, 1
local history = {}
local directTicks, postSamples = 0, 0
local function display(value, format)
    return value and string.format(format, value) or "unavailable"
end

local function sample(mode, speed, g, rate, demand)
    return string.format("%s IAS_KIAS=%s g=%s demandG=%s rollRate=%s p=%.3f outP=%.3f r=%.3f outR=%.4f rollBias=%.4f pathDeg=%s refDeg=%s",
        mode, display(speed and speed * 1.94384449, "%.1f"), display(g, "%.2f"),
        display(demand, "%.2f"), display(rate, "%.3f"),
        pitch, feedback and assisted(pitch, pitchCorrection) or pitch,
        roll, rollOutput(), rollBias, display(pathAngle, "%.2f"), display(pathReference, "%.2f"))
end

local function logBaseline()
    for offset = 0, sampleCount - 1 do
        local slot = (nextSlot + offset - 1) % sampleCount + 1
        if history[slot] then
            logEvent(string.format("baseline[%d] %s", offset - sampleCount + 1, history[slot]))
        end
    end
    history, nextSlot, directTicks, postSamples = {}, 1, 0, 0
end

local function measurements()
    local speed = sensor("getIndicatedAirSpeed")
    local g = sensor("getVerticalAcceleration")
    local rate = sensor("getRateOfRoll")
    return speed, g, rate
end

local function feedbackStandby(g, rate)
    local left = sensor("getWOW_LeftMainLandingGear")
    local right = sensor("getWOW_RightMainLandingGear")
    if (left or 0) > 0 or (right or 0) > 0 then return "weight on wheels" end
    if left == nil or right == nil then return "wheel sensors unavailable" end
    if not pitchSeen or not rollSeen then return "waiting for both assigned axes" end
    if not g or math.abs(g) >= 12 then return "invalid G feedback" end
    if not rate or math.abs(rate) >= 12 then return "invalid roll-rate feedback" end
end

local function suspendFeedback(reason)
    releaseHat()
    clearTrimDemand()
    clearPath()
    pitchCorrection = 0
    resetRoll()
    if feedback then
        feedback = false
        sendPitch()
        sendRoll()
    end
    if standbyReason ~= reason then
        standbyReason = reason
        logEvent("Assist stays on; corrections paused: " .. reason)
    end
end

local function leaveAssist(reason)
    direct(reason)
    announceMode("Off")
    directTicks, postSamples = 0, sampleCount
end

function SetCommand(command, value)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return end
    if command == PITCH then
        pitch, pitchSeen = clamp(value, -1, 1), true
        if math.abs(pitch) >= 0.05 then
            pitchReleased = false
            clearPath()
            releaseHat()
            clearTrimDemand()
        elseif math.abs(pitch) <= 0.03 then
            pitchReleased = true
        end
        sendPitch()
    elseif command == ROLL then
        roll, rollSeen = clamp(value, -1, 1), true
        if math.abs(roll) > rollCenter then releaseHat(); clearTrimDemand() end
        if math.abs(roll) >= rollRelease then resetRoll() end
        sendRoll()
    elseif command == TOGGLE then
        if value <= 0 then
            held = false
        elseif not held then
            held = true
            if active then
                leaveAssist("Direct (pilot toggle)")
            else
                local speed, g, rate = measurements()
                logBaseline()
                logEvent(sample("at toggle, Direct", speed, g, rate))
                active = true
                report("Assist")
                announceMode("On")
            end
        end
    end
end

function update()
    assistClock = assistClock + 1
    if not active then
        if heldTrim then releaseHat() end
        if not pitchSeen or not rollSeen then return end
        directTicks = directTicks + 1
        if directTicks < 25 then return end
        directTicks = 0
        local speed, g, rate = measurements()
        local line = sample("direct", speed, g, rate)
        history[nextSlot] = line
        nextSlot = nextSlot % sampleCount + 1
        if postSamples > 0 then
            logEvent(line)
            postSamples = postSamples - 1
        end
        return
    end
    local speed, g, rate = measurements()
    local reason = feedbackStandby(g, rate)
    if reason then
        suspendFeedback(reason)
        return
    end
    if not feedback then
        feedback, standbyReason = true, nil
        logEvent("Assist corrections active")
    end
    local base = axis(pitch)
    local demand = 1 + base * (base >= 0 and 3 or 1.4)
    followPath()
    local error = demand - g
    local target = math.abs(error) > 0.05 and clamp(0.06 * error, -0.06, 0.06) or 0
    if pitchReleased then
        -- No pitch command just because the current path climbs, descends, or carries more than 1 G.
        demand = nil
        target = pathError and clamp(0.016 * pathError, -0.06, 0.06) or 0
    end
    -- Only the small correction is rate-limited. Pilot commands pass through at once.
    pitchCorrection = pitchCorrection + clamp(target - pitchCorrection, -0.25 * dt, 0.25 * dt)
    updateRoll(rate)
    updateTrim(rate)
    sendPitch()
    sendRoll()
    ticks = ticks + 1
    if ticks % 25 == 0 then
        logEvent(sample("assist", speed, g, rate, demand))
    end
end

function release()
    releaseHat()
end

make_default_activity(dt)
need_to_be_closed = false

