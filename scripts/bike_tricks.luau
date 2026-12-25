-- BikeLifeVice 1.2.0 by DatSavageCactus: the bike (VISE, GTA VI 1.0.2.1, offline story mode)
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
-- Sport and dirt bikes: start a stoppie and it is held while the stick is forward. The throttle revs the
-- engine and spins the back wheel in the air.
--
-- Saving this file while the game runs reloads it, so you can tune it live.

local ViseHelpers = require("vise_helpers")

------------------------------------------------------------------------------
-- SETTINGS
------------------------------------------------------------------------------

local MENU_KEY = "F1" -- opens the settings menu
local HOP_BUTTON = "B" -- a small hop, in a wheelie or stoppie. Stick back lands it on the back wheel, forward on the front wheel
local HOP_AFTER = 1.0 -- how long after a wheelie or stoppie it still hops, seconds
local TRICK_BUTTON = "RB" -- hold this and push the right stick for a trick: "B" or "RB"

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
    tail: number?, -- how far back it goes unless the menu says otherwise: where the tail is on the road, degrees
    stoppie: number, -- stoppie angle in degrees, 0 = this style can't
    scrape: boolean?, -- room to play on the tail: it tips slower up there and takes longer to loop
    pedals: boolean?, -- a bicycle: you pedal it (A or right trigger) and it has no engine
    basic: boolean?, -- basic wheelies only: three wheels, so it stays level, and the game never lifts its front, so the mod does
    no_stand: boolean?, -- he doesn't stand on the seat of this one
}

local STYLES: { [string]: Style } = {
    dirt = { label = "Dirt", balance = 62, max = 85, over = 95, tail = 82, lift = 95, assist = 7, stoppie = 35 },
    sport = { label = "Sport", balance = 38, max = 57, over = 68, lift = 70, assist = 6, stoppie = 35 },
    alvino = { label = "Sport", balance = 45, max = 66, over = 78, lift = 75, assist = 6, stoppie = 35 }, -- its tail gets to the road at about 82
    double = { label = "Sport", balance = 64.5, max = 86, over = 112, tail = 91, lift = 90, assist = 7, stoppie = 35, scrape = true }, -- in the game its tail scrapes with the wheel still down at about 91
    street = { label = "Street", balance = 30, max = 47, over = 58, lift = 50, assist = 5, stoppie = 0 },
    bmx = { label = "BMX", balance = 45, max = 66, over = 77, lift = 90, assist = 7, stoppie = 35, pedals = true },
    tall = { label = "Bicycle", balance = 50, max = 72, over = 83, lift = 90, assist = 7, stoppie = 35, pedals = true },
    -- Where the tail gets to the road, seen when they went over backwards.
    aphid = { label = "Dirt", balance = 62, max = 85, over = 95, tail = 82, lift = 80, assist = 7, stoppie = 35, no_stand = true },
    esskey = { label = "Street", balance = 55, max = 77, over = 88, tail = 75, lift = 70, assist = 6, stoppie = 35 },
    high = { label = "Sport", balance = 57, max = 81, over = 92, tail = 80, lift = 80, assist = 6, stoppie = 35 },
    scooter = { label = "Scooter", balance = 42, max = 60, over = 71, lift = 65, assist = 6, stoppie = 35 },
    boomazoom = { label = "Boomazoom", balance = 44, max = 52, over = 63, lift = 40, assist = 6, stoppie = 0, basic = true },
    cruiser = { label = "Cruiser", balance = 36, max = 54, over = 65, lift = 65, assist = 6, stoppie = 35, pedals = true },
}

-- Only these bikes do tricks. Add a line to add a bike: model name = style.
local BIKES: { [string]: string } = {
    sanchez = "dirt",
    manchez = "dirt",
    enduro = "dirt",
    cliffhanger = "dirt",
    double = "double",
    carbonrs = "sport",
    alvinov1 = "alvino",
    lectro = "high",
    sfb1000 = "high",
    -- fcr = "street", -- out for now
    esskey = "esskey",
    aphid = "aphid",
    -- nimbe = "scooter", -- these two are off until their plates are done (in bike_rider and bike_sound as well)
    -- ragno = "scooter",
    mobilityscooter = "boomazoom",
    bmx = "bmx",
    crusher = "bmx",
    scorcher = "tall",
    erode = "bmx",
    cruiser = "tall",
    lombike = "cruiser",
}

------------------------------------------------------------------------------
-- STATE
------------------------------------------------------------------------------
local by_model: { [string]: { name: string, style: Style } } = {}
for name, style in BIKES do
    by_model[string.upper(ViseHelpers.model_hash64(name))] = { name = name, style = STYLES[style] }
end

type Mode = "none" | "wheelie" | "stoppie" | "loop" | "hop"

local mode: Mode = "none"
local pitch_now = 0.0 -- how far the front is up, radians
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
local loop_flat = false

local guard = 0.0 -- after a high wheelie the catch stays on this long, whatever ended it
local trace: { string } = {} -- the last moments, for the log when it is thrown up anyway
local thrown = 0
-- The back wheel stays on the road. Past the angle where the tail touches too, the bike can only turn about its tail
-- and the wheel comes up, so that angle is as far as it goes: the scrape point, set in the menu for each bike.
local wheel_bone: number? = nil
local wheel = { y = -0.66, z = -0.22 } -- the back axle, from the bike's middle: along it and up
local wheel_high, wheel_sat: number? = nil, nil -- how high the axle is now, and with the wheel on the road
local wheel_up: number? = nil -- how far the wheel is off the road, metres. nil = can't tell
local wheel_ahead = 0.0 -- how far the bike's middle is ahead of the axle, along the road
local ease_off = 0.0 -- the back wheel came up anyway: back off this much for a moment
local most_lift, lift_told, top_pitch = 0.0, 0, 0.0
local slope = 0.0 -- how steep the road is, the way the bike points
local road_was: { x: number, y: number, z: number }? = nil
local tail_time, tail_lean = 0.0, 0.0 -- how long the tail has been on the road, and you still leaning back on it
local rise: number? = nil -- how fast the bike climbs, smoothed: the road does that gently, a kick doesn't

-- What the menu sets
local assists: { [string]: number } = {} -- each bike's wheelie assist. 0 = you balance it all yourself, 1 = it holds itself at the lock point
local scrapes: { [string]: number } = {} -- each bike's scrape point, degrees. None = the bike's own
local locks: { [string]: number } = {} -- each bike's lock point, degrees. None = the bike's own balance point
local menu_open = false
local leans: { [string]: number } = {} -- each bike's lean strength, 1 = the usual
local LEAN_USUAL = 0.85
local STOPPIE_USUAL, STOPPIE_MOST = 45, 60 -- degrees: with full lean and a light brake, and with full brake
local BITE_FROM, BITE_FULL = 0.03, 0.09 -- how much brake (or throttle in a wheelie) it takes for the lean to bring it up
local stoppie_age, stoppie_top, prop = 0.0, 0.0, 0.0 -- how long, how high, and the extra push it needs to stay there
local undo_back = 0.0 -- how long after a trick it can still turn out to be rolling backwards
local roll_back: number? = nil -- rolling backwards out of a trick, at this speed
local roll_from, roll_time, roll_gas = 0.0, 0.0, 0.0
-- Prespinning: on the gas in a stoppie or rolling backwards the back wheel spins up, and the wheelie after it starts with that.
local prespin = { spin = 0.0, free = false, launch = 0.0, grip = 0.0, at_tail = false, along = nil :: number?, pulling = 0.0, vx = nil :: number?, vy = 0.0 } -- how fast the wheel spins (0 to 1), time left to get the front up, time until it has gripped, how the stoppie was moving
local SPIN_PUSH = 5 -- how much speed a wheel at full spin gives the wheelie, m/s
local brake_wait = false -- a stoppie ended at a standstill: the game would reverse on the brake still held
local hops: { [string]: number } = {} -- each bike's hop height, cm
local HOP_USUAL = 20
local hop_was, hop_time, hop_wait, hop_to, hop_goal = false, 0.0, 0.0, "level", 0.0
local hop_count = 0
local hop_ours, hop_left_for = false, 0.0 -- this press of B is the mod's, and how much longer it can hop
local hop_from, hop_most, hop_left, hop_cut = 0.0, 0.2, false, false -- where it started, how far up it goes, off the ground yet, keep the game's brake out
local hop_up, hop_air = 0.0, 0.4 -- how fast it leaves the ground, and how long it stays up
-- How far the lowest wheel hangs below the bike's middle at this angle: a bike standing on one wheel needs more room.
local function reach(tip: number): number
    return math.max(0.66 * math.sin(tip), -0.75 * math.sin(tip)) + 0.22 * math.cos(tip)
