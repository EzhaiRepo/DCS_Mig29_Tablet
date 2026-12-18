-- MiG-29A INDI flight control (replaces the MiGTablet Experimental FBW device in the same slot)
--
-- Closed-loop Incremental Nonlinear Dynamic Inversion on top of the stock MiG-29A, all three axes:
--
--     u = u0 + G(x0)^-1 ( nu - omega_dot0 - A dx )
--
--   u           the pitch / roll / pedal inputs handed to the MiG's own control system
--   u0          what those inputs actually were a moment ago, passed through the actuator lag
--               model and the same filter as the sensors so both are time aligned
--   nu          angular acceleration expected for the next moment (rate command + feed-forward)
--   omega_dot0  angular acceleration measured now (cockpit rate sensors, filtered, differentiated)
--   G(x0)       control effectiveness (rad/s^2 per unit input), scaled with dynamic pressure. Fitted
--               to flight 3 telemetry; diagonal plus the roll -> yaw coupling. ED's aerodynamics, the
--               ARU gearing, the boosters and the SAU are not modelled: they sit in omega_dot0.
--   A dx        pitch only: the change of pitch stability expected during the ~0.15 s between the
--               measurement and the moment the input acts
--
-- Modes (toggle: "MiG INDI - Toggle", your former FBW toggle key):
--   DIRECT  your stick and pedals pass straight through. The stock jet. (In-flight G estimates are
--           logged here for checking; the controller does not use them.)
--   INDI    rate command / attitude hold, at once on every bound axis.
--   STANDBY INDI selected but on the ground, below 30 m/s IAS or bad sensor data: direct pass-through.
-- Every flight starts with INDI selected (cfg.defaultOn).
-- Pedals: bind your rudder axis to "MiG INDI - Yaw" (and clear the stock Rudder axis) for yaw
-- INDI. Without that binding INDI runs pitch and roll and leaves the stock rudder alone.

local PITCH, ROLL, TOGGLE, YAW = 3988, 3989, 3990, 3991
local DT = 0.01
local sensors = get_base_data()

local cfg = {
    gain = {3.5, 3.5, 2.5},          -- rate error gains (1/s) in nu: p, q, r
    tauRef = 0.25,                   -- pilot command shaping (s)
    wn = 30, wnYaw = 15, zeta = 0.75, -- sensor / input sync filter (DCS rate sensors are clean, so it can be fast)
    -- Transport delay input -> surface, fitted to the flight 3 telemetry (tools/fit_windows.py):
    -- pitch ~60 ms, yaw ~70 ms; roll ~20-30 ms (flight 4: in-flight estimate and flutter onset agree).
    -- Delay + lag + filter align u0 with omega_dot0.
    delayCand = {0, 2, 4, 6, 9, 12, 16, 20}, -- candidates in 10 ms ticks for the in-flight check
    delay0 = {3, 6, 7},              -- ticks; used unless the in-flight fit is good (fitMax)
    delayFloor = {0, 6, 4},          -- an in-flight result never goes below these
    guardOut = 0.03, guardAcc = 0.12, -- output swing / acceleration that counts as oscillation. Real ones were
                                     -- +-0.12 and +-0.25 of pitch input; sensor noise gives about 0.01-0.02
    useIdent = false,                -- in-flight estimate is logged only. It picked 40 ms for an 80 ms yaw
                                     -- channel in the test; the values fitted from telemetry are used
    fitMax = 0.2,                    -- in-flight G/delay is used only if it leaves < 20 % unexplained
                                     -- (flight 3 had 47-82 % and was trusted anyway: that was the fault)
    tauAct = 0.04,                   -- surface lag (s)
    pMax = 2.6, qUp = 0.50, qDn = 0.35, rMax = 0.35,
    nMax = 9.0, nMin = -3.0, alphaMaxDeg = 22,
    -- Roll at high AoA (flight 4): the ailerons fade from ~17 deg, do nothing by ~20 and slightly reverse at
    -- 23, so the loop ran them to the stop for no roll. Full aileron up to ailFull deg, ailMin from ailFade.
    ailFull = 18, ailFade = 21, ailMin = 0.3,
    -- Roll stick during a hard pull lowers the AoA limit by up to rollUnload deg, to where ailerons work.
    rollUnload = 6, 
    -- Near full roll stick (0.5 -> 0.9) in slow flight it is rollUnloadSlow: at 13 deg the ailerons have about
    -- twice the effect they have at 16. None of this extra above slowRollHi (m/s IAS).
    rollUnloadSlow = 9,
    slowRollLo = 118, slowRollHi = 150,
    -- Slow roll (flight 5): from ~8 deg AoA the ailerons fade, but the rudder still yaws the jet and rolls it
    -- the same way. While the aileron is at its limit and the stick asks for more roll, hold up to sideMax deg
    -- of sideslip on the side that helps. Grows in from assistLo to assistHi deg AoA.
    sideMax = 8, assistLo = 10, assistHi = 14, assistTau = 0.25,
    nuMax = {6.0, 3.0, 1.5},
    inputRate = {3.0, 1.5, 2.0},     -- max change of each output per second (full scale = 1); pitch kept
                                     -- slower than the stabilator, so the surface never lags behind u0
    -- Control effectiveness G0, rad/s^2 per unit input at qbar = qbarRef, raw sensor axes. Fitted to
    -- flight 3 in 6 s windows that the model explains to > 80 % (tools/fit_windows.py):
    -- pitch ~8.5; yaw 1.2-1.8 over flights 3 and 4; roll 7-9 (flight 4, see below). Pitch had been set to 1.8, over 4x too small: every increment was too
    -- large, which was the once-per-second pitch swing.
    -- The signs are DCS's: +roll input -> +getRateOfRoll, +pull -> +getRateOfPitch,
    -- +right pedal -> NEGATIVE getRateOfYaw. Fixed: learning can never flip an axis.
    -- Roll was 4.0 until flight 4, half the real value: 5 Hz flutter right after INDI ON, then the guard
    -- held the gain at a third, which made roll sluggish.
    G0 = {8.0, 8.4, -1.5},
    Gyr = -0.35,                     -- measured coupling: roll input -> yaw acceleration (raw axes)
    gLo = 0.8, gHi = 1.4,            -- a good in-flight fit may move G only inside this range
    gSafety = {1.0, 1.0, 1.0},
    -- The state term of the INDI expansion, omega_dot_next = omega_dot0 + A dx + G du. It may be dropped
    -- only if nothing changes between the measurement and the moment the input acts. Here that takes
    -- ~0.15 s (filter + delay + surface), and the pitch stability -Ma*alpha moves a lot in that time.
    -- Fitted Ma is 12-18; a bit less is used so an error leaves the jet slower, not over-driven.
    MaLo = 12, MaHi = 16,            -- at 230 kt and 480 kt IAS, linear between
    defaultOn = true,                -- start every flight with INDI selected; the toggle gives DIRECT
    -- In the air INDI stays on down to flyOff (m/s IAS) and returns above flyOn. Until flight 5 it dropped
    -- out at 70 m/s: at 137 kt with full stick that removed the AoA limit in the middle of a slow fight.
    flyOff = 30, flyOn = 40,
    -- slow flight only (full effect below slowLo, none above slowHi, m/s IAS): with little aft stick the
    -- AoA limit drops to alphaCalm, so a slow jet with the stick released does not float up to 22 deg.
    alphaCalm = 16, slowLo = 75, slowHi = 100,
    handBack = 2.0,                  -- input units per second when INDI hands back to the stick at touchdown
    minSamples = 120, minSpeed = 70, -- learning confidence and minimum IAS (m/s)
    qbarRef = 15000,
}

