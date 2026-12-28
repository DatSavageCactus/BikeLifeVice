-- BikeLifeVice 1.4.1 by DatSavageCactus: the bike (VISE, GTA VI 1.0.2.1, offline story mode)
-- Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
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
local COMBO_TIME = 2.0 -- how long after a trick the next one still counts for the combo, seconds
local COMBO_RESET = 1.0 -- how long back in a plain wheelie before the combo's multiplier is 1 again, seconds
local CRAWL = 0.9 -- slowest a wheelie can go, m/s (0.9 is about 2 mph)
local SLOW = { COAST = 1.6, FAST = 0.03, BRAKE = 8 } -- how fast a wheelie loses speed, m/s a second: off the gas, that much more for each m/s, and on the brake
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
    quad: boolean?, -- four wheels: the two on the road hold it level sideways, so it steers without leaning and doesn't tip over
    hop: number?, -- how high it hops unless the menu says otherwise, cm
    no_hop: boolean?, -- too heavy to hop: B is the game's
    heavy: number?, -- how much harder than others its front is to get up, below the balance point. It takes its time, too
    heavy_up: number?, -- how much slower it tips and answers once it is up, 0 to 1
    no_stand: boolean?, -- he doesn't stand on the seat of this one
    tank: boolean?, -- a sport bike, with a tank to sit on: the high chair. The same bikes in rider.lua: SIT.TANK
}

local STYLES: { [string]: Style } = {
    dirt = { label = "Dirt", balance = 62, max = 85, over = 95, tail = 82, lift = 95, assist = 7, stoppie = 35 },
    sport = { label = "Sport", balance = 38, max = 57, over = 68, lift = 70, assist = 6, stoppie = 35, tank = true },
    alvino = { label = "Sport", balance = 45, max = 66, over = 78, lift = 75, assist = 6, stoppie = 35, tank = true }, -- its tail gets to the road at about 82
    double = { label = "Sport", balance = 64.5, max = 86, over = 112, tail = 91, lift = 90, assist = 7, stoppie = 35, scrape = true, tank = true }, -- in the game its tail scrapes with the wheel still down at about 91
    street = { label = "Street", balance = 30, max = 47, over = 58, lift = 50, assist = 5, stoppie = 0 },
    bmx = { label = "BMX", balance = 45, max = 66, over = 77, lift = 90, assist = 7, stoppie = 35, pedals = true },
    tall = { label = "Bicycle", balance = 50, max = 72, over = 83, lift = 90, assist = 7, stoppie = 35, pedals = true },
    -- Where the tail gets to the road: seen in test 40, when they went over backwards.
    aphid = { label = "Dirt", balance = 62, max = 85, over = 95, tail = 82, lift = 80, assist = 7, stoppie = 35, no_stand = true },
    esskey = { label = "Street", balance = 55, max = 77, over = 88, tail = 75, lift = 70, assist = 6, stoppie = 35 },
    high = { label = "Sport", balance = 57, max = 81, over = 92, tail = 80, lift = 80, assist = 6, stoppie = 35, tank = true },
    -- Its back wheel sits far back and its tail is short: with the Bolted Rear Mudguard nothing gets to the road before it goes over.
    fcr = { label = "Sport", balance = 57, max = 81, over = 92, lift = 80, assist = 6, stoppie = 35, tank = true },
    scooter = { label = "Scooter", balance = 42, max = 60, over = 71, lift = 65, assist = 6, stoppie = 35 },
    boomazoom = { label = "Boomazoom", balance = 44, max = 52, over = 63, lift = 40, assist = 6, stoppie = 0, basic = true },
    -- Guesses, to be tuned in the game: where it balances with the rider on it, and where the rack behind the seat gets to the road.
    quad = { label = "Quad", balance = 52, max = 76, over = 88, tail = 74, lift = 75, assist = 6, stoppie = 35, quad = true, hop = 6 },
    big_quad = { label = "Quad", balance = 52, max = 76, over = 88, tail = 74, lift = 34, assist = 6, stoppie = 35, quad = true, no_hop = true, heavy = 0.5, heavy_up = 0.5 },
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
    fcr = "fcr",
    esskey = "esskey",
    aphid = "aphid",
    -- nimbe = "scooter", -- these two are off until their plates are done (in rider.lua and sound.lua as well)
    -- ragno = "scooter",
    mobilityscooter = "boomazoom",
    bmx = "bmx",
    crusher = "bmx",
    scorcher = "tall",
    erode = "bmx",
    cruiser = "tall",
    lombike = "cruiser",
    blazer4 = "quad", -- the Nagasaki Street Blazer
    verus = "big_quad", -- the Dinka Verus, the lifeguards' and the police's too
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
local menu_hint = 0.0 -- how much longer the upper right says which key opens the menu
local HINT_TIME = 4.0
local trick_time, trick_dist = 0.0, 0.0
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
-- What only a quad needs. y, z: its front axle, measured like the back one. high, sat, up: that axle's height, as wheel_* below are
-- the back one's. side: how far the road tilts sideways. turn: how sharp it turns at speed, m/s of turning (guess). hop_turn: in the air.
-- usual, most: its stoppie angles, degrees (guesses: the front rack gets to the road early).
local four = { on = false, y = 0.75, z = -0.22, high = nil :: number?, sat = nil :: number?, up = nil :: number?, bones = nil :: { number }?, side = 0.0, half = 0.0,
    asked = 0.0, weigh = 0.0, thrown = 0.0, seen = 0.0, told = false, stuck = false, turn = 7, usual = 38, most = 50 }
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
-- A and B are the menu's while it is open and until both are let go after it: left = how much longer once they are, held = the same
-- for what is only off while one of them is down. b = is B down now
local ab = { left = 0.0, held = 0.0, free = false, b = false, always = {}, more = {} }
local leans: { [string]: number } = {} -- each bike's lean strength, 1 = how strong it was up to test 15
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
local HOP_USUAL = 20 -- a style can have its own: hop
local hop_was, hop_time, hop_wait, hop_to, hop_goal = false, 0.0, 0.0, "level", 0.0
local hop_count = 0
local hop_ours, hop_left_for = false, 0.0 -- this press of B is the mod's, and how much longer it can hop
local lights = { state = nil :: number?, left = 0.0, told = 0 } -- the headlights as they were before B, and how much longer to hold them
local hop_from, hop_most, hop_left, hop_cut = 0.0, 0.2, false, false -- where it started, how far up it goes, off the ground yet, keep the game's brake out
local hop_up, hop_air = 0.0, 0.4 -- how fast it leaves the ground, and how long it stays up
-- A quad going over onto its other wheels: one smooth turn at a planned height, low over the road but with no wheel on it halfway.
-- from = the angle it starts at, time = how long the turn takes, sag = how far the springs let the wheels down once they carry nothing,
-- climb = the speed up or down it was given last, off = clear of the road.
local glide = { on = false, from = 0.0, time = 0.3, clear = 0.04, sag = 0.0, climb = 0.0, off = false }
-- How far the lowest wheel hangs below the bike's middle at this angle: a bike standing on one wheel needs more room.
local function reach(tip: number): number
    if four.on then
        return math.max(-wheel.y * math.sin(tip), -four.y * math.sin(tip)) - (wheel.z + four.z) / 2 * math.cos(tip)
    end
    return math.max(0.66 * math.sin(tip), -0.75 * math.sin(tip)) + 0.22 * math.cos(tip)
end
local function glide_angle(time: number): number
    local part = math.clamp(time / glide.time, 0, 1)
    return glide.from + (hop_goal - glide.from) * part * part * (3 - 2 * part)
end
-- How high the bike's middle is to be over where it was on one wheel, not counting the springs.
local function glide_height(time: number, tilt: number, speed: number): number
    local hill = math.atan(tilt)
    local tip = glide_angle(time) - hill
    local flat = math.max(0, math.cos(math.clamp(tip * 3, -math.pi / 2, math.pi / 2))) -- near level all four are close: a little more room
    return tilt * speed * time + reach(tip) - reach(glide.from - hill) + math.min(1, time / 0.1) * (glide.clear + 0.05 * flat * flat)
        - 0.6 * math.max(0, time - glide.time * 0.7) -- and gently down onto the wheels it is going to
end
local wheel_light = false -- up by the tail: the back wheel carries little, so the game's engine and brake leave it alone
local kicks_told = 0
local pull_now = 0.0
local pull = math.rad(10) -- with the throttle away the engine drags the front down: this much more is needed, learned as you ride

-- What is on the screen: the counter, the combo and the messages. One line of the menu switches all of it on or off.
local screen = { on = vise.storage.get("on_screen") ~= 0, metric = true, asked = 0.0, left = 0.0, title = "", best = "", score = "" }
-- The combo: points for as long as the tricks are linked, times how many different ones there are in it. A plain wheelie
-- after a trick sets that back to 1. total: how far it went in wheelies and stoppies. top: the most it was worth before that.
local combo = { points = 0.0, mult = 0, quiet = 0.0, time = {} :: { [string]: number }, plain = 0.0, total = 0.0, top = 0.0 }
local stop = { time = 0.0, dist = 0.0, last = false } -- this stoppie. last: it's the last thing that was done, not a wheelie
local ever = { dist = 0.0, stoppie = 0.0, total = 0.0, time = 0.0, combo = 0.0 } -- the best on any bike
local bests: { [string]: { time: number, dist: number, combo: number } } = {} -- of each bike

------------------------------------------------------------------------------
-- HELPERS
------------------------------------------------------------------------------
local function call(name: string, sig: string, ...): (boolean, any, any, any)
    local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
    if not ok and not failed[name] then
        failed[name] = true
        vise.log("BikeLifeTricks: " .. name .. " failed: " .. tostring(a))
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

-- Comes off. The game may not do this on a quad: the log says so once, then it's the game's own crash that counts.
local function throw_off(ped: string)
    call("PED::KNOCK_PED_OFF_VEHICLE", "h->", ped)
    four.thrown = if four.on then 0.5 else 0.0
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
        vise.log(string.format("BikeLifeTricks: caught a kick upwards, %.1f to %.1f m/s, tail down %.2f s", vz, most, tail_time))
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
        vise.log(string.format("BikeLifeTricks: caught a kick upwards, %.1f to %.1f m/s, front at %.0f, wheel up %.0f cm", vz, most, math.deg(pitch), up * 100))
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
-- The middle of an axle of a quad, from its two wheels. first: 1 = back, 3 = front
local function axle_middle(veh: string, first: number): (boolean, number, number, number)
    local bones = four.bones
    if bones == nil then
        bones = {}
        for i, name in { 0x6512E1D6, 0x638BE088, 0xC5632281, 0x07F7A965 } do -- wheel_lr, wheel_rr, wheel_lf, wheel_rf
            local ok, b = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", veh, name)
            bones[i] = if ok and type(b) == "number" then b else -1
        end
        four.bones = bones
        if math.min(bones[1], bones[2], bones[3], bones[4]) < 0 then
            vise.log("BikeLifeTricks: the quad's wheels were not all found, using usual sizes")
        end
    end
    if bones[first] < 0 or bones[first + 1] < 0 then
        return false, 0, 0, 0
    end
    local a, ax, ay, az = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", veh, bones[first])
    local b, bx, by, bz = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", veh, bones[first + 1])
    if not (a and b) then
        return false, 0, 0, 0
    end
    if first == 1 then
        four.half = math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2 + (az - bz) ^ 2) / 2
    end
    return true, (ax + bx) / 2, (ay + by) / 2, (az + bz) / 2