end
local wheel_light = false -- up by the tail: the back wheel carries little, so the game's engine and brake leave it alone
local kicks_told = 0
local pull_now = 0.0
local pull = math.rad(10) -- with the throttle away the engine drags the front down: this much more is needed, learned as you ride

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

-- A tail pushed into the road gets thrown back out by the game, bike and all. Climbing faster than the road
-- can have it is taken off.
local function no_kick(vz: number, dt: number, high: boolean, up: boolean): number
    local was = rise or math.min(vz, if high then 0.5 else 1.5)
    local most = math.max(was, 0) + (if tail_time > 0 then 0 elseif high then 0.6 elseif up then 1.0 else 1.3)
    if up and vz > most + 0.4 then
        tail_time = 0.3 -- that was the tail
    end
    if vz > most + 0.7 then
        vise.log(string.format("bike_tricks: caught a kick upwards, %.1f to %.1f m/s, tail down %.2f s", vz, most, tail_time))
    end
    local now = math.min(vz, most)
    rise = was + (now - was) * math.min(1, dt * (if high and now > was then 0.5 else 3))
    return now
end

-- The bike turns about its middle, so the wheel swings with it. This lets the bike climb as fast as the turning
-- and the road ask for, and no faster: more than that and the wheel leaves the road. It never shoves the bike
-- into the road either: that squashes the tyre and makes it skip.
local function wheel_down(vz: number, dt: number, pitch: number, along: number): number
    local swing = rate_p * wheel_ahead
    local up = wheel_up or 0
    local high = pitch > math.rad(65)
    local road = if high then clamp(slope, -0.5, 0.5) * along else rise or math.min(vz - swing, 0.5)
    local most = road + swing + (if not high then 1.3 elseif up < 0.01 then 0.4 else 0.15)
    if high and up > 0.015 then
        most = road + swing - math.min(if up > 0.05 then 1.2 else 0.5, (up - 0.01) * 14)
    end
    if vz > most + 1 and kicks_told < 20 then
        kicks_told += 1
        vise.log(string.format("bike_tricks: caught a kick upwards, %.1f to %.1f m/s, front at %.0f, wheel up %.0f cm", vz, most, math.deg(pitch), up * 100))
    end
    local now = math.min(vz, most)
    if high then
        rise = road
    elseif up <= 0.03 then
        rise = road + (now - swing - road) * math.min(1, dt * 4)
    end
    return now
end

-- Which way the bike really points. The game's own angles stick at exactly 90 for a few degrees either side of straight up.
local AT = "ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS"
local function true_attitude(veh: string): (boolean, number, number, number)
    local a, ox, oy, oz = call(AT, "h,v3->v3", veh, 0.0, 0.0, 0.0)
    local b, rx, ry, rz = call(AT, "h,v3->v3", veh, 10.0, 0.0, 0.0)
    local c, fx, fy, fz = call(AT, "h,v3->v3", veh, 0.0, 10.0, 0.0)
    if not (a and b and c) then
        return false, 0, 0, 0
    end
    rx, ry, rz = (rx - ox) / 10, (ry - oy) / 10, (rz - oz) / 10
    fx, fy, fz = (fx - ox) / 10, (fy - oy) / 10, (fz - oz) / 10
    if math.abs(rx * rx + ry * ry + rz * rz - 1) > 0.05 or math.abs(fx * fx + fy * fy + fz * fz - 1) > 0.05 then
        return false, 0, 0, 0
    end
    local uz = rx * fy - ry * fx
    local tip = math.atan2(fz, uz)
    -- the back axle, and the road under it
    wheel_ahead = -(wheel.y * math.cos(tip) - wheel.z * math.sin(tip))
    wheel_high = nil
    local ok_h, h = call("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", veh, false)
    if ok_h and type(h) == "number" then
        local down = wheel.y * fz + wheel.z * uz
        if wheel_bone == nil then
            local ok_b, bone = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", veh, 0x6512E1D6) -- wheel_lr
            wheel_bone = if ok_b and type(bone) == "number" then bone else -1
        end
        if wheel_bone ~= nil and wheel_bone >= 0 then
            local ok_p, px, py, pz = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", veh, wheel_bone)
            if ok_p then
                local dx, dy, dz = px - ox, py - oy, pz - oz
                local along = dx * fx + dy * fy + dz * fz
                if along < -0.35 and along > -1.1 then
                    down = dz
                    wheel.y += (along - wheel.y) * 0.1
                    wheel.z += (dx * (ry * fz - rz * fy) + dy * (rz * fx - rx * fz) + dz * uz - wheel.z) * 0.1
                end
            end
        end
        -- the road is measured under the bike's middle, the wheel is further along it
        local road = oz - h
        if road_was ~= nil then
            local ahead = (ox - road_was.x) * -math.sin(math.atan2(ry, rx)) + (oy - road_was.y) * math.cos(math.atan2(ry, rx))
            if ahead > 0.25 then
                if ahead < 4 and math.abs(road - road_was.z) < ahead * 0.6 then
                    slope += ((road - road_was.z) / ahead - slope) * math.min(1, ahead * 0.8)
                end
                road_was = { x = ox, y = oy, z = road }
            elseif ahead < -0.25 then
                road_was = nil
            end
        end
        road_was = road_was or { x = ox, y = oy, z = road }
        local high = h + down + wheel_ahead * slope
        if high > 0.05 and high < 3 then
            wheel_high = high
        end
    end
    return true, tip, math.asin(clamp(-rz, -1, 1)), math.atan2(ry, rx)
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
do
    local ok, kit = pcall(require, "ui_kit")
    if ok then
        ui = kit
        ui.hud(function()
            if SHOW_POPUP and popup_left > 0 then
                draw_popup()
            end
        end)
    else
        vise.log("bike_tricks: no popup and no menu, ui_kit did not load: " .. tostring(kit))
    end
end

local function popup(text: string, seconds: number)
    popup_text, popup_left = text, seconds
end
local notice = 0.0 -- a trick's popup stays this long before the time comes back

------------------------------------------------------------------------------
-- TRICK CONTROLS
-- In a wheelie: hold TRICK_BUTTON and push the right stick to turn a trick on. The camera stays put
-- while it is held. Let go and the camera is yours again while the trick carries on, until the wheelie ends or
-- the same push turns it off.
------------------------------------------------------------------------------
local TRICKS: { [string]: string } = { back = "Hand drag", forward = "Trick forward", left = "Trick left", right = "Trick right" }
-- the game's own controls, by the hash of their names
local CAMERA = { 0xA987235F, 0xD2047988, 0xC0651D40, 0x8ED92E16, 0x08F8BC6D, 0xA1EB1353, 0xB6F3E4FE, 0x482560EE } -- INPUT_LOOK_LR, _UD, _UP/DOWN/LEFT/RIGHT_ONLY, INPUT_VEH_GUN_LR, _UD
-- what the button does in the game: headlights and ducking on B, shooting and the handbrake on RB. Off in a wheelie
local GAME_USE = if TRICK_BUTTON == "RB" then { 0x07CE1E61, 0x0283C582, 0xF4330038, 0xF1C341BA, 0x5572F386, 0x27AD4433, 0xF40AB198, 0x65D24C98, 0xCE668FED, 0x889A626F } else { 0xF1301666, 0x5B3690F2 }

-- Brake and throttle together in a wheelie: the clutch is in. The game would do a burnout, so it gets neither.
-- The brake still brakes, the throttle doesn't drive. bike_sound (ViceHook) revs the engine meanwhile.
local TRIGGERS = { 0x5B9FD4E2, 0x6E1F639B } -- INPUT_VEH_ACCELERATE, INPUT_VEH_BRAKE
local clutch, clutch_logged = false, 0

-- The hand drag needs the front up a bit. bike_rider (ViceHook) moves his hand and goes by the same buttons and
-- numbers, as the two scripts can't talk to each other: DRAG_FROM and DRAG_TO there.
local DRAG_FROM, DRAG_TO = 24, 18
local drag_down, drag_low = false, 0.0 -- has his hand been down, and how long the front has been too low for it
-- Standing on the seat (a tap of R3) is bike_rider's too. Followed here, as there is no hand drag while he stands.
local STAND_BUTTONS = { "RS", "R3" } -- whichever of the two VODKA knows it by
local standing, stand_held = false, 0.0

local trick: string? = nil
local b_was, stick_ready = false, false
local seen_stick, seen_game = 0.0, 0.0 -- for the log: how far the stick went, and how much of it the game saw

local function switch_off(controls: { number })
    for _, c in controls do
        call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, c, true)
    end
end