------------------------------------------------------------------------------------------------
local function clamp(x, lo, hi) return x < lo and lo or (x > hi and hi or x) end
local function sgn(x) return x < 0 and -1 or 1 end
local function logEvent(text) if log and log.write then log.write("MIG29_INDI", log.INFO, text) end end
local function report(text, t)
    logEvent(text)
    if show_message_to_user then pcall(show_message_to_user, "MiG INDI: " .. text, t or 4) end
end
local function sensor(name)
    local f = sensors and sensors[name]
    if not f then return nil end
    local ok, v = pcall(f)
    if ok and type(v) == "number" and v == v and math.abs(v) < 1e9 then return v end
end
local function now()
    if get_model_time then local ok, t = pcall(get_model_time); if ok and type(t) == "number" then return t end end
end

-- 2nd-order low pass with derivative output
-- (yaw is slower: its effectiveness is low, so noise would turn into large pedal inputs)
local function LP2(axis) return {y = 0, yd = 0, init = false, wn = axis == 3 and cfg.wnYaw or cfg.wn} end
local function lpStep(f, x, dt)
    if not f.init then f.y, f.yd, f.init = x, 0, true; return end
    local n = 4
    local h = dt / n
    for _ = 1, n do
        local ydd = f.wn * f.wn * (x - f.y) - 2 * cfg.zeta * f.wn * f.yd
        f.yd = f.yd + ydd * h
        f.y = f.y + f.yd * h
    end
end

------------------------------------------------------------------------------------------------
-- state
local pilot = {0, 0, 0}            -- pitch, roll, yaw (as received: +pull, +right, +right pedal)
local seen = {false, false, false}
local out = {0, 0, 0}              -- what we last sent
-- oscillation guard (backup): if an axis keeps reversing while the stick is steady, the G used on it is
-- raised, i.e. the loop gain lowered, until it stops. It then keeps that setting for minutes.
local guard = {1, 1, 1}
local guardLP, guardE = {0, 0, 0}, {0, 0, 0}
local lagU = {0, 0, 0}             -- actuator-lag model of out
local hist = {{}, {}, {}}          -- recent outputs, for the transport-delay model
local fOmega = {LP2(1), LP2(2), LP2(3)}
local fU = {LP2(1), LP2(2), LP2(3)}
local prevWd, prevUf, prevSt
local lastT
local mode = cfg.defaultOn and "INDI" or "DIRECT"   -- DIRECT, INDI
local flightState = {side = 0, corr = 0, n = 0, ww = 0, dd = 0, announced = not cfg.defaultOn, flying = false, handing = {false, false, false}}
-- sideslip direction: 3 s of data that agree with the kinematics, else 0 (= not used)
local function betaDir()
    if flightState.n <= 300 or math.abs(flightState.corr) <= 0.4 * math.sqrt(flightState.ww * flightState.dd) then return 0 end
    return flightState.corr > 0 and 1 or -1
end
local held = false
local engagedAxes = {false, false, false}
local ref, refDot = {0, 0, 0}, {0, 0, 0}
local blend = 1                    -- 1 = fully pilot (used for bumpless hand-back)
local gammaHold, gammaHeld
local ticks = 0
local udp
local standbyReason