end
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
            local ok_p, px, py, pz
            if four.on then
                ok_p, px, py, pz = axle_middle(veh, 1)
            else
                ok_p, px, py, pz = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", veh, wheel_bone)
            end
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
        four.high = nil
        if four.on then
            local front = four.y * fz + four.z * uz
            local ok_f, px, py, pz = axle_middle(veh, 3)
            if ok_f then
                local dx, dy, dz = px - ox, py - oy, pz - oz
                local along = dx * fx + dy * fy + dz * fz
                if along > 0.35 and along < 1.3 then
                    front = dz
                    four.y += (along - four.y) * 0.1
                    four.z += (dx * (ry * fz - rz * fy) + dy * (rz * fx - rx * fz) + dz * uz - four.z) * 0.1
                end
            end
            local ahead = four.y * math.cos(tip) - four.z * math.sin(tip)
            four.high = h + front - ahead * slope
        end
    end
    return true, tip, math.asin(clamp(-rz, -1, 1)), math.atan2(ry, rx)
end

-- Small readout, drawn with VISE's UI kit. It never takes the controls or the camera.
local ui: any = nil
local WHITE, GREY, ACCENT = { 249, 249, 249, 1 }, { 190, 190, 190, 1 }, { 255, 122, 26, 1 }
-- Time and distance, the bike's best under it, and the combo. Says how much room it took.
local function draw_counter(): number
    local d = ui.draw
    local lines: { any } = {}
    if screen.title ~= "" then
        table.insert(lines, { screen.title, 25, "bold", WHITE })
    end
    if screen.best ~= "" then
        table.insert(lines, { screen.best, 18, nil, GREY })
    end
    if screen.score ~= "" then
        table.insert(lines, { screen.score, 22, "bold", ACCENT })
    end
    if #lines == 0 then
        return 0
    end
    local w, h = 0, 14
    for _, l in lines do
        w = math.max(w, d.measure(l[1], l[2], l[3]) + 32)
        h += l[2] + 8
    end
    local x, y = ui.anchor("top", w, h)
    d.set_alpha(math.clamp(screen.left / 0.3, 0, 1))
    d.round_rect(x, y, w, h, 8, { 0, 0, 0, 0.55 })
    local at = y + 8
    for _, l in lines do
        d.text(l[1], x + w / 2, at, { size = l[2], face = l[3], align = "center", color = l[4] })
        at += l[2] + 8
    end
    d.set_alpha(1)
    return h + 8
end
local function draw_popup(lower: number)
    local size = 25
    local w = ui.draw.measure(popup_text, size, "bold") + 32
    local x, y = ui.anchor("top", w, 42)
    y += lower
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
            if not screen.on then
                return
            end
            local top = if screen.left > 0 then draw_counter() else 0
            if popup_left > 0 then
                draw_popup(top)
            end
        end)
    else
        vise.log("BikeLifeTricks: no popup and no menu, ui_kit did not load: " .. tostring(kit))
    end
end

local function popup(text: string, seconds: number)
    popup_text, popup_left = text, seconds
end

------------------------------------------------------------------------------
-- TRICK CONTROLS
-- In a wheelie: hold TRICK_BUTTON and push the right stick to turn a trick on. The camera stays put
-- while it is held. Let go and the camera is yours again while the trick carries on, until the wheelie ends or
-- a click of R3 ends the trick. From the hand drag a second push puts the other hand down too, and up brings it back.
-- Back: hand drag. Up: no-hander, both hands off the bars and out to the sides, sitting down. Up twice, quickly: high
-- chair, on the tank with his legs over the bars, without the no-hander first. Left: side saddle, both legs on that side.
-- Right: knee knocker, up over the seat on one knee, the other foot on its peg. In those three his hands stay on the bars, so there is throttle.
-- The high chair is for sport bikes. It also starts in a stoppie and for a moment after either (HOP_AFTER), and it stays on
-- when the bike comes down, until a click of R3.
------------------------------------------------------------------------------
local TRICKS: { [string]: string } = { back = "Hand drag", forward = "No-hander", chair = "High chair", left = "Side saddle", right = "Knee knocker" }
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
local FREE_FROM, FREE_TO = 16, 10 -- the same for the no-hander, which needs less room
local drag_down, drag_low = false, 0.0 -- has his hand been down, and how long the front has been too low for it
-- Standing on the seat (a tap of R3) is bike_rider's too. Followed here, as there is no hand drag while he stands.
local STAND_BUTTONS = { "RS", "R3" } -- whichever of the two VODKA knows it by
local standing, stand_held = false, 0.0
local stand_free = true -- false while he stands, or gets back down, from standing on two wheels

local trick: string? = nil
local both_hands = false -- the hand drag with the other hand down too
local function no_hands(): boolean -- nobody holds the bars
    return trick == "forward" or (trick == "back" and both_hands)
end
local loose = 0.0 -- both hands off: 1 = the bike leans but hardly turns with it
local LOOSE_TURN = 0.2 -- how much of the steering is left then
local hands_off = 0.0 -- nobody on the throttle: how much longer, as his hands take a moment to get back to the bars
local b_was, stick_ready = false, false
-- A push up waits this long for a second one before it is the no-hander: twice is the high chair,
-- on the bikes that have one. The same in rider.lua: SIT.TWICE.
local TWICE = 0.4
local up_wait: number? = nil -- how long ago the first push up was
local seen_stick, seen_game = 0.0, 0.0 -- for the log: how far the stick went, and how much of it the game saw

local function switch_off(controls: { number })
    for _, c in controls do
        call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, c, true)
    end
end

local function trick_name(way: string): string
    return if way == "back" and both_hands then "Two hand drag" else TRICKS[way]
end

local function stand_button(): boolean
    local held = false
    for i = #STAND_BUTTONS, 1, -1 do
        local ok, s = pcall(vise.input.pad_is_down, STAND_BUTTONS[i])
        if not ok then
            table.remove(STAND_BUTTONS, i) -- not a name it knows
        elseif s == true then
            held = true
        end
    end
    return held
end

local function follow_stand(up: number, weight: number, dt: number)
    local held = stand_button()
    local tapped = not held and stand_held > 0 and stand_held < 0.35
    stand_held = if held then stand_held + dt else 0.0
    if tapped then
        up_wait = nil
    end
    if tapped and trick ~= nil then -- out of any trick, back to sitting: this click doesn't stand him up
        popup(trick_name(trick) .. " off", 1.5)
        vise.log("BikeLifeTricks: R3, " .. trick_name(trick) .. " off")
        trick, tapped = nil, false
    end
    if tapped and stand_free and entry ~= nil and not entry.style.pedals and not entry.style.no_stand and (standing or (up > 14 and up < 104 and weight > 0.5)) then
        standing = not standing
        if standing then
            trick = nil
        end
    end
    if up < 12 then
        standing = false
    end
end

-- Standing up while just riding along on two wheels: three quick clicks of R3, and one to sit down. bike_rider
-- (ViceHook) stands him up and goes by the same clicks and numbers. With no hands on the bars there is no throttle.
-- R3 also looks behind, and the game keeps that: hence three, so that looking back doesn't stand him up.
local upright = {
    on = false,
    taps = 0, -- how many so far
    since = 0.0, -- how long ago the last one began
    held = 0.0, -- how long it lasted
    rest = 0.0, -- just sat down: how much longer a tap too many doesn't count
    riding = 0.0, -- how long he has been on this bike
    click = false, -- a press that began while he stood: if it's a short one, he sits down as it ends
    was = true, -- was it down a frame ago. True after getting on, so a press from before that doesn't count
    no_gas = 0.0, -- how much longer there is nobody on the throttle: his hands take a moment to get back to the bars
    tipped = 0.0, flying = 0.0, -- how long it has been up on one wheel, and in the air
    SHORT = 0.35, GAP = 1.0, -- a tap is shorter than this, and the next begins within this of it
    STAND = 3, -- this many taps to stand up. One sits him down again
    EXTRA = 0.5, -- one tap too many as he gets up doesn't sit him down again: for this long
    CHAIR = 1.2, -- after the high chair he takes this long to get back down: no taps count until then
    SETTLE = 3.0, -- not in the first seconds on a bike: bike_rider has to see him sit on it first
    calm = 0.0, CALM = 0.5, CALM_TIP = math.rad(6), -- not this soon after being up on one wheel this far
    LEVEL = math.rad(10), TIPPED = math.rad(14), BACK = 1.0,
    near = 0.0, weight = 0.0, -- how much longer the high chair can start, and 0 to 1 as it comes up on one wheel
    FRONT = 12, -- the front has to be up this much for a trick to start, degrees, but for the high chair. SIT.FRONT in rider.lua
    turn = 0.0, turning = false, log_at = 0.0, -- the steering he gives it, left is positive, and whether that is the mod's now
    TURN = 0.22, TURN_FAST = 0.14, -- how much of the steering is left, up to 8 m/s and from 25 m/s on. 1 = all of it
    TURN_IN = 0.5, -- how quickly that builds up and goes, a second: weight moves slower than a pair of bars
}