local function follow_stand(up: number, dt: number)
    local held = false
    for i = #STAND_BUTTONS, 1, -1 do
        local ok, s = pcall(vise.input.pad_is_down, STAND_BUTTONS[i])
        if not ok then
            table.remove(STAND_BUTTONS, i) -- not a name it knows
        elseif s == true then
            held = true
        end
    end
    local tapped = not held and stand_held > 0 and stand_held < 0.35
    stand_held = if held then stand_held + dt else 0.0
    if tapped and entry ~= nil and not entry.style.pedals and not entry.style.no_stand and (standing or (up > 14 and up < 104)) then
        standing = not standing
        if standing and trick == "back" then
            trick = nil
        end
    end
    if up < 12 then
        standing = false
    end
end

local function trick_controls(dt: number)
    if entry ~= nil and entry.style.basic then
        trick, b_was = nil, false
        return
    end
    local ok, b = pcall(vise.input.pad_is_down, TRICK_BUTTON)
    b = ok and b == true
    local wheelie = mode == "wheelie"
    -- One push, one trick. The stick counts even if it was on its way before the button was down.
    local x, y = vise.input.pad_axis("RX"), vise.input.pad_axis("RY")
    local far = math.sqrt(x * x + y * y)
    if far < 0.35 then
        stick_ready = true
    end
    if wheelie or b_was then
        switch_off(GAME_USE) -- also until it is let go, so the game doesn't get it as the wheelie ends
    end
    if not wheelie then
        trick = nil
        drag_down, drag_low, standing, stand_held = false, 0.0, false, 0.0
        b_was = b and b_was
        return
    end
    local up = math.deg(pitch_now)
    follow_stand(up, dt)
    if trick == "back" then
        drag_down = drag_down or up > DRAG_FROM
        drag_low = if drag_down and up < DRAG_TO then drag_low + dt else 0.0
        if drag_low > 0.3 then
            trick = nil
        end
    else
        drag_down, drag_low = false, 0.0
    end
    if b then
        switch_off(CAMERA)
        if not b_was then
            seen_stick, seen_game = 0.0, 0.0
        end
        for i = 1, 2 do
            local ok_n, n = call("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, CAMERA[i])
            if ok_n then
                seen_game = math.max(seen_game, math.abs(n))
            end
        end
        seen_stick = math.max(seen_stick, far)
        if far > 0.65 and stick_ready then
            stick_ready = false -- one push, one trick
            local way = if math.abs(y) >= math.abs(x) then (if y < 0 then "back" else "forward") else (if x < 0 then "left" else "right")
            if trick == way then
                trick = nil
                popup(TRICKS[way] .. " off", 1.5)
                notice = 1.2
            elseif way == "back" and standing then
                popup("Sit down to drag a hand", 1.5)
                notice = 1.2
            else
                trick = way
                popup(TRICKS[way] .. " on", 1.5)
                notice = 1.2
            end
            vise.log("bike_tricks: stick " .. way .. ", trick now " .. tostring(trick))
        end
    elseif b_was then
        vise.log(string.format("bike_tricks: button let go, stick went %.2f, the game's camera saw %.2f, trick %s", seen_stick, seen_game, tostring(trick)))
    end
    b_was = b
end

-- B hops in a wheelie or stoppie and just after one. The rest of the time it is the game's: headlights and ducking.
local HOP_USE = { 0xF1301666, 0x5B3690F2 }
local function hop_pressed(style: Style): boolean
    if style.pedals or style.basic then
        return false
    end
    if hop_ours or hop_left_for > 0 then
        switch_off(HOP_USE) -- and until it is let go, so the game doesn't get the end of a press
    end
    local ok, b = pcall(vise.input.pad_is_down, HOP_BUTTON)
    local now = ok and b == true
    local hit = now and not hop_was
    hop_was = now
    hop_ours = now and (hop_ours or (hit and hop_left_for > 0))
    return hit and hop_left_for > 0
end

local function pull_clutch(gas: number, brake: number)
    local need = if clutch then 0.06 else 0.12
    local now = mode == "wheelie" and entry ~= nil and not entry.style.pedals and gas > need and brake > need
    if now and not clutch and clutch_logged < 10 then
        clutch_logged += 1
        vise.log("bike_tricks: clutch in")
    end
    clutch = now
    if clutch then
        switch_off(TRIGGERS)
    end
end

-- Up by the tail the game's engine would spin the back wheel and its brake would lock it. The mod drives and brakes
-- the bike there by itself, and bike_sound keeps the engine's sound going.
local function light_wheel(on: boolean)
    if on ~= wheel_light then
        wheel_light = on
        if vise.events ~= nil then
            pcall(vise.events.emit, "bikelifevice.tail", on)
        end
    end
    if on then
        switch_off(TRIGGERS)
    end
end

local function finish()
    light_wheel(false)
    prespin.at_tail, prespin.grip, prespin.launch, prespin.along = false, 0.0, 0.0, nil
    pull_now = 0.0
    if mode ~= "none" then
        if mode == "stoppie" then
            vise.log(string.format("bike_tricks: stoppie got to %.0f degrees, extra push %.0f", math.deg(stoppie_top), math.deg(prop)))
        end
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
        if mode ~= "stoppie" and lift_told < 30 and top_pitch > math.rad(70) then
            lift_told += 1
            vise.log(string.format("bike_tricks: went back to %.0f degrees, back wheel came up %.0f cm at most, extra pull %.0f", math.deg(top_pitch), most_lift * 100, math.deg(pull)))
        end
        most_lift, top_pitch = 0.0, 0.0
        protect_left = 1.0 -- keeps you seated through the landing
    end
    mode = "none"
    dragging, turn_in, game_steer = false, 0.0, 0.0
    trick_time, trick_dist, release_time = 0.0, 0.0, 0.0
    target_rate, stuck_time, sense_time, down_time, air_time = 0.0, 0.0, 0.0, 0.0, 0.0
    tail_time, tail_lean = 0.0, 0.0
    if guard <= 0 then
        rise = nil
    end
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
    if lost > CRASH_HIT + (if prespin.launch > 0 then 3 else 0) and lost > best * 0.3 then -- landing a hop sideways does this too
        return string.format("hit something, %.1f to %.1f m/s", best, now)
    end
    local down = touching and (math.abs(side) > math.rad(68) or math.abs(tip) > math.rad(125))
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

-- How hard each bike pulls at full throttle, both wheels down: a wheelie gains speed just like that. A usual engine to begin
-- with. The bike's own is measured whenever you ride it flat out in a straight line, and kept.
local MORE_PULL = 0.2 -- how much harder than on two wheels a wheelie pulls at full throttle. It builds up from nothing with the throttle
local engine = { step = 5, cells = 14, by = {} :: { [string]: { [number]: number } }, counts = {} :: { [string]: number }, top = {} :: { [string]: number }, t = 0.0, from = 0.0, bad = 0.0, flat_out = 0.0, why = {} :: { [string]: number }, told = false }

local function engine_cells(name: string): { [number]: number }
    local cells = engine.by[name]
    if cells == nil then
        cells = {}
        for i = 1, engine.cells do
            local v = vise.storage.get("pull_" .. name .. "_" .. i)
            if type(v) == "number" and v >= 0 and v < 25 then
                cells[i] = v
            end
        end
        engine.by[name] = cells
    end
    return cells
end

local function engine_pull(e: any, speed: number): number
    local cells = engine_cells(e.name)
    local top = engine.top[e.name] or 50
    local function at(i: number): number
        local v = clamp((i - 0.5) * engine.step / top, 0, 1)
        local own = cells[i]
        if own ~= nil then
            -- A gear change or a hill can make one speed look weak. A bike that pulls harder when it's faster can do it here too.
            for j = i + 1, engine.cells do
                own = math.max(own, cells[j] or 0)
            end
            return own
        end
        return (if e.style.basic then 3 elseif e.style.tail == nil or e.style.scrape then 9 else 8) * (1 - v * v)
    end
    local x = clamp(speed / engine.step + 0.5, 1, engine.cells)
    local i = math.min(math.floor(x), engine.cells - 1)
    return at(i) + (at(i + 1) - at(i)) * (x - i)
end

-- Riding along with nothing going on: measure over a quarter of a second at a time.
local function engine_learn(name: string, speed: number, riding: boolean, wrong: string?, dt: number)
    if not riding then
        engine.t = 0.0
        return
    end
    if not engine.told then -- once, for the log: riding flat out and nothing measured, what is in the way
        engine.flat_out += dt
        if wrong ~= nil then
            engine.why[wrong] = (engine.why[wrong] or 0) + dt
        end
        if engine.flat_out > 5 then
            engine.told = true
            local list = {}
            for what, t in engine.why do
                table.insert(list, string.format("%s %.1f s", what, t))
            end
            vise.log("bike_tricks: 5 s at full throttle, not measuring because of: " .. (if #list > 0 then table.concat(list, ", ") else "nothing"))
        end
    end
    engine.bad = if wrong ~= nil then engine.bad + dt else 0.0
    if engine.bad > 0.1 then -- a wheel that skips for a moment is fine
        engine.t = 0.0
        return
    end
    if engine.t == 0 then
        engine.from = speed
    end
    engine.t += dt
    if engine.t < 0.25 then
        return
    end
    local pull_by = (speed - engine.from) / engine.t
    local i = math.floor((speed + engine.from) / 2 / engine.step) + 1
    engine.t = 0.0
    if pull_by < -0.5 or pull_by > 18 or i < 1 or i > engine.cells then
        return -- a bump, a hit or a kerb
    end
    local cells = engine_cells(name)
    local key = name .. "_" .. i
    cells[i] = if cells[i] ~= nil then cells[i] + (math.max(0, pull_by) - cells[i]) * 0.25 else math.max(0, pull_by)
    local n = (engine.counts[key] or 0) + 1
    engine.counts[key] = n
    if n == 1 or n % 8 == 0 then
        vise.storage.set("pull_" .. key, cells[i])
        if n == 1 then
            vise.log(string.format("bike_tricks: %s pulls %.1f m/s each second at %d to %d m/s", name, cells[i], (i - 1) * engine.step, i * engine.step))
        end
    end
end

local function forget_bike()
    guard = 0.0
    finish()
    wheel_bone, wheel_sat, wheel_up, ease_off = nil, nil, nil, 0.0
    wheel.y, wheel.z = -0.66, -0.22
    slope, road_was = 0.0, nil
    clutch = false
    legs = 0.0
    undo_back, brake_wait, roll_back = 0.0, false, nil
    prespin.spin = 0.0
    protect(nil)
    hop_left_for = 0.0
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
            if mode ~= "none" or guard > 0 then
                vise.log(string.format("bike_tricks: OFF THE BIKE in a %s, front at %.0f, leaning %.0f: %s", mode, math.deg(if prev then prev.p else 0), math.deg(if prev then prev.r else 0), table.concat(trace, " | ")))
            end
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
            local ok_m, top = call("VEHICLE::GET_VEHICLE_ESTIMATED_MAX_SPEED", "h->f32", veh)
            if ok_m and type(top) == "number" and top > (if entry.style.basic then 2 else 8) and top < 150 then
                engine.top[entry.name] = top
            end
            engine.t = 0.0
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
    pitch_now = pitch
    do
        local good, p, r, y = true_attitude(veh)
        if good then
            pitch, roll, yaw = p, r, y
        end
        -- With the front well up and the tail nowhere near the road, the wheel is on it: learn how high the axle sits.
        wheel_up = nil
        if wheel_high ~= nil then
            if wheel_sat == nil or (mode == "wheelie" and pitch > math.rad(20) and pitch < math.rad(72) and not in_air) then
                wheel_sat = if wheel_sat ~= nil then wheel_sat + (wheel_high - wheel_sat) * math.min(1, dt * 3) elseif not in_air then wheel_high else nil
            end
            if wheel_sat ~= nil and wheel_high - wheel_sat < 0.7 then
                wheel_up = wheel_high - wheel_sat
            end
        end
    end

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
    pull_clutch(gas, brake)
    if clutch then
        gas = 0.0
    end
    local steer = vise.input.pad_axis("LX") -- right is positive
    local lean = -vise.input.pad_axis("LY") -- 1 = right back, -1 = right forward

    local wrong = if in_air then "in the air" elseif not all_wheels and pitch - math.atan(slope) > math.rad(6) then "front wheel up"
        elseif math.abs(roll) > math.rad(20) then "leaning" elseif math.abs(slope) > 0.08 then "a hill" elseif math.abs(steer) > 0.6 then "steering" else nil
    engine_learn(entry.name, speed, mode == "none" and not style.pedals and gas > 0.9 and brake < 0.05 and roll_back == nil and speed > 1, wrong, raw_dt)

    if mode ~= "stoppie" then
        prespin.vx, prespin.free = nil, false
    end
    if (mode == "stoppie" and prespin.free) or (mode == "hop" and hop_cut) or roll_back ~= nil then
        prespin.spin = approach(prespin.spin, gas, (if gas > prespin.spin then 2 else 1) * dt)
    else
        prespin.spin = approach(prespin.spin, 0, 2.5 * dt)
    end

    local hill_now = math.atan(clamp(slope, -0.6, 0.6))
    if mode == "none" and all_wheels and math.abs(pitch - hill_now) < math.rad(12) then
        guard = 0.0 -- down on both wheels: it's the game's again
    end
    -- Up high the tail can lift the back tyre off the road: the game then calls it flying, the wheelie ends and
    -- the tail gets thrown out of the road with nobody there to catch it. So the catch outlasts the wheelie.
    if (mode == "wheelie" or mode == "loop") and pitch > math.rad(65) then
        guard = 1.5
    elseif guard > 0 then
        guard -= raw_dt
    end
    if guard > 0 then
        local ok_g, gx, gy, gz = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
        if ok_g then
            table.insert(trace, string.format("%s %.0f/%.0f up %.1f%s%s", string.sub(mode, 1, 1), math.deg(pitch), math.deg(rate_p), gz, if in_air then " air" else "", if wheel_up ~= nil and wheel_up > 0.02 then string.format(" wheel %.0fcm", wheel_up * 100) else ""))
            if #trace > 14 then
                table.remove(trace, 1)
            end
            if gz > 3 and thrown < 6 then
                thrown += 1
                vise.log("bike_tricks: THROWN UP: " .. table.concat(trace, " | "))
                table.clear(trace)
            end
            if mode == "none" then
                local calm = no_kick(gz, dt, true, true)
                if calm < gz then
                    call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, gx, gy, calm)
                end
            end
        end
    elseif mode == "none" then
        rise = nil
        table.clear(trace)
    end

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

    -- After a stoppie or a hop it can be rolling backwards. It rolls out freely then, and the brake only slows it: the
    -- game's own brake is reverse there and would drive it on. Nor does it reverse on a brake you were stopping with.
    if mode == "stoppie" or mode == "hop" then
        undo_back, brake_wait, roll_back = 1.5, speed < 3, nil
    elseif mode ~= "none" then
        undo_back, brake_wait, roll_back = 0.0, false, nil
    elseif undo_back > 0 then
        undo_back -= dt
        local ok_b, bx, by, bz = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
        local fx, fy = -math.sin(yaw), math.cos(yaw)
        local back = if ok_b then -(bx * fx + by * fy) else 0 -- how fast it rolls backwards. What slides sideways is the tyres' business
        if back > 0.4 and not in_air then
            switch_off(TRIGGERS) -- the game's throttle is a brake here
            undo_back, brake_wait = 1.5, true
            if roll_back == nil then
                roll_from, roll_time, roll_gas = back, 0.0, 0.0
            end
            roll_time += dt
            -- The tyre grips and the engine drags, so the game would stop it almost at once, on the throttle most of all. What that
            -- takes off is put back, but not what a wall or a kerb takes. The throttle only spins the back wheel up, for the
            -- wheelie: bike_sound does that, and the bike rolls on just the same.
            local was = roll_back or back
            local slow_by = 0.5 + 3 * brake + 6.5 * brake * brake + 9.8 * math.max(0, bz) / back
            local now = math.max(0, was - slow_by * dt)
            if back > was then
                now = math.max(0, back - slow_by * dt)
            elseif back < was - 1.5 then
                now = back
            end
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, bx - fx * (now - back), by - fy * (now - back), bz)
            roll_gas = math.max(roll_gas, gas)
            roll_back = now
        elseif roll_back ~= nil and not in_air then
            vise.log(string.format("bike_tricks: rolled backwards for %.1f s, from %.1f m/s, throttle up to %.1f", roll_time, roll_from, roll_gas))
            roll_back, undo_back = nil, 0.1 -- from here on the brake can reverse again, once it has been let go
        elseif brake_wait and brake > 0.1 and speed < 3 then
            undo_back = math.max(undo_back, 0.1)
            switch_off({ TRIGGERS[2] })
        end
        if brake <= 0.1 then
            brake_wait = false
        end
    else
        roll_back = nil
    end

    -- The hop: off the ground with both wheels, turning in the air to land on the wheel you lean to.
    hop_wait = math.max(0, hop_wait - dt)
    hop_left_for = if mode == "wheelie" or mode == "stoppie" then HOP_AFTER else math.max(0, hop_left_for - dt) -- a hop doesn't earn another
    if hop_pressed(style) and hop_wait <= 0 and mode ~= "hop" and mode ~= "loop" and not in_air and math.abs(roll) < math.rad(45) then
        local was = mode
        if lean < -0.3 and style.stoppie > 0 then
            hop_to, hop_goal = "front", clamp(pitch, -math.rad(50), -math.rad(33))
        elseif lean > 0.3 or (was == "wheelie" and lean > -0.3) then
            hop_to, hop_goal = "back", if was == "wheelie" then clamp(pitch, math.rad(35), math.rad(65)) else math.rad(35)
        else
            hop_to, hop_goal = "level", math.atan(clamp(slope, -0.3, 0.3))
        end
        if was ~= "wheelie" then
            trick_time, trick_dist = 0.0, 0.0
        end
        local hill = math.atan(clamp(slope, -0.3, 0.3))
        local more = reach(hop_goal - hill) - reach(pitch - hill)
        local h = (hops[entry.name] or HOP_USUAL) / 100
        if pitch * hop_goal < -0.05 then
            h *= 0.7 -- swapping wheels, both clear the ground by the turn alone
        end
        hop_most = h + math.max(0, more)
        hop_left, hop_cut = false, was == "stoppie"
        local ok_o, _, _, oz = call(AT, "h,v3->v3", veh, 0.0, 0.0, 0.0)
        hop_from = if ok_o then oz else 0.0
        hop_up = math.sqrt(2 * 9.8 * hop_most)
        hop_air = (hop_up + math.sqrt(math.max(0, hop_up * hop_up - 2 * 9.8 * more))) / 9.8
        light_wheel(false)
        mode, hop_time, guard, rise = "hop", 0.0, 0.0, nil
        pull_now, tail_time, tail_lean, dragging = 0.0, 0.0, 0.0, false
        protect(ped)
        hop_count += 1
        if hop_count <= 60 then
            vise.log(string.format("bike_tricks: hop from %s to %s, front at %.0f, speed %.1f", was, hop_to, math.deg(pitch), speed))
        end
    end
    if mode == "hop" then
        hop_time += dt
        local ok_h, hx, hy, hz = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
        if hop_cut then
            switch_off(TRIGGERS) -- bike_sound keeps a wheel that was spun up in the stoppie turning until it lands
        end
        -- The suspension soaks up part of the push, most of it with all the weight on the front wheel. So it is pushed until
        -- the wheels are off the ground, always as fast as it needs for the height that is left.
        if in_air and hop_time > 0.03 then
            hop_left = true
        end
        if ok_h and not hop_left and hop_time < 0.25 then
            local ok_o, _, _, oz = call(AT, "h,v3->v3", veh, 0.0, 0.0, 0.0)
            local climb = clamp(slope, -0.3, 0.3) * speed
            local risen = if ok_o then oz - hop_from - climb * hop_time else 0
            local up = math.sqrt(2 * 9.8 * clamp(hop_most - risen * 0.6, 0.05, hop_most)) + climb
            if hz < up then
                call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, hx, hy, up)
            end
        end
        if (hop_left and hop_time > 0.18 and not in_air) or (not hop_left and hop_time > 0.4) or hop_time > 1.5 then
            hop_wait = 0.25
            if hop_count <= 60 then
                vise.log(string.format("bike_tricks: landed on the %s after %.2f s%s, front at %.0f, speed %.1f", hop_to, hop_time, if hop_left then "" else " (never left the ground)", math.deg(pitch), speed))
            end
            target, target_rate = pitch, 0.0
            stuck_time, release_time, down_time, air_time, turn_in, game_steer = 0.0, 0.0, 0.0, 0.0, 0.0, 0.0
            if hop_to == "back" and pitch > math.rad(12) then
                local _, bx, by = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
                mode, hold_speed = "wheelie", math.max((bx or 0) * -math.sin(yaw) + (by or 0) * math.cos(yaw), CRAWL + SPIN_PUSH * prespin.spin)
                if prespin.spin > 0.1 then
                    prespin.grip = 0.4
                    vise.log(string.format("bike_tricks: wheel prespun to %.0f%% for the wheelie", prespin.spin * 100))
                end
            elseif hop_to == "front" and pitch < -math.rad(5) then
                mode = "stoppie"
                stoppie_age, stoppie_top, prop = 1.0, 0.0, 0.0
            else
                finish()
                return
            end
        else
            -- slowly at first, so no wheel is pushed into the road, and there as it lands
            local rate = clamp((hop_goal - pitch) / math.max(0.07, hop_air * 0.85 - hop_time), -math.rad(240), math.rad(240)) * math.min(1, 0.35 + hop_time * 6)
            turn_bike(veh, roll, yaw, rate, clamp(-roll * 6, -3, 3), -steer * math.rad(100) * (leans[entry.name] or LEAN_USUAL))
            return
        end
    end

    -- Sense a wheelie or stoppie: one wheel off the ground, tilted, and you leaning into it.
    -- The stick has to agree so that hills, ramps and landings don't set it off.
    if mode == "none" then
        local up = math.deg(pitch)
        local from_road = up - math.deg(hill_now) -- riding up or down a steep hill is no trick
        local steady = not in_air and math.abs(roll) < math.rad(50)
        local launch = steady and roll_back ~= nil and lean > STICK_START and gas > 0.1 and up > -8 -- rolling backwards, wheel spinning: stick back brings the front up
        local lifts = style.basic == true and steady and all_wheels and lean > 0.5 and gas > 0.3 and brake < 0.05 and speed >= START_SPEED and math.abs(from_road) < 8
        local wheelie = launch or lifts or (steady and (roll_back == nil or roll_back < 1.5) and lean > STICK_START and speed >= START_SPEED and ((not all_wheels and up > 5 and from_road > 5) or (up > 20 and from_road > 12)))
        local stoppie = steady and style.stoppie > 0 and lean < -STICK_START and speed >= (if style.pedals then 2 else 3)
            and ((not all_wheels and up < -6 and from_road < -6) or (up < -20 and from_road < -12) or (lean < -0.55 and brake > BITE_FROM + 0.02 and gas < (if style.pedals then 0.8 else 0.1) and speed < 45 and roll_back == nil))
        sense_time = if wheelie or stoppie then sense_time + dt else 0.0
        if sense_time < 0.06 or rest_time > 0 then
            return
        end
        mode = if wheelie then "wheelie" else "stoppie"
        target = pitch
        target_rate = clamp(rate_p, -2, 2)
        stoppie_age, stoppie_top, prop = 0.0, 0.0, 0.0
        hold_speed = math.max(speed, CRAWL)
        if launch then
            hold_speed = CRAWL + SPIN_PUSH * prespin.spin
            target_rate = math.max(target_rate, math.rad(60 + 40 * prespin.spin))
            prespin.launch, prespin.grip = 0.6, 0.4
            vise.log(string.format("bike_tricks: wheelie out of a backwards roll at %.1f m/s, wheel prespun to %.0f%%", roll_back or 0, prespin.spin * 100))
        end
        if lifts and not launch then
            target_rate = math.max(target_rate, math.rad(32))
            prespin.launch = 0.6
        end
        protect(ped)
        vise.log(string.format("bike_tricks: %s sensed, pitch %.0f speed %.1f", mode, up, speed))
    end

    -- Looping out: carry it over backwards, throw you off, then leave the bike to the game.
    if mode == "loop" then
        loop_time += dt
        if not loop_flat then
            call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", veh, loop_x * 3.4, loop_y * 3.4, 0.0)
        end
        local ok_l, lx, ly, lz = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
        if ok_l then
            local calm = no_kick(lz, dt, true, true)
            if calm < lz then
                call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, lx, ly, calm)
            end
        end
        if loop_time > (if loop_flat then 0.05 else 0.35) then
            call("PED::KNOCK_PED_OFF_VEHICLE", "h->", ped)
            rest_time = 2.0
            finish()
        end
        return
    end

    -- Both wheels down again: hands off straight away.
    local landed = if mode == "wheelie" then pitch < math.rad(12) or pitch - hill_now < math.rad(6) else pitch > -math.rad(10) or pitch - hill_now > -math.rad(5)
    local flat = if mode == "wheelie" then pitch < math.rad(2) else pitch > -math.rad(2)
    if mode == "stoppie" then
        stoppie_age += dt
    end
    prespin.launch = math.max(0, prespin.launch - dt)
    local rising = (mode == "stoppie" and stoppie_age < 0.6 and brake > BITE_FROM and lean < -0.15) or (mode == "wheelie" and prespin.launch > 0 and lean > 0.1)
    down_time = if ((landed and all_wheels) or flat) and not rising then down_time + dt else 0.0
    air_time = if in_air then air_time + dt else 0.0
    local held = mode == "wheelie" and in_air and pitch > math.rad(65) and air_time < 1.5 and (wheel_up == nil or wheel_up < 0.5)
    if down_time > 0.08 or (air_time > 0.25 and not held) then
        finish()
        return
    end

    if mode == "wheelie" then
        local lift = math.rad(style.lift)
        local assist = assists[entry.name] or 0
        local strength = leans[entry.name] or LEAN_USUAL
        local tail = style.tail ~= nil -- its tail really gets to the road
        local limit = scrapes[entry.name] or style.tail or style.max
        local most_back = if tail then math.min(style.max, limit) else limit
        local over = style.over + limit - (style.tail or style.max)
        local lock = math.min(locks[entry.name] or style.balance, limit)
        local balance = math.rad(lock)
        -- How much the slow-speed handling is in charge: all of it below 4 m/s, none above 10.
        local slow = 1 - clamp((speed - 4) / 6, 0, 1)

        if stuck_time < 1 and math.abs(roll) < math.rad(65) then
            -- Balance. Off the balance point the bike falls away from it, faster the
            -- further it is, with a steady pull towards the ground. Nothing here holds
            -- it up for you: only your lean, throttle and rear brake push back.
            local ease = 1 - HELP
            local past = target - balance
            if past < 0 and lock > 50 then
                past *= 50 / lock -- a longer way up is not a harder one
            end
            local drag_at = math.max(0, math.rad(most_back) - balance)
            if style.scrape and past > drag_at then
                past = drag_at + (past - drag_at) * 0.25
            end
            local calm = if style.pedals then 1 else 1 - 0.4 * clamp(1 - math.abs(past) / math.rad(15), 0, 1) -- calmer close to balance
            local fall = ease * (4.5 * math.sin(past) * calm - 0.45)
            -- The assist pulls it to the lock point and holds it there. Leaning back lets go of it too, so the scrape is
            -- all yours whatever the assist is set to. Leaning forward or the rear brake switches the assist off bit by bit, so you can always put it down.
            local help = assist * clamp((math.deg(pitch) - 15) / 15, 0, 1) * (if lean > 0 then 1 - 0.85 * lean else 1 + lean) * (if clutch then 1 else 1 - brake)
            if style.basic then
                fall -= 1.8 * clamp(1 - 2 * lean, 0, 1) -- a heavy front end: without the stick back it drops, it doesn't hang there
            end
            fall = fall * (1 - help) + 6 * help * (balance - target)
            -- Forward puts it down, and forward with the rear brake drops it.
            local down = math.max(0, -lean)
            local drop = clamp((down - 0.15) * 2, 0, 1) * clamp((brake - 0.1) * 2.5, 0, 1)
            -- (the first part keeps brake and lean back holding it still, whatever the strength)
            -- Coming up takes a touch of throttle with the lean. Near the balance point the lean alone holds it.
            local lift_by = 1.0
            if lean > 0 and not style.pedals then
                local ok_t, rt = pcall(vise.input.pad_axis, "RT")
                local bite = clamp(((if ok_t then rt else gas) - BITE_FROM) / (BITE_FULL - BITE_FROM), 0, 1)
                local near = clamp((pitch - balance * 0.68) / (balance * 0.17), 0, 1)
                lift_by = 0.15 + 0.85 * math.max(bite, near)
            end
            local you = 0.6 * math.max(0, 1 - strength) * math.max(0, math.min(lean, brake)) + strength * (3.5 * lean * lift_by - 3 * down * down) - 22 * drop + 1.4 * gas * (1 - 0.85 * help) - 3.2 * strength * brake * (if clutch then 1 - 0.85 * help else 1)
            target_rate += (fall + you - (2 + 2.5 * HELP + 3 * help) * target_rate) * dt
            if dragging and target_rate > 0 then
                target_rate *= 1 - (if style.scrape then 9 else 5) * dt -- the scraping tail slows the tip: your chance to save it
            end
            target_rate = clamp(target_rate, -math.rad(60 + 60 * down + 70 * drop), lift)
            target += target_rate * dt
            -- Never run far ahead of where the bike really is.
            target = clamp(target, pitch - math.rad(20 + 25 * drop), pitch + math.rad(if tail and pitch > math.rad(limit - 10) then 8 else 25))
            local low, high = -math.rad(5), math.rad(most_back)
            dragging = target > high
            -- The wheel stays down: no further back than where the tail touches the road as well.
            local up = wheel_up or (if in_air and air_time > 0.1 then 0.06 else 0)
            local hangs = pitch > math.rad(72) and up > (if tail and pitch > math.rad(limit - 6) then 0.03 else 0.05)
            local hill = math.atan(slope) -- the limit is from the road, not from level
            top_pitch = math.max(top_pitch, pitch)
            if hangs then
                most_lift = math.max(most_lift, up)
                ease_off = math.min(math.rad(15), ease_off + math.rad(if up > 0.08 then 90 else 25) * dt)
                target = math.min(target, pitch - math.rad(math.min(4, up * 40)))
                target_rate = math.min(target_rate, 0)
            else
                ease_off = math.max(0, ease_off - math.rad(2) * dt)
            end
            local furthest = (if tail then math.rad(limit) else math.rad(100)) - ease_off
            -- Only where the bike really is counts, not where it is headed.
            local touching = tail and pitch > math.rad(limit - 10) + hill and up > 0.015 -- it got to the road a little sooner
            local on_tail = hangs or touching or pitch > furthest + hill - math.rad(3)
            if pitch < math.rad(most_back - 3) then
                dragging = false
            end
            if target > furthest + hill then
                target = furthest + hill
                target_rate = math.min(target_rate, 0)
            end
            if on_tail then
                dragging = true
            end
            prespin.at_tail = not style.pedals and (touching or pitch > furthest + hill - math.rad(if prespin.at_tail then 7 else 2))
            light_wheel(prespin.at_tail or prespin.grip > 0) -- a prespun wheel is catching the road: no burnout
            if not prespin.at_tail then
                pull_now = 0.0
            elseif hangs or lean < -0.2 or brake > 0.1 then
                pull_now = approach(pull_now, 0, 12 * dt)
            elseif rate_p > math.rad(12) + math.max(0, furthest + hill - pitch) * 3 then
                pull_now = approach(pull_now, 0, 20 * dt) -- coming in too fast: it would swing past and up onto its tail
            else
                pull_now = approach(pull_now, pull, 7 * dt) -- never all at once: that slams the tail into the road
                local short = target - pitch
                if short > math.rad(1.5) and rate_p < math.rad(15) then
                    pull = math.min(math.rad(150), pull + math.rad(120) * dt)
                elseif short < -math.rad(1) or rate_p > math.rad(40) then
                    pull = math.max(0, pull - math.rad(120) * dt)
                end
            end
            tail_time = if on_tail then 0.1 else math.max(0, tail_time - dt)
            tail_lean = if on_tail and lean > 0.6 then tail_lean + dt else math.max(0, tail_lean - 2 * dt)
            if LOOP_OUT and ((pitch > math.rad(over) and target_rate > -0.2) or tail_lean > (if style.scrape then 2.5 else 1.8)) then
                vise.log(string.format("bike_tricks: %s at %.0f after %.1f s, speed %.1f", if pitch <= math.rad(over) then "LOOPED OUT over the tail" else "LOOPED OUT", math.deg(pitch), trick_time, speed))
                popup(string.format("Looped out  %.1fs", trick_time), 3)
                mode = "loop"
                loop_flat = tail_time > 0 -- the tail is on the road: you come off, the bike isn't pushed over it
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
        if ok_v and release_time == 0 and (pitch > math.rad(10) or prespin.launch > 0) then
            local along = vx * fx + vy * fy
            local side = vx * fy - vy * fx
            -- Legs run out of push as it gets faster. An engine pulls as hard as it does with both wheels down.
            local push = if style.pedals then 2.2 * math.max(0, 1 - hold_speed / 9) else engine_pull(entry, hold_speed)
            local idle = if style.pedals then 1 else 1 - gas -- coasting and scraping only slow it with the throttle off
            if along >= 0.3 and prespin.along == nil then -- still coming out of a backwards roll it has its own pull, below
                hold_speed += gas * push * (if style.pedals then 1 else 1 + MORE_PULL * gas) * dt
            end
            hold_speed -= (brake * 4.5 + (0.4 + (if dragging then 3 else 0)) * idle) * dt
            if along > 0.3 and prespin.along == nil then
                hold_speed = math.min(hold_speed, along + 4) -- held back by grass or a wall, it doesn't save the speed up
            end
            hold_speed = clamp(hold_speed, CRAWL, 60)
            if along < -0.3 then
                switch_off(TRIGGERS) -- rolling backwards the game's brake is reverse, and its throttle a brake
            elseif prespin.grip > 0 and along > 0.3 then
                prespin.grip = math.max(0, prespin.grip - dt)
            end
            local new_along = along + clamp(hold_speed - along, -20 * dt, (6 + push + 12 * brake) * dt)
            -- Out of a backwards roll it goes through standstill and up to speed in one even pull. That is counted from the speed it was
            -- given, not from what it does: around standstill the game holds the bike back, and it would stop there.
            if along < 0.3 or prespin.along ~= nil then
                local from = prespin.along or along
                if prespin.along == nil then
                    prespin.pulling = 0.0
                elseif along < from - 2 then
                    from = along -- something is in the way
                end
                prespin.pulling += dt
                new_along = math.min(hold_speed, from + 16 * dt)
                if new_along > 0.3 and new_along >= hold_speed - 0.1 then
                    prespin.along = nil
                    if prespin.pulling > 0.15 then
                        vise.log(string.format("bike_tricks: from rolling backwards to %.1f m/s forwards in %.2f s", new_along, prespin.pulling))
                    end
                else
                    prespin.along = new_along
                end
            end
            local new_side = side * (1 - clamp(6 * dt, 0, 1)) -- rear tyre grip: go where the bike points
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh,
                fx * new_along + fy * new_side, fy * new_along - fx * new_side,
                if prespin.launch > 0 and not in_air and pitch < math.rad(20) then math.max(vz, clamp(target_rate * wheel_ahead, 0, 1.2)) else wheel_down(vz, dt, pitch, along)) -- the front comes up about the back wheel
            stuck_time = if along < -0.3 then 0.0 elseif along < 0.3 then stuck_time + dt else 0.0
        end

        -- Steering. The stick leans the bike, and the lean is what turns it, so it swings in
        -- and stands back up on its own. Small stick movements are softened, more so at speed.
        local soft = 0.35 + 0.35 * (1 - slow)
        local stick = steer * strength * (1 - soft + soft * math.abs(steer))
        turn_in = approach(turn_in, stick, 4.5 * dt)
        local full_lean = math.rad(if style.basic then 3 else 24 + 16 * (1 - slow))
        local want_side = turn_in * full_lean
        local roll_rate = (want_side - roll) * 6 - rate_r * 0.15

        local leaning = clamp(roll / full_lean, -1, 1)
        local turn = -(0.65 * leaning + 0.35 * turn_in) * TURN * math.min(2.4, 14 / math.max(speed, 1))
        -- The game steers too, hard at speed. Learn what it adds on top and take it back off.
        local off = turn - rate_y
        game_steer = clamp(game_steer + off * 5 * dt, -2.5, 2.5)
        local yaw_rate = turn + game_steer + clamp(off * 0.4, -1, 1)

        notice -= dt
        if trick_time >= 1 and notice <= 0 then
            popup(if trick then string.format("%s  %.1fs", TRICKS[trick], trick_time) else string.format("%.1fs", trick_time), 0.5)
        end
        if pitch > math.rad(12) then
            trick_time += dt
            trick_dist += speed * dt
        end
        -- close to the road the tail comes down gently
        local most = if tail then clamp(12 + (limit + math.deg(math.atan(slope)) - math.deg(pitch)) * 5, 12, 160) elseif pitch > math.rad(limit) then 100 else 160
        -- put down in a hurry, but not slammed: it slows as the front gets to the road
        local hurry = math.max(0, -lean) * brake
        local least = 160 + clamp(math.deg(pitch) * 4 - 80, 0, 50) * math.min(1, hurry * 2)
        local rate = clamp((target - pitch) * style.assist + target_rate * 0.7, -math.rad(least), math.rad(most)) + pull_now

        turn_bike(veh, roll, yaw, rate, clamp(roll_rate, -4, 4), clamp(yaw_rate, -4.5, 4.5))
    elseif mode == "stoppie" then
        -- The brake is progressive: more of it slows you quicker and lifts the back higher. So does more stick forward,
        -- without the slowing. The mod brakes by itself here: the game's brake turns into reverse once the bike has
        -- swung round and rolls backwards.
        -- The game gets no throttle either: it treats that as a brake once the bike has swung round, and the wheel stands
        -- still. With the back wheel off the road bike_sound and BikeWheelSpin turn it instead.
        local wheel_free = not all_wheels or pitch < -math.rad(8)
        prespin.free = wheel_free
        switch_off(TRIGGERS)
        local strength = leans[entry.name] or LEAN_USUAL
        local ok_v, vx, vy, vz = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
        local backwards = false
        if ok_v then
            -- With the back wheel up the throttle only spins it. If the game pushes the bike along with it, or drags on it
            -- while it rolls backwards, that comes off again: it moves the same with and without the throttle.
            local fx, fy = -math.sin(yaw), math.cos(yaw)
            local along = vx * fx + vy * fy
            if prespin.vx ~= nil and wheel_free and (prespin.spin > 0 or along < -0.5) then
                local push = (vx - prespin.vx) * fx + (vy - prespin.vy) * fy
                if push > 0 and push < 1.5 then -- more than that is something it hit
                    vx, vy = vx - fx * push, vy - fy * push
                end
            end
            local flat = math.sqrt(vx * vx + vy * vy)
            backwards = vx * -math.sin(yaw) + vy * math.cos(yaw) < -0.5
            local slow_by = 0.8 + 3 * brake + 6.5 * brake * brake -- the same when it has swung round: it rolls on backwards
            if flat > 0.05 then
                local keep = math.max(0, flat - slow_by * dt) / flat
                prespin.vx, prespin.vy = vx * keep, vy * keep
                call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, vx * keep, vy * keep, vz)
            end
        end
        local up = -math.deg(pitch)
        local push = math.max(0, -lean)
        if (push > 0.15 or (brake > 0.15 and lean < 0.3)) and speed >= (if backwards then 2 else 1.2) then
            release_time = 0.0
            -- Lean alone doesn't bring the back up: it takes a touch of brake with it. Once it is up near balance the lean
            -- alone keeps it there.
            local bite = clamp((brake - BITE_FROM) / (BITE_FULL - BITE_FROM), 0, 1)
            local near = clamp((up - 14) / 12, 0, 1)
            local hold = math.max(bite, near)
            local wanted = 12 + (STOPPIE_USUAL - 12) * math.min(1.1, push * strength / LEAN_USUAL) + 18 * brake * brake
            wanted = math.rad(math.min(STOPPIE_MOST, wanted)) * hold
            local steep = -target
            if wanted > steep then
                steep = approach(steep, wanted, math.rad(30 + 35 * push + 30 * brake) * hold * dt)
            else -- easing off lets it sink, slowly while you still lean on it
                steep = approach(steep, wanted, math.rad(55 - 43 * near * math.min(1, push * 2.5)) * dt)
            end
            target = -steep
        else
            target = approach(target, 0, math.rad(80) * dt)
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
        stoppie_top = math.max(stoppie_top, -pitch)
        -- The road pushes back on the front wheel, so it needs a little more than it is asked for. Learned as it goes.
        local short = pitch - target
        if target < -math.rad(5) and release_time == 0 then
            prop = clamp(prop + short * 9 * dt, 0, math.rad(130))
        else
            prop = approach(prop, 0, math.rad(400) * dt)
        end
        local rate = clamp((target - pitch) * style.assist - rate_p * 0.15, -math.rad(160), math.rad(160)) - prop
        -- It turns about its middle, but stands on the front wheel: the middle has to rise as the back comes up.
        if short > math.rad(1) and rate < 0 and not in_air then
            local ok_u, ux, uy, uz = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
            local ahead = 0.75 * math.cos(pitch) + 0.22 * math.sin(pitch)
            local rise_by = math.min(1.3, math.min(short * 5, math.rad(80)) * ahead) + clamp(slope, -0.3, 0.3) * speed
            if ok_u and uz < rise_by then
                call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, ux, uy, rise_by)
            end
        end
        turn_bike(veh, roll, yaw, rate, clamp(rate_r, -4, 4) * 0.85, if math.abs(steer) > 0.2 then approach(clamp(rate_y, -3, 3), -steer * math.rad(95) * (leans[entry.name] or LEAN_USUAL), 6 * dt) else clamp(rate_y, -3, 3))
    end

    if DEBUG_LOG and log_wait <= 0 then
        log_wait = 0.25
        vise.log(string.format(
            "bike_tricks: %s pitch %.0f target %.0f roll %.0f speed %.1f hold %.1f%s gas %.1f brake %.1f lean %.1f steer %.1f turning %.0f fix %.0f wheels %s",
            mode, math.deg(pitch), math.deg(target), math.deg(roll), speed, hold_speed, if dragging then " DRAG" else "", gas, brake, lean, steer, math.deg(rate_y), math.deg(game_steer), tostring(all_wheels)
        ))
    end
