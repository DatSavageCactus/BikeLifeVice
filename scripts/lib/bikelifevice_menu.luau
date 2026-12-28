-- BikeLifeVice 1.4.0-test62 by DatSavageCactus: the menu
-- Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
-- What the menu looks like: the list, its colors, and the Christmas and New Year's banners. BikeLifeTricks.luau says what is in it.
-- The pictures are in scripts/bikelifevice, and bikelifevice_art says where each piece is in them.

local Art = require("bikelifevice_art")

local Menu = {}

local WIDTH = 440
local ROW, HEAD, FOOT = 42, 34, 66
local U = WIDTH / 340 -- the banners were drawn 340 wide and 150 high
local BANNER, SMALL_BANNER = 150 * U, 128
local LEAST_OPACITY = 20 -- percent: below that you couldn't find it again

local sin, cos, floor = math.sin, math.cos, math.floor
local random = math.random

------------------------------------------------------------------------------
-- COLORS: hue 0 to 360, strength and brightness 0 to 100
------------------------------------------------------------------------------
local PARTS = { "Banner left", "Banner right", "Title", "Selector bar", "Text", "Background", "Lines" }
local BANNER_1, BANNER_2, TITLE, SELECTOR, TEXT, BACK, LINES = 1, 2, 3, 4, 5, 6, 7
local SETS: { { any } } = {
    { "Vice", { { 322, 85, 52 }, { 266, 75, 38 }, { 0, 0, 100 }, { 322, 80, 45 }, { 0, 0, 96 }, { 245, 30, 8 }, { 322, 85, 58 } } },
    { "Ocean", { { 190, 90, 42 }, { 220, 80, 30 }, { 0, 0, 100 }, { 200, 85, 38 }, { 0, 0, 96 }, { 215, 40, 8 }, { 190, 90, 50 } } },
    { "Lime", { { 95, 75, 40 }, { 150, 70, 22 }, { 0, 0, 100 }, { 100, 70, 32 }, { 0, 0, 96 }, { 140, 20, 7 }, { 95, 80, 50 } } },
    { "Sunset", { { 32, 95, 52 }, { 350, 80, 45 }, { 0, 0, 100 }, { 15, 85, 46 }, { 0, 0, 96 }, { 340, 25, 8 }, { 32, 95, 55 } } },
    { "Blackout", { { 0, 0, 20 }, { 0, 0, 6 }, { 0, 0, 100 }, { 0, 0, 30 }, { 0, 0, 96 }, { 0, 0, 5 }, { 0, 0, 45 } } },
    { "Blood", { { 0, 85, 42 }, { 350, 80, 16 }, { 0, 0, 100 }, { 0, 80, 38 }, { 0, 0, 96 }, { 0, 25, 6 }, { 0, 85, 50 } } },
    { "Gold", { { 45, 90, 48 }, { 30, 75, 24 }, { 0, 0, 100 }, { 42, 85, 34 }, { 45, 30, 95 }, { 40, 20, 6 }, { 45, 90, 52 } } },
    { "Grape", { { 285, 70, 48 }, { 255, 70, 26 }, { 0, 0, 100 }, { 275, 60, 42 }, { 0, 0, 96 }, { 265, 35, 8 }, { 285, 75, 62 } } },
    { "Ice", { { 195, 75, 72 }, { 215, 60, 45 }, { 0, 0, 100 }, { 205, 60, 45 }, { 200, 40, 96 }, { 215, 35, 12 }, { 195, 75, 75 } } },
    { "Mint", { { 165, 65, 48 }, { 190, 70, 24 }, { 0, 0, 100 }, { 168, 65, 32 }, { 0, 0, 96 }, { 180, 30, 7 }, { 165, 70, 52 } } },
}
local BARS = { "Shine", "Pulse", "Sweep fill", "Side glow", "Still" }

local function rgb(c: { number }, into: { number }): { number }
    local s, l = c[2] / 100, c[3] / 100
    local a = s * math.min(l, 1 - l)
    for i, n in { 0, 8, 4 } do
        local k = (n + c[1] / 30) % 12
        into[i] = floor(255 * (l - a * math.max(-1, math.min(k - 3, 9 - k, 1))) + 0.5)
    end
    into[4] = 1
    return into
end

------------------------------------------------------------------------------
-- WHAT IS SAVED
------------------------------------------------------------------------------
local function saved(key: string): any
    local ok, v = pcall(vise.storage.get, key)
    return if ok then v else nil
end

local function read_colors(text: any): { { number } }?
    if type(text) ~= "string" then
        return nil
    end
    local list = {}
    for h, s, l in string.gmatch(text, "(%d+),(%d+),(%d+)") do
        table.insert(list, { math.clamp(tonumber(h) :: number, 0, 360), math.clamp(tonumber(s) :: number, 0, 100), math.clamp(tonumber(l) :: number, 0, 100) })
    end
    return if #list == #PARTS then list else nil
end

local own = read_colors(saved("menu_own")) -- the player's own colors
local look = {
    set = saved("menu_set"),
    bar = saved("menu_bar"),
    festive = saved("menu_holidays") ~= "Off",
    particles = saved("menu_particles") ~= 0,
    moves = saved("menu_moves") ~= 0, -- the holiday animations
    opacity = saved("menu_opacity"),
}
if table.find(BARS, look.bar) == nil then
    look.bar = BARS[1]
end
look.opacity = if type(look.opacity) == "number" and look.opacity == look.opacity then math.clamp(look.opacity, LEAST_OPACITY, 100) else 100

local colors: { { number } } = {}
local shown: { { number } } = {} -- the same as red, green and blue
for i = 1, #PARTS do
    shown[i] = { 0, 0, 0, 1 }
end