local function upright_over(why: string)
    if upright.on then
        upright.on = false
        vise.log("BikeLifeTricks: no longer standing: " .. why)
    end
    upright.taps = 0
end

local function stand_or_sit(style: Style, ped: any, tip: number, in_air: boolean, all_wheels: boolean, dt: number)
    local b = stand_button()
    local hit = b and not upright.was
    upright.was = b
    upright.flying = if in_air then upright.flying + dt else 0.0
    upright.tipped = if not in_air and not all_wheels and math.abs(tip) > upright.TIPPED then upright.tipped + dt else 0.0
    upright.riding += dt
    upright.calm = if not all_wheels and not in_air and math.abs(tip) > upright.CALM_TIP then 0.0 else upright.calm + dt
    if upright.on or upright.taps > 0 then
        if upright.on and upright.tipped > 0.2 then
            upright_over("up on one wheel")
        elseif upright.on and upright.flying > 0.5 then
            upright_over("in the air")
        else
            local ok_r, falling = call("PED::IS_PED_RAGDOLL", "h->b", ped)
            local ok_d, dead = call("ENTITY::IS_ENTITY_DEAD", "h->b", ped)
            if (ok_r and falling == true) or (ok_d and dead == true) then
                upright_over("he's falling")
                upright.calm, upright.was = 0.0, true
                hit = false
            end
        end
    end

    upright.rest = math.max(0, upright.rest - dt)
    if not upright.on and upright.taps > 0 then
        upright.since += dt
        if b and not hit then
            upright.held += dt
        end
        if upright.held >= upright.SHORT or upright.since > upright.GAP then
            upright.taps = 0 -- held, or too long ago
        end
    end
    if trick == "chair" then -- that click ends the high chair
        upright.taps, upright.rest = 0, upright.CHAIR
    end
    if upright.on then
        if hit then
            upright.click, upright.held = upright.rest <= 0, 0.0
        elseif b then
            upright.held += dt
        elseif upright.click then
            upright.click = false
            if upright.held < upright.SHORT then -- held, it looks behind
                upright.on, upright.taps, upright.rest = false, 0, upright.GAP
                popup("Sitting down", 1.5)
                vise.log("BikeLifeTricks: sitting down while riding")
            end
        end
    elseif upright.calm < upright.CALM then
        upright.taps = 0
    elseif hit and not style.pedals and not style.basic and not style.no_stand and upright.riding > upright.SETTLE and upright.rest <= 0 then
        upright.taps, upright.since, upright.held = upright.taps + 1, 0.0, 0.0
        if upright.taps < upright.STAND then
            -- more to come
        elseif not (math.abs(tip) < upright.LEVEL and all_wheels and not in_air) then
            upright.taps = upright.STAND - 1 -- over a bump: the next one will do
        else
            upright.on, upright.taps, upright.click = true, 0, false
            upright.rest = upright.EXTRA
            popup("Standing", 1.5)
            vise.log("BikeLifeTricks: standing up while riding")
        end
    end
    upright.no_gas = if upright.on then upright.BACK else math.max(0, upright.no_gas - dt)
    stand_free = upright.no_gas <= 0
end

-- No hands on the bars: he can only lean it round, so just a little of the steering is left until they are back.
-- The game's own is off meanwhile, and what is left goes in as the push on the bars that also holds them in a hand drag.
local function lean_round(veh: any, speed: number, rate: number, dt: number)
    if upright.no_gas <= 0 then
        if upright.turning then
            upright.turning, upright.turn = false, 0.0
            call("VEHICLE::SET_VEHICLE_STEER_BIAS", "h,f32->", veh, 0.0)
        end
        return
    end
    upright.turning = true
    local stick = vise.input.pad_axis("LX")
    local left = upright.TURN + (upright.TURN_FAST - upright.TURN) * math.clamp((speed - 8) / 17, 0, 1)
    local step = upright.TURN_IN * dt
    upright.turn += math.clamp(-stick * left - upright.turn, -step, step)
    if not call("VEHICLE::SET_VEHICLE_STEER_BIAS", "h,f32->", veh, upright.turn) then
        return -- better the game's steering than none
    end
    switch_off({ 0xF1E2852C, 0x9DF54706, 0x97A8FD98 }) -- INPUT_VEH_MOVE_LR, _LEFT_ONLY, _RIGHT_ONLY
    upright.log_at -= dt
    if upright.log_at <= 0 and math.abs(stick) > 0.5 then
        upright.log_at = 2.0
        vise.log(string.format("BikeLifeTricks: standing, stick %.2f, steering %.2f, turns %.0f degrees a second at %.0f m/s", stick, upright.turn, math.deg(rate), speed))
    end
end

local function trick_controls(dt: number)
    if entry ~= nil and entry.style.basic then
        trick, b_was, up_wait = nil, false, nil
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
    -- How long it has been up on one wheel, and how long ago that was, as rider.lua counts it: weight and drag.near there.
    local tilt = math.abs(math.deg(pitch_now))
    local lifted = (wheelie or mode == "stoppie") and tilt > (if upright.weight > 0 then 6 else 10)
    upright.weight = clamp(upright.weight + (if lifted or trick == "chair" then 3 else -4) * dt, 0, 1)
    upright.near = if lifted then HOP_AFTER else math.max(0, upright.near - dt)
    -- Where a trick can start. The high chair can in a stoppie too, and for a moment after either one.
    local tank = entry ~= nil and entry.style.tank == true
    local starts = wheelie or (tank and trick ~= "chair" and mode ~= "loop" and upright.near > 0 and upright.no_gas <= 0)
    if starts or b_was then
        switch_off(GAME_USE) -- also until it is let go, so the game doesn't get it as the wheelie ends
    end
    if not wheelie then
        if trick ~= "chair" or mode == "loop" or entry == nil then
            trick = nil -- only the high chair goes on
        end
        drag_down, drag_low, standing = false, 0.0, false
        if trick == nil and not starts then
            up_wait, stand_held = nil, 0.0
            b_was = b and b_was
            return
        end
    end
    local up = math.deg(pitch_now)
    follow_stand(up, upright.weight, dt)
    if not wheelie and trick ~= nil then
        local ok_r, falling = call("PED::IS_PED_RAGDOLL", "h->b", ViseHelpers.player_ped())
        if ok_r and falling == true then
            trick = nil
        end
        up_wait = nil
        b_was = b and b_was
        return
    end
    if trick == "chair" then
        drag_down, drag_low = true, 0.0 -- that one doesn't mind the front coming down
    elseif trick ~= nil then
        drag_down = drag_down or up > (if trick == "back" then DRAG_FROM else FREE_FROM)
        drag_low = if drag_down and up < (if trick == "back" then DRAG_TO else FREE_TO) then drag_low + dt else 0.0
        if drag_low > 0.3 then
            trick = nil
        end
    else
        drag_down, drag_low = false, 0.0
    end
    local seated = entry ~= nil and not entry.style.pedals and not entry.style.no_stand -- the ones where he leaves his seat: not on every bike
    local high = wheelie and up > upright.FRONT
    local function start(way: string)
        if trick == "back" and way == "back" and not both_hands then
            both_hands = true
            popup(trick_name(way) .. " on", 1.5)
        elseif trick == way or (not high and way ~= "chair") then
            -- already doing it, or it needs a wheelie
        elseif standing or upright.on then
            popup(if way == "back" then "Sit down to drag a hand" elseif way == "forward" then "Sit down for a no-hander" else "Sit down for that trick", 1.5)
        elseif way ~= "back" and way ~= "forward" and not seated then
            popup(TRICKS[way] .. ": not on this bike", 1.5)
        else
            trick, both_hands = way, false
            drag_down, drag_low = false, 0.0 -- from one straight into the other: it starts over
            popup(TRICKS[way] .. " on", 1.5)
        end
        vise.log("BikeLifeTricks: stick " .. way .. ", trick now " .. tostring(trick) .. (if trick ~= nil and both_hands then ", both hands" else ""))
    end
    if up_wait ~= nil then
        up_wait += dt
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
        if far > 0.65 and stick_ready and upright.no_gas <= 0 and (high or (tank and trick ~= "chair" and upright.near > 0)) then -- not while he is still getting back down
            stick_ready = false -- one push, one trick
            local way = if math.abs(y) >= math.abs(x) then (if y < 0 then "back" else "forward") else (if x < 0 then "left" else "right")
            if way == "forward" and trick == "back" and both_hands then
                up_wait, both_hands = nil, false -- the other hand goes back to the bars, and with it the throttle
                popup(trick_name("back") .. " on", 1.5)
                vise.log("BikeLifeTricks: stick forward, back to one hand")
            elseif way == "forward" and tank and not standing then
                if up_wait ~= nil then
                    up_wait = nil
                    start("chair")
                else
                    up_wait = 0.0 -- which of the two it is shows in a moment
                end
            else
                up_wait = nil
                start(way)
            end
        end
    elseif b_was then
        vise.log(string.format("BikeLifeTricks: button let go, stick went %.2f, the game's camera saw %.2f, trick %s", seen_stick, seen_game, tostring(trick)))
    end
    if up_wait ~= nil and up_wait >= TWICE then
        up_wait = nil
        start("forward")
    end
    b_was = b