end

------------------------------------------------------------------------------
-- MENU
-- MENU_KEY opens and closes it. Up and down pick a line, left and right change it: arrow keys or D-pad. You keep
-- riding meanwhile, and what you change works at once. The D-pad does nothing else while it is open.
------------------------------------------------------------------------------
local DPAD = { 0x4CF871D0, 0x0F39B3D4, 0x972F8D1E, 0xE8342FF2, 0x580C4473, 0xF1301666, 0xAC4BD4F1, 0x22E0F7E7, 0x9785CE13, 0x4915AC0A, 0xF72F6DE8 } -- phone, map, characters, HUD, lights, wheels, radio
type Row = { label: string, value: () -> (number?, string), low: () -> number, high: () -> number, step: number, set: (number) -> (), help: string }
local save_wait: number? = nil

local function save_settings()
    save_wait = nil
    for name, v in assists do
        vise.storage.set("assist_" .. name, v)
    end
    for name, v in leans do
        vise.storage.set("lean_" .. name, v)
    end
    for name, v in hops do
        vise.storage.set("hop_" .. name, v)
    end
    for name, v in scrapes do
        vise.storage.set("scrape_" .. name, v)
    end
    for name, deg in locks do
        vise.storage.set("lock_" .. name, deg)
    end
end

local function saved_number(key: string, lo: number, hi: number): number?
    local v = vise.storage.get(key)
    return if type(v) == "number" and v == v then clamp(v, lo, hi) else nil