local function use_set(name: any)
    local from = if name == "Custom" then own else nil
    if from == nil then
        local set = SETS[1]
        for _, s in SETS do
            if s[1] == name then
                set = s
            end
        end
        from, name = set[2], set[1]
    end
    look.set = name
    for i = 1, #PARTS do
        colors[i] = table.clone((from :: any)[i])
        rgb(colors[i], shown[i])
    end
end
use_set(look.set)

Menu.changed = false -- something here has to be saved
function Menu.save()
    if not Menu.changed then
        return
    end
    Menu.changed = false
    vise.storage.set("menu_set", look.set)
    vise.storage.set("menu_bar", look.bar)
    vise.storage.set("menu_holidays", if look.festive then "On" else "Off")
    vise.storage.set("menu_particles", if look.particles then 1 else 0)
    vise.storage.set("menu_moves", if look.moves then 1 else 0)
    vise.storage.set("menu_opacity", look.opacity)
    if own ~= nil then
        local list = {}
        for i, c in own do
            list[i] = string.format("%d,%d,%d", c[1], c[2], c[3])
        end
        vise.storage.set("menu_own", table.concat(list, ";"))
    end
end

local function next_of(list: { any }, now: any, way: number): any
    return list[((table.find(list, now) or 1) - 1 + way) % #list + 1]
end

------------------------------------------------------------------------------
-- HOLIDAYS
------------------------------------------------------------------------------
-- Christmas from December 17 to 28, New Year's from December 29 to January 7, by the computer's date. Older versions of VISE can't tell it.
local function by_date(): string?
    local ok, day = pcall(function()
        return (vise :: any).time.date("%m%d")
    end)
    local n = if ok then tonumber(day) else nil
    if n == nil then
        return nil
    end
    return if n >= 1217 and n <= 1228 then "christmas" elseif n >= 1229 or n <= 107 then "newyear" else nil
end

local HOLIDAY_LOOKS: { [string]: any } = {
    christmas = { select = { 168, 31, 45, 1 }, lines = { 168, 31, 45, 1 }, glow = { 159, 208, 255 } },
    newyear = { select = { 138, 101, 20, 1 }, lines = { 224, 176, 64, 1 }, glow = { 255, 211, 92 } },
}
local HOLIDAY_BACK, WHITE = { 9, 12, 19, 1 }, { 255, 255, 255, 1 }

------------------------------------------------------------------------------
-- DRAWING
------------------------------------------------------------------------------
local ui: any, d: any = nil, nil
local SPRITE, SPRITE_SIG = "0x9F47B86CD5A28148", "u64,u32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->"
local box = { 0, 0, 0, 0 } -- nothing is drawn outside of this
local fade = 1.0 -- how solid the background and the banner are
local ox, oy = 0.0, 0.0 -- where the banner starts
local clock = 2.6 -- seconds the pictures have been moving. It stands still when the holiday animations are off
local step = 0.0 -- how much of that is new
local fall, fall_step = 2.6, 0.0 -- the same for the snow and the confetti, which have their own switch

local function bounds(x: number, y: number, w: number, h: number)
    box[1], box[2], box[3], box[4] = x, y, w, h
    d.clip(box)
end

-- The kit draws pictures too, but only whole ones. This is its own way of drawing a piece of one.
-- Never turned: the game stretches a turned picture by the shape of the screen. What turns has a picture for every angle.
local function sprite(key: string, hash: number, x: number, y: number, w: number, h: number, r: number, g: number, b: number, a: number, u1: number, v1: number, u2: number, v2: number)
    local st = d.state
    if a <= 0.004 or w <= 0 or h <= 0 or st.skipped then
        return
    end
    local cx, cy, cr, cb = box[1], box[2], box[1] + box[3], box[2] + box[4]
    if x >= cr or y >= cb or x + w <= cx or y + h <= cy then
        return
    end
    local pu, pv = (u2 - u1) / w, (v2 - v1) / h
    local right, bottom = math.min(x + w, cr), math.min(y + h, cb)
    if x < cx then
        u1 += pu * (cx - x)
        x = cx
    end
    if y < cy then
        v1 += pv * (cy - y)
        y = cy
    end
    u2, v2 = u1 + pu * (right - x), v1 + pv * (bottom - y)
    w, h = right - x, bottom - y
    st.count += 1
    if st.backend == "game" then
        if st.count > d.GAME.max_per_frame then
            st.dropped += 1
            return
        end
        local W = st.width
        pcall(vise.native.call, SPRITE, SPRITE_SIG, key, hash, (x + w / 2) / W, (y + h / 2) / 1080, w / W, h / 1080, 0, r, g, b, floor(a * 255 + 0.5), u1, v1, u2, v2)
    elseif st.backend == "record" then
        table.insert(st.record, { "image", x, y, w, h, r, g, b, a, key, hash, u1, v1, u2, v2, 0 })
    end
end

local sheets: { [string]: any } = {}
local function sheet(name: string): any
    local s = sheets[name]
    if s == nil then
        s = false
        local backend = d.state.backend
        if backend == nil then
            return nil -- not yet
        elseif backend ~= "overlay" then
            local art = Art[name]
            local ok, p = pcall(d.picture, "bikelifevice/" .. name .. ".png", "bikelifevice_" .. name)
            if ok and p ~= nil and art ~= nil then
                s = { key = p.key, hash = vise.joaat(p.name), w = art.w, h = art.h, at = art.at, from = art.from, to = art.to }
            else
                vise.log("BikeLifeTricks: menu picture " .. name .. ".png is missing, the menu does without")
            end
        end
        sheets[name] = s
    end
    return if s then s else nil
end

-- A piece of a picture, placed in the banner's own units. from and part: which stretch of a long strip.
local now_sheet: any = nil
local function put(name: string, x: number, y: number, w: number, h: number, a: number, c: { number }?, from: number?, part: number?)
    local s = now_sheet
    local at = s.at[name]
    local u1, u2 = at[1] + 0.5, at[1] + at[3] - 0.5
    if from ~= nil then
        u1 = at[1] + at[3] * from
        u2 = u1 + at[3] * (part :: number)
    end
    local r, g, b = 255, 255, 255
    if c ~= nil then
        r, g, b = c[1], c[2], c[3]
    end
    sprite(s.key, s.hash, ox + x * U, oy + y * U, w * U, h * U, r, g, b, a * fade, u1 / s.w, (at[2] + 0.5) / s.h, u2 / s.w, (at[2] + at[4] - 0.5) / s.h)
end

-- The pictures of what turns: one for every step of the turn, picked by number.
local ride: any = nil -- the sheet they are on
local function frames(name: string, n: number): { string }
    local list = {}
    for i = 1, n do
        list[i] = name .. i
    end
    return list
end
local QUAD, HAT_1, HAT_2, NEAR, FAR, FLAKE = frames("back", 16), frames("hat1_", 16), frames("hat2_", 16), frames("near", 12), frames("far", 4), frames("flake", 10)
local BIKE, WHEEL = frames("bike", 16), frames("wheel", 12)
local PAPER = {} -- confetti: how much of it you see, then its turn
for i = 1, 5 do
    PAPER[i] = frames("paper" .. i .. "_", 12)
end

-- One of them with its middle, or the rear axle for a rider, at x, y.
local function put_frame(name: string, x: number, y: number, size: number, r: number, g: number, b: number, a: number)
    local s = ride
    local at = s.at[name]
    sprite(s.key, s.hash, ox + (x + at[7] * size) * U, oy + (y + at[8] * size) * U, at[5] * size * U, at[6] * size * U, r, g, b, a * fade, at[1] / s.w, at[2] / s.h, (at[1] + at[3]) / s.w, (at[2] + at[4]) / s.h)
end

-- The rider, leaned back this far.
local function put_rider(list: { string }, x: number, y: number, up: number)
    local at = (up - ride.from) / (ride.to - ride.from)
    put_frame(list[math.clamp(floor(at * (#list - 1) + 1.5), 1, #list)], x, y, 1, 255, 255, 255, 1)
end

-- Something round that looks the same again after every part of a turn: which picture of it.
local function turned(list: { string }, turn: number, part: number): string
    return list[floor(turn / part * #list + 0.5) % #list + 1]
end

-- A wheel: lx, ly is its middle seen from the rear axle at x, y, before the bike leans back.
local function put_wheel(list: { string }, part: number, x: number, y: number, up: number, lx: number, ly: number, size: number, spin: number)
    put_frame(turned(list, up + spin, part), x + lx * cos(up) - ly * sin(up), y + lx * sin(up) + ly * cos(up), size, 255, 255, 255, 1)
end

local paint = { 0, 0, 0, 1 } -- one color, used again and again: a new one for each piece would keep the garbage collector busy
local function tint(r: number, g: number, b: number, a: number): { number }
    paint[1], paint[2], paint[3], paint[4] = r, g, b, a * fade
    return paint
end
local function block(x: number, y: number, w: number, h: number, c: { number })
    d.rect(ox + x * U, oy + y * U, w * U, h * U, c)
end
local function dot(x: number, y: number, r: number, c: { number })
    d.shape("circle", ox + (x - r) * U, oy + (y - r) * U, r * 2 * U, r * 2 * U, c)
end

-- What the back wheel throws up.
local spray: { { number } } = {}
for i = 1, 18 do
    spray[i] = { -random() * 40, -random() * 8, 0, 0, random() } -- x and y from the wheel, their speeds, and how much is left
end
local function draw_spray(x: number, y: number, r: number, c: { number })
    for _, p in spray do
        p[5] -= step * 2.1
        if p[5] <= 0 then
            p[1], p[2], p[3], p[4], p[5] = 0, 0, -84 - random() * 120, -30 - random() * 84, p[5] + 1
        end
        p[1] += p[3] * step
        p[2] += p[4] * step
        p[4] += 250 * step
        if y + p[2] < 149 then
            dot(x + p[1], y + p[2], r, tint(c[1], c[2], c[3], p[5]))
        end
    end
end

local function draw_title(t: number, glow: { number })
    put("glow", 0, -8, 340, 92, 0.75 + 0.25 * sin(t * 2.5), glow)
    put("title", 20, 14, 300, 40, 1)
    put("sub", 85, 53, 170, 18, 1, glow)
end

local AURORA = { { 70, 255, 170, 0.22 }, { 90, 200, 255, 0.18 }, { 190, 110, 255, 0.17 } }
local SNOW = { 243, 248, 255 }
local TREES = { "tree1", "tree2", "tree3", "tree4" }
local function christmas_banner(t: number)
    put("sky", 0, 0, 340, 150, 1)
    for i, c in AURORA do
        put("aurora", 0, -3 + i * 13, 340, 64 + 5 * sin(t * 0.8 + i), c[4], c, (t * (0.03 + 0.012 * i) + i * 0.3) % 1 * 0.5, 0.5)
    end
    put("moon", 289, 13, 26, 26, 1)
    put("far", 0, 44, 340, 86, 1, nil, t * 12 % 484 / 824, 340 / 824)
    for i = 0, 4 do
        local x, s = (i * 112 - t * 50) % 560 - 90, (72 + i * 17 % 22) / 80
        put(TREES[(floor(t * 2.4) + i) % 4 + 1], x - 30 * s, 136 - 90 * s, 60 * s, 98 * s, 1)
    end
    put("ground", 0, 132, 340, 18, 1)
    for i = 0, 8 do
        block((i * 50 - t * 160) % 450 - 50, 141, 24, 2, tint(120, 150, 190, 0.5))
    end
    local x, y, up = 128 + 18 * sin(t / 1.5), 129, -0.62 - 0.12 * sin(t / 0.52)
    draw_spray(x - 6, 138, 2.2, SNOW)
    local spin = t * 8 % (2 * math.pi)
    put_wheel(FAR, math.pi / 6, x, y, up, 6, -4, 1, spin)
    put_wheel(FAR, math.pi / 6, x, y, up, 47.05, -3.95, 0.95, spin)
    put_rider(QUAD, x, y, up)
    put_wheel(NEAR, math.pi / 2, x, y, up, 0, 0, 1, spin)
    put_wheel(NEAR, math.pi / 2, x, y, up, 41, 0, 0.9, spin)
    put_rider(if sin(t * 11) > 0 then HAT_1 else HAT_2, x, y, up)
    draw_title(t, HOLIDAY_LOOKS.christmas.glow)
end

local flakes: { { number } } = {}
for i = 1, 16 do
    flakes[i] = { random() * 340, random(), 3.6 + random() * 3.8, 34 + random() * 30, random() * 6 } -- across, how far down, size, speed, turn
end
local LAYERS = { { 0.8, 30, 0.55 }, { 1.15, 48, 0.8 }, { 1.6, 72, 0.9 } } -- how big, how fast, how white
local function christmas_cover(h: number)
    block(0, 148, 340, 7, tint(SNOW[1], SNOW[2], SNOW[3], 1))
    put("drift", 0, 142, 340, 34, 1)
    put("pile", 0, h - 17, 340, 20, 1)
end
local function snowfall(t: number, h: number)
    for i, l in LAYERS do
        local size = l[1]
        local tall, part = 200 * size, math.min(0.88, 340 / (380 * size))
        local from = (1 - part) * (0.5 + 0.5 * sin(t * 0.7 + i * 2))
        local y = t * l[2] % tall - tall
        while y < h do
            put("snow", 0, y, 340, tall, l[3], nil, from, part)
            y += tall
        end
    end
    for _, f in flakes do
        f[2] += f[4] * fall_step / h
        if f[2] > 1.02 then
            f[2] -= 1.04
            f[1] = random() * 340
        end
        f[5] += fall_step * 0.6
        local r = f[3]
        put_frame(turned(FLAKE, f[5], math.pi / 3), f[1] + 14 * sin(t * 0.9 + r * 9), f[2] * h, r / 9, 255, 255, 255, 0.85)
    end
end

-- A rocket: across, height, how high it goes, how big it bursts, how long ago it burst (under 0: still going up), and its color.
local ROCKETS = { { 255, 214, 92 }, { 255, 92, 173 }, { 87, 200, 255 }, { 190, 110, 255 }, { 120, 255, 140 }, { 255, 110, 90 } }
local rockets: { { any } } = { { 72, 40, 40, 1.1, 0.42, ROCKETS[1] }, { 246, 30, 30, 1.2, 0.6, ROCKETS[2] }, { 168, 52, 52, 0.8, 0.24, ROCKETS[3] }, { 300, 60, 60, 0.7, 0.8, ROCKETS[4] }, { 25, 116, 24, 0.9, -0.5, ROCKETS[5] } }
local BURST_TIME = 1.3
local BURSTS = {}
for i = 1, 12 do
    BURSTS[i] = "burst" .. i
end
local CONFETTI = { { 247, 200, 71 }, { 245, 71, 158 }, { 71, 200, 245 }, { 187, 71, 245 } }
local confetti: { { number } } = {}
for i = 1, 26 do
    confetti[i] = { random() * 340, random(), 30 + random() * 42, random() * 6 }
end
local function newyear_banner(t: number)
    put("sky", 0, 0, 340, 120, 1)
    local lit = 0.0
    for _, r in rockets do
        if r[5] < 0 then
            r[2] -= 144 * step
            if r[2] <= r[3] then
                r[5] = 0
            else
                block(r[1] - 1, r[2], 2, 9, tint(255, 233, 168, 1))
            end
        else
            r[5] += step
            if r[5] >= BURST_TIME then
                r[1], r[2], r[3], r[4], r[5], r[6] = 25 + random() * 290, 118 + random() * 60, 16 + random() * 42, 0.75 + random() * 0.6, -1, ROCKETS[random(#ROCKETS)]
            else
                local at = r[5] / BURST_TIME
                local f = at * 11
                local n, size = floor(f), 170 * r[4]
                lit += 1 - at
                put(BURSTS[n + 1], r[1] - size / 2, r[2] - size * 0.46, size, size, 1 - (f - n) ^ 2, r[6])
                put(BURSTS[n + 2], r[1] - size / 2, r[2] - size * 0.46, size, size, f - n, r[6])
            end
        end
    end
    block(0, 0, 340, 120, tint(255, 200, 240, math.min(0.2, lit * 0.05)))
    local from = t * 20 % 468 / 808
    put("city1", 0, 44, 340, 72, 1, nil, from, 340 / 808)
    put("city2", 0, 44, 340, 72, math.clamp(0.5 + 2.5 * sin(t * 1.7), 0, 1), nil, from, 340 / 808)
    put("water", 0, 116, 340, 16, 1)
    for i = 0, 13 do
        local c = CONFETTI[i % 4 + 1]
        block(i * 37 % 340, 118 + i * 5 % 12, 12 + 6 * sin(t * 3.3 + i), 1.4, tint(c[1], c[2], c[3], 0.25 + 0.25 * sin(t * 3.8 + i)))
    end
    block(0, 132, 340, 18, tint(27, 29, 42, 1))
    for i = 0, 8 do
        block((i * 50 - t * 200) % 450 - 50, 144, 24, 2, tint(255, 201, 77, 1))
    end
    local x, y, up = 128 + 18 * sin(t / 1.3), 130, -0.7 - 0.1 * sin(t / 0.52)
    draw_spray(x - 14, 138, 1.2, ROCKETS[1])
    local spin = t * 12 % (2 * math.pi)
    put_wheel(WHEEL, math.pi * 0.4, x, y, up, 0, 0, 1, spin)
    put_wheel(WHEEL, math.pi * 0.4, x, y, up, 45, 0, 1, spin)
    put_rider(BIKE, x, y, up)
    local lx, ly = x + 45 * cos(up) + 20 * sin(up), y + 45 * sin(up) - 20 * cos(up) -- the headlight
    d.shape("soft", ox + (lx - 15) * U, oy + (ly - 15) * U, 30 * U, 30 * U, tint(255, 240, 180, 0.6))
    draw_title(t, HOLIDAY_LOOKS.newyear.glow)
end
local function confetti_fall(t: number, h: number)
    for i, f in confetti do
        f[2] += f[3] * fall_step / h
        if f[2] > 1.02 then
            f[2] -= 1.04
            f[1] = random() * 340
        end
        local c = CONFETTI[i % 4 + 1]
        local seen = PAPER[math.clamp(floor(5 * math.abs(sin(t * 5.9 + f[4])) + 0.5), 1, 5)] -- it tumbles
        put_frame(turned(seen, t * 2.5 + f[4], math.pi), f[1] + 10 * sin(t * 2 + f[4]), f[2] * h, 1, c[1], c[2], c[3], 1)
    end
end

------------------------------------------------------------------------------
-- WHAT IS IN IT
------------------------------------------------------------------------------
-- A row: label and help; value() for what it says on the right; turn(way) for left and right; go: the page it opens;
-- bar() for a slider, 0 to 1, nil for none now (rainbow: with all the hues under it); swatch() for a color.
-- press() for something that is done once: it takes a second press, and says "Done" unless it returns false. about() says what it would be done to, nil if it can't be now.
export type Row = { label: string, help: string, value: (() -> string)?, turn: ((number) -> ())?, go: string?, bar: (() -> number?)?, rainbow: boolean?, swatch: (() -> { number })?, press: (() -> any)?, about: (() -> string?)? }
export type Page = { title: string, up: string?, rows: { Row } }

local pages: { [string]: Page } = {}
local help_heights: { [string]: number } = {} -- how tall the longest description on each page is
local page, row = "main", 1
local came_from: { [string]: number } = {}

local part = 1 -- which part gets colored
local function change_color(i: number, way: number, most: number, by: number)
    local v = colors[part][i]
    v = if i == 1 then (v + way * by) % 360 else math.clamp(v + way * by, 0, most)
    if look.set ~= "Custom" then
        look.set = "Custom" -- from here on these are the player's own
    end
    colors[part][i] = v
    own = {}
    for n, c in colors do
        (own :: any)[n] = table.clone(c)
    end
    rgb(colors[part], shown[part])
end

local function on_off(v: boolean): string
    return if v then "On" else "Off"
end

local THEMES_PAGE: Page = {
    title = "Themes", up = "settings",
    rows = {
        { label = "Festive", help = "Shows the holiday theme around its date, your own colors the rest of the year.",
            value = function() return on_off(look.festive) end,
            turn = function() look.festive = not look.festive end },
        { label = "Color set", help = "Ready-made colors to use or start from.",
            value = function() return look.set end,
            turn = function(way)
                local names = {}
                for i, s in SETS do
                    names[i] = s[1]
                end
                if own ~= nil then
                    table.insert(names, "Custom")
                end
                use_set(next_of(names, look.set, way))
            end },
        { label = "Part to color", help = "Which part of the menu the three sliders change.",
            value = function() return PARTS[part] end,
            swatch = function() return shown[part] end,
            turn = function(way) part = (part - 1 + way) % #PARTS + 1 end },
        { label = "Hue", help = "The color itself. A white, grey or black part needs some strength first.", rainbow = true,
            value = function() return string.format("%d", colors[part][1]) end,
            bar = function() return colors[part][1] / 360 end,
            turn = function(way) change_color(1, way, 360, 4) end },
        { label = "Strength", help = "0 is grey, 100 is full color.",
            value = function() return string.format("%d", colors[part][2]) end,
            bar = function() return colors[part][2] / 100 end,
            turn = function(way) change_color(2, way, 100, 2) end },
        { label = "Brightness", help = "0 is black, 100 is white.",
            value = function() return string.format("%d", colors[part][3]) end,
            bar = function() return colors[part][3] / 100 end,
            turn = function(way) change_color(3, way, 100, 2) end },
        { label = "Selector bar", help = "How the highlighted row moves.",
            value = function() return look.bar end,
            turn = function(way) look.bar = next_of(BARS, look.bar, way) end },
    },
}

local PARTICLES_ROW: Row = { label = "Particles", help = "The falling snow and confetti of the holiday themes. Off takes them away.",
    value = function() return on_off(look.particles) end,
    turn = function() look.particles = not look.particles end }
local MOVES_ROW: Row = { label = "Holiday animations", help = "Off keeps the holiday themes still. Particles have their own switch.",
    value = function() return on_off(look.moves) end,
    turn = function() look.moves = not look.moves end }
local OPACITY_ROW: Row = { label = "Menu opacity", help = "Lower lets the game show through. The text stays solid.",
    value = function() return string.format("%d%%", look.opacity) end,
    bar = function() return (look.opacity - LEAST_OPACITY) / (100 - LEAST_OPACITY) end,
    turn = function(way) look.opacity = math.clamp(look.opacity + way * 5, LEAST_OPACITY, 100) end }

-- kit: VISE's UI kit. bests, bike: the rows of those pages. more: rows for the top of the menu settings. tricks: name, buttons, how it works.
function Menu.setup(kit: any, bests: { Row }, bike: { Row }, more: { Row }, tricks: { { string } })
    ui, d = kit, kit.draw
    pages.main = { title = "Main menu", rows = {
        { label = "Best stats", help = "Your all-time bests on every bike.", go = "bests" },
        { label = "Bike settings", help = "Change how this bike rides.", go = "bike" },
        { label = "Trick list", help = "Every trick and its buttons.", go = "tricks" },
        { label = "Menu settings", help = "Themes, colors and what shows on screen.", go = "settings" },
    } }
    pages.bests = { title = "Best stats", up = "main", rows = bests }
    pages.bike = { title = "Bike settings", up = "main", rows = bike }
    local list: { Row } = {}
    for i, t in tricks do
        list[i] = { label = t[1], value = function() return t[2] end, help = t[3] }
    end
    pages.tricks = { title = "Trick list", up = "main", rows = list }
    local settings = table.clone(more)
    for _, r in {
        { label = "Themes", help = "Festive, color sets, your own colors and the selector bar.", go = "themes" },
        PARTICLES_ROW, MOVES_ROW, OPACITY_ROW,
    } :: { Row } do
        table.insert(settings, r)
    end
    pages.settings = { title = "Menu settings", up = "main", rows = settings }
    pages.themes = THEMES_PAGE
end

local function open_page(name: string)
    came_from[page] = row
    page, row = name, 1
end
local function go_up(): boolean
    local up = pages[page].up
    if up == nil then
        return false
    end
    page, row = up, came_from[up] or 1
    return true
end

local since = 0.0 -- how long the selector bar has been on this row

-- Another mod's page, with its row above the menu settings. tab is what that mod gave, nil if it isn't there:
-- { label, title, help, rows = { { id, label, help, value, kind = "press", "turn", "slide" (with at, 0 to 1) or nil } } }.
-- used(id, way) tells it what was pressed.
local tab_rows: { any } = {}
function Menu.tab(tab: any, used: (string, number) -> ())
    local main = pages.main.rows
    local at: number? = nil
    for i, r in main do
        if r.go == "tab" then
            at = i
        end
    end
    if tab == nil then
        if at ~= nil then
            table.remove(main, at)
            if page == "tab" then
                page, row = "main", at
            elseif page == "main" and row > at then
                row -= 1
            end
            if came_from.main ~= nil and came_from.main > at then
                came_from.main -= 1
            end
            table.clear(help_heights)
        end
        return
    end
    tab_rows = tab.rows
    local list: { Row } = {}
    for i, t in tab.rows do
        list[i] = {
            label = t.label, help = t.help,
            value = function() return tab_rows[i].value end,
            turn = if t.kind == "turn" or t.kind == "slide" then function(way) used(t.id, way) end else nil,
            bar = if t.kind == "slide" then function() return tab_rows[i].at end else nil,
            press = if t.kind == "press" then function() used(t.id, 1) return false end else nil,
            about = if t.kind == "press" then function() return t.id end else nil,
        }
    end
    pages.tab = { title = tab.title, up = "main", rows = list }
    if page == "tab" then
        row = math.clamp(row, 1, #list)
    end
    if at == nil then
        at = #main
        table.clear(help_heights)
        table.insert(main, #main, { label = tab.label, help = tab.help, go = "tab" })
        if page == "main" and row >= (at :: number) then
            row += 1
        end
    end
end

-- The row with press() that waits for its second press: for what, how much longer, and how much longer it says "Done".
local ask = { about = nil :: string?, left = 0.0, done = 0.0 }
local function press_row(r: Row)
    local about = if r.about ~= nil then r.about() else ""
    if about == nil or ask.done > 0 then
        return
    elseif ask.left > 0 and ask.about == about then
        ask.left, ask.done = 0, 1.5
        if (r.press :: any)() == false then
            ask.done = 0
        end
    else
        ask.about, ask.left = about, 4
    end
end

-- What was pressed: way is -1 for left and 1 for right. Says false if the menu should close.
function Menu.press(updown: number, way: number, enter: boolean, back: boolean): boolean
    local rows = pages[page].rows
    if updown ~= 0 then
        row = (row - 1 + updown) % #rows + 1
        since, ask.left, ask.done = 0, 0, 0
    end
    local r = rows[row]
    if back then
        since, ask.left, ask.done = 0, 0, 0
        return go_up()
    elseif r.press ~= nil and enter then
        press_row(r)
    elseif r.turn ~= nil and (way ~= 0 or (enter and r.bar == nil)) then
        r.turn(if way ~= 0 then way else 1)
        Menu.changed = true
    elseif r.go ~= nil and (way > 0 or enter) then
        open_page(r.go)
        since = 0
    elseif way < 0 and pages[page].up ~= nil then
        go_up()
        since = 0
    end
    return true
end

-- Can left and right be held down on this row?
function Menu.repeats(): boolean
    local r = pages[page].rows[row]
    return r.turn ~= nil and r.bar ~= nil
end

local today: string? = nil -- the holiday it is, looked up when the menu opens
local cost = { frames = 0, total = 0.0, most = 0.0, pieces = 0 }
local function ms(): number
    local ok, v = pcall(function()
        return (vise :: any).perf.now_ms()
    end)
    return if ok and type(v) == "number" then v else 0
end

-- Loading a picture holds the game up for a moment. So the ones for today are loaded one at a time soon after the start, not when the menu opens.
local ahead: { string }? = nil
local ahead_wait = 1.0
function Menu.load_ahead(dt: number)
    if ahead == nil then
        local h = if look.festive then by_date() else nil
        ahead = if h ~= nil then { "menu", h, h .. "_ride" } else { "menu" }
    end
    if #(ahead :: any) == 0 then
        return
    end
    ahead_wait -= dt
    if ahead_wait > 0 then
        return
    end
    ahead_wait = 0.3
    local name = table.remove(ahead :: any, 1)
    pcall(function() -- if it is too early for the game, it is loaded when the menu opens
        (vise :: any).gameui.picture_load("bikelifevice/" .. name .. ".png", "bikelifevice_" .. name)
    end)
end

function Menu.opened()
    today = by_date()
    table.clear(help_heights)
    page, row, since = "main", 1, 0
    ask.left, ask.done = 0, 0
    cost.frames, cost.total, cost.most, cost.pieces = 0, 0, 0, 0
end
function Menu.closed()
    if cost.frames > 30 then
        vise.log(string.format("BikeLifeTricks: the menu took %.2f ms a frame to draw, %.2f at most, up to %d pieces, %d frames", cost.total / cost.frames, cost.most, cost.pieces, cost.frames))
    end
end

------------------------------------------------------------------------------
-- THE LIST
------------------------------------------------------------------------------
local edge = { 0, 0, 0, 1 }
local function with(c: { number }, a: number): { number }
    edge[1], edge[2], edge[3], edge[4] = c[1], c[2], c[3], a
    return edge
end

local function draw_bar(x: number, y: number, c: { number }, words: { number }, t: number, still: boolean)
    local kind = if not still then look.bar elseif look.bar == "Side glow" then "Side still" else "Still"
    if kind == "Side glow" or kind == "Side still" then
        d.shape("fade_right", x, y, WIDTH, ROW, c)
        d.rect(x, y, 5, ROW, with(words, if kind == "Side still" then 1 else 0.75 + 0.25 * sin(t * 6)))
        return
    end
    d.rect(x, y, WIDTH, ROW, with(c, if kind == "Pulse" then 0.78 + 0.22 * cos(since * 4.8) else 1))
    if kind == "Shine" then
        d.shape("fade_mid", x - 120 + since % 1.9 / 1.9 * (WIDTH + 120), y, 120, ROW, with(WHITE, 0.4))
    elseif kind == "Sweep fill" then
        local at = since % 1.6 / 1.6
        d.rect(x, y, WIDTH * math.min(1, at / 0.7), ROW, with(WHITE, 0.25 * math.min(1, (1 - at) / 0.3)))
    end
end

local RAINBOW = { { 255, 0, 0, 1 }, { 255, 255, 0, 1 }, { 0, 255, 0, 1 }, { 0, 255, 255, 1 }, { 0, 0, 255, 1 }, { 255, 0, 255, 1 }, { 255, 0, 0, 1 } }
local TEXT_LEFT = { size = 22, color = WHITE }
local TEXT_RIGHT = { size = 22, align = "right", color = WHITE }
local TEXT_HEAD = { size = 17, face = "bold", color = WHITE }
local TEXT_COUNT = { size = 17, face = "bold", align = "right", color = WHITE }
local TEXT_HELP = { size = 18, wrap = WIDTH - 36, color = WHITE }
local TEXT_SIZE = { size = 18, wrap = WIDTH - 36, measure = true }

-- Room for the longest description on the page, so the menu keeps its height from row to row.
local function help_height(name: string): number
    local tall = help_heights[name]
    if tall == nil then
        tall = 0
        for _, r in pages[name].rows do
            local _, h = d.text(r.help, 0, 0, TEXT_SIZE)
            tall = math.max(tall, h)
        end
        help_heights[name] = tall
    end
    return tall
end

local function draw_row(r: Row, x: number, y: number, on: boolean, words: { number })
    TEXT_LEFT.color, TEXT_RIGHT.color = words, words
    d.text(r.label, x + 18, y + 8, TEXT_LEFT)
    local right = x + WIDTH - 18
    if r.go ~= nil then
        d.shape("chevron_right", right - 14, y + ROW / 2 - 9, 18, 18, words)
        return
    end
    if r.turn ~= nil then
        if on then
            d.shape("chevron_right", right - 12, y + ROW / 2 - 8, 16, 16, words)
        end
        right -= 18
    end
    local wide = 0
    local at = if r.bar ~= nil then r.bar() else nil
    if r.value ~= nil then
        local says = r.value()
        if on and r.press ~= nil then
            says = if ask.left > 0 and (r.about == nil or r.about() == ask.about) then "Press again" elseif ask.done > 0 then "Done" else says
        end
        wide = d.text(says, right, y + 8, TEXT_RIGHT)
    end
    if at ~= nil then
        wide = 208
        local bx, by, bw = right - wide, y + ROW / 2 - 4, 134
        if r.rainbow then
            for i = 1, 6 do
                local px = bx + (i - 1) * bw / 6
                d.rect(px, by, bw / 6, 8, RAINBOW[i + 1])
                d.shape("fade_right", px, by, bw / 6, 8, RAINBOW[i])
            end
        else
            d.rect(bx, by, bw, 8, with(words, 0.25))
            d.rect(bx, by, bw * at, 8, with(words, 0.9))
        end
        d.rect(bx + bw * at - 3, by - 5, 6, 18, words)
    elseif r.swatch ~= nil then
        d.rect(right - wide - 42, y + ROW / 2 - 9, 32, 18, words)
        d.rect(right - wide - 40, y + ROW / 2 - 7, 28, 14, r.swatch())
        wide += 42
    end
    if on and r.turn ~= nil then
        d.shape("chevron_left", right - wide - 22, y + ROW / 2 - 8, 16, 16, words)
    end
end

local RIDES = { christmas = "christmas_ride", newyear = "newyear_ride" }
local function draw(dt: number)
    ask.left, ask.done = math.max(0, ask.left - dt), math.max(0, ask.done - dt)
    local p = pages[page]
    local themes = p == THEMES_PAGE -- always on a solid background, and the player's own colors show there below the Festive row
    local holiday: string? = nil
    if look.festive and (not themes or row == 1) then
        holiday = today
    end
    local pics = if holiday ~= nil then sheet(holiday) else nil
    ride = if holiday ~= nil then sheet(RIDES[holiday]) else nil
    if pics == nil or ride == nil then
        holiday = nil
    end
    local still = holiday ~= nil and not look.moves
    step = if look.moves then dt else 0
    clock = (clock + step) % 36000
    since += if still then 0 else dt
    fall_step = if look.particles then dt else 0
    fall = (fall + fall_step) % 36000
    fade = if themes then 1 else look.opacity / 100
    local theme = if holiday ~= nil then HOLIDAY_LOOKS[holiday] else nil
    local words = if theme then WHITE else shown[TEXT]
    local lines = if theme then theme.lines else shown[LINES]
    local back = if theme then HOLIDAY_BACK else shown[BACK]

    local x, y = ui.anchor("top_left", WIDTH, 100)
    local top = if theme then BANNER else SMALL_BANNER
    local foot = math.max(FOOT, help_height(page) + 20) + (if holiday == "christmas" then 22 else 0)
    local head = HEAD + (if holiday == "christmas" then 16 else 0) -- the icicles hang into it
    local h = top + head + #p.rows * ROW + foot
    ox, oy = x, y
    d.set_alpha(1)
    bounds(x, y, WIDTH, h)
    d.rect(x, y + top, WIDTH, h - top, with(back, fade))

    -- the banner
    if theme then
        now_sheet = pics
        bounds(x, y, WIDTH, top)
        if holiday == "christmas" then
            christmas_banner(clock)
        else
            newyear_banner(clock)
        end
        bounds(x, y, WIDTH, h)
    else
        d.rect(x, y, WIDTH, top, with(shown[BANNER_2], fade))
        d.shape("fade_right", x, y, WIDTH, top, with(shown[BANNER_1], fade))
        now_sheet = sheet("menu")
        if now_sheet ~= nil then
            local c = shown[TITLE]
            local at, s = now_sheet.at.title, now_sheet
            sprite(s.key, s.hash, x + (WIDTH - 363) / 2, y + top / 2 - 25, 363, 46.2, c[1], c[2], c[3], 1, at[1] / s.w, at[2] / s.h, (at[1] + at[3]) / s.w, (at[2] + at[4]) / s.h)
        else
            d.text("BIKELIFEVICE", x + WIDTH / 2, y + top / 2 - 28, { size = 46, face = "bold", align = "center", color = shown[TITLE] })
        end
    end

    -- which page, and how far down it
    y += top
    TEXT_HEAD.color, TEXT_COUNT.color = words, words
    y += head
    d.text(string.upper(p.title), x + 18, y - 27, TEXT_HEAD)
    d.text(string.format("%d / %d", row, #p.rows), x + WIDTH - 18, y - 27, TEXT_COUNT)
    d.rect(x, y - 2, WIDTH, 2, lines)
    draw_bar(x, y + (row - 1) * ROW, if theme then theme.select else shown[SELECTOR], words, since, still)
    for i, r in p.rows do
        draw_row(r, x, y + (i - 1) * ROW, i == row, words)
    end
    y += #p.rows * ROW
    d.rect(x, y, WIDTH, 2, lines)
    TEXT_HELP.color = words
    local _, tall = d.text(p.rows[row].help, x + 18, y + 10, TEXT_HELP)
    help_heights[page] = math.max(help_heights[page], tall) -- it can change while the menu is open

    -- What falls over all of it comes last: if the game's limit on pieces is reached, that's what goes missing.
    if holiday == "christmas" then
        christmas_cover(h / U)
        if look.particles then
            snowfall(fall, h / U)
        end
    elseif holiday == "newyear" and look.particles then
        confetti_fall(fall, h / U)
    end
    d.clip(nil)
end

-- The small box in the upper right that says which key opens the menu, in the menu's colors. a: how solid it is.
function Menu.hint(key: string, a: number)
    local size, tall = 13, 28
    local TAIL = "for the Bike Life Vice menu"
    local first, last = d.measure("Press", size, "bold"), d.measure(TAIL, size, "bold")
    local cap = math.max(20, d.measure(key, size, "bold") + 11)
    local w = 11 + first + 5 + cap + 5 + last + 9
    local x, y = ui.anchor("top_right", w, tall)
    local theme = if look.festive then HOLIDAY_LOOKS[by_date() or ""] else nil
    local words = if theme then WHITE else shown[TEXT]
    d.clip(nil)
    d.set_alpha(a)
    d.rect(x, y, w, tall, with(if theme then HOLIDAY_BACK else shown[BACK], 0.85))
    d.rect(x, y, 3, tall, if theme then theme.lines else shown[LINES])
    local at = x + 11
    d.text("Press", at, y + 7, { size = size, face = "bold", color = words })
    at += first + 5
    d.round_rect(at, y + 5, cap, tall - 10, 3, if theme then theme.select else shown[SELECTOR])
    d.text(key, at + cap / 2, y + 7, { size = size, face = "bold", align = "center", color = words })
    d.text(TAIL, at + cap + 5, y + 7, { size = size, face = "bold", color = words })
    d.set_alpha(1)
end

function Menu.draw(dt: number)
    local from, before = ms(), d.count()
    draw(dt)
    local took = ms() - from
    cost.frames += 1
    cost.total += took
    cost.most = math.max(cost.most, took)
    cost.pieces = math.max(cost.pieces, d.count() - before)
end

return Menu