end

-- B hops in a wheelie or stoppie and just after one. The rest of the time it is the game's: headlights and ducking.
local HOP_USE = { 0xF1301666, 0x5B3690F2, 0x514CDF47 } -- the last is on B when riding, the game has no name for it

-- Switching B off for the game isn't always enough: the headlights could still change. So they are put back as they were
-- before a press that was the mod's, until a moment after B is let go.
local function keep_lights(b: boolean, dt: number)
    if hop_ours then
        lights.left = 0.5
    elseif b or (lights.left <= 0 and hop_left_for <= 0) then
        lights.state, lights.left = nil, 0.0 -- this press is the game's, or B can't hop
        return
    else
        lights.left = math.max(0, lights.left - dt)
    end
    local ok, state = call("VEHICLE::_GET_HEADLIGHT_STATE", "h->i32", bike)
    if not ok or type(state) ~= "number" then
        return
    end
    if lights.left <= 0 then
        lights.state = state
    elseif lights.state ~= nil and state ~= lights.state and lights.state >= 0 and lights.state <= 3 then
        call("VEHICLE::_SET_HEADLIGHT_STATE_OF_VEHICLE", "h,i32,i32,i32->", bike, lights.state, 0, 0)
        lights.told += 1
        if lights.told <= 20 then
            vise.log(string.format("BikeLifeTricks: B changed the headlights from %d to %d, put back", lights.state, state))
        end
    end
end

-- No hops while he drags a hand or two or stands, nor for the moment he needs to get back on the bike after that.
-- B is still kept from the game in a wheelie then, so the headlights stay as they are.
local hop_rest = 0.0
local HOP_REST = 0.5
local function hop_pressed(style: Style, dt: number): boolean
    if trick ~= nil or standing or not stand_free or hands_off > 0 then
        hop_rest = HOP_REST
    else
        hop_rest = math.max(0, hop_rest - dt)
    end
    if ab.left > 0 then
        hop_was, hop_ours = ab.b, ab.b -- pressed in the menu: no hop, and no headlights either
        keep_lights(ab.b, dt)
        return false
    end
    if style.pedals or style.basic or style.no_hop then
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
    keep_lights(now, dt)
    return hit and hop_left_for > 0 and hop_rest <= 0
end

local function pull_clutch(gas: number, brake: number)
    local need = if clutch then 0.06 else 0.12
    local now = mode == "wheelie" and entry ~= nil and not entry.style.pedals and gas > need and brake > need
    if now and not clutch and clutch_logged < 10 then
        clutch_logged += 1
        vise.log("BikeLifeTricks: clutch in")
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

local function best_of(name: string): { time: number, dist: number, combo: number }
    local b = bests[name]
    if b == nil then
        local function saved(what: string): number
            local v = vise.storage.get(what .. "_" .. name)
            return if type(v) == "number" and v == v and v > 0 then v else 0
        end
        b = { time = saved("best_time"), dist = saved("best_dist"), combo = saved("best_combo") }
        bests[name] = b
    end
    return b
end

-- As the game shows distances: metric or not is one of its own settings.
local function far(m: number): string
    if screen.metric then
        return if m < 1000 then string.format("%.0f m", m) else string.format("%.2f km", m / 1000)
    end
    local miles = m / 1609.344
    return if miles < 0.1 then string.format("%.0f ft", m * 3.28084) else string.format("%.2f mi", miles)
end

local function dotted(n: number): string -- 12,345
    local text = string.format("%.0f", math.floor(n))
    while true do
        local more, found = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
        if found == 0 then
            return text
        end
        text = more
    end
end

-- The best on any bike. Says if it is a new one.
local function keep_ever(what: string, v: number): boolean
    if v <= (ever :: any)[what] then
        return false
    end
    (ever :: any)[what] = v
    vise.storage.set("ever_" .. what, v)
    if what == "dist" or what == "stoppie" then
        keep_ever("total", v)
    end
    return true
end

-- A wheelie is over: what it was stays on the screen for a moment, and the bike's best is kept.
local function keep_best()
    if entry == nil then
        return
    end
    local b = best_of(entry.name)
    local longer, further = trick_time > b.time, trick_dist > b.dist
    if longer then
        b.time = trick_time
        vise.storage.set("best_time_" .. entry.name, b.time)
    end
    if further then
        b.dist = trick_dist
        vise.storage.set("best_dist_" .. entry.name, b.dist)
    end
    keep_ever("time", trick_time)
    keep_ever("dist", trick_dist)
    screen.title = string.format("Wheelie   %.1fs   %s", trick_time, far(trick_dist))
    screen.best = if longer and further then "New best on this bike" elseif longer then "New best time on this bike" elseif further then "New best distance on this bike"
        else string.format("Best on this bike  %.1fs   %s", b.time, far(b.dist))
    screen.left = 3
end

local function keep_stoppie()
    if stop.time >= 1 then
        local new = keep_ever("stoppie", stop.dist)
        screen.title = string.format("Stoppie   %.1fs   %s", stop.time, far(stop.dist))
        screen.best = if new then "New best stoppie" else "Best stoppie  " .. far(ever.stoppie)
        screen.left = 3
        vise.log(string.format("BikeLifeTricks: stoppie over, %.1f s, %.0f m (best %.0f m)", stop.time, stop.dist, ever.stoppie))
    end
    stop.time, stop.dist = 0.0, 0.0
end

local function clear_combo()
    combo.points, combo.mult, combo.quiet, combo.plain, combo.total, combo.top = 0.0, 0, 0.0, 0.0, 0.0, 0.0
    table.clear(combo.time)
end

local function lose_combo()
    if combo.mult > 1 or combo.top > 0 then
        screen.score = string.format("Lost  %s", dotted(math.max(combo.top, combo.points * combo.mult)))
        screen.left = 3
        vise.log(string.format("BikeLifeTricks: combo lost, %.0f x %d", combo.points, combo.mult))
    else
        screen.score = ""
    end
    clear_combo()
end

local function finish()
    light_wheel(false)
    prespin.at_tail, prespin.grip, prespin.launch, prespin.along = false, 0.0, 0.0, nil
    pull_now = 0.0
    loose = 0.0
    if mode ~= "none" then
        if mode == "stoppie" then
            vise.log(string.format("BikeLifeTricks: stoppie got to %.0f degrees, extra push %.0f", math.deg(stoppie_top), math.deg(prop)))
        end
        if mode ~= "loop" and trick_time >= 1 then
            keep_best()
        end
        keep_stoppie()
        if mode ~= "stoppie" then
            vise.log(string.format("BikeLifeTricks: %s over, %.1f s, %.0f m (best on this bike %.1f s)", mode, trick_time, trick_dist, if entry then best_of(entry.name).time else 0))
        end
        if mode ~= "stoppie" and lift_told < 30 and top_pitch > math.rad(70) then
            lift_told += 1
            vise.log(string.format("BikeLifeTricks: went back to %.0f degrees, back wheel came up %.0f cm at most, extra pull %.0f", math.deg(top_pitch), most_lift * 100, math.deg(pull)))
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
    local down = touching and (math.abs(side) > math.rad(if four.on then 80 else 68) or math.abs(tip) > math.rad(125))
    over_time = if down then over_time + dt else 0.0
    if over_time > 0.25 then
        return string.format("went down, up %.0f over %.0f", math.deg(tip), math.deg(side))
    end
    return nil
end

