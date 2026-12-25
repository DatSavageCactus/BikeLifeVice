-- BikeLifeVice 1.1.2 by DatSavageCactus: the bike (VISE, GTA VI 1.0.2.1, offline story mode)
-- Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
-- Slow wheelies you balance yourself, plus stoppies, on chosen bikes only.
--
-- No buttons. Pull a wheelie the way the game does it (stick back and throttle).
-- When the front wheel leaves the ground the mod takes over, and you keep it up:
-- the bike always wants to fall one way or the other, forward if you do nothing.
--     Left stick back/forward  leans you back or forward
--     Right trigger            tips the bike back, and speeds up
--     Left trigger             rear brake: tips it forward, and slows down
--     Left stick left/right    steers, by leaning when slow
-- Lean back too far and the tail drags. Go further and it loops out: the bike goes
-- over backwards and you come off. A stab of rear brake is what saves it.
-- When the front lands the mod lets go.
-- Sport bikes: start a stoppie and it is held while the stick is forward.
--
-- Saving this file while the game runs reloads it, so you can tune it live.

local ViseHelpers = require("vise_helpers")

------------------------------------------------------------------------------
-- SETTINGS
------------------------------------------------------------------------------

-- BALANCE. The numbers to play with:
local HELP = 0.25 -- 0 = twitchy, 1 = lazy. Lower falls faster and needs quicker hands
local TURN = 1.0 -- how hard it turns on one wheel. 1.5 = sharper, 0.5 = lazier
local LOOP_OUT = true -- false = the bike stops at its limit and never goes over
local SHOW_POPUP = true -- small time readout at the top of the screen
local CRAWL = 0.9 -- slowest a wheelie can go, m/s (0.9 is about 2 mph)
local START_SPEED = 0.8 -- how fast you must be rolling, m/s

local STICK_START = 0.25 -- how far back the stick must be for a raised front to count, 0 to 1

local DEBUG_LOG = false -- writes angles to vise.log four times a second during tricks
local STAY_ON_BIKE = true -- bumps can't knock you off while a trick is running. A real crash still does
local CRASH_OUT = true -- false = crashing in a trick leaves you on the bike
local CRASH_HIT = 4.0 -- how much speed a hit has to take off at once to throw you, m/s (4 is about 9 mph)

type Style = {
    label: string,
    balance: number, -- angle the wheelie settles at, degrees
    max: number, -- the tail starts to drag here, degrees
    over: number, -- past here it loops out, degrees
    lift: number, -- how fast the front comes up, degrees per second
    assist: number, -- how firmly the angle is held (higher = steadier)
    stoppie: number, -- stoppie angle in degrees, 0 = this style can't
    pedals: boolean?, -- a bicycle: you pedal it (A or right trigger) and it has no engine
}

local STYLES: { [string]: Style } = {
    dirt = { label = "Dirt", balance = 50, max = 70, over = 80, lift = 95, assist = 7, stoppie = 0 },
    sport = { label = "Sport", balance = 38, max = 57, over = 68, lift = 70, assist = 6, stoppie = 35 },
    street = { label = "Street", balance = 30, max = 47, over = 58, lift = 50, assist = 5, stoppie = 0 },
    bmx = { label = "BMX", balance = 45, max = 66, over = 77, lift = 90, assist = 7, stoppie = 0, pedals = true },
    cruiser = { label = "Cruiser", balance = 36, max = 54, over = 65, lift = 65, assist = 6, stoppie = 0, pedals = true },
}

-- Only these bikes do tricks. Add a line to add a bike: model name = style.
local BIKES: { [string]: string } = {
    sanchez = "dirt",
    manchez = "dirt",
    enduro = "dirt",
    cliffhanger = "dirt",
    double = "sport",
    carbonrs = "sport",
    lectro = "sport",
    fcr = "street",
    esskey = "street",
    aphid = "street",
    bmx = "bmx",
    crusher = "bmx",
    scorcher = "bmx",
    erode = "bmx",
    cruiser = "cruiser",
    lombike = "cruiser",
    tribike = "cruiser",
}