end

-- The lock point can go up to where the tail is on the road on the Double-T, and just short of it on the others.
local function lock_top(style: Style): number
    return if style.scrape then style.max else style.max - 2
end
local function scrape_range(style: Style): (number, number)
    if style.tail ~= nil then
        return 70, 100
    end
    return style.max - 15, style.max + 25
end

local assist_before = saved_number("assist", 0, 1) -- early versions had one for all bikes
for name, style in BIKES do
    assists[name] = (saved_number("assist_" .. name, 0, 1) or assist_before) :: any
    leans[name] = saved_number("lean_" .. name, 0.75, 1.3) :: any
    hops[name] = saved_number("hop_" .. name, 5, 60) :: any
    scrapes[name] = saved_number("scrape_" .. name, scrape_range(STYLES[style])) :: any
    locks[name] = saved_number("lock_" .. name, 20, lock_top(STYLES[style])) :: any
end

-- One line of the menu for a setting each bike has its own of.
local function bike_row(label: string, help: string, unit: string, step: number, kept: { [string]: number }, scale: number, usual: (Style) -> number, range: (Style) -> (number, number)): Row
    return {
        label = label, step = step, help = help,
        value = function()
            if entry == nil then
                return nil, "get on a bike"
            end
            local v = (kept[entry.name] or usual(entry.style)) * scale
            return v, string.format("%.0f", v) .. unit
        end,
        low = function() return if entry then (range(entry.style)) else 0 end,
        high = function() return if entry then (select(2, range(entry.style))) else 100 end,
        set = function(v)
            if entry ~= nil then
                kept[entry.name] = v / scale
            end
        end,
    }