-- Tapping or holding A pedals, and so does the right trigger. It fades between taps.
local function pedalling(gas: number, dt: number): number
    local ok, down = pcall(vise.input.pad_is_down, "A")
    local push = math.max(gas, if ok and down and ab.left <= 0 then 1 else 0)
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
            vise.log("BikeLifeTricks: 5 s at full throttle, not measuring because of: " .. (if #list > 0 then table.concat(list, ", ") else "nothing"))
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
            vise.log(string.format("BikeLifeTricks: %s pulls %.1f m/s each second at %d to %d m/s", name, cells[i], (i - 1) * engine.step, i * engine.step))
        end
    end
end

local function forget_bike()
    guard = 0.0
    finish()
    keep_ever("total", combo.total)
    wheel_bone, wheel_sat, wheel_up, ease_off = nil, nil, nil, 0.0
    wheel.y, wheel.z = -0.66, -0.22
    four.on, four.y, four.z, four.sat, four.up, four.bones, four.side = false, 0.75, -0.22, nil, nil, nil, 0.0
    four.asked, four.thrown, four.seen = 0.0, 0.0, 0.0
    slope, road_was = 0.0, nil
    clutch = false
    legs = 0.0
    undo_back, brake_wait, roll_back = 0.0, false, nil
    prespin.spin = 0.0
    protect(nil)
    hop_left_for = 0.0
    lights.state, lights.left = nil, 0.0
    upright_over("off the bike")
    upright.was, upright.no_gas, upright.riding, upright.rest = true, 0.0, 0.0, 0.0
    upright.turn, upright.turning = 0.0, false
    upright.near, upright.weight = 0.0, 0.0
    stand_free = true
    clear_combo()
    trick = nil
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
                vise.log(string.format("BikeLifeTricks: OFF THE BIKE in a %s, front at %.0f, leaning %.0f: %s", mode, math.deg(if prev then prev.p else 0), math.deg(if prev then prev.r else 0), table.concat(trace, " | ")))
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
            vise.log("BikeLifeTricks: vehicle model " .. tostring(model) .. (if entry then " = " .. entry.name else " (no tricks)"))
        end
        if entry ~= nil then
            local ok_m, top = call("VEHICLE::GET_VEHICLE_ESTIMATED_MAX_SPEED", "h->f32", veh)
            if ok_m and type(top) == "number" and top > (if entry.style.basic then 2 else 8) and top < 150 then
                engine.top[entry.name] = top
            end
            engine.t = 0.0
            four.on = entry.style.quad == true
            menu_hint = HINT_TIME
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
        if four.on then
            local calm = mode == "none" and all_wheels and not in_air
            four.up = nil
            if four.high ~= nil and calm then
                four.sat = if four.sat ~= nil then four.sat + (four.high - four.sat) * math.min(1, dt * 3) else four.high
            end
            if four.high ~= nil and four.sat ~= nil then
                four.up = four.high - four.sat
            end
            four.side += (roll - four.side) * math.min(1, dt * (if calm then 8 elseif mode == "stoppie" and math.abs(vise.input.pad_axis("LX")) > 0.2 then 0.4 elseif mode == "wheelie" or mode == "stoppie" then 2 else 0))
            -- The game may look for the road straight under the frame, and call it flying with two wheels on it. Where the axle is counts.
            if in_air and mode == "wheelie" and pitch > math.rad(12) and wheel_up ~= nil and wheel_up < 0.12 then
                in_air = false
            elseif in_air and mode == "stoppie" and pitch < -math.rad(8) and four.up ~= nil and four.up < 0.12 then
                in_air = false
            elseif in_air and mode == "hop" and hop_left and hop_time > 0.25 and ((pitch > math.rad(20) and wheel_up ~= nil and wheel_up < 0.03) or (pitch < -math.rad(20) and four.up ~= nil and four.up < 0.03)) then
                in_air = false
            end
            if mode ~= "none" and wheel_up ~= nil and four.up ~= nil and wheel_up < 0.04 and four.up < 0.04 then
                all_wheels = true -- one of four in a dip is no trick going on
            end
            if not four.told and calm then
                four.seen += dt
                if four.seen > 2 then
                    four.told = true
                    vise.log(string.format("BikeLifeTricks: quad measured: back axle %.2f, front axle %.2f from its middle, %.2f high, wheels %.2f apart", wheel.y, four.y, wheel_sat or 0, four.half * 2))
                end
            end
            if four.thrown > 0 then
                four.thrown -= dt
                if four.thrown <= 0 and not four.stuck then
                    four.stuck = true
                    vise.log("BikeLifeTricks: the game did not take the rider off the quad (KNOCK_PED_OFF_VEHICLE)")
                end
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
    hands_off = if mode ~= "wheelie" then 0.0 elseif no_hands() then 0.6 else math.max(0, hands_off - dt)
    stand_or_sit(style, ped, pitch, in_air, all_wheels, dt)
    lean_round(veh, speed, rate_y, dt)
    if (hands_off > 0 or upright.no_gas > 0) and not style.pedals then
        gas = 0.0
        switch_off({ TRIGGERS[1] })
    end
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
                vise.log("BikeLifeTricks: THROWN UP: " .. table.concat(trace, " | "))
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
            vise.log("BikeLifeTricks: CRASHED, " .. why)
            keep_ever("total", combo.total) -- as the wheelie it ends still counts too
            lose_combo()
            finish()
            upright_over("a crash")
            protect(nil)
            throw_off(ped)
            popup(text, 3)
            rest_time = 2.0
            table.clear(lately)
            over_time = 0.0
            return
        end
    elseif upright.on then -- just riding a crash is the game's, but he doesn't stay standing through one
        local ok_c, cx, cy = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
        local why = if ok_c then crashed(math.sqrt(cx * cx + cy * cy), raw_dt, pitch, roll, not in_air) else nil
        if why ~= nil then
            upright_over(why)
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
            vise.log(string.format("BikeLifeTricks: rolled backwards for %.1f s, from %.1f m/s, throttle up to %.1f", roll_time, roll_from, roll_gas))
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
    if hop_pressed(style, dt) and hop_wait <= 0 and mode ~= "hop" and mode ~= "loop" and not in_air and math.abs(roll) < math.rad(45) then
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
        keep_stoppie()
        local hill = math.atan(clamp(slope, -0.3, 0.3))
        local more = reach(hop_goal - hill) - reach(pitch - hill)
        local h = (hops[entry.name] or style.hop or HOP_USUAL) / 100
        if pitch * hop_goal < -0.05 then
            h *= 0.7 -- swapping wheels, both clear the ground by the turn alone
        end
        hop_most = h + math.max(0, more)
        glide.on = false
        if style.quad then -- heavy and wide: it goes over onto its other wheels low above the road, it doesn't jump there
            hop_most = h + math.max(0, more * 0.5)
            glide.on, glide.off, glide.sag, glide.climb = pitch * hop_goal < -0.05, false, 0.0, 0.0
            glide.from, glide.clear = pitch, h
            glide.time = clamp(math.abs(hop_goal - pitch) / math.rad(230), 0.26, 0.42)
        end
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
            vise.log(string.format("BikeLifeTricks: hop from %s to %s, front at %.0f, speed %.1f", was, hop_to, math.deg(pitch), speed))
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
        if ok_h and not hop_left and hop_time < (if glide.on then 0.12 else 0.25) then
            local ok_o, _, _, oz = call(AT, "h,v3->v3", veh, 0.0, 0.0, 0.0)
            local climb = clamp(slope, -0.3, 0.3) * speed
            local risen = if ok_o then oz - hop_from - climb * hop_time else 0
            local up = math.sqrt(2 * 9.8 * clamp(hop_most - risen * 0.6, 0.05, hop_most)) + climb
            if hz < up then
                call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, hx, hy, up)
            end
        end
        if ok_h and glide.on and (hop_left or hop_time > 0.12) and hop_time < glide.time + 0.3 then
            local ok_o, _, _, oz = call(AT, "h,v3->v3", veh, 0.0, 0.0, 0.0)
            local tilt = clamp(slope, -0.3, 0.3)
            if ok_o then
                if not glide.off then
                    glide.off, glide.climb = true, hz
                    glide.sag = clamp(oz - hop_from - tilt * speed * hop_time - reach(pitch - math.atan(tilt)) + reach(glide.from - math.atan(tilt)), 0, 0.2)
                elseif not in_air and hop_time < glide.time * 0.7 then
                    glide.sag = math.min(0.3, glide.sag + 0.5 * dt) -- a wheel is on the road: a little higher
                end
                local want = hop_from + glide.sag + glide_height(hop_time, tilt, speed) - oz
                local go = (glide_height(hop_time + dt, tilt, speed) - glide_height(hop_time, tilt, speed)) / dt + want * 8
                glide.climb = clamp(go, glide.climb - 25 * dt, glide.climb + 25 * dt)
                call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, hx, hy, glide.climb)
            end
        end
        local over = not glide.on or hop_time > glide.time * 0.85
        if (hop_left and over and hop_time > 0.18 and not in_air) or (not hop_left and hop_time > 0.4) or hop_time > 1.5 then
            hop_wait = 0.25
            if hop_count <= 60 then
                vise.log(string.format("BikeLifeTricks: landed on the %s after %.2f s%s, front at %.0f, speed %.1f", hop_to, hop_time, if hop_left then "" else " (never left the ground)", math.deg(pitch), speed))
            end
            target, target_rate = pitch, 0.0
            stuck_time, release_time, down_time, air_time, turn_in, game_steer = 0.0, 0.0, 0.0, 0.0, 0.0, 0.0
            if hop_to == "back" and pitch > math.rad(12) then
                local _, bx, by = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
                mode, hold_speed = "wheelie", math.max((bx or 0) * -math.sin(yaw) + (by or 0) * math.cos(yaw), CRAWL + SPIN_PUSH * prespin.spin)
                if prespin.spin > 0.1 then
                    prespin.grip = 0.4
                    vise.log(string.format("BikeLifeTricks: wheel prespun to %.0f%% for the wheelie", prespin.spin * 100))
                end
            elseif hop_to == "front" and pitch < -math.rad(5) then
                if trick_time >= 1 then
                    keep_best() -- the wheelie before it ends here
                end
                trick_time, trick_dist = 0.0, 0.0
                mode = "stoppie"
                stoppie_age, stoppie_top, prop = 1.0, 0.0, 0.0
            else
                finish()
                return
            end
        else
            -- slowly at first, so no wheel is pushed into the road, and there as it lands
            local top = math.rad(240)
            local rate = clamp((hop_goal - pitch) / math.max(0.07, hop_air * 0.85 - hop_time), -top, top) * math.min(1, 0.35 + hop_time * 6)
            if glide.on then
                local at = glide_angle(hop_time)
                rate = clamp((glide_angle(hop_time + dt) - at) / dt + (at - pitch) * 8, -math.rad(420), math.rad(420))
            end
            turn_bike(veh, roll, yaw, rate, clamp((if four.on then four.side - roll else -roll) * 6, -3, 3), -steer * math.rad(100) * (leans[entry.name] or LEAN_USUAL))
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
        local seated = not upright.on -- standing on the seat, the stick back over a bump only leans him
        if four.on then
            local ask = steady and all_wheels and roll_back == nil and lean > 0.8 and math.abs(steer) < 0.5 and gas > (if style.heavy then 0.85 else 0.5) and brake < 0.05 and speed >= START_SPEED and math.abs(from_road) < 8
            four.asked = if ask then four.asked + dt else 0.0
            lifts = four.asked > (if style.heavy then 0.45 else 0.15)
        end
        local front_off, back_off = not all_wheels, not all_wheels
        if four.on then -- one of four in a dip isn't an axle off the ground
            front_off, back_off = front_off and (four.up == nil or four.up > 0.12), back_off and (wheel_up == nil or wheel_up > 0.08)
        end
        local wheelie = seated and (launch or lifts or (steady and (roll_back == nil or roll_back < 1.5) and lean > STICK_START and speed >= START_SPEED and ((front_off and up > 5 and from_road > 5) or (up > 20 and from_road > 12))))
        local stoppie = steady and style.stoppie > 0 and lean < -STICK_START and speed >= (if style.pedals then 2 else 3)
            and ((back_off and up < -6 and from_road < -6) or (up < -20 and from_road < -12) or (lean < -0.55 and brake > BITE_FROM + 0.02 and gas < (if style.pedals then 0.8 else 0.1) and speed < 45 and roll_back == nil))
        sense_time = if wheelie or stoppie then sense_time + dt else 0.0
        if sense_time < 0.06 or rest_time > 0 then
            return
        end
        mode = if wheelie then "wheelie" else "stoppie"
        target = pitch
        four.weigh = 0
        target_rate = clamp(rate_p, -2, 2)
        stoppie_age, stoppie_top, prop = 0.0, 0.0, 0.0
        hold_speed = math.max(speed, CRAWL)
        if launch then
            hold_speed = CRAWL + SPIN_PUSH * prespin.spin
            target_rate = math.max(target_rate, math.rad(60 + 40 * prespin.spin))
            prespin.launch, prespin.grip = 0.6, 0.4
            vise.log(string.format("BikeLifeTricks: wheelie out of a backwards roll at %.1f m/s, wheel prespun to %.0f%%", roll_back or 0, prespin.spin * 100))
        end
        if lifts and not launch then
            target_rate = math.max(target_rate, math.rad(if style.heavy then 18 else 32))
            prespin.launch = if style.heavy then 1.2 else 0.6
        end
        protect(ped)
        vise.log(string.format("BikeLifeTricks: %s sensed, pitch %.0f speed %.1f", mode, up, speed))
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
            throw_off(ped)
            rest_time = 2.0
            finish()
        end
        return
    end

    -- Both wheels down again: hands off straight away.
    local landed = if mode == "wheelie" then pitch < math.rad(12) or pitch - hill_now < math.rad(6) else pitch > -math.rad(10) or pitch - hill_now > -math.rad(5)
    local flat = if mode == "wheelie" then pitch < math.rad(2) else pitch > -math.rad(2)
    if four.on and mode == "wheelie" then
        landed, flat = pitch - hill_now < math.rad(6), pitch - hill_now < math.rad(2)
    end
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
            if four.on then
                past = math.max(past, -math.rad(50)) -- nor is one that starts on a hill down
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
                local bite = clamp(((if ok_t and hands_off <= 0 and upright.no_gas <= 0 then rt else gas) - BITE_FROM) / (BITE_FULL - BITE_FROM), 0, 1)
                local near = clamp((pitch - balance * 0.68) / (balance * 0.17), 0, 1)
                if style.heavy then
                    bite = clamp((gas - 0.4) / 0.5, 0, 1) -- a touch of throttle isn't enough for this one
                end
                lift_by = 0.15 + 0.85 * math.max(bite, near)
            end
            local you = 0.6 * math.max(0, 1 - strength) * math.max(0, math.min(lean, brake)) + strength * (3.5 * lean * lift_by - 3 * down * down) - 22 * drop + 1.4 * gas * (1 - 0.85 * help) - 3.2 * strength * brake * (if clutch then 1 - 0.85 * help else 1)
            -- All that weight in front: it pulls the front down until close to the balance point, and from there it is like any other.
            if style.heavy then
                fall -= style.heavy * clamp((balance * 0.85 - pitch) / math.rad(20), 0, 1) * (1 - help)
            end
            -- Once it is up a heavy one is slow in everything: to tip either way, and to answer the gas and the brake. All of it is
            -- slowed alike, so the balance point stays where it is. Getting the front up is not: that is slow enough by itself.
            local react, slows = 1.0, 1.0
            if style.heavy then
                if pitch > balance * 0.85 then
                    four.weigh = math.min(1, four.weigh + 2.5 * dt)
                elseif lean > 0.3 and gas > 0.4 and pitch < balance * 0.7 then
                    four.weigh = math.max(0, four.weigh - 2.5 * dt) -- pulling it up again from low down
                end
                react = 1 - style.heavy_up * four.weigh * (1 - 0.4 * drop)
                slows = 1 - 0.4 * style.heavy_up * four.weigh
            end
            target_rate += ((fall + you) * react - (2 + 2.5 * HELP + 3 * help) * slows * target_rate) * dt
            if dragging and target_rate > 0 then
                target_rate *= 1 - (if style.scrape then 9 else 5) * dt -- the scraping tail slows the tip: your chance to save it
            end
            target_rate = clamp(target_rate, -math.rad(60 + 60 * down + 70 * drop), lift)
            target += target_rate * dt
            -- Never run far ahead of where the bike really is.
            target = clamp(target, pitch - math.rad(20 + 25 * drop), pitch + math.rad(if tail and pitch > math.rad(limit - 10) then 8 else 25))
            local low, high = (if four.on then math.min(0, hill_now) else 0) - math.rad(5), math.rad(most_back)
            dragging = target > high
            -- The wheel stays down: no further back than where the tail touches the road as well.
            local up = wheel_up or (if in_air and air_time > 0.1 then 0.06 else 0)
            local hangs = pitch > math.rad(if four.on then limit - 10 else 72) and up > (if tail and pitch > math.rad(limit - 6) then 0.03 else 0.05)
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
                vise.log(string.format("BikeLifeTricks: %s at %.0f after %.1f s, speed %.1f", if pitch <= math.rad(over) then "LOOPED OUT over the tail" else "LOOPED OUT", math.deg(pitch), trick_time, speed))
                popup(string.format("Looped out  %.1fs", trick_time), 3)
                lose_combo()
                screen.left = math.min(screen.left, 3)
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
        local forward = if four.on then -0.1 else 0.3 -- from here on it isn't rolling backwards. A quad can stand still on its back wheels
        if ok_v and release_time == 0 and (pitch > math.rad(10) or prespin.launch > 0) then
            local along = vx * fx + vy * fy
            local side = vx * fy - vy * fx
            -- Legs run out of push as it gets faster. An engine pulls as hard as it does with both wheels down.
            local push = if style.pedals then 2.2 * math.max(0, 1 - hold_speed / 9) else engine_pull(entry, hold_speed)
            local idle = if style.pedals then 1 else 1 - gas -- coasting and scraping only slow it with the throttle off
            if along >= forward and prespin.along == nil then -- still coming out of a backwards roll it has its own pull, below
                hold_speed += gas * push * (if style.pedals then 1 else 1 + (if style.heavy then 0 else MORE_PULL) * gas) * dt
            end
            -- Off the gas the engine holds it back, more at speed. A bicycle has none and rolls on.
            local coast = if style.pedals then 0.4 else SLOW.COAST + SLOW.FAST * hold_speed
            hold_speed -= (brake * (if style.pedals then 4.5 else SLOW.BRAKE) + (coast + (if dragging then 3 else 0)) * idle) * dt
            if along > 0.3 and prespin.along == nil then
                hold_speed = math.min(hold_speed, along + 4) -- held back by grass or a wall, it doesn't save the speed up
            end
            hold_speed = clamp(hold_speed, if four.on then 0 else CRAWL, 60)
            if along < -0.3 then
                switch_off(TRIGGERS) -- rolling backwards the game's brake is reverse, and its throttle a brake
            elseif prespin.grip > 0 and along > 0.3 then
                prespin.grip = math.max(0, prespin.grip - dt)
            end
            local new_along = along + clamp(hold_speed - along, -20 * dt, (6 + push + 12 * brake) * dt)
            -- Out of a backwards roll it goes through standstill and up to speed in one even pull. That is counted from the speed it was
            -- given, not from what it does: around standstill the game holds the bike back, and it would stop there.
            if along < forward or prespin.along ~= nil then
                local from = prespin.along or along
                if prespin.along == nil then
                    prespin.pulling = 0.0
                elseif along < from - 2 then
                    from = along -- something is in the way
                end
                prespin.pulling += dt
                new_along = math.min(hold_speed, from + 16 * dt)
                if new_along > forward and new_along >= hold_speed - 0.1 then
                    prespin.along = nil
                    if prespin.pulling > 0.15 then
                        vise.log(string.format("BikeLifeTricks: from rolling backwards to %.1f m/s forwards in %.2f s", new_along, prespin.pulling))
                    end
                else
                    prespin.along = new_along
                end
            end
            local new_side = side * (1 - clamp(6 * dt, 0, 1)) -- rear tyre grip: go where the bike points
            call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh,
                fx * new_along + fy * new_side, fy * new_along - fx * new_side,
                if prespin.launch > 0 and not in_air and pitch < math.rad(20) then math.max(vz, clamp(target_rate * wheel_ahead, 0, 1.2) + (if four.on then clamp(slope, -0.5, 0.5) * along else 0)) else wheel_down(vz, dt, pitch, along)) -- the front comes up about the back wheel
            stuck_time = if along < -0.3 or four.on then 0.0 elseif along < 0.3 then stuck_time + dt else 0.0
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
        loose = approach(loose, if hands_off > 0 then 1 else 0, 2.5 * dt)
        local turn = -(0.65 * leaning + 0.35 * turn_in) * TURN * math.min(2.4, 14 / math.max(speed, 1)) * (1 - (1 - LOOSE_TURN) * loose)
        if four.on then
            -- Two wheels on the road hold it level with it. What the road does to it sideways is passed on, calmed a little.
            roll_rate = clamp(rate_r * 0.9, -2, 2) + clamp((four.side - roll) * 1.5, -0.4, 0.4)
            turn = -turn_in * TURN * math.min(1.6, four.turn * (if style.heavy then 0.7 else 1) / math.max(speed, 1)) * clamp(0.3 + speed / 3, 0.3, 1) * (1 - (1 - LOOSE_TURN) * loose)
        end
        -- The game steers too, hard at speed. Learn what it adds on top and take it back off.
        local off = turn - rate_y
        game_steer = clamp(game_steer + off * 5 * dt, -2.5, 2.5)
        local yaw_rate = turn + game_steer + clamp(off * 0.4, -1, 1)

        if pitch > math.rad(12) then
            trick_time += dt
            trick_dist += speed * dt
            combo.total += speed * dt
            stop.last = false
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
            if four.on and prespin.vx ~= nil and math.abs(steer) > 0.2 then -- both tyres would scrub it to a stop halfway round
                local lost = math.sqrt(prespin.vx * prespin.vx + prespin.vy * prespin.vy) - math.sqrt(vx * vx + vy * vy)
                if math.abs(lost) < 1 then
                    vx, vy = prespin.vx, prespin.vy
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
            local usual, most = STOPPIE_USUAL, STOPPIE_MOST
            if four.on then
                usual, most = four.usual, four.most
            end
            local wanted = 12 + (usual - 12) * math.min(1.1, push * strength / LEAN_USUAL) + 18 * brake * brake
            wanted = math.rad(math.min(most, wanted)) * hold
            local steep = -target
            if wanted > steep then
                steep = approach(steep, wanted, math.rad(30 + 35 * push + 30 * brake) * hold * (if style.heavy then 0.6 else 1) * dt)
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
        if pitch < -math.rad(5) then
            stop.time += dt
            stop.dist += speed * dt
            combo.total += speed * dt
            stop.last = true
        end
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
            local ahead = if four.on then four.y * math.cos(pitch) - four.z * math.sin(pitch) else 0.75 * math.cos(pitch) + 0.22 * math.sin(pitch)
            local rise_by = math.min(1.3, math.min(short * 5, math.rad(80)) * ahead) + clamp(slope, -0.3, 0.3) * speed
            if ok_u and uz < rise_by then
                call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", veh, ux, uy, rise_by)
            end
        end
        local swing = if four.on then math.min(math.rad(95), 2 * four.turn * (if style.heavy then 0.7 else 1) / math.max(speed, 1)) else math.rad(95) -- two tyres don't pivot as easily at speed
        -- Swinging round slides both front tyres, and that would tip it over sideways: it is held level then.
        local sliding = false
        if four.on then
            local ok_u, ux, uy = call("ENTITY::GET_ENTITY_SPEED_VECTOR", "h,b->v3", veh, false)
            sliding = math.abs(steer) > 0.2 or (ok_u and math.abs(ux * math.cos(yaw) + uy * math.sin(yaw)) > 0.7)
        end
        local sway = if sliding then clamp((four.side - roll) * 10, -5, 5) else clamp(rate_r, -4, 4) * 0.85
        turn_bike(veh, roll, yaw, rate, sway, if math.abs(steer) > 0.2 then approach(clamp(rate_y, -3, 3), -steer * swing * (leans[entry.name] or LEAN_USUAL), 6 * dt) else clamp(rate_y, -3, 3))
    end

    if DEBUG_LOG and log_wait <= 0 then
        log_wait = 0.25
        vise.log(string.format(
            "BikeLifeTricks: %s pitch %.0f target %.0f roll %.0f speed %.1f hold %.1f%s gas %.1f brake %.1f lean %.1f steer %.1f turning %.0f fix %.0f wheels %s",
            mode, math.deg(pitch), math.deg(target), math.deg(roll), speed, hold_speed, if dragging then " DRAG" else "", gas, brake, lean, steer, math.deg(rate_y), math.deg(game_steer), tostring(all_wheels)
        ))
    end