------------------------------------------------------------------------------
-- STATE
------------------------------------------------------------------------------
local by_model: { [string]: { name: string, style: Style } } = {}
for name, style in BIKES do
    by_model[string.upper(ViseHelpers.model_hash64(name))] = { name = name, style = STYLES[style] }
end

type Mode = "none" | "wheelie" | "stoppie" | "loop"

local mode: Mode = "none"
local bike: string? = nil
local entry: { name: string, style: Style }? = nil
local target = 0.0 -- wanted pitch, radians
local target_rate = 0.0 -- how fast the balance is moving, radians per second
local hold_speed = 0.0 -- speed the wheelie is keeping, m/s
local stuck_time = 0.0
local dragging = false -- tail on the ground
local turn_in = 0.0 -- steering, smoothed
local game_steer = 0.0 -- correction for the steering the game adds by itself
local loop_time, loop_x, loop_y = 0.0, 0.0, 0.0
local rest_time = 0.0 -- no new wheelie until this runs out
local popup_text, popup_left = "", 0.0
local trick_time, trick_dist, best_time = 0.0, 0.0, 0.0
local release_time = 0.0 -- how long the front (or rear) has been coming down
local log_wait = 0.0
local protected_ped: string? = nil
local sense_time = 0.0 -- how long a wheelie or stoppie has been sensed
local down_time = 0.0 -- how long both wheels have been back on the ground
local air_time = 0.0
local protect_left = 0.0
local lately: { { t: number, v: number } } = {} -- road speed over the last moment, for spotting a crash
local legs = 0.0 -- how hard you are pedalling, 0 to 1
local over_time = 0.0 -- how long the bike has been on its side or its roof
local failed: { [string]: boolean } = {}
local prev: { p: number, r: number, y: number }? = nil
local rate_p, rate_r, rate_y = 0.0, 0.0, 0.0

local saved_best = vise.storage.get("best_time")
if type(saved_best) == "number" then
    best_time = saved_best
end

------------------------------------------------------------------------------
-- HELPERS
------------------------------------------------------------------------------
local function call(name: string, sig: string, ...): (boolean, any, any, any)
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if not ok and not failed[name] then
        failed[name] = true
        vise.log("bike_tricks: " .. name .. " failed: " .. tostring(a))
    end
    return ok, a, b, c
end

local function clamp(v: number, lo: number, hi: number): number
    return math.max(lo, math.min(hi, v))
end

local function wrap(a: number): number
    return (a + math.pi) % (2 * math.pi) - math.pi
end

local function approach(v: number, goal: number, step: number): number
    if v < goal then
        return math.min(goal, v + step)
    end
    return math.max(goal, v - step)
end

local function protect(ped: string?)
    if ped == protected_ped then
        return
    end
    if protected_ped ~= nil and ViseHelpers.entity_exists(protected_ped) then
        call("PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", protected_ped, 0)
    end
    if ped ~= nil and STAY_ON_BIKE then
        call("PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", ped, 1)
        protected_ped = ped
    else
        protected_ped = nil
    end
end

-- The bike's attitude as a rider sees it, from the game's yaw / pitch / roll:
--   tip      how far the front is up (runs on past 90 when it goes over)
--   side     how far the whole bike leans towards the right, seen from behind
--   heading  the way it travels, level with the ground
-- The game's own roll turns about the bike's length, which points at the sky in a
-- wheelie. Leaning with that twists the bike and throws the heading off.
local function attitude(pitch: number, roll: number, yaw: number): (number, number, number)
    local cy, sy = math.cos(yaw), math.sin(yaw)
    local cp, sp = math.cos(pitch), math.sin(pitch)
    local cr, sr = math.cos(roll), math.sin(roll)
    local rx, ry, rz = cy * cr - sy * sp * sr, sy * cr + cy * sp * sr, -cp * sr -- its right side
    return math.atan2(sp, cp * cr), math.asin(clamp(-rz, -1, 1)), math.atan2(ry, rx)