-- RLS: three rows (outputs p, q, r in raw sensor axes). Regressors per row: the three normalised
-- input changes (their coefficients ARE G) plus the changes of the aircraft's own state (rates,
-- alpha, beta). The state terms soak up the aerodynamic response so it is not mistaken for G.
local NR = 8
local G = {}
for i = 1, 3 do G[i] = {0, 0, 0, 0, 0, 0, 0, 0} end
local P = {}
local nInfo = {0, 0, 0}            -- informative samples per input
local signHist = {0, 0, 0}         -- consecutive updates with the same diagonal sign
local lastSign = {0, 0, 0}
local function resetP(i)
    P[i] = {}
    for a = 1, NR do
        P[i][a] = {}
        for b = 1, NR do P[i][a][b] = (a == b) and (a <= 3 and 400 or 50) or 0 end
    end
end
for i = 1, 3 do resetP(i) end

-- signs of physical axes in the sensor frame: fixed from the measured DCS prior
local function axisSign(i) return sgn(cfg.G0[i]) end
local function confident(i)
    return nInfo[i] >= cfg.minSamples and signHist[i] >= 40 and sgn(G[i][i]) == axisSign(i)
end

-- Delay identification. For every axis and every candidate delay the device keeps its own copy of
-- "input -> delay -> lag -> sync filter" and a small RLS fit
--     d(omega_dot) = g * s * du + c1 * d(omega) + c2 * d(alpha) + c3 * d(beta)
-- The candidate whose fit leaves the smallest residual (and has the right sign) is the delay the jet
-- really has; the controller then uses that delay for u0 and that g as the diagonal of G.
-- The first flight log showed why: a guessed delay too short -> 5 Hz buzz, too long -> sluggish.
local NI = 4   -- regressors: s*du (its coefficient is g), d(omega_i), d(alpha), d(beta)
local function identP() local P = {} for a = 1, NI do P[a] = {} for b = 1, NI do P[a][b] = a == b and 2000 or 0 end end return P end
local ident = {}
local identPrevA, identPrevB
for i = 1, 3 do
    ident[i] = {best = nil, cand = {}}
    for k = 1, #cfg.delayCand do
        ident[i].cand[k] = {lag = 0, f = LP2(i), prev = nil, th = {0, 0, 0, 0}, P = identP(),
                            res = 0, yv = 1e-9, n = 0}
    end
end
local function identStep(c, x, y)
    local P, th = c.P, c.th
    local Px, den, pred = {}, 0.998, 0
    for a = 1, NI do
        local sum = 0
        for b = 1, NI do sum = sum + P[a][b] * x[b] end
        Px[a] = sum
        den = den + x[a] * sum
        pred = pred + (th[a] or 0) * x[a]
    end
    local e = y - pred
    c.res = c.res + (e * e - c.res) * 0.003
    c.yv = c.yv + (y * y - c.yv) * 0.003
    for a = 1, NI do th[a] = (th[a] or 0) + Px[a] / den * e end
    local tr = 0
    for a = 1, NI do
        for b = 1, NI do P[a][b] = (P[a][b] - Px[a] * Px[b] / den) / 0.998 end
        tr = tr + P[a][a]
    end
    if tr > 1e5 or tr ~= tr then c.P = identP() end
    c.n = c.n + 1