end

------------------------------------------------------------------------------
-- MENU
-- MENU_KEY opens and closes it. Up and down pick a line, left and right change it or go in and out of a page: arrow keys
-- or D-pad. Enter or A and Backspace or B do that too. You keep riding meanwhile, and what you change works at once. The
-- D-pad, A and B do nothing else while it is open. How it looks is in lib/bikelifevice_menu.luau, and what A and B do in the
-- game is in lib/bikelifevice_buttons.luau.
------------------------------------------------------------------------------
local DPAD = { 0x4CF871D0, 0x0F39B3D4, 0x972F8D1E, 0xE8342FF2, 0x580C4473, 0xF1301666, 0xAC4BD4F1, 0x22E0F7E7, 0x9785CE13, 0x4915AC0A, 0xF72F6DE8 } -- phone, map, characters, HUD, lights, wheels, radio
type Row = { label: string, value: () -> (number?, string), low: () -> number, high: () -> number, step: number, set: (number) -> (), help: string }
local save_wait: number? = nil
local menu: any = nil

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
    vise.storage.set("on_screen", if screen.on then 1 else 0)
    if menu ~= nil then
        menu.save()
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

for what in ever do
    (ever :: any)[what] = saved_number("ever_" .. what, 0, 1e12) or 0
end
for name in BIKES do -- what was ridden before there were bests for all bikes
    ever.dist = math.max(ever.dist, saved_number("best_dist_" .. name, 0, 1e12) or 0)
    ever.time = math.max(ever.time, saved_number("best_time_" .. name, 0, 1e12) or 0)
    ever.combo = math.max(ever.combo, saved_number("best_combo_" .. name, 0, 1e12) or 0)