end

-- Turns the bike at these speeds, in radians per second.
local function turn_bike(veh: string, side: number, heading: number, tip_rate: number, side_rate: number, heading_rate: number)
    local ch, sh = math.cos(heading), math.sin(heading)
    local cs, ss = math.cos(side), math.sin(side)
    call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", veh,
        tip_rate * ch * cs - side_rate * sh,
        tip_rate * sh * cs + side_rate * ch,
        heading_rate - tip_rate * ss)
end

-- Small readout, drawn with VISE's UI kit. It never takes the controls or the camera.
local ui: any = nil
local function draw_popup()
    local size = 25
    local w = ui.draw.measure(popup_text, size, "bold") + 32
    local x, y = ui.anchor("top", w, 42)
    ui.draw.set_alpha(math.clamp(popup_left / 0.3, 0, 1))
    ui.draw.round_rect(x, y, w, 42, 8, { 0, 0, 0, 0.55 })
    ui.draw.text(popup_text, x + w / 2, y + 8, { size = size, face = "bold", align = "center", color = { 249, 249, 249, 1 } })
    ui.draw.set_alpha(1)
end
if SHOW_POPUP then
    local ok, kit = pcall(require, "ui_kit")
    if ok then
        ui = kit
        ui.hud(draw_popup)
    else
        vise.log("bike_tricks: no popup, ui_kit did not load: " .. tostring(kit))
    end
end

local function popup(text: string, seconds: number)
    popup_text, popup_left = text, seconds
end

local function finish()
    if mode ~= "none" then
        if mode == "wheelie" and trick_time >= 1 then
            if trick_time > best_time then
                best_time = trick_time
                vise.storage.set("best_time", best_time)
                popup(string.format("New best  %.1fs", trick_time), 3)
            else
                popup(string.format("%.1fs   best %.1fs", trick_time, best_time), 3)
            end
        end
        vise.log(string.format("bike_tricks: %s over, %.1f s, %.0f m (best wheelie %.1f s)", mode, trick_time, trick_dist, best_time))
        protect_left = 1.0 -- keeps you seated through the landing
    end
    mode = "none"
    dragging, turn_in, game_steer = false, 0.0, 0.0
    trick_time, trick_dist, release_time = 0.0, 0.0, 0.0
    target_rate, stuck_time, sense_time, down_time, air_time = 0.0, 0.0, 0.0, 0.0, 0.0
end

-- Has it hit something, or gone down? The mod keeps you from being knocked off in a trick, so it
-- has to see a crash for itself. Brakes and a dragging tail take nowhere near this much off at once.
local function crashed(now: number, dt: number, tip: number, side: number, touching: boolean): string?
    for _, s in lately do
        s.t += dt
    end
    while #lately > 0 and lately[1].t > 0.15 do
        table.remove(lately, 1)
    end
    local best = now
    for _, s in lately do
        best = math.max(best, s.v)
    end
    table.insert(lately, { t = 0, v = now })
    local lost = best - now
    if lost > CRASH_HIT and lost > best * 0.3 then
        return string.format("hit something, %.1f to %.1f m/s", best, now)
    end
    local down = touching and (math.abs(side) > math.rad(68) or math.abs(tip) > math.rad(110))
    over_time = if down then over_time + dt else 0.0
    if over_time > 0.25 then
        return string.format("went down, up %.0f over %.0f", math.deg(tip), math.deg(side))
    end
    return nil
end

-- Tapping or holding A pedals, and so does the right trigger. It fades between taps.
local function pedalling(gas: number, dt: number): number
    local ok, down = pcall(vise.input.pad_is_down, "A")
    local push = math.max(gas, if ok and down then 1 else 0)
    legs = approach(legs, push, (if push > legs then 6 else 1.6) * dt)
    return legs
end

local function forget_bike()
    finish()
    legs = 0.0
    protect(nil)
    bike, entry, prev = nil, nil, nil
end