end
local function identPick(i)
    local bestK, bestScore
    for k, c in ipairs(ident[i].cand) do
        if c.n > 150 and sgn(c.th[1]) == axisSign(i) then
            local score = c.res / math.max(c.yv, 1e-9)
            if not bestScore or score < bestScore then bestK, bestScore = k, score end
        end
    end
    -- candidates the data cannot tell apart (within 10 % of the best) count as a tie: take the
    -- middle one, not the shortest (too short a delay is what made the loop buzz)
    if bestK then
        local tied = {}
        for k, c in ipairs(ident[i].cand) do
            if c.n > 150 and sgn(c.th[1]) == axisSign(i) and c.res / math.max(c.yv, 1e-9) <= bestScore * 1.10 then tied[#tied + 1] = k end
        end
        bestK = tied[math.floor(#tied / 2) + 1] or bestK   -- middle, upper one on an even count
    end
    ident[i].best, ident[i].score = bestK, bestScore
end
-- an in-flight result counts only if its fit is good
local function identGood(i)
    local e = ident[i]
    return cfg.useIdent and e.best and e.score and e.score < cfg.fitMax and e.cand[e.best] or nil
end
local function axisDelay(i)
    return identGood(i) and math.max(cfg.delayFloor[i], cfg.delayCand[ident[i].best]) or cfg.delay0[i]
end
local function identG(i)
    local c = identGood(i)
    return c and math.abs(c.th[1]) or nil
end

-- G actually used by the controller. Diagonal: the fitted G0, moved by the in-flight estimate only
-- when that fit is good, and only inside [gLo, gHi]. Coupling: the measured roll -> yaw term.
local function Gused(i, j)
    if i == j then
        local g0 = math.abs(cfg.G0[i])
        local gi = identG(i)
        return axisSign(i) * (gi and clamp(gi, cfg.gLo * g0, cfg.gHi * g0) or g0) * cfg.gSafety[i] * guard[i]
    end
    return (i == 3 and j == 1) and cfg.Gyr or 0
end

-- bank-angle sign: the sim's roll angle may be either convention; learn it from roll rate
local phiCorr, phiN = 0, 0
-- same for sideslip: standard beta grows when the nose yaws left (beta_dot ~ -r); learn the sensor sign
local prevBeta
local prevPhi

------------------------------------------------------------------------------------------------
-- persistence of the learned G (so the next flight engages at once)
local store
do
    local ok, dir = pcall(function() return lfs and lfs.writedir and lfs.writedir() end)
    if ok and dir then store = dir .. "Logs/MiG29-INDI-learned.lua" end
end
local function saveG()
    if not store or not io or not io.open then return end
    local f = io.open(store, "w")
    if not f then return end
    f:write("return {G={")
    for i = 1, 3 do
        f:write("{")
        for j = 1, NR do f:write(string.format("%.6g,", G[i][j])) end
        f:write("},")
    end
    f:write(string.format("},n={%d,%d,%d},id={", nInfo[1], nInfo[2], nInfo[3]))
    for i = 1, 3 do
        local k = ident[i].best
        if k then f:write(string.format("{%d,%.6g,%.6g},", k, ident[i].cand[k].th[1], ident[i].cand[k].th[2]))
        else f:write("false,") end
    end
    f:write(string.format("},phi=%d,beta=%d}\n", phiN > 50 and sgn(phiCorr) or 0, betaDir()))
    f:close()
end
local function loadG()
    if not store or not loadfile then return end
    local chunk = loadfile(store)
    if not chunk then return end
    local ok, t = pcall(chunk)
    if not ok or type(t) ~= "table" or type(t.G) ~= "table" then return end
    for i = 1, 3 do for j = 1, NR do
        local v = t.G[i] and tonumber(t.G[i][j])
        if v and v == v and math.abs(v) < 1e3 then G[i][j] = v end
    end end
    for i = 1, 3 do
        local n = t.n and tonumber(t.n[i]) or 0
        nInfo[i] = math.min(n, cfg.minSamples)
        if n >= cfg.minSamples and G[i][i] ~= 0 then signHist[i], lastSign[i] = 40, sgn(G[i][i]) end
        for j = 1, 3 do P[i][j][j] = 20 end   -- learned values start trusted, still adapt
    end
    -- sensor directions found on earlier flights: used from the start, still outvoted by new evidence
    if t.phi == 1 or t.phi == -1 then phiCorr, phiN = 5 * t.phi, 51 end
    if t.beta == 1 or t.beta == -1 then flightState.corr, flightState.n, flightState.ww, flightState.dd = 0.2 * t.beta, 301, 0.2, 0.2 end
    logEvent(string.format("loaded %s (bank sign %s, sideslip sign %s)", store, tostring(t.phi), tostring(t.beta)))
end
pcall(loadG)

------------------------------------------------------------------------------------------------
-- optional live telemetry to the scope (127.0.0.1:49331) if LuaSocket is reachable here
do
    local ok, socket = pcall(function()
        if package and lfs and lfs.currentdir then
            package.path = package.path .. ";" .. lfs.currentdir() .. "/LuaSocket/?.lua"
            package.cpath = package.cpath .. ";" .. lfs.currentdir() .. "/LuaSocket/?.dll"
        end
        return require("socket")
    end)
    if ok and socket and socket.udp then
        udp = socket.udp()
        if udp then pcall(udp.settimeout, udp, 0) end
    end
end

------------------------------------------------------------------------------------------------
local function rlsUpdate(i, x, y)
    local Pi, th = P[i], G[i]
    local Px = {}
    local den, pred = 0.997, 0
    for a = 1, NR do
        local sum = 0
        for b = 1, NR do sum = sum + Pi[a][b] * x[b] end
        Px[a] = sum
        den = den + x[a] * sum
        pred = pred + th[a] * x[a]
    end
    local err = y - pred
    for a = 1, NR do th[a] = th[a] + Px[a] / den * err end
    local tr = 0
    for a = 1, NR do
        for b = 1, NR do Pi[a][b] = (Pi[a][b] - Px[a] * Px[b] / den) / 0.997 end
        tr = tr + Pi[a][a]
    end
    if tr > 6000 or tr ~= tr then resetP(i) end
    for a = 1, NR do th[a] = clamp(th[a], a <= 3 and -60 or -300, a <= 3 and 60 or 300) end
end

local function solve(A, b, n)  -- small dense solve with partial pivoting; A is n x n
    local M = {}
    for i = 1, n do M[i] = {}; for j = 1, n do M[i][j] = A[i][j] end; M[i][n + 1] = b[i] end
    for c = 1, n do
        local p = c
        for r = c + 1, n do if math.abs(M[r][c]) > math.abs(M[p][c]) then p = r end end
        if math.abs(M[p][c]) < 1e-9 then return nil end
        M[c], M[p] = M[p], M[c]
        for r = 1, n do
            if r ~= c then
                local f = M[r][c] / M[c][c]
                for k = c, n + 1 do M[r][k] = M[r][k] - f * M[c][k] end
            end
        end
    end
    local x = {}
    for i = 1, n do x[i] = M[i][n + 1] / M[i][i] end
    return x
end

local CMD = {2002, 2001, 2003}   -- internal order roll, pitch, yaw -> DCS roll, pitch, rudder

local function direct(reason)
    mode = "DIRECT"
    for i = 1, 3 do engagedAxes[i] = false end
    blend = 1
    report(reason)
end

------------------------------------------------------------------------------------------------
function SetCommand(command, value)
    if type(value) ~= "number" or value ~= value then return end
    local idx = command == PITCH and 2 or command == ROLL and 1 or command == YAW and 3 or nil
    -- internal axis order: 1 roll (p), 2 pitch (q), 3 yaw (r)
    if idx then
        pilot[idx], seen[idx] = clamp(value, -1, 1), true
        if mode == "DIRECT" or not engagedAxes[idx] then
            out[idx] = pilot[idx]
            dispatch_action(nil, CMD[idx], out[idx])
        end
    elseif command == TOGGLE then
        if value <= 0 then held = false
        elseif not held then
            held = true
            if mode == "INDI" then
                saveG()
                direct("DIRECT (stock MiG-29A)")
            else
                mode, blend = "INDI", 0
                gammaHeld = false
                standbyReason = nil
                local names, parts = {"roll", "pitch", "yaw"}, {}
                for i = 1, 3 do
                    parts[#parts + 1] = names[i] .. string.format(" %dms%s", axisDelay(i) * 10, identGood(i) and " measured" or "")
                end
                report("INDI ON  (" .. table.concat(parts, ", ") .. ")"
                    .. (seen[3] and "" or "  (yaw: bind pedals to MiG INDI - Yaw)"))
                for i = 1, 3 do ref[i], refDot[i] = 0, 0 end
                ref.init = false
            end
        end
    end
end

-- map pilot command index to the INDI axis index (they are the same order: roll, pitch, yaw)
local function shape(x)
    local m = math.max(0, math.abs(x) - 0.02) / 0.98
    return sgn(x) * (0.4 * m + 0.6 * m * m * m)
end

function update()
    local t = now()
    if not t then return end
    if not lastT then lastT = t; return end
    local dt = t - lastT
    if dt <= 0 then return end          -- paused
    lastT = t
    if dt > 0.1 then                      -- long stall: restart filters
        for i = 1, 3 do fOmega[i].init, fU[i].init = false, false end
        prevWd, prevUf = nil, nil
        return
    end
    ticks = ticks + 1

    -- sensors (raw sim conventions)
    local w = {sensor("getRateOfRoll"), sensor("getRateOfPitch"), sensor("getRateOfYaw")}
    local ias, tas = sensor("getIndicatedAirSpeed"), sensor("getTrueAirSpeed")
    local alpha, nz = sensor("getAngleOfAttack"), sensor("getVerticalAcceleration")
    local phi, theta = sensor("getRoll"), sensor("getPitch")
    local vv = sensor("getVerticalVelocity")
    local wowL, wowR = sensor("getWOW_LeftMainLandingGear"), sensor("getWOW_RightMainLandingGear")
    local valid = w[1] and w[2] and w[3] and ias and tas and alpha and nz
    if not valid then
        if mode == "INDI" and standbyReason ~= "sensors" then standbyReason = "sensors"; report("STANDBY (sensor data unavailable)") end
        return
    end

    -- filters: rates -> omega_f, omega_dot0 ; inputs -> actuator lag -> same filter -> u0
    -- the increment already sent but still in the delay is not counted in u0 yet: without this
    -- the loop keeps adding increments that are in flight, which is the 5 Hz chatter seen in DCS
    local qbar = 0.5 * 1.225 * ias * ias
    local s = math.max(qbar, 500) / cfg.qbarRef
    local airborne = (wowL or 0) <= 0 and (wowR or 0) <= 0 and ias > cfg.minSpeed
    local maxD = cfg.delayCand[#cfg.delayCand]
    local identOn = airborne and mode ~= "INDI"
    local betaNow = sensor("getAngleOfSlide") or 0
    local dAlpha = identPrevA and (alpha - identPrevA) or nil
    local dBeta = identPrevB and (betaNow - identPrevB) or 0
    identPrevA, identPrevB = alpha, betaNow
    for i = 1, 3 do
        local wOld, wdOld = fOmega[i].y, fOmega[i].yd
        lpStep(fOmega[i], w[i], dt)
        local h = hist[i]
        h[#h + 1] = out[i]
        while #h > maxD + 1 do table.remove(h, 1) end
        local function back(d) return h[math.max(1, #h - d)] end
        -- the controller's own u0, with the measured delay of this axis
        lagU[i] = lagU[i] + (back(axisDelay(i)) - lagU[i]) * math.min(1, dt / cfg.tauAct)
        lpStep(fU[i], lagU[i], dt)
        -- delay identification: every candidate runs the same chain, fitted while flying direct
        local dy, dw = fOmega[i].yd - wdOld, fOmega[i].y - wOld
        for k, c in ipairs(ident[i].cand) do
            c.lag = c.lag + (back(cfg.delayCand[k]) - c.lag) * math.min(1, dt / cfg.tauAct)
            lpStep(c.f, c.lag, dt)
            local x1 = c.prev and s * (c.f.y - c.prev) or 0
            c.prev = c.f.y
            if identOn and fOmega[i].init and math.abs(x1) > 2e-5 and dAlpha then identStep(c, {x1, dw, dAlpha, dBeta}, dy) end
        end
        if identOn and ticks % 50 == 0 then identPick(i) end
    end
    local wd = {fOmega[1].yd, fOmega[2].yd, fOmega[3].yd}
    local u0 = {fU[1].y, fU[2].y, fU[3].y}

    -- learn the coupling terms of G from increments, only airborne and with real excitation
    local beta = sensor("getAngleOfSlide") or 0
    local st = {fOmega[1].y, fOmega[2].y, fOmega[3].y, alpha, beta}
    -- learn only while the pilot flies directly: in closed loop the input increments are driven by
    -- the state and the estimate would drift (it can even flip sign). G is frozen while INDI flies.
    if prevWd and prevUf and prevSt and airborne and mode ~= "INDI" then
        local x = {s * (u0[1] - prevUf[1]), s * (u0[2] - prevUf[2]), s * (u0[3] - prevUf[3])}
        for k = 1, 5 do x[3 + k] = st[k] - prevSt[k] end
        local ex = math.abs(x[1]) + math.abs(x[2]) + math.abs(x[3])
        if ex > 4e-4 then
            for i = 1, 3 do rlsUpdate(i, x, wd[i] - prevWd[i]) end
            for j = 1, 3 do
                if math.abs(x[j]) > 2e-4 and math.abs(x[j]) > 0.5 * ex then
                    nInfo[j] = nInfo[j] + 1
                    local sg = sgn(G[j][j])
                    if sg == lastSign[j] then signHist[j] = signHist[j] + 1 else signHist[j], lastSign[j] = 0, sg end
                end
            end
        end
    end
    prevWd, prevUf, prevSt = wd, u0, st

    -- physical (stick-sense) rates: positive = the direction positive input drives
    local sig = {axisSign(1), axisSign(2), axisSign(3)}
    local ws = {sig[1] * w[1], sig[2] * w[2], sig[3] * w[3]}
    -- learn which way the roll angle sensor counts (needed for turn coordination)
    if phi and prevPhi and airborne and math.abs(ws[1]) > 0.1 then
        local dphi = (phi - prevPhi) / dt
        if math.abs(dphi) < 5 then phiCorr, phiN = phiCorr + ws[1] * dphi, phiN + 1 end
    end
    prevPhi = phi
    -- sideslip sensor direction: compare its change with beta_dot = p sin(a) - r cos(a) + g/V sin(bank),
    -- which holds in any mode (INDI is on from the start, so it can not wait for DIRECT flying)
    if prevBeta and airborne and phi and phiN > 50 then
        local db = (beta - prevBeta) / dt
        local want = ws[1] * math.sin(alpha) - ws[3] * math.cos(alpha)
            + 9.81 / math.max(tas, 60) * math.sin(sgn(phiCorr) * phi) * (theta and math.cos(theta) or 1)
        if math.abs(db) < 2 and math.abs(want) > 0.02 then 
            flightState.corr, flightState.n = flightState.corr + want * db, flightState.n + 1
            flightState.ww, flightState.dd = flightState.ww + want * want, flightState.dd + db * db
        end
    end
    prevBeta = beta
    local betaSign = betaDir()
    if betaSign == 0 then betaSign = nil end
    local phiSign = phiN > 50 and sgn(phiCorr) or nil

    if mode ~= "INDI" then
        if ticks % 100 == 0 then
            local function id(i)
                local k = ident[i].best
                if not k then return "-" end
                local c = ident[i].cand[k]
                return string.format("%dms g=%.2f fit=%.2f", cfg.delayCand[k] * 10, c.th[1], ident[i].score or -1)
            end
            logEvent(string.format("direct t=%.1f ias=%.0f roll[%s] pitch[%s] yaw[%s]", t, ias, id(1), id(2), id(3)))
        end
        if ticks % 3000 == 0 then saveG() end
        return
    end

    -- INDI selected: standby only on the wheels or with almost no airspeed
    if not flightState.announced then flightState.announced = true; report("INDI ON by default  (toggle for the stock jet)", 6) end
    local wheels = (wowL or 0) > 0 or (wowR or 0) > 0
    flightState.flying = not wheels and ias > (flightState.flying and cfg.flyOff or cfg.flyOn)
    nz = clamp(nz, -12, 12)
    if not flightState.flying then
        local reason = wheels and "on the ground" or "no airspeed"
        if standbyReason ~= reason then
            if not standbyReason then flightState.handing = {engagedAxes[1], engagedAxes[2], engagedAxes[3]} end
            standbyReason = reason; report("STANDBY (" .. reason .. ")")
        end
        for i = 1, 3 do if seen[i] then
            local step = cfg.handBack * dt
            -- ease from what INDI was holding to the stick, then follow the stick exactly
            out[i] = flightState.handing[i] and out[i] + clamp(pilot[i] - out[i], -step, step) or pilot[i]
            if math.abs(out[i] - pilot[i]) < 1e-6 then flightState.handing[i] = false end
            dispatch_action(nil, CMD[i], out[i])
        end end
        ref.init, flightState.side = false, 0
        return
    elseif standbyReason then
        standbyReason = nil
        report("INDI active")
    end

    -- which axes run INDI now
    for i = 1, 3 do engagedAxes[i] = seen[i] end

    -- references (stick-sense frame)
    local V = math.max(tas, 60)
    local g0 = 9.81
    local pin, rin, yin = shape(pilot[2]), shape(pilot[1]), seen[3] and shape(pilot[3]) or 0
    local cth = theta and math.cos(theta) or 1
    local phiPhys = (phi and phiSign) and phiSign * phi or 0
    local phiC = clamp(phiPhys, -1.3, 1.3)
    local turning = math.abs(phiPhys) < 1.3   -- no turn compensation steep or inverted
    local qTurn = turning and g0 / V * math.tan(phiC) * math.sin(phiC) * cth or 0
    local rTurn = (turning and phiSign) and g0 / V * math.sin(phiC) * cth or 0
    local handsOff = math.abs(pilot[2]) < 0.03 and math.abs(phiPhys) < 1.2
    local gamma = (vv and tas > 1) and math.asin(clamp(vv / tas, -1, 1)) or 0
    if not handsOff or not gammaHeld then gammaHold, gammaHeld = gamma, handsOff end
    local qPath = handsOff and clamp(0.5 * (gammaHold - gamma), -0.06, 0.06) or 0
    -- g command: full aft stick asks for the pitch rate that holds nMax at this speed and attitude
    local gz = cth * math.cos(phiPhys)                  -- share of gravity along the lift axis
    local qHold = qTurn + qPath
    local qc
    if pin >= 0 then
        qc = qHold + pin * (math.min(cfg.qUp, (cfg.nMax - gz) * g0 / V) - qHold)
    else
        qc = qHold + pin * math.min(cfg.qDn, (1 - cfg.nMin) * g0 / V)
    end
    local ul = cfg.rollUnload + (cfg.rollUnloadSlow - cfg.rollUnload) * clamp((math.abs(pilot[1]) - 0.5) / 0.4, 0, 1)
        * clamp((cfg.slowRollHi - ias) / (cfg.slowRollHi - cfg.slowRollLo), 0, 1)
    local alphaMax = cfg.alphaMaxDeg - ul * clamp((math.abs(pilot[1]) - 0.15) / 0.45, 0, 1)
    local slow = clamp((cfg.slowHi - ias) / (cfg.slowHi - cfg.slowLo), 0, 1)
    local calm = cfg.alphaCalm + (cfg.alphaMaxDeg - cfg.alphaCalm) * clamp(pilot[2] / 0.5, 0, 1)
    alphaMax = math.min(alphaMax, alphaMax + slow * (calm - alphaMax))
    -- AoA limit: alpha_dot = q - g0/V (nz - gz), so cap alpha_dot, not q. The pull is untouched
    -- until alpha is close to the limit, and the turn rate there stays available.
    qc = math.min(qc, (nz - gz) * g0 / V + 2.5 * (math.rad(alphaMax) - alpha))
    local pc = cfg.pMax * rin
    local betaStd = betaSign and betaSign * beta or 0
    local rc = cfg.rMax * yin + rTurn + ws[1] * math.tan(clamp(alpha, 0, 0.6)) + 1.5 * (betaStd + (betaSign and flightState.side or 0))
    local cmd = {pc, qc, rc}
    if not ref.init then for i = 1, 3 do ref[i] = ws[i] end; ref.init = true end
    local nu = {}
    for i = 1, 3 do
        refDot[i] = (cmd[i] - ref[i]) / cfg.tauRef
        ref[i] = ref[i] + refDot[i] * dt
        local n = refDot[i] + cfg.gain[i] * (ref[i] - ws[i])
        nu[i] = clamp(n, -cfg.nuMax[i], cfg.nuMax[i])
    end

    -- INDI increment on the engaged axes. Work in raw sensor axes: e_raw = sig*(nu) - wd.
    -- Non-engaged inputs follow the pilot; their change is fed forward through G.
    local eng, idx = {}, {}
    for i = 1, 3 do if engagedAxes[i] then eng[#eng + 1] = i; idx[i] = #eng end end
    local ail = clamp(1 - (math.deg(alpha) - cfg.ailFull) / (cfg.ailFade - cfg.ailFull), 0, 1)
    local uMax = {cfg.ailMin + (1 - cfg.ailMin) * ail, 1, 1}
    local du = {0, 0, 0}
    for j = 1, 3 do
        if not engagedAxes[j] and seen[j] then du[j] = pilot[j] - u0[j] end
    end
    if #eng > 0 then
        local A, b = {}, {}
        for a, i in ipairs(eng) do
            A[a] = {}
            local rhs = sig[i] * nu[i] - wd[i]
            if i == 2 then
                local Ma = cfg.MaLo + (cfg.MaHi - cfg.MaLo) * clamp((ias - 118) / 129, 0, 1)
                local alphaDot = ws[2] - (nz - gz) * g0 / V
                local T = 2 * cfg.zeta / cfg.wn + axisDelay(2) * 0.01 + cfg.tauAct
                rhs = rhs + sig[2] * Ma * s * clamp(alphaDot, -0.5, 0.5) * T
            end
            for j = 1, 3 do
                local gij = Gused(i, j) * s
                if engagedAxes[j] then A[a][idx[j]] = gij else rhs = rhs - gij * du[j] end
            end
            b[a] = rhs
        end
        local x = solve(A, b, #eng)
        if x then for a, i in ipairs(eng) do du[i] = x[a] end end
        -- The aileron can only give what is left before its limit. Until flight 5 the yaw row was solved with
        -- the full, impossible roll increment, so it held back rudder to balance aileron that never came:
        -- in slow full-stick rolls the rudder averaged zero and ~5 deg of sideslip built up against the roll.
        local short = 0
        if x and engagedAxes[1] then
            local want = u0[1] + du[1]
            local got = clamp(want, -uMax[1], uMax[1])
            short = want - got
            du[1] = got - u0[1]
            if engagedAxes[3] then du[3] = du[3] + Gused(3, 1) * short / Gused(3, 3) end
        end
        local k = clamp((math.deg(alpha) - cfg.assistLo) / (cfg.assistHi - cfg.assistLo), 0, 1)
        -- only in the direction the pilot is asking for
        local help = short * pilot[1] > 0 and clamp(short, -1, 1) * math.abs(pilot[1]) or 0
        flightState.side = flightState.side + (k * help * math.rad(cfg.sideMax) - flightState.side) * math.min(1, dt / cfg.assistTau)
    end

    -- outputs: u = u0 + delta_u, rate-limited and blended in after engagement
    blend = math.max(0, blend - dt / 0.4)
    for i = 1, 3 do
        if seen[i] then
            local target = engagedAxes[i] and clamp(u0[i] + du[i], -uMax[i], uMax[i]) or pilot[i]
            local step = cfg.inputRate[i] * dt
            local v = out[i] + clamp(target - out[i], -step, step)
            if not engagedAxes[i] then v = pilot[i] end
            out[i] = clamp(v, -1, 1)
            dispatch_action(nil, CMD[i], out[i])
            -- Guard (backup only): an unstable loop keeps reversing while the stick is steady. Two
            -- detectors, counted separately: the band-passed output (> guardOut) and the rate tracking
            -- error (> 0.06 rad/s + 15 %). 5 reversals of one of them in 2.5 s = oscillation.
            -- Fast stick movement clears the count, so the pilot cannot trip it.
            local rv = guardE[i]
            if type(rv) ~= "table" then rv = {o = 0, e = 0, eLP = 0, pLP = pilot[i], ot = {}, et = {}}; guardE[i] = rv end
            rv.pLP = rv.pLP + (pilot[i] - rv.pLP) * math.min(1, dt / 0.15)
            if math.abs(pilot[i] - rv.pLP) > 0.05 then rv.quietFrom = t + 0.7 end
            guardLP[i] = guardLP[i] + (out[i] - guardLP[i]) * math.min(1, dt / 0.05)
            local hp = out[i] - guardLP[i]
            -- same acceleration threshold on every axis: weak axes need more input for it
            local go = math.max(cfg.guardOut, cfg.guardAcc / (math.abs(Gused(i, i)) * s))
            local so = hp > go and 1 or (hp < -go and -1 or 0)
            if so ~= 0 and so ~= rv.o then
                if rv.o ~= 0 then rv.ot[#rv.ot + 1] = t end
                rv.o = so
            end
            local err = ref[i] - ws[i]
            rv.eLP = rv.eLP + (err - rv.eLP) * math.min(1, dt / 1.0)
            local eh = err - rv.eLP
            local thr = 0.06 + 0.15 * math.abs(ref[i])
            local se = eh > thr and 1 or (eh < -thr and -1 or 0)
            if se ~= 0 and se ~= rv.e then
                if rv.e ~= 0 then rv.et[#rv.et + 1] = t end
                rv.e = se
            end
            if t < (rv.quietFrom or 0) then rv.ot, rv.et = {}, {} end
            while rv.ot[1] and rv.ot[1] < t - 2.5 do table.remove(rv.ot, 1) end
            while rv.et[1] and rv.et[1] < t - 2.5 do table.remove(rv.et, 1) end
            local was = guard[i]
            if #rv.ot >= 5 or #rv.et >= 5 then
                guard[i] = math.min(3, guard[i] * (1 + 1.0 * dt))
            else
                -- remember what worked: give it back over minutes, not seconds (flight 3 cycled
                -- calm -> recovered -> oscillating again about every 5 s)
                guard[i] = math.max(1, guard[i] - 0.004 * dt)
            end
            if was < 1.3 and guard[i] >= 1.3 then
                report(({"roll", "pitch", "yaw"})[i] .. " oscillation: gain reduced")
            end
        end
    end

    -- telemetry
    local line = string.format("%.3f,%d,%.1f,%.2f,%.1f,%.0f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%s%s%s,%.2f,%.2f,%.2f",
        t, 1, dt * 1000, math.deg(alpha), nz, ias * 1.943844,
        ws[1], ws[2], ws[3], ref[1], ref[2], ref[3], nu[1], nu[2], nu[3],
        sig[1] * wd[1], sig[2] * wd[2], sig[3] * wd[3],
        pilot[1], pilot[2], pilot[3], out[1], out[2], out[3],
        Gused(1, 1) * s, Gused(2, 2) * s, Gused(3, 3) * s,
        engagedAxes[1] and "R" or "-", engagedAxes[2] and "P" or "-", engagedAxes[3] and "Y" or "-", guard[1], guard[2], guard[3])
    if udp then pcall(udp.sendto, udp, line .. "\n", "127.0.0.1", 49331) end
    -- log only: data for the next fits (TAS, Mach, altitude, sideslip, bank, pitch, sensor signs)
    if ticks % 10 == 0 then
        logEvent(string.format("indi %s,%.1f,%.3f,%.0f,%.4f,%.3f,%.3f,%d,%d", line, tas, sensor("getMachNumber") or 0,
            sensor("getBarometricAltitude") or 0, beta, phi or 0, theta or 0, phiSign or 0, betaSign or 0))
        if ticks % 6000 == 0 then saveG() end
    end
end

function INDI_debug() return G, nInfo, signHist, guard, ident, mode, phiN > 50 and sgn(phiCorr) or 0, betaDir() end

function release()
    pcall(saveG)
end

make_default_activity(DT)
need_to_be_closed = false