end
ever.total = math.max(ever.total, ever.dist, ever.stoppie)

local assist_before = saved_number("assist", 0, 1) -- test 12 and 13 had one for all bikes
for name, style in BIKES do
    assists[name] = (saved_number("assist_" .. name, 0, 1) or assist_before) :: any
    leans[name] = saved_number("lean_" .. name, 0.75, 1.3) :: any
    hops[name] = saved_number("hop_" .. name, 5, 60) :: any
    scrapes[name] = saved_number("scrape_" .. name, scrape_range(STYLES[style])) :: any
    locks[name] = saved_number("lock_" .. name, 20, lock_top(STYLES[style])) :: any
end

-- The trick list in the menu. A new trick gets a line here: its name, its buttons, and how it works.
local TRICK_LIST = {
    { "Wheelie", "Stick back + RT", "Left stick back and gas. Balance it with the left stick, the gas and the rear brake (LT)." },
    { "Stoppie", "Stick forward + LT", "Left stick forward and a light brake while rolling. Not on the Boomazoom." },
    { "Bunny hop", HOP_BUTTON, "In a wheelie or stoppie, or just after one. Lean to pick the wheel it lands on. Not on bicycles, the Boomazoom or the Verus." },
    { "Hand drag", TRICK_BUTTON .. " + right stick down", "In a wheelie: one hand down to the road. The same again puts the other one down too. Click the right stick to end it." },
    { "Two hand drag", "Hand drag, then again", TRICK_BUTTON .. " + right stick down a second time. No gas with no hands on the bars. Right stick up: back to one hand. Click it to end it." },
    { "No-hander", TRICK_BUTTON .. " + right stick up", "In a sitting wheelie: both hands off the bars. No gas meanwhile. Click the right stick to end it." },
    { "High chair", TRICK_BUTTON .. " + right stick up x2", "Sport bikes only. Two quick pushes in a wheelie or stoppie, or just after one: up on the tank. Stays on when you come down. Click the right stick to end it." },
    { "Side saddle", TRICK_BUTTON .. " + right stick left", "In a sitting wheelie: both legs over to the left side. Not on bicycles or the Aphid." },
    { "Knee knocker", TRICK_BUTTON .. " + right stick right", "In a sitting wheelie: up on one knee on the seat, the other foot on its peg. Not on bicycles or the Aphid." },
    { "End a trick", "Click right stick", "In any of the tricks with " .. TRICK_BUTTON .. ": he sits back down normally." },
    { "Seat stand", "Click right stick", "One click in a plain wheelie to stand on the seat, one more to sit down. Not on bicycles or the Aphid." },
    { "Stand while riding", "Click right stick x3", "Three quick clicks with both wheels down, one to sit down. No gas meanwhile. Not on bicycles or the Aphid." },
}

-- One line of the menu for a setting each bike has its own of.
local function bike_row(label: string, help: string, unit: string, step: number, kept: { [string]: number }, scale: number, usual: (Style) -> number, range: (Style) -> (number, number)): Row
    return {
        label = label, step = step, help = help,
        value = function()
            if entry == nil then
                return nil, "get on a bike"
            end
            if kept == hops and entry.style.no_hop then
                return nil, "too heavy to hop"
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
        function(s) return s.hop or HOP_USUAL end, function() return 5, 60 end),
}
-- All of the lines above back to how this bike comes. Its bests stay.
local function reset_bike()
    if entry == nil then
        return
    end
    local name = entry.name
    assists[name] = 0 -- kept as a 0: with nothing saved, the one number from the first tests would come back
    for what, kept in { lean = leans, hop = hops, scrape = scrapes, lock = locks } :: { [string]: any } do
        kept[name] = nil
        pcall(vise.storage.remove, what .. "_" .. name)
    end
    vise.log("BikeLifeTricks: settings of " .. name .. " back to default")
end
local function best_row(label: string, help: string, value: () -> string): any
    return { label = label, help = help, value = value }
end
if ui ~= nil then
    local ok, m = pcall(require, "bikelifevice_menu")
    if ok then
        menu = m
        local bike_rows = {}
        for i, r in ROWS do
            bike_rows[i] = {
                label = r.label, help = r.help,
                value = function()
                    return (select(2, r.value()))
                end,
                turn = function(way: number)
                    local v = r.value()
                    if v ~= nil then
                        r.set(clamp(math.round(v / r.step + way) * r.step, r.low(), r.high()))
                    end
                end,
                bar = function()
                    local v = r.value()
                    return if v ~= nil then clamp((v - r.low()) / (r.high() - r.low()), 0, 1) else nil
                end,
            }
        end
        table.insert(bike_rows, {
            label = "Reset to default", help = "Puts all settings of this bike back to default. Other bikes and your bests stay.",
            value = function() return if entry == nil then "get on a bike" else "" end,
            about = function() return if entry ~= nil then entry.name else nil end,
            press = reset_bike,
        } :: any)
        menu.setup(ui, {
            best_row("Wheelie distance", "The longest single wheelie.", function() return far(ever.dist) end),
            best_row("Stoppie distance", "The longest single stoppie.", function() return far(ever.stoppie) end),
            best_row("Total distance", "The longest combo, its wheelies and stoppies added up.", function() return far(ever.total) end),
            best_row("Wheelie time", "The longest time on one wheel.", function() return string.format("%.1fs", ever.time) end),
            best_row("Combo", "The best score.", function() return dotted(ever.combo) end),
        }, bike_rows, { {
            label = "Show Distance/Score Counter", help = "Counter, combo and all messages. Same for all bikes.",
            value = function() return if screen.on then "On" else "Off" end,
            turn = function() screen.on = not screen.on end,
        } }, TRICK_LIST)
    else
        vise.log("BikeLifeTricks: no menu, lib/bikelifevice_menu.luau did not load: " .. tostring(m))
    end