end

local ROWS: { Row } = {
    bike_row("Wheelie assist", "How much it holds itself up. 0 is all you.", "%", 5, assists, 100,
        function() return 0 end, function() return 0, 100 end),
    bike_row("Lock point", "The height the assist holds it at.", "\u{B0}", 1, locks, 1,
        function(s) return s.balance end, function(s) return 20, lock_top(s) end),
    bike_row("Scrape point", "How far back it goes when you lean back.", "\u{B0}", 1, scrapes, 1,
        function(s) return s.tail or s.max end, scrape_range),
    bike_row("Lean strength", "How hard the stick and brake tip it.", "%", 5, leans, 100,
        function() return LEAN_USUAL end, function() return 75, 130 end),
    bike_row("Hop height", "B hops. Lean to pick the wheel it lands on.", " cm", 1, hops, 1,
        function() return HOP_USUAL end, function() return 5, 60 end),
}
local row = 1
local keys: { [string]: number } = {} -- how long each is held

local function key(name: string, dt: number, repeats: boolean): boolean
    local ok_k, k = pcall(vise.input.is_down, name)
    local ok_p, p = pcall(vise.input.pad_is_down, "DPAD_" .. name)
    if not ((ok_k and k == true) or (ok_p and p == true)) then
        keys[name] = nil
        return false
    end
    local t = keys[name]
    if t == nil then
        keys[name] = 0
        return true
    end
    keys[name] = t + dt
    if repeats and t + dt > 0.4 then
        keys[name] = 0.34 -- again in 0.06 s
        return true
    end
    return false