------------------------------------------------------------------------------
-- MAIN LOOP
------------------------------------------------------------------------------
local function ride(raw_dt: number)
    local dt = clamp(raw_dt, 0.002, 0.05)
    log_wait -= dt
    rest_time = math.max(0, rest_time - dt)

    local ped = ViseHelpers.player_ped()
    local veh = if ped ~= nil then ViseHelpers.current_vehicle(ped) else nil
    if ped == nil or veh == nil then
        if bike ~= nil then
            forget_bike()
        end
        return
    end

    if veh ~= bike then
        forget_bike()
        bike = veh
        local ok, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
        if ok then
            entry = by_model[string.upper(tostring(model))]
            vise.log("bike_tricks: vehicle model " .. tostring(model) .. (if entry then " = " .. entry.name else " (no tricks)"))
        end
        if entry ~= nil then
            popup("Wheelie mod on", 2)
        end
    end
    if entry == nil then
        return
    end
    if mode == "none" and protected_ped ~= nil then
        protect_left -= dt
        if protect_left <= 0 then
            protect(nil)
        end
    end
    local style = entry.style

    local ok_r, raw_pitch, raw_roll, raw_yaw = call("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", veh, 2)
    local ok_s, speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", veh)
    local ok_a, in_air = call("ENTITY::IS_ENTITY_IN_AIR", "h->b", veh)
    local ok_w, all_wheels = call("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", "h->b", veh)
    if not (ok_r and ok_s and ok_a and ok_w) then
        return
    end

    local pitch, roll, yaw = attitude(raw_pitch, raw_roll, raw_yaw)

    -- Lean and steering speed, measured from the last frame and smoothed.
    if prev ~= nil then
        local k = clamp(dt * 20, 0, 1)
        rate_p += (wrap(pitch - prev.p) / raw_dt - rate_p) * k
        rate_r += (wrap(roll - prev.r) / raw_dt - rate_r) * k
        rate_y += (wrap(yaw - prev.y) / raw_dt - rate_y) * k
    else
        rate_p, rate_r, rate_y = 0.0, 0.0, 0.0
    end
    prev = { p = pitch, r = roll, y = yaw }

    local gas = vise.input.pad_axis("RT")
    if style.pedals then
        gas = pedalling(gas, dt)
    end
    local brake = vise.input.pad_axis("LT")
    local steer = vise.input.pad_axis("LX") -- right is positive
    local lean = -vise.input.pad_axis("LY") -- 1 = right back, -1 = right forward

    -- A crash throws you off, in a trick or in the second after one.
    if CRASH_OUT and mode ~= "loop" and (mode ~= "none" or protected_ped ~= nil) then
        local ok_c, cx, cy = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
        local why = if ok_c then crashed(math.sqrt(cx * cx + cy * cy), raw_dt, pitch, roll, not in_air) else nil
        if why ~= nil then
            local text = if trick_time >= 1 then string.format("Crashed  %.1fs", trick_time) else "Crashed"
            vise.log("bike_tricks: CRASHED, " .. why)
            finish()
            protect(nil)
            call("PED::KNOCK_PED_OFF_VEHICLE", "h->", ped)
            popup(text, 3)
            rest_time = 2.0
            table.clear(lately)
            over_time = 0.0
            return
        end
    else
        table.clear(lately)
        over_time = 0.0
    end

    -- Sense a wheelie or stoppie: one wheel off the ground, tilted, and you leaning into it.
    -- The stick has to agree so that hills, ramps and landings don't set it off.
    if mode == "none" then
        local up = math.deg(pitch)
        local steady = not in_air and math.abs(roll) < math.rad(50)
        local wheelie = steady and lean > STICK_START and speed >= START_SPEED and ((not all_wheels and up > 5) or up > 20)
        local stoppie = steady and style.stoppie > 0 and lean < -STICK_START and speed >= 3
            and ((not all_wheels and up < -6) or up < -20)
        sense_time = if wheelie or stoppie then sense_time + dt else 0.0
        if sense_time < 0.06 or rest_time > 0 then
            return
        end
        mode = if wheelie then "wheelie" else "stoppie"
        target = pitch
        target_rate = clamp(rate_p, -2, 2)
        hold_speed = math.max(speed, CRAWL)
        protect(ped)
        vise.log(string.format("bike_tricks: %s sensed, pitch %.0f speed %.1f", mode, up, speed))
    end

    -- Looping out: carry it over backwards, throw you off, then leave the bike to the game.
    if mode == "loop" then
        loop_time += dt
        call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", veh, loop_x * 3.4, loop_y * 3.4, 0.0)
        if loop_time > 0.35 then
            call("PED::KNOCK_PED_OFF_VEHICLE", "h->", ped)
            rest_time = 2.0
            finish()
        end
        return
    end

    -- Both wheels down again: hands off straight away.
    local landed = if mode == "wheelie" then pitch < math.rad(12) else pitch > -math.rad(10)
    local flat = if mode == "wheelie" then pitch < math.rad(2) else pitch > -math.rad(2)
    down_time = if (landed and all_wheels) or flat then down_time + dt else 0.0
    air_time = if in_air then air_time + dt else 0.0
    if down_time > 0.08 or air_time > 0.25 then
        finish()
        return
    end

    if mode == "wheelie" then
        local lift = math.rad(style.lift)
        local balance = math.rad(style.balance)
        -- How much the slow-speed handling is in charge: all of it below 4 m/s, none above 10.
        local slow = 1 - clamp((speed - 4) / 6, 0, 1)

        if stuck_time < 1 and math.abs(roll) < math.rad(65) then
            -- Balance. Off the balance point the bike falls away from it, faster the
            -- further it is, with a steady pull towards the ground. Nothing here holds
            -- it up for you: only your lean, throttle and rear brake push back.
            local ease = 1 - HELP
            local fall = ease * (4.5 * math.sin(target - balance) - 0.45)
            local you = 3.5 * lean + 1.4 * gas - 3.2 * brake
            target_rate += (fall + you - (2 + 2.5 * HELP) * target_rate) * dt
            if dragging and target_rate > 0 then
                target_rate *= 1 - 5 * dt -- the scraping tail slows the tip: your chance to save it
            end
            target_rate = clamp(target_rate, -math.rad(60), lift)
            target += target_rate * dt
            -- Never run far ahead of where the bike really is.
            target = clamp(target, pitch - math.rad(20), pitch + math.rad(25))
            local low, high = -math.rad(5), math.rad(style.max)
            dragging = target > high
            if LOOP_OUT and pitch > math.rad(style.over) and target_rate > -0.2 then
                vise.log(string.format("bike_tricks: LOOPED OUT at %.0f after %.1f s, speed %.1f", math.deg(pitch), trick_time, speed))
                popup(string.format("Looped out  %.1fs", trick_time), 3)
                mode = "loop"
                loop_time, loop_x, loop_y = 0.0, math.cos(yaw), math.sin(yaw)
                protect(nil)
                return
            elseif dragging and not LOOP_OUT then
                target = high
                target_rate = math.min(target_rate, 0)
            elseif target < low and target_rate < 0 then
                target = low
                target_rate = 0.0
            end
        else
            target = approach(target, 0, lift * 0.8 * dt)
            target_rate = 0.0
            release_time += dt
            if pitch < math.rad(4) or release_time > 2.5 then
                finish()
                return
            end
        end

        -- Speed. Triggers move it gently, letting go coasts, and it never rolls backwards.
        local fx, fy = -math.sin(yaw), math.cos(yaw)
        local ok_v, vx, vy, vz = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
        if ok_v and release_time == 0 and pitch > math.rad(10) then
            local along = vx * fx + vy * fy
            local side = vx * fy - vy * fx
            -- Legs run out of push as it gets faster. An engine doesn't, not here.
            local push = if style.pedals then 2.2 * math.max(0, 1 - hold_speed / 9) else 2.5 + hold_speed * 0.15
            hold_speed += (gas * push - brake * 4.5) * dt
            hold_speed -= (0.4 + (if dragging then 3 else 0)) * dt -- coasting, or the tail scraping
            hold_speed = clamp(hold_speed, CRAWL, 60)
            local new_along = along + clamp(hold_speed - along, -20 * dt, (6 + 12 * brake) * dt)
            local new_side = side * (1 - clamp(6 * dt, 0, 1)) -- rear tyre grip: go where the bike points
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh,
                fx * new_along + fy * new_side, fy * new_along - fx * new_side, vz)
            stuck_time = if along < 0.3 then stuck_time + dt else 0.0
        end

        -- Steering. The stick leans the bike, and the lean is what turns it, so it swings in
        -- and stands back up on its own. Small stick movements are softened, more so at speed.
        local soft = 0.35 + 0.35 * (1 - slow)
        local stick = steer * (1 - soft + soft * math.abs(steer))
        turn_in = approach(turn_in, stick, 4.5 * dt)
        local full_lean = math.rad(24 + 16 * (1 - slow))
        local want_side = turn_in * full_lean
        local roll_rate = (want_side - roll) * 6 - rate_r * 0.15

        local leaning = clamp(roll / full_lean, -1, 1)
        local turn = -(0.65 * leaning + 0.35 * turn_in) * TURN * math.min(2.4, 14 / math.max(speed, 1))
        -- The game steers too, hard at speed. Learn what it adds on top and take it back off.
        local off = turn - rate_y
        game_steer = clamp(game_steer + off * 5 * dt, -2.5, 2.5)
        local yaw_rate = turn + game_steer + clamp(off * 0.4, -1, 1)

        if trick_time >= 1 then
            popup(string.format("%.1fs", trick_time), 0.5)
        end
        if pitch > math.rad(12) then
            trick_time += dt
            trick_dist += speed * dt
        end
        local rate = clamp((target - pitch) * style.assist + target_rate * 0.7, -math.rad(160), math.rad(160))
        turn_bike(veh, roll, yaw, rate, clamp(roll_rate, -4, 4), clamp(yaw_rate, -4.5, 4.5))
    elseif mode == "stoppie" then
        local down = math.rad(60)
        if lean < -0.15 and speed >= 1.5 then
            release_time = 0.0
            target = approach(target, -math.rad(style.stoppie), down * dt)
        else
            target = approach(target, 0, down * dt)
            release_time += dt
            if pitch > -math.rad(5) or release_time > 2.5 then
                finish()
                return
            end
        end
    else
        return
    end

    if mode == "stoppie" then
        local rate = clamp((target - pitch) * style.assist - rate_p * 0.15, -math.rad(160), math.rad(160))
        turn_bike(veh, roll, yaw, rate, clamp(rate_r, -4, 4) * 0.85, clamp(rate_y, -3, 3))
    end

    if DEBUG_LOG and log_wait <= 0 then
        log_wait = 0.25
        vise.log(string.format(
            "bike_tricks: %s pitch %.0f target %.0f roll %.0f speed %.1f hold %.1f%s gas %.1f brake %.1f lean %.1f steer %.1f turning %.0f fix %.0f wheels %s",
            mode, math.deg(pitch), math.deg(target), math.deg(roll), speed, hold_speed, if dragging then " DRAG" else "", gas, brake, lean, steer, math.deg(rate_y), math.deg(game_steer), tostring(all_wheels)
        ))
    end
end

vise.on_tick(function(raw_dt: number)
    if raw_dt <= 0 or not vise.native.available() then
        return
    end
    ride(raw_dt)
    if ui ~= nil and popup_left > 0 then
        popup_left -= raw_dt
        ui.tick(raw_dt)
    end
end)

vise.on_unload(function(reason: string)
    if reason ~= "shutdown" and vise.native.available() then
        protect(nil)
    end
end)

vise.log("bike_tricks: BikeLifeVice 1.1.2 ready")