end
local keys: { [string]: number } = {} -- how long each is held

local function key(name: string, dt: number, repeats: boolean, pad: string?): boolean
    local ok_k, k = pcall(vise.input.is_down, name)
    local ok_p, p = pcall(vise.input.pad_is_down, pad or "DPAD_" .. name)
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

do
    local ok, b = pcall(require, "bikelifevice_buttons")
    if ok and type(b) == "table" then
        ab.always, ab.more = b.always, b.held
        for _, c in b.hop or {} do
            table.insert(HOP_USE, c)
        end
    else
        vise.log("BikeLifeTricks: lib/bikelifevice_buttons.luau did not load, A and B still work in the game while the menu is open: " .. tostring(b))
    end
end

-- Keeps A and B from the game, on foot too. The sticks and triggers stay the game's.
local function menu_buttons(dt: number)
    if menu_open then
        ab.left, ab.free = 0.15, false
    elseif ab.left <= 0 then
        return
    end
    local ok_a, a = pcall(vise.input.pad_is_down, "A")
    local ok_b, b = pcall(vise.input.pad_is_down, "B")
    ab.b = ok_b and b == true
    if (ab.b or (ok_a and a == true)) and not ab.free then
        ab.left, ab.held = 0.15, 0.15
    else
        if not menu_open then
            ab.free = true -- let go since it closed: new presses are the game's again
            ab.left -= dt
        end
        ab.held -= dt
    end
    switch_off(ab.always)
    if ab.held > 0 then
        switch_off(ab.more)
        switch_off(HOP_USE)
    end
end

-- The GoPro mod's page in the menu. It is a mod of its own: when it isn't there, neither is its row.
-- It is asked again five times a second while the menu is open, and after a press.
local tab_wait = 0.0
local function tab_used(id: string, way: number)
    pcall(vise.exports.call, "gopro.press", id, way)
    tab_wait = 0
end
local function follow_tab(dt: number)
    tab_wait -= dt
    if tab_wait > 0 then
        return
    end
    tab_wait = 0.2
    local tab: any = nil
    if (vise :: any).exports ~= nil and vise.exports.has("gopro.tab") then
        local ok, t = pcall(vise.exports.call, "gopro.tab")
        if ok and type(t) == "table" and type(t.rows) == "table" and #t.rows > 0 then
            tab = t
        end
    end
    menu.tab(tab, tab_used)
end

local function menu_keys(dt: number)
    local ok, hit = pcall(vise.input.just_pressed, MENU_KEY)
    if ok and hit == true and menu ~= nil then
        menu_open = not menu_open
        table.clear(keys)
        if menu_open then
            menu_hint = 0.0 -- found it
            for _, name in { "UP", "DOWN", "LEFT", "RIGHT" } do
                key(name, 0, false)
            end
            key("ENTER", 0, false, "A")
            key("BACKSPACE", 0, false, "B")
            for name in keys do
                keys[name] = -math.huge -- was down already: does nothing until it is let go
            end
            tab_wait = 0
            follow_tab(0)
            menu.opened()
        else
            menu.closed()
        end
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
    follow_tab(dt)
    switch_off(DPAD)
    local up = (if key("DOWN", dt, true) then 1 else 0) - (if key("UP", dt, true) then 1 else 0)
    local held = menu.repeats()
    local way = (if key("RIGHT", dt, held) then 1 else 0) - (if key("LEFT", dt, held) then 1 else 0)
    local enter, back = key("ENTER", dt, false, "A"), key("BACKSPACE", dt, false, "B")
    if up ~= 0 or way ~= 0 or enter or back then
        if not menu.press(up, way, enter, back) then
            menu_open = false
            menu.closed()
        end
        if way ~= 0 or enter then
            save_wait = 1.0
        end
    end
end

if menu ~= nil then
    ui.hud(function(dt: number)
        if menu_open then
            menu.draw(dt)
        elseif menu_hint > 0 and screen.on then
            menu.hint(MENU_KEY, clamp(math.min(menu_hint, HINT_TIME - menu_hint) / 0.3, 0, 1))
        end
    end)
end

-- Points a second for what is going on. A trick counts as one more in the combo after half a second of it.
-- Hops earn nothing and aren't shown: they only take you from one trick to the next.
local POINTS = { Wheelie = 100, Stoppie = 150, ["Seat stand"] = 150, ["Hand drag"] = 200, ["Two hand drag"] = 350, ["No-hander"] = 250, ["High chair"] = 300, ["Side saddle"] = 250, ["Knee knocker"] = 200 }
local function count_tricks(dt: number)
    screen.left = math.max(0, screen.left - dt)
    if screen.left <= 0 then
        screen.title, screen.best, screen.score = "", "", ""
    end
    screen.asked -= dt
    if screen.asked <= 0 and mode ~= "none" then
        screen.asked = 10
        local ok, metric = call("MISC::SHOULD_USE_METRIC_MEASUREMENTS", "->b")
        if ok and type(metric) == "boolean" then
            screen.metric = metric
        end
    end
    if entry == nil then
        return
    end
    local now: string? = nil
    if mode == "wheelie" and pitch_now > math.rad(12) then
        now = if trick ~= nil and drag_down then trick_name(trick) elseif standing then "Seat stand" else "Wheelie"
    elseif mode == "stoppie" then
        now = if trick == "chair" then "High chair" else "Stoppie"
    end
    local function add(name: string, points: number, time: number)
        local before = combo.time[name] or 0
        combo.time[name] = before + time
        combo.points += points
        if before < 0.5 and before + time >= 0.5 and (name ~= "Wheelie" or combo.mult == 0) then
            combo.mult += 1
        end
        combo.quiet = 0.0
    end
    if now ~= nil then
        add(now, POINTS[now] * dt, dt)
    elseif mode ~= "hop" and combo.points > 0 then
        combo.quiet += dt
    end
    -- Back in a plain wheelie for a moment: the multiplier starts over, the points and the distance carry on.
    if now == "Wheelie" then
        combo.plain += dt
        if combo.plain >= COMBO_RESET and combo.plain - dt < COMBO_RESET then
            if combo.mult > 1 then
                combo.top = math.max(combo.top, combo.points * combo.mult)
                vise.log(string.format("BikeLifeTricks: back in a wheelie, x%d is x1 again", combo.mult))
            end
            table.clear(combo.time)
            combo.time.Wheelie, combo.mult = 1, 1
        end
    elseif now ~= nil then
        combo.plain = 0.0
    end
    local score = math.max(combo.top, combo.points * combo.mult)
    local linked = combo.mult > 1 or combo.top > 0
    if combo.points > 0 and combo.quiet > COMBO_TIME then
        local b = best_of(entry.name)
        local further = keep_ever("total", combo.total) or combo.total >= ever.total
        if linked then
            local new = score > b.combo
            if new then
                b.combo = score
                vise.storage.set("best_combo_" .. entry.name, math.floor(score))
            end
            keep_ever("combo", math.floor(score))
            screen.title = "Total   " .. far(combo.total)
            screen.best = if further then "New best total distance" else "Best total  " .. far(ever.total)
            screen.score = (if new then "New best combo  " else "Combo  ") .. dotted(score) .. (if new then "" else "   best " .. dotted(b.combo))
            screen.left = 3
            vise.log(string.format("BikeLifeTricks: combo %.0f x %d = %.0f, %.0f m (best on this bike %.0f)", combo.points, combo.mult, score, combo.total, b.combo))
        end
        clear_combo()
        return
    end
    if combo.points <= 0 then
        return
    end
    -- What is going on now, by name. After a trick the last of it stays while the next one still counts.
    if mode == "hop" and screen.left > 0 then
        screen.left = math.max(screen.left, 0.5) -- a hop isn't shown: what it came from stays until it lands
    end
    local name = now
    if name ~= nil then
        local time, dist = trick_time, trick_dist
        local best = ""
        if mode == "stoppie" then
            time, dist = stop.time, stop.dist
            best = if ever.stoppie > 0 then "Best stoppie  " .. far(ever.stoppie) else ""
        else
            local b = best_of(entry.name)
            best = if b.time > 0 then string.format("Best on this bike  %.1fs   %s", b.time, far(b.dist)) else ""
        end
        if time >= 0.5 then
            screen.title, screen.best = string.format("%s   %.1fs   %s", name, time, far(dist)), best
            screen.left = 0.5
        end
    end
    local more = combo.total > (if stop.last then stop.dist else trick_dist) + 1 -- than this one wheelie or stoppie
    screen.score = if linked then string.format("%s  x%d%s", dotted(combo.points), combo.mult, if more then "   total " .. far(combo.total) else "") else ""
    if linked and screen.left > 0 then
        screen.left = math.max(screen.left, 0.5)
    end
end

vise.on_tick(function(raw_dt: number)
    if raw_dt <= 0 or not vise.native.available() then
        return
    end
    menu_keys(raw_dt)
    menu_buttons(raw_dt)
    if menu ~= nil and not menu_open then
        menu.load_ahead(raw_dt)
    end
    ride(raw_dt)
    trick_controls(raw_dt)
    count_tricks(raw_dt)
    if ui ~= nil and (popup_left > 0 or screen.left > 0 or menu_open or menu_hint > 0) then
        popup_left -= raw_dt
        menu_hint = math.max(0, menu_hint - raw_dt)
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

vise.log("BikeLifeTricks: BikeLifeVice 1.4.1 ready")