end

local function menu_keys(dt: number)
    local ok, hit = pcall(vise.input.just_pressed, MENU_KEY)
    if ok and hit == true and ui ~= nil then
        menu_open = not menu_open
        table.clear(keys)
        if not menu_open and save_wait ~= nil then
            save_settings()
        end
    end
    if save_wait ~= nil then
        save_wait -= dt
        if save_wait <= 0 then
            save_settings()
        end
    end
    if not menu_open then
        return
    end
    switch_off(DPAD)
    if key("UP", dt, false) then
        row = (row - 2) % #ROWS + 1
    end
    if key("DOWN", dt, false) then
        row = row % #ROWS + 1
    end
    local way = (if key("RIGHT", dt, true) then 1 else 0) - (if key("LEFT", dt, true) then 1 else 0)
    local r = ROWS[row]
    local v = r.value()
    if way ~= 0 and v ~= nil then
        r.set(clamp(math.round(v / r.step + way) * r.step, r.low(), r.high()))
        save_wait = 1.0
    end
end

local WHITE, GREY, ACCENT = { 249, 249, 249, 1 }, { 190, 190, 190, 1 }, { 255, 122, 26, 1 }
local function draw_menu()
    if not menu_open then
        return
    end
    local d = ui.draw
    local w, h = 400, 84 + #ROWS * 72 + 62
    local x, y = ui.anchor("left", w, h)
    d.set_alpha(1)
    d.round_rect(x, y, w, h, 10, { 0, 0, 0, 0.78 })
    d.text("BikeLifeVice", x + 22, y + 16, { size = 30, face = "bold", color = WHITE })
    d.text(MENU_KEY .. " closes", x + w - 22, y + 22, { size = 19, align = "right", color = GREY })
    d.rect(x + 22, y + 62, w - 44, 2, { 255, 255, 255, 0.2 })
    for i, r in ROWS do
        local top = y + 76 + (i - 1) * 72
        local v, text = r.value()
        if i == row then
            d.round_rect(x + 10, top, w - 20, 66, 6, { 255, 255, 255, 0.13 })
        end
        d.text(r.label, x + 22, top + 8, { size = 23, face = "bold", color = if i == row then WHITE else GREY })
        d.text(text, x + w - 22, top + 8, { size = 23, face = "bold", align = "right", color = if i == row then WHITE else GREY })
        d.rect(x + 22, top + 46, w - 44, 6, { 255, 255, 255, 0.22 })
        if v ~= nil then
            local part = clamp((v - r.low()) / (r.high() - r.low()), 0, 1)
            if part > 0 then
                d.rect(x + 22, top + 46, (w - 44) * part, 6, ACCENT)
            end
            d.rect(x + 22 + (w - 44) * part - 3, top + 40, 6, 18, WHITE)
        end
    end
    d.text(ROWS[row].help, x + 22, y + h - 50, { size = 18, color = GREY, wrap = w - 44 })
end
if ui ~= nil then
    ui.hud(draw_menu)
end

vise.on_tick(function(raw_dt: number)
    if raw_dt <= 0 or not vise.native.available() then
        return
    end
    menu_keys(raw_dt)
    ride(raw_dt)
    trick_controls(raw_dt)
    if ui ~= nil and (popup_left > 0 or menu_open) then
        popup_left -= raw_dt
        ui.tick(raw_dt)
    end
end)

vise.on_unload(function(reason: string)
    if save_wait ~= nil then
        save_settings()
    end
    if reason ~= "shutdown" and vise.native.available() then
        protect(nil)
    end
end)

vise.log("bike_tricks: BikeLifeVice 1.2.0 ready")
