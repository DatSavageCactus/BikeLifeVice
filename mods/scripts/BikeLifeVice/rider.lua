-- BikeLifeVice by DatSavageCactus: the rider
-- Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
-- Moves the rider's body during wheelies and stoppies.
-- Goes with BikeLifeTricks.luau, which handles the bike. This only touches the rider.
-- Needs the plugin (BikeLifeVice.asi), or moving him is very slow.
-- Saving this file while the game runs reloads it.

local part = require("part")("rider")
local MOVE = 1.0        -- how much he moves. 0.5 = calmer, 1.5 = wilder
local LOG = false         -- a line a second in ViceHook.log while he moves
local HANDS_ON = true   -- keeps his hands on the bars while his body moves
local FOOT_DOWN = 1.5   -- puts a foot down in wheelies slower than this, m/s (1.5 is about 3 mph). 0 = never
local STAND = true      -- tap the right stick (R3) in a wheelie: he stands up on the seat. Again: sits down

local DRAG = true       -- hold RB and pull the right stick back in a wheelie: he drags a hand on the road. Again: the other hand too. A click of R3: both back on the bars
local DRAG_FROM, DRAG_TO = 24, 18 -- his hand goes down once the front is this far up, and the drag ends when it's back under the second, degrees
-- The no-hander: hold RB and push the right stick up while he sits in a wheelie. Both hands off the bars, arms out. A click of R3: back on.
local FREE = {
  FROM = 16, TO = 10,    -- as DRAG_FROM and DRAG_TO. BikeLifeTricks.luau goes by the same numbers: FREE_FROM, FREE_TO
  ARMS = 78, HANDS = 88, -- how far his upper arms and his forearms are out from hanging down, degrees. 90 = level
  AHEAD = -6, BEND = 20, -- his upper arms ahead of him (less than 0: behind), and how far his elbows bend forward, degrees
  FINGERS = 0.8,         -- how far his hands open. 1 = flat
  BACK = 97,             -- how he sits: 90 = straight up, more = leaning back, degrees
  OPEN = { 50, 92 },     -- his back off the tank, least and most, degrees
  SLIDE = 0.04,          -- how far he slides back on the seat, metres
}
-- His head in the no-hander and in the three below: his whole neck turns it, not just the top of it, and he looks where the
-- camera looks, as far as a neck goes. Degrees.
FREE.LOOK = {
  DOWN = 28, UP = 45,    -- how far his chin goes down and up from his back
  SIDE = 70,             -- how far he looks round. With the camera further round than AWAY he starts to look ahead again
  AWAY = 105, BACK = 150,
  LOW = -14, HIGH = 22,  -- how far he looks down and up with the camera
  REST = -12,            -- the camera looks down this much when it just follows the bike: he looks straight ahead then
  SPEED = 6,             -- how quickly his head follows
}
-- Three more ways to sit in a wheelie, hands on the bars: hold RB and push the right stick up twice, left or right. R3: back.
-- Metres and degrees, seen from the bike. They begin and end at the same angles as the no-hander, but for the high chair: that
-- also starts in a stoppie and for a moment after either one, and goes on when the bike comes down, until R3.
local SIT = {
  TWICE = 0.4,           -- a second push up within this of the first: high chair, not the no-hander. The same in BikeLifeTricks.luau
  AFTER = 1.0,           -- how long after a wheelie or stoppie the high chair can still start, seconds. HOP_AFTER in BikeLifeTricks.luau
  FRONT = 12,            -- the front has to be up this much for any other trick to start. upright.FRONT in BikeLifeTricks.luau
  REST = 1.2,            -- after it no clicks of R3 count for this long. upright.CHAIR in BikeLifeTricks.luau
  UP = 0.95, DOWN = 1.2, -- how fast he gets there and back, times a second
  SWING = 1,             -- how much his loose legs swing. 0 = not at all, 2 = twice as much
  LIMIT = 0.965,         -- how straight his arms may get. 1 = fully
  chair = { name = "high chair", ahead = 0.29, up = 0.10, back = 100, open = { 30, 84 }, turn = 0, twist = 0, share = 0.5,
    from = { 0.08, 0.3 }, over = 0.13, wide = 24, toes = 35 }, -- on the tank, his legs over the bars. over: that far over the grips
  side = { name = "side saddle", ahead = 0.05, up = 0.01, out = 0.05, back = 97, open = { 30, 88 }, turn = 66, twist = 20, share = 0.4,
    from = { 0, 0.16 }, toes = 28 }, -- both legs on the left. turn: his hips, twist: his shoulders
  kneel = { name = "knee knocker", knee = 0.055, back = 80, open = { 16, 80 }, over = 26, turn = 8, twist = 0, share = 0.85,
    from = { 0.05, 0 }, toes = 66 }, -- his left knee on the seat with his foot back over the tail, his right foot on its peg. knee: how thick
    -- his knee is, over: how far his hips are behind being right over it, seen from the road, degrees
}
-- The high chair is for sport bikes: the ones with "tank" in BikeLifeTricks.luau.
SIT.TANK = {
  [0xBBE573F0B7DA49A8] = true, -- double
  [0x736D06980A834213] = true, -- carbonrs
  [0x303FCE14BF767611] = true, -- alvinov1
  [0x3E6C5CF47EB6609D] = true, -- lectro
  [0x074C429DDE950BC5] = true, -- sfb1000
  [0xC7F646CD87F9A2F4] = true, -- fcr
}
-- How high the seat and the tail are along the bike's middle, metres from there, from the bikes' own models: every 10 cm from 85 cm
-- behind it to 25 cm ahead. The others are in seats.lua next to this file. A bike in neither: as
-- far under his hips as on the Double-T.
SIT.TOP = {
  [0xBBE573F0B7DA49A8] = { 0.40, 0.39, 0.39, 0.35, 0.32, 0.30, 0.28, 0.39, 0.43, 0.46, 0.48, 0.46 }, -- double
  [0x303FCE14BF767611] = { 0.45, 0.50, 0.51, 0.49, 0.38, 0.33, 0.31, 0.31, 0.40, 0.43, 0.45, 0.44 }, -- alvinov1
  [0x736D06980A834213] = { 0.40, 0.42, 0.42, 0.41, 0.39, 0.31, 0.29, 0.27, 0.42, 0.46, 0.46, 0.45 }, -- carbonrs
  [0x3E6C5CF47EB6609D] = { 0.45, 0.51, 0.49, 0.46, 0.37, 0.32, 0.30, 0.29, 0.39, 0.43, 0.42, 0.41 }, -- lectro
  [0x074C429DDE950BC5] = { 0.46, 0.47, 0.47, 0.40, 0.34, 0.29, 0.28, 0.33, 0.40, 0.44, 0.44, 0.42 }, -- sfb1000
  [0xC7F646CD87F9A2F4] = { 0.42, 0.42, 0.45, 0.45, 0.43, 0.34, 0.35, 0.40, 0.46, 0.49, 0.50, 0.50 }, -- fcr
  [0x0664E3ECEF2012C2] = { 0.20, 0.25, 0.26, 0.28, 0.27, 0.22, 0.20, 0.19, 0.21, 0.27, 0.35, 0.38 }, -- cliffhanger
}
do
  local fine, seats = pcall(require, "seats")
  for key, t in pairs(fine and type(seats) == "table" and seats or {}) do
    if not SIT.TOP[key] and type(t) == "table" and #t == 12 then SIT.TOP[key] = t end
  end
end
SIT.UNDER = 0.21 -- the seat is this far under his hips when he sits, metres. Seen in the game on the Double-T
local BARS = 1.0        -- how far the bars are turned towards him while he drags. 0 = not at all, 1 = as far as they go
local PALM = 0          -- moves his hand while it drags, metres. Higher (0.03) if it sinks into the road, lower (-0.03) if it floats

-- Standing on the seat while just riding along on two wheels: three quick clicks of R3, and one to sit down. BikeLifeTricks.luau
-- (no throttle then) goes by the same clicks and numbers. The two can't talk to each other, so keep them the same.
local ON_FLAT = {
  SHORT = 0.35, GAP = 1.0,           -- a tap is shorter than this, and the next begins within this of it, seconds
  STAND = 3,                         -- this many taps to stand up
  EXTRA = 0.5,                       -- one tap too many as he gets up doesn't sit him down again: for this long
  SETTLE = 3.0,                      -- not in the first seconds on a bike: he has to be seen sitting on it first
  LEVEL = 10,                        -- only with the front less than this up or down, degrees
  CALM = 0.5, CALM_TIP = 6,          -- and not this soon after being up on one wheel this far, seconds and degrees
  TIPPED = 14, TIPPED_FOR = 0.2,     -- up on one wheel this far for this long: he sits down
  AIR = 0.5,                         -- in the air this long: he sits down
  UP = 0.9, DOWN = 1.0,              -- how fast he gets up and sits down, times a second
  HANDS = 0.45,                      -- his hands are off the bars by this much of the way up
  HIT = 4.0,                          -- this much speed gone at once is a crash, m/s: he sits down
  LEGS = 0.955, BEND = 9,            -- how straight his legs are (1 = fully), how far he bends forward, degrees
  ARMS_OUT = 40, ARMS_AHEAD = 6, ELBOWS = 28, -- his arms out from his body and a little ahead, and how bent they are, degrees
  FINGERS = 0.7,                     -- how far his hands open. 1 = flat
  SWAY = 1,                          -- how much he moves to keep his balance. 0 = stands still, 2 = twice as much
  WEIGHT = 1,                        -- how much his arms and back work in a turn. 0 = not at all
}
-- Never the same twice: a few slow waves that don't fit together, about -1 to 1. t in seconds, one number for each part of him.
function ON_FLAT.wave(t, part_)
  return 0.5 * math.sin(t * 1.13 + part_ * 2.1) + 0.32 * math.sin(t * 1.91 + part_ * 4.7) + 0.18 * math.sin(t * 3.37 + part_ * 1.3)
end

local SEAT = 0          -- moves his feet when he stands on the seat, metres. Lower (-0.05) if they float
-- How high the seat is over the road. Bikes not listed use the lowest he has sat while riding.
local SEAT_HEIGHT = {
  [0x10D323D555AC74DB] = 0.83, -- sanchez
  [0xC63881012176A9D4] = 0.84, -- enduro
  [0x502184DCCEADEC47] = 0.86, -- manchez
  [0xBBE573F0B7DA49A8] = 0.68, -- double
  [0x87B6C9B709DD0B2F] = 0.78, -- esskey
  [0x303FCE14BF767611] = 0.78, -- alvinov1
  [0x3E6C5CF47EB6609D] = 0.80, -- lectro
  [0x074C429DDE950BC5] = 0.79, -- sfb1000
  [0xC7F646CD87F9A2F4] = 0.83, -- fcr
}
-- He doesn't stand up on these.
local NO_STAND = {
  [0x64C00B97DCD65192] = true, -- aphid
}

local BIKES = {
  [0x10D323D555AC74DB] = true, -- sanchez
  [0x502184DCCEADEC47] = true, -- manchez
  [0xC63881012176A9D4] = true, -- enduro
  [0x0664E3ECEF2012C2] = true, -- cliffhanger
  [0xBBE573F0B7DA49A8] = true, -- double
  [0x736D06980A834213] = true, -- carbonrs
  [0x303FCE14BF767611] = true, -- alvinov1
  [0x3E6C5CF47EB6609D] = true, -- lectro
  [0xC7F646CD87F9A2F4] = true, -- fcr
  [0x87B6C9B709DD0B2F] = true, -- esskey
  [0x64C00B97DCD65192] = true, -- aphid
  -- [0xA4E829B7E368EF47] = true, -- nimbe, off until its plate is done
  -- [0x5CC62112F58B4E42] = true, -- ragno, the same
  [0x074C429DDE950BC5] = true, -- sfb1000
}

-- Quads: no foot down, and his hand goes down behind the rear wheels, not through them. Where those are, seen from the
-- bike's middle: how far out they reach, ahead, up, and how big they are. Only used until they are seen in the game.
local QUADS = {
  [0xF72D33977C9E3BBB] = { out = 0.56, y = -0.6, z = -0.2, r = 0.26 }, -- blazer4
  [0x4B82320CC5293143] = { out = 0.56, y = -0.6, z = -0.2, r = 0.26 }, -- verus
}
for key in pairs(QUADS) do BIKES[key] = true end

-- Bicycles: he rides them the same way, but doesn't stand on the seat.
local BICYCLES = {
  [0x70D54E4D43616BCB] = true, -- bmx
  [0xC90B5928E300DA7F] = true, -- cruiser
  [0x475005FA83394E3E] = true, -- crusher
  [0x80E3E11FE143AFD4] = true, -- erode
  [0x51FE21298AB08763] = true, -- lombike
  [0xB8A9409BD69C586C] = true, -- scorcher
}
for key in pairs(BICYCLES) do BIKES[key] = true end

---------------------------------------------------------------- maths
local sin, cos, sqrt, rad, deg = math.sin, math.cos, math.sqrt, math.rad, math.deg
local function clamp(v, a, b) return v < a and a or v > b and b or v end
local function V(x, y, z) return { x = x, y = y, z = z } end
local function sub(a, b) return V(a.x - b.x, a.y - b.y, a.z - b.z) end
local function add(a, b) return V(a.x + b.x, a.y + b.y, a.z + b.z) end
local function mulv(a, k) return V(a.x * k, a.y * k, a.z * k) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function cross(a, b) return V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end
local function len(a) return sqrt(dot(a, a)) end
local function norm(a) local l = len(a); return l > 1e-6 and mulv(a, 1 / l) or V(0, 0, 0) end

-- quaternions: { x, y, z, w }
local ONE = { 0, 0, 0, 1 }
local function qmul(a, b)
  return {
    a[4] * b[1] + a[1] * b[4] + a[2] * b[3] - a[3] * b[2],
    a[4] * b[2] - a[1] * b[3] + a[2] * b[4] + a[3] * b[1],
    a[4] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[4],
    a[4] * b[4] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3],
  }
end
local function qexp(v) -- from a turn: direction is the axis, length the angle
  local a = len(v)
  if a < 1e-7 then return ONE end
  local s = sin(a / 2) / a
  return { v.x * s, v.y * s, v.z * s, cos(a / 2) }
end
local function qlog(q)
  local s = sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2)
  if s < 1e-7 then return V(0, 0, 0) end
  local a = 2 * math.atan(s, math.abs(q[4])) * (q[4] < 0 and -1 or 1) / s
  return V(q[1] * a, q[2] * a, q[3] * a)
end
local function qturn(q, v)
  local u = V(q[1], q[2], q[3])
  local t = mulv(cross(u, v), 2)
  return add(add(v, mulv(t, q[4])), cross(u, t))
end
local function qback(q) return { -q[1], -q[2], -q[3], q[4] } end
local function qpart(q, k) return qexp(mulv(qlog(q), k)) end -- that much of a turn
local function qunit(q)
  local l = sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2 + q[4] ^ 2)
  return { q[1] / l, q[2] / l, q[3] / l, q[4] / l }
end
local function qaxes(x, y, z) -- the turn that takes the plain axes onto these three
  local t = x.x + y.y + z.z
  if t > 0 then
    local k = sqrt(t + 1) * 2
    return qunit({ (y.z - z.y) / k, (z.x - x.z) / k, (x.y - y.x) / k, k / 4 })
  elseif x.x > y.y and x.x > z.z then
    local k = sqrt(1 + x.x - y.y - z.z) * 2
    return qunit({ k / 4, (y.x + x.y) / k, (z.x + x.z) / k, (y.z - z.y) / k })
  elseif y.y > z.z then
    local k = sqrt(1 + y.y - x.x - z.z) * 2
    return qunit({ (y.x + x.y) / k, k / 4, (z.y + y.z) / k, (z.x - x.z) / k })
  end
  local k = sqrt(1 + z.z - x.x - y.y) * 2
  return qunit({ (z.x + x.z) / k, (z.y + y.z) / k, k / 4, (x.y - y.x) / k })
end
local function qdegrees(q) -- as X, then Y, then Z about the bone's own axes
  local x, y, z, w = q[1], q[2], q[3], q[4]
  local m02 = 2 * (x * z + w * y)
  return deg(math.atan(-2 * (y * z - w * x), 1 - 2 * (x * x + y * y))),
    deg(math.asin(clamp(m02, -1, 1))),
    deg(math.atan(-2 * (x * y - w * z), 1 - 2 * (y * y + z * z)))
end

---------------------------------------------------------------- bones
local function tag(name) -- the game's own hash for a bone's name
  local h = 0
  for i = 1, #name do
    h = ((h << 4) + name:byte(i)) & 0xFFFFFFFF
    local g = h & 0xF0000000
    if g ~= 0 then h = h ~ (g >> 24) end
    h = h & ~g & 0xFFFFFFFF
  end
  return h % 0xFE8F + 0x170
end

local ZERO = V(0, 0, 0)
local function place(ped, bone, off)
  return vh.native("PED::GET_PED_BONE_COORDS", ped, bone, off or ZERO)
end
-- Where a bone is and which way its own axes point, in the world.
-- The third way follows from the other two, which saves the game a question. The first time each bone is asked, to be sure of that.
local square = {}
local AHEAD, ASIDE, ALONG = V(0.3, 0, 0), V(0, 0.3, 0), V(0, 0, 0.3)
local function frame(ped, bone)
  local p = place(ped, bone)
  local x, y = norm(sub(place(ped, bone, AHEAD), p)), norm(sub(place(ped, bone, ASIDE), p))
  if square[bone] then return { p = p, x = x, y = y, z = norm(cross(x, y)) } end
  local z = norm(sub(place(ped, bone, ALONG), p))
  if square[bone] == nil then square[bone] = dot(z, cross(x, y)) > 0.999 end
  return { p = p, x = x, y = y, z = z }
end
local function into(f, v) return V(dot(v, f.x), dot(v, f.y), dot(v, f.z)) end
local PELVIS = tag("SKEL_PELVIS")
local HEAD = tag("SKEL_HEAD")
local ROOT, SPINE_ROOT = tag("SKEL_ROOT"), tag("SKEL_SPINE_ROOT")
local SPINES = { "SKEL_SPINE0", "SKEL_SPINE1", "SKEL_SPINE2", "SKEL_SPINE3" }
local ARMS = {}
for _, s in ipairs({ "L", "R" }) do
  ARMS[#ARMS + 1] = { side = s, up = tag("SKEL_" .. s .. "_UPPERARM"), low = tag("SKEL_" .. s .. "_FOREARM"),
    hand = tag("SKEL_" .. s .. "_HAND"), collar = tag("SKEL_" .. s .. "_CLAVICLE"), fingers = {} }
  for f = 1, 4 do -- not the thumb
    local one = {}
    for j = 0, 2 do one[j + 1] = tag("SKEL_" .. s .. "_FINGER" .. f .. j) end
    ARMS[#ARMS].fingers[f] = one
  end
end

local LEGS = {}
for i, s in ipairs({ "L", "R" }) do
  LEGS[i] = { side = i == 1 and -1 or 1, name = i == 1 and "left" or "right", down = 0,
    thigh = tag("SKEL_" .. s .. "_THIGH"), calf = tag("SKEL_" .. s .. "_CALF"), foot = tag("SKEL_" .. s .. "_FOOT"), toe = tag("SKEL_" .. s .. "_TOE0") }
end

---------------------------------------------------------------- state
local rider, spines = nil, nil
local shape, shape_at = nil, -99 -- his pose on the bike as the game has it, measured from his hips
local slow_time, resting = 0, 0   -- too slow for how long, and how long he is left alone
local quiet = 0                  -- frames since we last changed him
local weight = 0            -- 0 = game's own pose, 1 = ours
local back = { v = 0, s = 0 }   -- leaning back (+) or forward (-), radians
local side = { v = 0, s = 0 }   -- leaning right (+) or left (-)
local look = { v = 0, s = 0 }   -- turning his head left (+) or right (-)
local clock_was, clock, log_wait = 0, 0, 0
local foot_side = -1        -- which foot goes down: -1 left, 1 right
local slow_for, side_for = 0, 0
local foot_note = ""
local legs_ok = false
-- Standing on the seat; e: 0 sitting, 1 up. on: in a wheelie. On two wheels: up: he is to stand, flat: up, or not all the
-- way back on the seat yet, free: 0 hands on the bars, 1 out to the sides.
local stand = { on = false, e = 0, broken = false, off = 0, up = false, flat = false, free = 0, was = true, turn = { v = 0, s = 0 } }
local air_for = 0 -- how long both wheels have been off the road
local rs_held, tapped = 0, false      -- how long R3 has been down
local probe, map, map_tries = nil, nil, 0 -- which way the game moves him, measured once
local turns, shifts = {}, {} -- what was set on him the last few frames, newest first

-- Dragging a hand. on: switched on; e: 0 hands on the bars, 1 hanging off with a hand on the road.
-- lock: how far the bars are turned, -1 to 1. up: it is the no-hander that is switched on; free: the one he is doing. two: both hands down; two_e: 0 one hand, 1 the other one down too
local drag = { near = 0, on = false, e = 0, side = -1, low = 0, was_down = false, ready = false, fix = 0, slope = 0,
  lines = 0, log_at = 0, lock = 0, two = false, two_e = 0, fix2 = 0, up = false, free = false }

-- A body follows with a bit of lag and overshoot, not like a machine.
local function spring(s, goal, dt, speed)
  local a = speed * speed * (goal - s.v) - 2 * 0.6 * speed * s.s
  s.s = s.s + a * dt
  s.v = s.v + s.s * dt
end

local function set(ped, bone, q)
  local x, y, z = qdegrees(q)
  return vh.bone_rotation(ped, bone, x, y, z)
end

-- His hips slide back on the seat when a foot goes down to the road, and stay put otherwise.
local hip = { on = 0, slide = 0 }

-- While a trick is on, BikeRiderStill.asi keeps the game from moving him about (k: 1 held, 0 the game's again), and says
-- so if it works. Without it he is followed as well as can be done from here, a frame late.
local still = { k = 0, at_ = -99 }
local NECKS = { "SKEL_NECK_1", "SKEL_NECK_0", "SKEL_NECK_2", "SKEL_NECK0", "SKEL_NECK1", "SKEL_NECK" }
local STILL_TOO = { tag("SKEL_L_CLAVICLE"), tag("SKEL_R_CLAVICLE"), LEGS[1].toe, LEGS[2].toe }
part.on("bikelifevice.still_on", function() still.at_ = clock end)
local function hold_still(k)
  if k > 0 or still.k > 0 then vh.emit("bikelifevice.still", k) end
  still.k = k
  if k <= 0 then still.root, still.hips, still.checks, still.good, still.off, still.no = nil, nil, nil, nil, nil, nil end
end
-- The game rocks him about with his very first bone, and his hips hang from that one. The plugin holds them against it,
-- and puts on what they are moved by from here in the same frame. Only if where it has his hips is where they are seen here.
local is_still
part.on("bikelifevice.still_hips", function(_, v)
  local n = {}
  for w in tostring(v):gmatch("%-?[%d.]+") do n[#n + 1] = tonumber(w) end
  still.hips = #n == 3 and V(n[1], n[2], n[3]) or nil
end)
-- On a bicycle his feet go round with the pedals. The plugin says where the game has them, whatever is held of him.
local pedals = { at_ = -99 }
part.on("bikelifevice.still_feet", function(_, v)
  local n = {}
  for w in tostring(v):gmatch("%-?[%d.]+") do n[#n + 1] = tonumber(w) end
  if #n ~= 14 then return end
  local now = {}
  for i = 1, 2 do
    local k = i * 7 - 6
    now[i] = { p = V(n[k], n[k + 1], n[k + 2]), q = qunit({ n[k + 3], n[k + 4], n[k + 5], n[k + 6] }) }
  end
  if clock - pedals.at_ > 0.2 then pedals.was = nil end
  pedals.was, pedals.now, pedals.at_ = pedals.now and pedals.was ~= nil and pedals.now or now, now, clock
end)
local function push_there(root, ped, sent, late, move)
  if not is_still() and not still.root then return end
  if not still.root then
    if not still.hips or still.no then return end
    local was = shifts[late] and shifts[late][PELVIS] or ZERO
    local seen = sub(into(root, sub(place(ped, PELVIS), root.p)), was)
    local off, told = len(sub(seen, still.hips)), still.hips
    still.hips = nil
    still.checks, still.good = (still.checks or 0) + 1, off < 0.04 and (still.good or 0) + 1 or 0
    if still.proven == tostring(ped) then still.good = 3 end -- seen to be right for him before: a check now can fail while he is rocked fast
    still.off = math.max(still.off or 0, off)
    if still.good >= 3 then
      still.root, still.proven = true, tostring(ped)
      vh.log(string.format("rider: his hips are held against the rocking now, after %d looks (off by %.1f cm)", still.checks, still.off * 100))
    elseif still.checks % 30 == 0 then
      vh.log(string.format("rider: his hips are NOT held against the rocking: at %.0f %.0f %.0f cm, the plugin has them at %.0f %.0f %.0f",
        seen.x * 100, seen.y * 100, seen.z * 100, told.x * 100, told.y * 100, told.z * 100))
      still.no = still.checks >= 300
    end
    if not still.root then return end
  end
  local a, b = sent[PELVIS] or ZERO, sent[SPINE_ROOT] or ZERO
  vh.emit("bikelifevice.still_push", string.format("%.4f %.4f %.4f %.4f %.4f %.4f", a.x, a.y, a.z, b.x, b.y, b.z))
  move[PELVIS], move[SPINE_ROOT] = ZERO, ZERO
end
function is_still() return still.k >= 1 and clock - still.at_ < 0.3 end

local function let_go()
  hold_still(0)
  if rider then
    vh.bone_rotation_clear(rider)
    if stand.e > 0 or probe or hip.on > 0 or drag.e > 0 then vh.bone_transform_clear(rider) end
  end
  rider, weight, quiet = nil, 0, 0
  for _, leg in ipairs(LEGS) do leg.down, leg.pose, leg.sent = 0, nil, nil end
  slow_for, side_for, foot_note = 0, 0, ""
  stand.on, stand.e, stand.off, stand.est, stand.fit = false, 0, 0, nil, nil
  stand.flat, stand.up, stand.free, stand.turn = false, false, 0, { v = 0, s = 0 }
  turns, shifts, probe = {}, {}, nil
  back, side, look = { v = 0, s = 0 }, { v = 0, s = 0 }, { v = 0, s = 0 }
  hip.on, hip.slide, hip.est = 0, 0, nil
  drag.on, drag.e, drag.low, drag.was_down, drag.fix, drag.est = false, 0, 0, false, 0, nil
  drag.two, drag.two_e, drag.fix2, drag.up, drag.free, drag.wait = false, 0, 0, false, false, nil
  drag.lock = 0 -- the bars are the game's again as soon as they aren't held
end

local function find_spine(ped)
  local got, names = {}, {}
  for _, n in ipairs(SPINES) do
    if vh.bone_rotation(ped, tag(n), 0, 0, 0) then got[#got + 1] = tag(n); names[#names + 1] = n end
  end
  -- His legs: all three bones there, and as long as a leg's are. If not, they're left alone.
  legs_ok = true
  for _, leg in ipairs(LEGS) do
    local all = vh.bone_rotation(ped, leg.thigh, 0, 0, 0) and vh.bone_rotation(ped, leg.calf, 0, 0, 0)
      and vh.bone_rotation(ped, leg.foot, 0, 0, 0)
    local hip, knee, ankle = place(ped, leg.thigh), place(ped, leg.calf), place(ped, leg.foot)
    local upper, lower = len(sub(knee, hip)), len(sub(ankle, knee))
    local fine = all and upper > 0.3 and upper < 0.65 and lower > 0.3 and lower < 0.65
    vh.log(string.format("rider %s leg: %s, thigh %.0f shin %.0f cm", leg.name, fine and "found" or "NOT FOUND, no foot down", upper * 100, lower * 100))
    legs_ok = legs_ok and fine
  end
  still.necks = {}
  for _, n in ipairs(NECKS) do if vh.bone_rotation(ped, tag(n), 0, 0, 0) then table.insert(still.necks, tag(n)); names[#names + 1] = n end end
  local a, b = frame(ped, ROOT), place(ped, PELVIS)
  local lifts = vh.bone_transform and vh.bone_transform(ped, PELVIS, 0, 0, 0, 1, 1, 1)
    and vh.bone_transform(ped, SPINE_ROOT, 0, 0, 0, 1, 1, 1) and vh.bone_rotation(ped, SPINE_ROOT, 0, 0, 0)
    and vh.bone_rotation(ped, PELVIS, 0, 0, 0)
  if vh.bone_transform_clear then vh.bone_transform_clear(ped) end
  stand.broken = not lifts or len(a.x) < 0.5 or len(sub(b, a.p)) > 1.4
  vh.log(string.format("rider can stand up: %s (root to hips %.0f cm)", stand.broken and "NO" or "yes", len(sub(b, a.p)) * 100))
  local found = 0
  for _, a in ipairs(ARMS) do
    a.open = nil
    a.has_collar = vh.bone_rotation(ped, a.collar, 0, 0, 0)
    for _, f in ipairs(a.fingers) do
      f.there = vh.bone_rotation(ped, f[1], 0, 0, 0) and vh.bone_rotation(ped, f[2], 0, 0, 0) and vh.bone_rotation(ped, f[3], 0, 0, 0)
      found = found + (f.there and 1 or 0)
    end
  end
  if found < 8 then vh.log(string.format("rider fingers: only %d of 8 found, his hand may stay closed when it drags", found)) end
  vh.bone_rotation_clear(ped)
  vh.log("rider bones: " .. (#names > 0 and table.concat(names, " ") or "NO SPINE FOUND"))
  return got
end

-- Measures his pose while the game has him to itself: where each bone is and how its
-- axes point, from his hips. After this nothing has to be read back while he moves.
-- What might stay fixed to the bike as he is seen: the bike itself, now or up to
-- three frames ago, or failing that his root bone (his bones can be seen a little late, which is a long way at speed).
local BASES = { "now", "ago1", "ago2", "ago3", "root" }
local past = {}
local function remember(bike, bike_axes)
  table.insert(past, 1, { p = vh.native("ENTITY::GET_ENTITY_COORDS", bike, false), q = qaxes(bike_axes.x, bike_axes.y, bike_axes.z) })
  past[5] = nil
end
local function bases(ped)
  local f = frame(ped, ROOT)
  return { root = { p = f.p, q = qaxes(f.x, f.y, f.z) }, now = past[1], ago1 = past[2] or past[1],
    ago2 = past[3] or past[1], ago3 = past[4] or past[1] }
end
local bars = { tries = 0 }
-- Good enough to learn from: both hands out in front at about the same height, as far as real hands ever
-- match. One may sit a little ahead of the other or roll the throttle. Odd moments are outvoted later.
local heard = { yes = 0, no = 0, at_ = -99, lines = 0 }
local function near_bars(ped, bike_axes, speed)
  local o = past[1].p
  local l, r = into(bike_axes, sub(place(ped, ARMS[1].hand), o)), into(bike_axes, sub(place(ped, ARMS[2].hand), o))
  local h = into(bike_axes, sub(place(ped, PELVIS), o))
  local wide = r.x - l.x
  local crook = (math.abs(l.y - r.y) + math.abs(l.z - r.z) + math.abs(l.x + r.x)) * 100 -- how far the bars are turned, more or less, cm
  local good = wide > 0.3 and wide < 1.15 and math.abs(l.x + r.x) < 0.24 and math.abs(l.y - r.y) < 0.2 and math.abs(l.z - r.z) < 0.15
    and (l.y + r.y) / 2 - h.y > 0.15
  heard[good and "yes" or "no"] = heard[good and "yes" or "no"] + 1
  if LOG and clock - heard.at_ > 1 and heard.lines < 80 then
    heard.at_, heard.lines = clock, heard.lines + 1
    local b = ""
    if bars.pivot == nil then
      local ok, n = pcall(vh.native, "ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", bars.bike, 0xAE29F7F3)
      bars.pivot = ok and type(n) == "number" and n >= 0 and n or false
    end
    if bars.pivot then
      local ok, p = pcall(vh.native, "ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", bars.bike, bars.pivot)
      if ok and p then local v = into(bike_axes, sub(p, o)); b = string.format(", bars turn at %.2f %.2f %.2f", v.x, v.y, v.z) end
    end
    vh.log(string.format("rider: hands %s at %.1f m/s: left %.2f %.2f %.2f right %.2f %.2f %.2f hips %.2f %.2f %.2f%s", good and "used" or "NOT used", speed,
      l.x, l.y, l.z, r.x, r.y, r.z, h.x, h.y, h.z, b))
  end
  return good, crook
end
-- Where the seat is, seen from the bike: he sits on it at his lowest, but rises off it as he rides.
local function find_seat(ped, bike, bike_axes, tip)
  local h = vh.native("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", bike, false)
  if type(h) ~= "number" or h < 0.25 or h > 0.9 then h = 0.54 end
  stand.height = stand.height and stand.height + (h - stand.height) * 0.05 or h
  local p_ = place(ped, PELVIS)
  local hips = into(bike_axes, sub(p_, past[1].p))
  -- In a bend he hangs off to one side, lower than he ever sits. That only counts until he is seen in the middle.
  hips.mid = math.abs(hips.x) < 0.04
  -- Put on a bike all at once he passes through places he never sits. Only where he stays for a moment counts.
  local n_ = stand.near
  if not n_ or math.abs(hips.z - n_.z) > 0.02 or math.abs(hips.y - n_.y) > 0.03 then stand.near = { y = hips.y, z = hips.z, at_ = clock } end
  hips.loose = clock - stand.near.at_ < 0.3
  if stand.sit and hips.loose then return end
  local was = stand.sit
  -- Well above it for a whole second: he never sat that low, it was him getting on.
  if was and not BICYCLES[vh.model_key(bike)] and hips.mid and hips.z > was.z + 0.12 and clock - stand.near.at_ > 1 then was = nil end
  if not was or was.loose or hips.mid and not was.mid or hips.mid == was.mid and hips.z < was.z then
    stand.sit = hips
    local root = frame(ped, ROOT)
    hips.root = into(root, sub(p_, root.p))
    for i = 1, 4 do hips["y" .. i] = into(bike_axes, sub(p_, (past[i] or past[1]).p)).y end
  end
end
-- The bars themselves. Each bike has a point on either handlebar grip, found by the game's own
-- name for it (hbgrip_l, hbgrip_r). Not every bike has them. Seen from the bike, so speed doesn't matter.
local GRIP_POINTS = { 0x06D8C72B, 0x3881AA80 }
local HAND_BACK = V(0, -0.07, 0.04) -- a wrist sits this far behind and above the grip, if nothing better is known
local function find_bars(bike, bike_axes, dt)
  if bars.off then return end
  local at_ = {}
  for i, name in ipairs(GRIP_POINTS) do
    if not bars[i] then
      local ok, n = pcall(vh.native, "ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", bike, name)
      bars[i] = ok and type(n) == "number" and n >= 0 and n or nil
    end
    local ok, p = false, nil
    if bars[i] then ok, p = pcall(vh.native, "ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", bike, bars[i]) end
    if not ok or type(p) ~= "table" and type(p) ~= "userdata" then at_ = nil; break end
    at_[i] = into(bike_axes, sub(p, past[1].p))
  end
  local l, r_ = at_ and at_[1], at_ and at_[2]
  if not l or l.x > -0.15 or r_.x < 0.15 or len(l) > 1.8 or len(r_) > 1.8 or math.abs(l.x + r_.x) > 0.25 then
    bars.tries = bars.tries + 1
    if bars.tries == 40 then
      bars.off = not bars.home
      vh.log("rider: this bike has no grip points, going by his hands" .. (l and string.format(" (%.2f %.2f %.2f, %.2f %.2f %.2f)", l.x, l.y, l.z, r_.x, r_.y, r_.z) or ""))
    end
    return
  end
  -- The slowest look is the surest one. From there they only move as far as steering takes them.
  local straight = math.abs(l.y - r_.y) < 0.06 and math.abs(l.z - r_.z) < 0.06 -- the bars aren't turned
  local speed = past[2] and len(sub(past[1].p, past[2].p)) / dt or 0
  if not bars.home and not straight then return end
  if straight and (not bars.home or speed < bars.slow) then
    if not bars.home then vh.log(string.format("rider: grips found, left %.2f %.2f %.2f right %.2f %.2f %.2f at %.1f m/s", l.x, l.y, l.z, r_.x, r_.y, r_.z, speed)) end
    bars.home, bars.slow = { l, r_ }, speed
  end
  bars.seen = at_
  bars.now = {}
  for i = 1, 2 do
    local d = sub(at_[i], bars.home[i])
    local m = len(d)
    bars.now[i] = add(bars.home[i], m > 0.12 and mulv(d, 0.12 / m) or d)
  end
end

-- The same for a quad's rear wheels. How big they are comes from how high its middle is over the road.
function QUADS.look(q, bike, bike_axes, tip)
  if q.done or math.abs(tip) > rad(8) or not stand.height then return end
  local at_ = {}
  for i, name in ipairs({ 0x6512E1D6, 0x638BE088 }) do -- wheel_lr, wheel_rr
    local ok, n = pcall(vh.native, "ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", bike, name)
    if not ok or type(n) ~= "number" or n < 0 then q.done = true; vh.log("rider: this quad's rear wheels have no name here, going by a guess"); return end
    local ok2, p = pcall(vh.native, "ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", bike, n)
    if not ok2 or type(p) ~= "table" and type(p) ~= "userdata" then return end
    at_[i] = into(bike_axes, sub(p, past[1].p))
  end
  local l, r_ = at_[1], at_[2]
  local speed = past[2] and len(sub(past[1].p, past[2].p)) or 9
  if speed > 0.1 or l.x > -0.2 or r_.x < 0.2 or l.x < -0.8 or r_.x > 0.8 or math.abs(l.y - r_.y) > 0.1 or l.y > -0.25 or l.y < -1.2 then return end
  q.done = true
  q.out = (r_.x - l.x) / 2 + 0.13 -- half a tyre
  q.y, q.z = (l.y + r_.y) / 2, (l.z + r_.z) / 2
  q.r = clamp(stand.height + q.z, 0.2, 0.36)
  vh.log(string.format("rider: rear wheels %.2f out, %.2f ahead, %.2f up, %.2f big", q.out, q.y, q.z, q.r))
end

-- His grip on the bars, from many looks while he rides with both hands on them. The middle one
-- of each number is used, so a moment with a hand off or the bars turned doesn't count.
local looks, look_at, mounted = {}, -99, -99
local known, known_for = {}, nil -- the seat of each kind of bike he has ridden for a while
local function look_at_grip(ped, bike_axes, speed)
  if clock - look_at < 0.2 or speed < 2.5 or clock - mounted < 1.5 then return end
  look_at = clock
  local base, one = bases(ped), { crook = 0 }
  if bars.now then -- is each hand really on its grip?
    one.hold = {}
    for i, a in ipairs(ARMS) do
      one.hold[i] = sub(into(bike_axes, sub(place(ped, a.hand), past[1].p)), bars.now[i])
      bars.gap = bars.gap or {}
      bars.gap[i] = len(one.hold[i])
    end
    if bars.gap[1] > 0.17 or bars.gap[2] > 0.17 then return end
  else
    local good, crook = near_bars(ped, bike_axes, speed)
    if not good then return end
    one.crook = crook
  end
  for i, a in ipairs(ARMS) do
    local f = frame(ped, a.hand)
    local q = qaxes(f.x, f.y, f.z)
    one[i] = {}
    for _, n in ipairs(BASES) do
      local back_ = qback(base[n].q)
      one[i][n] = { p = qturn(back_, sub(f.p, base[n].p)), q = qmul(back_, q) }
    end
  end
  table.insert(looks, 1, one)
  if #looks > 60 then -- drop the most crooked one
    local worst = 1
    for i, o in ipairs(looks) do if o.crook > looks[worst].crook then worst = i end end
    table.remove(looks, worst)
  end
end
local function middle(list_, get)
  local m = {}
  for _, c in ipairs({ "x", "y", "z" }) do
    local list = {}
    for _, one in ipairs(list_) do list[#list + 1] = get(one)[c] end
    table.sort(list)
    m[c] = list[(#list + 1) // 2]
  end
  return V(m.x, m.y, m.z)
end
-- What was learned with the bars straightest on this kind of bike is kept, so one odd ride can't spoil it.
local KEPT = { "now", "root" }
local function kept_grip(key)
  local n = {}
  for v in tostring(vh.store.get(key, "")):gmatch("%S+") do n[#n + 1] = tonumber(v) end
  if #n ~= 1 + #ARMS * #KEPT * 7 then return nil end
  local k = { crook = n[1] }
  local at_ = 2
  for i = 1, #ARMS do
    k[i] = {}
    for _, b in ipairs(KEPT) do
      k[i][b] = { p = V(n[at_], n[at_ + 1], n[at_ + 2]), q = qunit({ n[at_ + 3], n[at_ + 4], n[at_ + 5], n[at_ + 6] }) }
      at_ = at_ + 7
    end
  end
  return k
end
local function keep_grip(key, k)
  local t = { string.format("%.2f", k.crook) }
  for i = 1, #ARMS do
    for _, b in ipairs(KEPT) do
      local g = k[i][b]
      t[#t + 1] = string.format("%.4f %.4f %.4f %.5f %.5f %.5f %.5f", g.p.x, g.p.y, g.p.z, g.q[1], g.q[2], g.q[3], g.q[4])
    end
  end
  vh.store.set(key, table.concat(t, " "))
end
local function settle_grip(bike)
  if bars.now then
    for i, a in ipairs(ARMS) do
      a.hold = #looks >= 3 and looks[1].hold and looks[#looks].hold and middle(looks, function(one) return one.hold[i] end) or a.hold or HAND_BACK
    end
  end
  local key = "bars_" .. string.format("%016X", vh.model_key(bike))
  local old, new = kept_grip(key), nil
  if #looks >= 4 then
    -- Turned bars take his hands with them, so the looks with the bars straightest are the true ones.
    local straight = {}
    for i, one in ipairs(looks) do straight[i] = one end
    table.sort(straight, function(a, b) return a.crook < b.crook end)
    for i = #straight, math.max(5, #straight // 3) + 1, -1 do straight[i] = nil end
    new = { crook = straight[(#straight + 1) // 2].crook }
    for i = 1, #ARMS do
      new[i] = {}
      for _, n in ipairs(BASES) do
        local m = middle(straight, function(one) return one[i][n].p end)
        local best, near = nil, 1e9
        for _, one in ipairs(straight) do
          local d = len(sub(one[i][n].p, m))
          if d < near then best, near = one[i][n].q, d end
        end
        new[i][n] = { p = m, q = best }
      end
    end
  end
  local use = new
  if old and (not new or old.crook < new.crook - 1.5) then use = old
  elseif new and new.crook < 9 then
    if old and math.abs(old.crook - new.crook) <= 1.5 then -- as good as each other: meet in the middle
      for i = 1, #ARMS do for _, b in ipairs(KEPT) do
        new[i][b] = { p = mulv(add(old[i][b].p, new[i][b].p), 0.5), q = qunit(qmul(qpart(qmul(new[i][b].q, qback(old[i][b].q)), 0.5), old[i][b].q)) }
      end end
    end
    keep_grip(key, new)
  end
  if not use then
    vh.log(string.format("rider: nothing learned about the bars yet (%d looks, %d turned down), using how he sat down", #looks, heard.no))
    return
  end
  for i, a in ipairs(ARMS) do
    a.rest = a.rest or {}
    for _, n in ipairs(BASES) do a.rest[n] = use[i][n] or use[i].now end
  end
  if LOG then
    local l, r_ = use[1].now.p, use[2].now.p
    vh.log(string.format("rider: bars from %s, %d looks, crooked by %.1f cm (kept one %.1f): left %.2f %.2f %.2f right %.2f %.2f %.2f", use == old and "before" or "this ride",
      #looks, new and new.crook or -1, old and old.crook or -1, l.x, l.y, l.z, r_.x, r_.y, r_.z))
  end
end
-- How each hand is made: which way it points, where its palm is, and how his fingers open. Seen once, on the bars.
local function look_at_hands(ped, hips, bike_axes)
  for _, a in ipairs(ARMS) do
    if not a.open then
      local h, w = shape[a.hand], frame(ped, a.hand)
      local q = qaxes(w.x, w.y, w.z)
      local along, long, chains = norm(sub(h.p, shape[a.low].p)), 0.1, {}
      along = add(add(mulv(hips.x, along.x), mulv(hips.y, along.y)), mulv(hips.z, along.z))
      local mean, n = ZERO, 0
      for i, f in ipairs(a.fingers) do
        if f.there then
          local c = { frame(ped, f[1]), frame(ped, f[2]), frame(ped, f[3]) }
          local root_, l1, l2 = sub(c[1].p, w.p), len(sub(c[2].p, c[1].p)), len(sub(c[3].p, c[2].p))
          if len(root_) > 0.04 and len(root_) < 0.16 and l1 > 0.015 and l1 < 0.08 and l2 > 0.01 and l2 < 0.06 then
            chains[#chains + 1] = { f = f, c = c, l = len(root_) + l1 + l2 * 1.9 }
            mean, n = add(mean, norm(root_)), n + 1
          end
        end
      end
      if n >= 2 then along = norm(mean) end
      -- A bar runs across his palm, so the bike's own right is across the hand.
      local across = norm(sub(bike_axes.x, mulv(along, dot(bike_axes.x, along))))
      local palm = cross(along, across)
      a.open = {}
      for _, ch in ipairs(chains) do
        long = math.max(long, ch.l)
        local want = norm(add(along, mulv(palm, 0.12))) -- not quite straight
        local before = ONE -- what the joints before this one have done to it
        local last
        for j = 1, 3 do
          local fq = qmul(before, qaxes(ch.c[j].x, ch.c[j].y, ch.c[j].z))
          local dir
          if j < 3 then
            local v = norm(sub(ch.c[j + 1].p, ch.c[j].p))
            dir = qturn(before, v)
            last = qturn(qback(fq), dir)
          else
            dir = qturn(fq, last) -- its tip isn't a bone: it points along the bone, as the one before it does
          end
          local c_ = cross(dir, want)
          local l = len(c_)
          local turn = l > 1e-5 and qexp(mulv(c_, math.min(math.atan(l, dot(dir, want)), rad(100)) / l)) or ONE
          a.open[ch.f[j]] = qmul(qback(fq), qmul(turn, fq))
          before = qmul(turn, before)
        end
      end
      a.shut = {} -- each joint as it lies round the grip, from the one before it
      for _, ch in ipairs(chains) do
        local before = q
        for j = 1, 3 do
          local fq = qaxes(ch.c[j].x, ch.c[j].y, ch.c[j].z)
          a.shut[#a.shut + 1] = { bone = ch.f[j], first = j == 1, q = qmul(qback(before), fq) }
          before = fq
        end
      end
      a.along, a.across, a.long = qturn(qback(q), along), qturn(qback(q), across), clamp(long, 0.1, 0.21)
    end
  end
end

local function measure(ped, bike, bike_axes, riding)
  if shape and not near_bars(ped, bike_axes, 0) then shape_at = clock - 2.5; return end
  local hips = frame(ped, PELVIS)
  local got = {}
  local function take(bone)
    local f = frame(ped, bone)
    got[bone] = { p = into(hips, sub(f.p, hips.p)), x = into(hips, f.x), y = into(hips, f.y), z = into(hips, f.z) }
  end
  for _, b in ipairs(spines) do take(b) end
  take(HEAD)
  take(SPINE_ROOT)
  for _, a in ipairs(ARMS) do take(a.up); take(a.low); take(a.hand) end
  shape, shape_at = got, clock
  look_at_hands(ped, hips, bike_axes)
  -- How his feet sit on the pegs, from the bike: on the ground they lie the same way.
  for _, leg in ipairs(LEGS) do
    local f = frame(ped, leg.foot)
    leg.rest = qaxes(into(bike_axes, f.x), into(bike_axes, f.y), into(bike_axes, f.z))
    -- On the peg his toes hang down. Level the sole: with it flat the toe bone is some 25
    -- degrees under the ankle.
    local toe = into(bike_axes, sub(place(ped, leg.toe), f.p))
    local l = len(toe)
    leg.ball = l > 0.08 and l < 0.3 and l or 0.155
    leg.hang = nil
    if l > 0.08 and l < 0.3 and toe.y > 0.03 then
      leg.hang = clamp(math.atan(-toe.z, toe.y) - rad(25), -rad(30), rad(60))
      leg.rest = qmul(qexp(V(leg.hang, 0, 0)), leg.rest)
    end
  end
  -- The same from his root, which stays put on the bike: the seat, and his grip on the bars.
  -- Taken from normal riding, as the game shifts him about once the front is up.
  if stand.hips and not riding then return end
  local base = bases(ped)
  local hands = {}
  for i, a in ipairs(ARMS) do
    local f = frame(ped, a.hand)
    hands[i] = { p = f.p, q = qaxes(f.x, f.y, f.z) }
  end
  stand.hips = true
  for _, n in ipairs(BASES) do
    local b, back_ = base[n], qback(base[n].q)
    for i, a in ipairs(ARMS) do
      a.rest = a.rest or {}
      a.rest[n] = { p = qturn(back_, sub(hands[i].p, b.p)), q = qmul(back_, hands[i].q) }
    end
  end
  local h = frame(ped, HEAD)
  stand.head = qaxes(into(bike_axes, h.x), into(bike_axes, h.y), into(bike_axes, h.z))
end

-- A piece of him that has been turned and moved: rot is the turn, off the shift.
local function at(m, v) return add(qturn(m.rot, v), m.off) end
local function axes(m, b) return { x = qturn(m.rot, b.x), y = qturn(m.rot, b.y), z = qturn(m.rot, b.z) } end
-- Turns it further by `turn` about the point `pivot`.
local function swing(m, turn, pivot)
  local q = qexp(turn)
  return { rot = qmul(q, m.rot), off = add(qturn(q, sub(m.off, pivot)), pivot) }
end

local function bend_spine(turn, out, m)
  m = m or { rot = ONE, off = ZERO }
  for _, bone in ipairs(spines) do
    local b = shape[bone]
    out[bone] = qexp(into(axes(m, b), turn))
    m = swing(m, turn, at(m, b.p))
  end
  return m
end

-- The arm, solved exactly: elbow and shoulder put the hand back where the game has it, and
-- the wrist keeps its grip. The game still moves the hands with the bars underneath this.
local function solve_arm(chest, arm, out)
  local up, low, hand = shape[arm.up], shape[arm.low], shape[arm.hand]
  local s, e, h, goal = at(chest, up.p), at(chest, low.p), at(chest, hand.p), hand.p
  local upper, lower, far = len(sub(e, s)), len(sub(h, e)), len(sub(goal, s))
  local want = clamp(far, math.abs(upper - lower) + 0.02, upper + lower - 0.003)
  local a, b = norm(sub(s, e)), norm(sub(h, e))
  local now = math.acos(clamp(dot(a, b), -1, 1))
  local need = math.acos(clamp((upper ^ 2 + lower ^ 2 - want ^ 2) / (2 * upper * lower), -1, 1))
  local hinge = cross(a, b)
  hinge = len(hinge) < 0.02 and qturn(chest.rot, low.z) or norm(hinge)
  local bend = mulv(hinge, need - now)
  out[arm.low] = qexp(into(axes(chest, low), bend))
  local fore = swing(chest, bend, e)
  local h2 = at(fore, hand.p)
  local from, to = norm(sub(h2, s)), norm(sub(goal, s))
  local c = cross(from, to)
  local l = len(c)
  local lift = l > 1e-7 and mulv(c, math.atan(l, dot(from, to)) / l) or ZERO
  out[arm.up] = qexp(into(axes(chest, up), lift))
  local all = swing(fore, lift, s)
  local undo = { -all.rot[1], -all.rot[2], -all.rot[3], all.rot[4] }
  out[arm.hand] = qexp(into(axes(all, hand), qlog(undo)))
  return far - (upper + lower - 0.003) -- how far short he is, when positive
end

---------------------------------------------------------------- foot down
function QUADS.high(q, t) return -q.y * sin(t) - q.z * cos(t) + q.r end
-- How high the bike's middle is over the road. The rear wheel is on it, so there is a
-- good guess to check the game's own answer against.
local function road_below(bike, tip)
  local guess = 0.68 * math.abs(sin(tip)) + 0.21 * cos(tip) + 0.33
  local q = QUADS[vh.model_key(bike)]
  if q then guess = QUADS.high(q, tip) end
  local h = vh.native("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", bike, false)
  if type(h) == "number" and math.abs(h - guess) < 0.4 then return h, "" end
  return guess, " (guessed)"
end

local BALL = 0.025       -- the joint under the ball of his foot, over the road
local SOLE = rad(25)     -- with the sole flat that joint is this far under the ankle
local HEEL = { rad(14), rad(42) } -- his heel is off the road at least and at most this much
local TOES = 0.21        -- his ankle can't be higher than this with the foot still down

-- Turns one leg so its foot is on the road beside the bike. `leg.down` is how far along
-- that is, 0 to 1. The game moves his legs about in a wheelie, so where it has them is
-- worked out as he goes: what is seen, less what was turned here.
local hip_moved -- how far his hips were moved, in the world
local function smooth(k) k = clamp(k, 0, 1); return k * k * (3 - 2 * k) end
local function solve_leg(ped, leg, hips, out, road, level, tip, dt)
  local ft, fc, ff = frame(ped, leg.thigh), frame(ped, leg.calf), frame(ped, leg.foot)
  local function q_of(f) return qaxes(into(hips, f.x), into(hips, f.y), into(hips, f.z)) end
  local qt, qc, qf = q_of(ft), q_of(fc), q_of(ff)
  local sent = leg.sent and leg.sent[1] or { ONE, ONE, ONE }
  local seen = {
    qmul(qt, qback(sent[1])),
    qmul(qmul(qback(qt), qc), qback(sent[2])),
    qmul(qmul(qback(qc), qf), qback(sent[3])),
  }
  if not leg.pose then
    leg.pose = seen
    leg.toes = qmul(qback(qf), q_of(frame(ped, leg.toe))) -- his toes from his foot
    leg.knee = into(ft, sub(fc.p, ft.p)) -- the knee from the thigh, the ankle from the shin: these never change
    leg.ankle = into(fc, sub(ff.p, fc.p))
  else
    local k = math.min(1, dt * 5)
    for i = 1, 3 do
      leg.pose[i] = qunit(qmul(qpart(qmul(seen[i], qback(leg.pose[i])), k), leg.pose[i]))
    end
  end
  local a_thigh = leg.pose[1]
  local a_calf = qmul(a_thigh, leg.pose[2])
  local a_foot = qmul(a_calf, leg.pose[3])

  -- Where the foot goes: beside him and a touch ahead, trailing lightly over the road.
  local hip = ft.p
  -- It stays there while his hips rock over it. With the bike almost upright it's wider, clear of the tail.
  local high = smooth((tip - rad(60)) / rad(25))
  local moved = hip_moved or ZERO
  local spot = add(hip, add(mulv(level.x, leg.side * (0.2 + 0.07 * high)), mulv(level.y, 0.1 - 0.06 * high)))
  spot = sub(spot, V(moved.x, moved.y, 0))
  local upper, lower = len(leg.knee), len(leg.ankle)
  local most = upper + lower - 0.012
  local flat = (spot.x - hip.x) ^ 2 + (spot.y - hip.y) ^ 2
  local reach = sqrt(math.max(0.01, most * most - flat))
  local need = hip.z - road - reach             -- how high his ankle ends up at full stretch
  local ball = leg.ball or 0.155
  local lowest, highest = BALL + ball * sin(SOLE + HEEL[1]), BALL + ball * sin(SOLE + HEEL[2])
  local ankle = clamp(need, lowest, highest)
  leg.over_by = need - moved.z - highest -- how much too high he sits, before anything is done about it
  leg.short = need - TOES                        -- over 0: he can't touch
  spot.z = road + ankle + 0.004 * (1 + sin(clock * 6.3))
  local goal = into(hips, sub(spot, hip))
  local d, far = norm(goal), clamp(len(goal), math.abs(upper - lower) + 0.02, most)

  -- Knee forward and out.
  local pole = into(hips, add(mulv(level.y, 1), mulv(level.x, leg.side * (0.45 + 0.6 * high))))
  pole = norm(sub(pole, mulv(d, dot(pole, d))))
  local ca = clamp((upper ^ 2 + far ^ 2 - lower ^ 2) / (2 * upper * far), -1, 1)
  local u2 = add(mulv(d, ca), mulv(pole, sqrt(1 - ca * ca)))
  local v2 = norm(sub(mulv(d, far), mulv(u2, upper)))
  local n2 = norm(cross(pole, d))
  local u1, v1 = norm(qturn(a_thigh, leg.knee)), norm(qturn(a_calf, leg.ankle))
  local n1 = cross(u1, v1)
  n1 = len(n1) < 0.05 and n2 or norm(n1)
  n1 = norm(sub(n1, mulv(u1, dot(n1, u1))))
  local function onto(a, n, b, m) -- turns a onto b and n onto m
    return qmul(qaxes(b, m, cross(b, m)), qback(qaxes(a, n, cross(a, n))))
  end
  local g_thigh = qmul(onto(u1, n1, u2, n2), a_thigh)
  local g_calf = qmul(onto(v1, norm(sub(n1, mulv(v1, dot(n1, v1)))), v2, n2), a_calf)
  -- On the ball of his foot: heel up, toes flat on the road, pointing out a little.
  local point = math.asin(clamp((ankle - BALL) / ball, 0, 0.95)) - SOLE
  local lie = qmul(qexp(V(0, 0, -leg.side * rad(12))), qmul(qexp(V(-point, 0, 0)), leg.rest))
  local g_foot = qmul(qaxes(into(hips, level.x), into(hips, level.y), into(hips, level.z)), lie)

  local e = leg.down * leg.down * (3 - 2 * leg.down)
  local q = {
    qpart(qmul(qback(a_thigh), g_thigh), e),
    qpart(qmul(qback(leg.pose[2]), qmul(qback(g_thigh), g_calf)), e),
    qpart(qmul(qback(leg.pose[3]), qmul(qback(g_calf), g_foot)), e),
  }
  out[leg.thigh], out[leg.calf], out[leg.foot] = q[1], q[2], q[3]
  local toes = qmul(leg.rest, leg.toes) -- as they lie with the foot flat
  out[leg.toe] = qpart(qmul(qback(toes), qmul(qexp(V(point, 0, 0)), toes)), e)
  leg.sent = leg.sent or { { ONE, ONE, ONE } }
  leg.sent[#leg.sent + 1] = q
  if #leg.sent > 2 then table.remove(leg.sent, 1) end -- what is seen is a frame or so old
  leg.over = ff.p.z - road
end

local function feet(ped, bike, hips, out, tip, lean, stick, level, dt)
  local speed = vh.native("ENTITY::GET_ENTITY_SPEED", bike) or 99
  local good = legs_ok and not stand.on and stand.e <= 0 and not drag.want and drag.e <= 0 and FOOT_DOWN > 0 and not QUADS[vh.model_key(bike)] and tip > rad(14) and tip < rad(108) and math.abs(lean) < rad(40)
  -- It has to be slow for a moment, and picks up again a bit faster, so it never flickers.
  local any = LEGS[1].down > 0 or LEGS[2].down > 0
  slow_for = (good and speed < FOOT_DOWN * (any and 1.4 or 1)) and slow_for + dt or 0
  -- The inside foot of a turn. Changing over takes a steady lean the other way.
  local to = (lean + rad(8) * stick) > rad(5) and 1 or (lean + rad(8) * stick) < -rad(5) and -1 or foot_side
  side_for = to ~= foot_side and side_for + dt or 0
  if side_for > (any and 0.5 or 0.1) then foot_side, side_for = to, 0 end

  foot_note = ""
  local road, how
  for i, leg in ipairs(LEGS) do
    local other = LEGS[3 - i]
    local want = slow_for > 0.2 and leg.side == foot_side and other.down < 0.2
      and (leg.short or 0) < (leg.down > 0 and 0.16 or 0.1)
    if leg.short and leg.down <= 0 then leg.short = leg.short - 0.05 * dt end -- try again in a while
    leg.down = clamp(leg.down + (want and 3 or -4) * dt, 0, 1)
    if leg.down > 0 then
      if not road then
        local h
        h, how = road_below(bike, tip)
        road = vh.native("ENTITY::GET_ENTITY_COORDS", bike, false).z - h
      end
      solve_leg(ped, leg, hips, out, road, level, tip, dt)
      foot_note = string.format(", %s foot down %.1f, ankle %.0f cm over the road%s", leg.name, leg.down, leg.over * 100, how)
    elseif leg.sent then
      out[leg.thigh], out[leg.calf], out[leg.foot], out[leg.toe] = ONE, ONE, ONE, ONE
      leg.sent, leg.pose = nil, nil
    end
  end
end

-- Where he looks with the camera, how far round and how far up, radians. ahead: which way the bike goes.
function FREE.look(ahead, dt)
  local L, yaw, pitch = FREE.LOOK, 0, 0
  local ok, c = pcall(vh.native, "CAM::GET_GAMEPLAY_CAM_ROT", 2)
  if ok and type(c) == "table" and type(c.x) == "number" and type(c.z) == "number" then
    local off = c.z - math.atan(-ahead.x, ahead.y)
    off = deg(math.atan(sin(off), cos(off)))
    local far = math.min(math.abs(off), L.SIDE) * clamp((L.BACK - math.abs(off)) / (L.BACK - L.AWAY), 0, 1)
    yaw = rad(off < 0 and -far or far)
    pitch = rad(clamp(deg(c.x) - L.REST, L.LOW, L.HIGH))
  end
  local k = 1 - math.exp(-L.SPEED * dt)
  L.yaw, L.pitch = (L.yaw or 0) + (yaw - (L.yaw or 0)) * k, (L.pitch or 0) + (pitch - (L.pitch or 0)) * k
  return L.yaw, L.pitch
end

---------------------------------------------------------------- standing on the seat
-- Everything here is measured from his root, which the game keeps fixed to the bike.
-- A piece is { p = place, q = which way it's turned }.
local function on(a, b) return { p = add(a.p, qturn(a.q, b.p)), q = qmul(a.q, b.q) } end -- b given from a
local function from(a, b) return { p = qturn(qback(a.q), sub(b.p, a.p)), q = qmul(qback(a.q), b.q) } end
local function mix(a, b, k) return add(a, mulv(sub(b, a), k)) end
local function qmix(a, b, k) return qunit(qmul(qpart(qmul(b, qback(a)), k), a)) end

-- An arm or a leg, bent so its end is at `goal`, with the knee or elbow towards `pole`.
-- `base` is what it hangs on, `limb` its three pieces as the game has them, each from the last.
local function solve_limb(base, limb, goal, pole, out, bones, give)
  local a1 = on(base, limb[1]); local a2 = on(a1, limb[2]); local a3 = on(a2, limb[3])
  local upper, lower = len(limb[2].p), len(limb[3].p)
  local way = sub(goal.p, a1.p)
  local d, far = norm(way), clamp(len(way), math.abs(upper - lower) + 0.02, upper + lower - 0.004)
  if give then -- a leg eases into full stretch instead of snapping straight
    local full = upper + lower
    local over = len(way) / full - (1 - give)
    if over > 0 then far = full * (1 - give + give * 0.93 * (1 - math.exp(-over / give))) end
  end
  pole = norm(sub(pole, mulv(d, dot(pole, d))))
  local ca = clamp((upper ^ 2 + far ^ 2 - lower ^ 2) / (2 * upper * far), -1, 1)
  local u2 = add(mulv(d, ca), mulv(pole, sqrt(1 - ca * ca)))
  local v2 = norm(sub(mulv(d, far), mulv(u2, upper)))
  local n2 = norm(cross(pole, d))
  local u1, v1 = norm(sub(a2.p, a1.p)), norm(sub(a3.p, a2.p))
  local n1 = cross(u1, v1)
  n1 = len(n1) < 0.05 and n2 or norm(n1)
  local function onto(a, n, b, m)
    return qmul(qaxes(b, m, cross(b, m)), qback(qaxes(a, n, cross(a, n))))
  end
  local g1 = qmul(onto(u1, norm(sub(n1, mulv(u1, dot(n1, u1)))), u2, n2), a1.q)
  local g2 = qmul(onto(v1, norm(sub(n1, mulv(v1, dot(n1, v1)))), v2, n2), a2.q)
  out[bones[1]] = qmul(qback(a1.q), g1)
  out[bones[2]] = qmul(qback(limb[2].q), qmul(qback(g1), g2))
  out[bones[3]] = qmul(qback(limb[3].q), qmul(qback(g2), goal.q))
  return len(way) - (upper + lower - 0.004)
end

-- How he stands: how high his hips are over his feet, how far ahead of them, and how far he
-- bends over, picked so that his hands reach the bars and he looks balanced.
-- bar: the bars from his feet. trunk: hips to shoulders. All in metres and radians.
local function posture(bar_ahead, bar_up, trunk, arm, leg)
  local best, b_h, b_a, b_lean = 1e9, 0.6, 0, 0.6
  for li = 0, 9 do
    local bend = rad(8 + li * 8)
    local ta, tu = trunk * sin(bend), trunk * cos(bend)
    for hi = 0, 9 do
      local h = leg * (0.93 - hi * 0.045)
      local dv = h + tu - bar_up
      local room = (arm * 0.96) ^ 2 - dv * dv
      local miss = 0
      if room < 0 then miss = math.abs(dv) - arm * 0.96; room = 0 end
      room = sqrt(room)
      local ideal = -0.35 * ta
      local a = clamp(ideal, bar_ahead - ta - room, bar_ahead - ta + room)
      local over = math.max(0, sqrt(h * h + a * a) - leg * 0.97)
      local cost = 7 * (a - ideal) ^ 2 + 1.6 * (0.9 * leg - h) ^ 2 + 0.45 * (bend - rad(25)) ^ 2 + 40 * miss ^ 2 + 40 * over ^ 2
      if cost < best then best, b_h, b_a, b_lean = cost, h, a, bend end
    end
  end
  return b_h, b_a, b_lean
end

-- A hand rolls with its whole forearm, not at the wrist: turn only the hand and a watch, which sits
-- on the forearm, is left behind. So the roll is taken out of the wrist and given to the forearm.
-- way: the hand from the forearm. held: how the hand is turned on the forearm in the game's own pose.
-- calm: how it was before the bars turned, if the roll should count from there.
local function roll_forearm(out, arm, way, held, calm)
  local h = out[arm.hand]
  if not h or len(way) < 0.05 then return 0 end
  if LOG then arm.bent = deg(len(qlog(h))) end
  local along = norm(way)
  local mine = qturn(qback(held), along) -- the same line, as the hand sees it
  local from_, line = h, mine
  if calm then from_, line = qmul(qback(calm), qmul(held, h)), qturn(qback(calm), along) end
  local roll = 2 * math.atan(from_[1] * line.x + from_[2] * line.y + from_[3] * line.z, from_[4])
  roll = roll > math.pi and roll - 2 * math.pi or roll < -math.pi and roll + 2 * math.pi or roll
  arm.roll = deg(roll)
  roll = clamp(roll, -rad(110), rad(110))
  out[arm.low] = qmul(out[arm.low] or ONE, qexp(mulv(along, roll)))
  out[arm.hand] = qmul(qexp(mulv(mine, -roll)), h)
end

-- In a wheelie his hands are on the bars, so whatever they keep still against is fixed to the bike.
local function watch_grip(ped)
  if not stand.hips then return end
  local base = bases(ped)
  stand.err = stand.err or {}
  for _, n in ipairs(BASES) do
    local b, off = base[n], 0
    for _, a in ipairs(ARMS) do off = off + len(sub(qturn(qback(b.q), sub(place(ped, a.hand), b.p)), a.rest[n].p)) / 2 end
    stand.err[n] = (stand.err[n] or off) * 0.9 + off * 0.1
  end
  stand.looked = (stand.looked or 0) + 1
  if stand.looked < 25 then return end -- a second of watching first
  stand.base = "now"
  for _, n in ipairs(BASES) do if stand.err[n] < stand.err[stand.base] - (n == "root" and 0.08 or 0.02) then stand.base = n end end
end

-- Which way does he go when he's moved? He is nudged under a centimetre back and forth for
-- a moment in a wheelie, and what that does is compared with the root's, the bike's and the
-- road's own directions. Done once and remembered.
local FRAMES = { "root", "bike", "road" }
local NUDGE, NUDGES = 0.008, 64
local function nudge(n) -- a scramble of ups and downs, held two frames, different on each axis
  local k = n // 2
  local function bit(a) return (sin(k * 12.9898 + a * 78.233) * 43758.5453) % 1 < 0.5 and NUDGE or -NUDGE end
  return V(bit(1), bit(2), bit(3))
end
local function solve3(A, B) -- A symmetric 3x3, B 3x3: A * X = B
  local m = {}
  for i = 1, 3 do m[i] = { A[i][1], A[i][2], A[i][3], B[i][1], B[i][2], B[i][3] } end
  for i = 1, 3 do
    local p = i
    for j = i + 1, 3 do if math.abs(m[j][i]) > math.abs(m[p][i]) then p = j end end
    m[i], m[p] = m[p], m[i]
    if math.abs(m[i][i]) < 1e-12 then return nil end
    for j = 1, 3 do
      if j ~= i then
        local f = m[j][i] / m[i][i]
        for c = i, 6 do m[j][c] = m[j][c] - f * m[i][c] end
      end
    end
  end
  local X = {}
  for i = 1, 3 do X[i] = { m[i][4] / m[i][i], m[i][5] / m[i][i], m[i][6] / m[i][i] } end
  return X
end
local function parts(v) return { v.x, v.y, v.z } end
local function read_probe(list, key) -- best frame, how the axes go, how late, how good
  local best
  for _, name in ipairs(FRAMES) do
    local y = {}
    for i, s in ipairs(list) do y[i] = into(s[name], s[key]) end
    for late = 0, 4 do
      local A, B, total, n = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, 0, 0
      local rows = {}
      for i = 6, #list - 1 do
        local function bend_(f) return parts(add(sub(f(i + 1), mulv(f(i), 2)), f(i - 1))) end -- slow movement drops out
        local d, v = bend_(function(j) return list[j - late].d end), bend_(function(j) return y[j] end)
        rows[#rows + 1] = { d, v }
        for a = 1, 3 do for b = 1, 3 do A[a][b] = A[a][b] + d[a] * d[b]; B[a][b] = B[a][b] + d[a] * v[b] end end
      end
      local X = solve3(A, B) -- row a: where a push along axis a sends him
      if X then
        local left = 0
        for _, row in ipairs(rows) do
          for b = 1, 3 do
            local e = row[2][b] - (row[1][1] * X[1][b] + row[1][2] * X[2][b] + row[1][3] * X[3][b])
            left, total = left + e * e, total + row[2][b] ^ 2
          end
        end
        -- Straight along that frame's own axes?
        local snap, off, used = {}, 0, {}
        for a = 1, 3 do
          local m = 1
          for b = 2, 3 do if math.abs(X[a][b]) > math.abs(X[a][m]) then m = b end end
          snap[a] = { m, X[a][m] < 0 and -1 or 1 }
          used[m] = true
          for b = 1, 3 do off = off + (X[a][b] - (b == m and snap[a][2] or 0)) ^ 2 end
        end
        off = sqrt(off / 3)
        local fine = used[1] and used[2] and used[3]
        local score = off + sqrt(left / math.max(total, 1e-12)) + (fine and 0 or 5)
        if not best or score < best.score then
          best = { frame = name, snap = snap, late = late, X = X, off = off, left = sqrt(left / math.max(total, 1e-12)), score = score, fine = fine }
        end
      end
    end
  end
  return best
end
local function map_text(m)
  local t = m.frame
  for a = 1, 3 do t = t .. " " .. (m.snap[a][2] < 0 and "-" or "+") .. ("xyz"):sub(m.snap[a][1], m.snap[a][1]) end
  return t
end
local function map_from(text)
  local f, a, b, c, l = tostring(text):match("^(%a+) ([+-][xyz]) ([+-][xyz]) ([+-][xyz]) (%d)$")
  if not f then return nil end
  local function one(t) return { ("xyz"):find(t:sub(2, 2), 1, true), t:sub(1, 1) == "-" and -1 or 1 } end
  return { frame = f, snap = { one(a), one(b), one(c) }, late = tonumber(l) }
end
-- A move in the world, as the numbers that make the game do it.
local function as_push(m, frames, v)
  local p, o = parts(into(frames[m.frame], v)), {}
  for a = 1, 3 do o[a] = p[m.snap[a][1]] * m.snap[a][2] end
  return V(o[1], o[2], o[3])
end
local function run_probe(ped, frames, move)
  probe = probe or { n = 0, list = {} }
  local r_ = frames.root
  probe.n = probe.n + 1
  probe.list[probe.n] = { root = frames.root, bike = frames.bike, road = frames.road,
    hips = sub(place(ped, PELVIS), r_.p), low = sub(place(ped, SPINE_ROOT), r_.p), d = nudge(probe.n) }
  -- What was set on frame n shows on a later one: d is stored with the frame that set it.
  if probe.n < NUDGES then
    move[PELVIS], move[SPINE_ROOT] = probe.list[probe.n].d, probe.list[probe.n].d
    return
  end
  local a, b = read_probe(probe.list, "hips"), read_probe(probe.list, "low")
  probe = nil
  vh.bone_transform_clear(ped)
  map_tries = map_tries + 1
  local good = a and b and a.fine and b.fine and a.off < 0.3 and b.off < 0.3
  if a and b then
    vh.log(string.format("rider moves: hips %s late %d (off %.2f, noise %.2f), body %s late %d (off %.2f, noise %.2f)%s",
      map_text(a), a.late, a.off, a.left, map_text(b), b.late, b.off, b.left, good and "" or ", NOT CLEAR"))
  end
  if a and b and not good then
    for n, m in pairs({ hips = a, body = b }) do
      local X = m.X
      vh.log(string.format("rider moves %s, in %s: x %.2f %.2f %.2f, y %.2f %.2f %.2f, z %.2f %.2f %.2f", n, m.frame,
        X[1][1], X[1][2], X[1][3], X[2][1], X[2][2], X[2][3], X[3][1], X[3][2], X[3][3]))
    end
  end
  if stand.flat then -- level, the road and the bike point the same way: good enough here, but a wheelie needs its own
    stand.flat_map = good and { hips = a, low = b } or nil
    map_tries = map_tries - 1
  elseif good then
    map = { hips = a, low = b }
    vh.store.set("moves", map_text(a) .. " " .. a.late .. "|" .. map_text(b) .. " " .. b.late)
  elseif map_tries >= 4 then
    stand.broken = true
    vh.log("rider: can't tell which way he moves, no standing up")
  end
end
do
  local a, b = tostring(vh.store.get("moves", "")):match("^(.-)|(.-)$")
  a, b = a and map_from(a), b and map_from(b)
  if a and b then map = { hips = a, low = b } end
end

-- An ankle's height over the seat, a bit behind where he sits, seen from his root.
local function stand_spot(bx, by, bz, bike)
  local high = SEAT_HEIGHT[vh.model_key(bike)]
  local seat = high and high - stand.height or clamp(stand.sit.z - 0.39, 0.68 - stand.height, 0.98 - stand.height)
  stand.seat = seat
  -- His root is fixed to the bike and is seen at the same moment as the rest of him, so his feet can't slide with speed.
  return add(sub(stand.sit.root, mulv(bx, stand.sit.x)), add(mulv(by, -0.1), mulv(bz, seat + 0.1 + SEAT - stand.sit.z)))
end

local BEND_FREE, BEND_MORE = rad(10), rad(12) -- how far a wrist bends freely, and how much more at the very most
-- One arm to its grip on the bars (arm_.grip). His hand may turn round the grip, and his wrist stays about straight.
local function hold_bar(g_chest, arm_, pole, bx, o)
  local l = arm_.limb
  -- A wrist only bends so far. Past that his palm stays on the bar and his hand tilts instead, or a
  -- watch, which sits on the end of the forearm, ends up beside his wrist.
  local palm = mulv(norm(qturn(qback(l[3].q), l[3].p)), 0.08)
  local held = add(arm_.grip.p, qturn(arm_.grip.q, palm))
  local goal, short = arm_.grip, nil
  -- A hand turns freely round a grip: as the bike comes up it rolls back, and the wrist stays about straight.
  local reach_ = norm(palm)
  for _ = 1, 3 do
    solve_limb(g_chest, l, goal, pole, o, { arm_.up, arm_.low, arm_.hand })
    local elbow_ = on(on(g_chest, { p = l[1].p, q = qmul(l[1].q, o[arm_.up]) }), l[2]).p
    local want_, have_ = norm(sub(goal.p, elbow_)), qturn(goal.q, reach_)
    local a_ = sub(have_, mulv(bx, dot(have_, bx)))
    local b_ = sub(want_, mulv(bx, dot(want_, bx)))
    if len(a_) < 0.15 or len(b_) < 0.15 then break end
    local turn_ = math.atan(dot(cross(a_, b_), bx), dot(a_, b_))
    local g_q = qunit(qmul(qexp(mulv(bx, turn_)), goal.q))
    goal = { p = sub(held, qturn(g_q, palm)), q = g_q }
    if math.abs(turn_) < rad(1) then break end
  end
  local rolled = goal
  for pass = 1, 4 do
    short = solve_limb(g_chest, l, goal, pole, o, { arm_.up, arm_.low, arm_.hand })
    if pass == 4 then break end
    local along = norm(palm)
    local q = qmul(qback(goal.q), rolled.q) -- from where it is now to where it would like to be
    local h_ = qmul(o[arm_.hand], q)
    local w_ = 2 * math.atan(h_[1] * along.x + h_[2] * along.y + h_[3] * along.z, h_[4])
    local tw = qexp(mulv(along, w_))
    local sw = qmul(qback(tw), h_)
    if sw[4] < 0 then sw = { -sw[1], -sw[2], -sw[3], -sw[4] } end
    local s_ = len(qlog(sw))
    if pass == 1 then arm_.bend = deg(s_) end
    if s_ < BEND_FREE then break end
    local s2 = BEND_FREE + BEND_MORE * (1 - math.exp(-(s_ - BEND_FREE) / BEND_MORE))
    local fore = on(on(g_chest, { p = l[1].p, q = qmul(l[1].q, o[arm_.up]) }), { p = l[2].p, q = qmul(l[2].q, o[arm_.low]) })
    local g_q = qunit(qmul(qmul(fore.q, l[3].q), qmul(tw, qpart(sw, s2 / s_))))
    goal = { p = sub(held, qturn(g_q, palm)), q = g_q }
  end
  return goal, short
end

-- What the game has a bone doing, followed closely: p and q are where it is about to be, rp and rq how it was at the start, near enough.
local limbs = {}
for _, a in ipairs(ARMS) do limbs[a.up], limbs[a.low], limbs[a.hand] = true, true, true end
for _, l in ipairs(LEGS) do limbs[l.thigh], limbs[l.calf], limbs[l.foot] = true, true, true end
local function follow(est, bone, r, dt)
  local e = est[bone]
  if not e then
    est[bone] = { p = r.p, q = r.q, sp = r.p, sq = r.q, vp = ZERO, vq = ZERO, rp = r.p, rq = r.q }
    return est[bone]
  end
  local a, b = 0.6, 0.15 / math.max(dt, 0.002)
  if limbs[bone] then a, b = 0.5, 0 end -- gentler: these turn a lot more
  if is_still() then a, b, e.vp, e.vq = math.min(0.5, dt * 10), 0, ZERO, ZERO end -- nothing to follow
  local p, q = add(e.sp, mulv(e.vp, dt)), qmul(e.sq, qexp(mulv(e.vq, dt)))
  local off, turn = sub(r.p, p), qlog(qmul(qback(q), r.q))
  e.sp, e.sq = add(p, mulv(off, a)), qunit(qmul(q, qexp(mulv(turn, a))))
  e.vp, e.vq = add(e.vp, mulv(off, b)), add(e.vq, mulv(turn, b))
  if len(e.vp) > 1.5 then e.vp = mulv(e.vp, 1.5 / len(e.vp)) end
  if len(e.vq) > 8 then e.vq = mulv(e.vq, 8 / len(e.vq)) end
  e.p, e.q = add(e.sp, mulv(e.vp, dt)), qunit(qmul(e.sq, qexp(mulv(e.vq, dt))))
  local k = math.min(1, dt * 0.02)
  e.rp, e.rq = mix(e.rp, r.p, k), qmix(e.rq, r.q, k)
  return e
end
-- That bone held still: 0 as the game has it, 1 as it is on average.
local function held(est, bone, k)
  local e = est[bone]
  return { p = mix(e.p, e.rp, k), q = qmix(e.q, e.rq, k) }
end

local function long_(est, a, b) return len(est[a].rp) + len(est[b].rp) end -- how long an arm or a leg is

local function stand_up(ped, bike, out, move, level, bike_axes, frames, tip, dt)
  local root = frame(ped, ROOT)
  local function see(bone)
    local f = frame(ped, bone)
    return { p = into(root, sub(f.p, root.p)), q = qaxes(into(root, f.x), into(root, f.y), into(root, f.z)) }
  end
  -- What the game has him doing: what is seen, less what was set here.
  local est, first = stand.est, stand.est == nil
  if first then est = {}; stand.est = est end
  local k = first and 1 or math.min(1, dt * 6)
  local flat = stand.flat -- on two wheels, no hands
  local moves = map or stand.flat_map
  local late = math.max(1, moves.hips.late)
  local was, moved = turns[late] or {}, shifts[late] or {}
  local function learn(bone, parent, now)
    local r = from(parent, now)
    if was[bone] then r.q = qmul(r.q, qback(was[bone])) end
    if moved[bone] then r.p = sub(r.p, moved[bone]) end
    return follow(est, bone, r, dt)
  end
  local still = { p = ZERO, q = ONE }
  local hips, low = see(PELVIS), see(SPINE_ROOT)
  learn(PELVIS, still, hips); learn(SPINE_ROOT, still, low)
  -- The game keeps him moving about on the bike. That is taken out as he gets up.
  local calm = smooth(stand.e / 0.95)
  local hips0, low0 = held(est, PELVIS, calm), held(est, SPINE_ROOT, calm)
  local top = spines[#spines]
  local chest, at_ = nil, low
  local own = { p = ZERO, q = ONE } -- his back as it is on average, from its lowest bone
  for _, b in ipairs(spines) do
    chest = see(b)
    learn(b, at_, chest)
    at_, own = chest, on(own, held(est, b, 1))
  end
  local c = from(low, chest) -- his spine as it is, with whatever bend is on it
  stand.chest = first and c or { p = mix(stand.chest.p, c.p, k), q = qmix(stand.chest.q, c.q, k) }
  local seen_chest = stand.chest
  stand.chest = { p = mix(seen_chest.p, own.p, calm), q = qmix(seen_chest.q, own.q, calm) }
  local function limb(parent, a, b, d)
    local fa, fb, fd = see(a), see(b), see(d)
    return { learn(a, parent, fa), learn(b, fa, fb), learn(d, fb, fd) }
  end

  local X, Y, Z = into(root, level.x), into(root, level.y), into(root, level.z)
  local bx, by, bz = into(root, bike_axes.x), into(root, bike_axes.y), into(root, bike_axes.z)
  for _, a in ipairs(ARMS) do a.limb = limb(chest, a.up, a.low, a.hand) end
  for _, l in ipairs(LEGS) do
    l.limb = limb(hips, l.thigh, l.calf, l.foot)
    l.held = { held(est, l.thigh, calm), held(est, l.calf, calm), held(est, l.foot, calm) }
  end

  -- Where the seat and bars are, from whatever is fixed to the bike.
  for _, a in ipairs(ARMS) do a.grip = a.rest.root end
  if bars.now then -- the grips are known: nothing to work out
    for i, a in ipairs(ARMS) do
      local v = add(bars.now[i], a.hold or HAND_BACK)
      local w_ = add(past[1].p, add(add(mulv(bike_axes.x, v.x), mulv(bike_axes.y, v.y)), mulv(bike_axes.z, v.z)))
      a.grip = { p = into(root, sub(w_, root.p)), q = a.grip.q }
    end
  end

  -- His feet on the seat, towards the back of it, and the bars.
  local seat = stand_spot(bx, by, bz, bike) -- an ankle's height over it
  local chest0 = on(low0, stand.chest)
  local shoulders = mulv(add(on(chest0, ARMS[1].limb[1]).p, on(chest0, ARMS[2].limb[1]).p), 0.5)
  local trunk = sub(shoulders, hips0.p)
  local bars = sub(mulv(add(ARMS[1].grip.p, ARMS[2].grip.p), 0.5), seat)
  local tall = sqrt(dot(trunk, Y) ^ 2 + dot(trunk, Z) ^ 2)
  local arm, leg = long_(est, ARMS[1].low, ARMS[1].hand), long_(est, LEGS[1].calf, LEGS[1].foot)
  -- Shoulders and grips are further out than his middle: take that off the arm's reach.
  local wide = 0
  for _, a_ in ipairs(ARMS) do wide = math.max(wide, math.abs(dot(sub(a_.grip.p, on(chest0, a_.limb[1]).p), X))) end
  local h, a, bend = posture(dot(bars, Y), dot(bars, Z), tall, sqrt(math.max(0.04, arm * arm - wide * wide)), leg)
  if flat then -- nothing to reach for: upright, his weight over his feet
    bend = rad(ON_FLAT.BEND) + back.v
    local top_ = mulv(add(LEGS[1].limb[1].p, LEGS[2].limb[1].p), 0.5) -- where his legs start, from his hips
    top_ = qturn(qexp(mulv(X, math.atan(dot(trunk, Y), dot(trunk, Z)) - bend)), qturn(hips0.q, top_))
    h, a = leg * ON_FLAT.LEGS - dot(top_, Z), -0.45 * tall * sin(bend)
  end
  -- Keeping his balance: his hips drift, his shoulders go a little the other way and his arms make up for both. In a turn his
  -- weight goes to the inside. Only with his hands off, on two wheels. Nothing of this in a wheelie or stoppie.
  local sway, into_ = flat and stand.free * smooth(stand.e / 0.95) * ON_FLAT.SWAY or 0, flat and stand.free * stand.turn.v * ON_FLAT.WEIGHT or 0
  local function wave(n) return ON_FLAT.wave(stand.time or 0, n) * sway end
  local drift = flat and wave(1) or 0
  local fit = stand.fit
  if fit then
    -- Eased twice, so a new best pose is slid into and never stepped into.
    local f, g = math.min(1, dt * (stand.e >= 1 and 3.5 or 7)), fit.next
    g.h, g.a, g.bend = g.h + (h - g.h) * f, g.a + (a - g.a) * f, g.bend + (bend - g.bend) * f
    fit.h, fit.a, fit.bend = fit.h + (g.h - fit.h) * f, fit.a + (g.a - fit.a) * f, fit.bend + (g.bend - fit.bend) * f
  else
    fit = { h = h, a = a, bend = bend, next = { h = h, a = a, bend = bend } }
    stand.fit = fit
  end

  -- Up off the seat first, then one foot after the other.
  local e = stand.e
  local rise = smooth(e / 0.95)
  local spot = add(seat, add(mulv(Z, fit.h), mulv(Y, fit.a)))
  local lean_now = math.atan(dot(trunk, Y), dot(trunk, Z))
  local over = (fit.bend - lean_now) * rise
  local tilt = side.v * 0.7 * rise -- into the turn; no balancing in a trick
  -- On two wheels side.v is how far all of him leans, from his feet up. Sitting he already leans with the bike.
  if flat then tilt = (side.v - math.asin(clamp(-dot(bx, Z), -1, 1))) * rise end
  local turn = qmul(qexp(mulv(Y, tilt)), qexp(mulv(X, -over)))
  if flat then spot = add(spot, add(mulv(X, fit.h * sin(side.v)), mulv(Z, fit.h * (cos(side.v) - 1)))) end
  if flat then spot = add(spot, add(mulv(X, 0.022 * drift + 0.02 * into_), add(mulv(Y, 0.014 * wave(2)), mulv(Z, 0.008 * wave(3) - 0.012 * (math.abs(into_) + sway))))) end
  local at_hips = add(mix(hips0.p, spot, rise), mulv(X, flat and 0 or tilt * 0.25))
  local g_hips = { p = at_hips, q = qmul(turn, hips0.q) }
  local g_low = { p = add(at_hips, qturn(turn, sub(low0.p, hips0.p))), q = qmul(turn, low0.q) }
  -- That was worked out for the middle of his shoulders. One is always a bit further off, and he
  -- sways, so now each arm is checked by itself and he moves over until both hands reach.
  local g_chest = on(g_low, stand.chest)
  local bends = {}
  if flat then -- his shoulders lean against his hips and turn into the bend, a bit in each bone of his back
    local v = add(mulv(Y, rad(-2.2) * drift + rad(0.8) * wave(4) + rad(2) * into_), add(mulv(X, rad(1.4) * wave(5)), mulv(Z, rad(1.8) * wave(6) - rad(9) * into_)))
    local bit, was_, now_ = qexp(mulv(v, 1 / math.max(1, #spines))), g_low, g_low
    for _, b in ipairs(spines) do
      was_, now_ = on(was_, held(est, b, 1)), on(now_, held(est, b, 1))
      bends[b] = qmul(qback(now_.q), qmul(bit, now_.q))
      now_ = { p = now_.p, q = qmul(bit, now_.q) }
    end
    g_chest = on(now_, from(was_, g_chest))
  end
  local shift = ZERO
  for _ = 1, 8 do
    for _, l in ipairs(LEGS) do -- his feet stay on the seat
      local way = sub(add(seat, mulv(bx, l.side * 0.08)), add(on(g_hips, l.limb[1]).p, shift))
      shift = add(shift, mulv(norm(way), math.max(0, len(way) - leg * 0.985)))
    end
    for _, a_ in ipairs(ARMS) do -- last, so the hands win
      local way = sub(a_.grip.p, add(on(g_chest, a_.limb[1]).p, shift))
      shift = add(shift, mulv(norm(way), math.max(0, len(way) - arm * 0.97) * (1 - stand.free)))
    end
  end
  local far_ = len(shift)
  if far_ > 0.25 then shift = mulv(shift, 0.25 / far_) end
  shift = mulv(shift, rise)
  stand.shift = len(shift)
  for _, g in ipairs({ g_hips, g_low, g_chest }) do g.p = add(g.p, shift) end
  local sent = {}
  local function lift(bone, to, home, m)
    local v = sub(to, home)
    sent[bone] = v
    local world = add(add(mulv(root.x, v.x), mulv(root.y, v.y)), mulv(root.z, v.z))
    local p = as_push(m, frames, world)
    move[bone] = V(clamp(p.x, -0.98, 0.98), clamp(p.y, -0.98, 0.98), clamp(p.z, -0.98, 0.98))
  end
  lift(PELVIS, g_hips.p, est[PELVIS].p, moves.hips)
  lift(SPINE_ROOT, g_low.p, est[SPINE_ROOT].p, moves.low)
  out[PELVIS], out[SPINE_ROOT] = qmul(qback(est[PELVIS].q), g_hips.q), qmul(qback(est[SPINE_ROOT].q), g_low.q)
  for _, b in ipairs(spines) do out[b] = qmul(qmul(qback(est[b].q), held(est, b, rise).q), qpart(out[b] or ONE, 1 - rise)) end
  for b, q in pairs(bends) do out[b] = qmul(out[b], q) end

  -- Arms: hands stay where they hold the bars.
  stand.grip_off = 0
  if e >= 1 then
    stand.hands = {}
    for i, a_ in ipairs(ARMS) do stand.hands[i] = len(sub(see(a_.hand).p, a_.aim or a_.grip.p)) * 100 end
  end
  local blend = clamp(e * 6, 0, 1)
  stand.arms = -1
  for i, arm_ in ipairs(ARMS) do
    local o, l = {}, arm_.limb
    local s0 = on(chest0, l[1]); local e0 = on(s0, l[2]); local h0 = on(e0, l[3])
    stand.grip_off = math.max(stand.grip_off, len(sub(h0.p, arm_.grip.p)))
    local line = norm(sub(h0.p, s0.p))
    local elbow = sub(e0.p, s0.p)
    elbow = norm(sub(elbow, mulv(line, dot(elbow, line))))
    local out_ = i == 1 and -1 or 1
    local pole = norm(mix(elbow, norm(add(mulv(X, out_ * 0.9), add(mulv(Y, -0.35), mulv(Z, 0.1)))), rise))
    local goal, short = hold_bar(g_chest, arm_, pole, bx, o)
    arm_.aim = goal.p
    stand.arms = math.max(stand.arms, short)
    if stand.free > 0 then -- hanging out to the side for balance, higher on the side he leans away from
      local function body(v) return qturn(qexp(mulv(Y, side.v)), add(add(mulv(X, out_ * v.x), mulv(Y, v.y)), mulv(Z, v.z))) end
      -- Each arm has a drift of its own, and both lift against the way his hips go. In a turn the outer one comes up and
      -- ahead and the inner one goes down and back, like pulling the bike round with his weight.
      local wide_ = rad(ON_FLAT.ARMS_OUT) - out_ * side.v * 0.25 + rad(6) * wave(10 + i) - out_ * rad(5) * drift + rad(out_ * into_ < 0 and 13 or 1) * math.abs(into_)
      local ahead_ = rad(ON_FLAT.ARMS_AHEAD) + rad(7) * wave(12 + i) - out_ * rad(9) * into_
      local bent_ = rad(ON_FLAT.ELBOWS) + rad(9) * wave(14 + i) + out_ * rad(9) * into_
      local s1 = on(g_chest, l[1]).p
      local function down(turned) return V(sin(wide_), cos(wide_) * sin(turned), -cos(wide_) * cos(turned)) end
      local u_, f_ = body(down(ahead_ - bent_ * 0.35)), body(down(ahead_ + bent_ * 0.65))
      local e1 = add(s1, mulv(u_, len(l[2].p)))
      local w1 = add(e1, mulv(f_, len(l[3].p)))
      local q1
      if arm_.along then -- his palm faces down and in
        local palm_ = body(V(-cos(wide_), -0.3, -sin(wide_)))
        palm_ = norm(sub(palm_, mulv(f_, dot(palm_, f_))))
        local x1 = cross(palm_, f_)
        q1 = qmul(qaxes(f_, x1, cross(f_, x1)), qback(qaxes(arm_.along, arm_.across, cross(arm_.along, arm_.across))))
      else
        q1 = on(g_chest, on(l[1], on(l[2], l[3]))).q
      end
      local mine = {}
      solve_limb(g_chest, l, { p = w1, q = q1 }, sub(e1, mix(s1, w1, 0.5)), mine, { arm_.up, arm_.low, arm_.hand })
      for bone, q in pairs(mine) do o[bone] = qmix(o[bone], q, stand.free) end
      for bone, q in pairs(arm_.open or {}) do out[bone] = qpart(q, ON_FLAT.FINGERS * stand.free) end
    end
    for bone, q in pairs(o) do out[bone] = qmix(out[bone] or ONE, q, blend) end
    arm_.on_low = { way = l[3].p, held = l[3].q }
  end

  -- Legs: from the pegs onto the seat, left then right, each lifted clear on the way.
  for i, l in ipairs(LEGS) do
    local t0 = on(hips0, l.held[1]); local k0 = on(t0, l.held[2]); local f0 = on(k0, l.held[3])
    local go = smooth((e - (i == 1 and 0.12 or 0.4)) / 0.45)
    local line = norm(sub(f0.p, t0.p))
    local knee = sub(k0.p, t0.p)
    knee = norm(sub(knee, mulv(line, dot(knee, line))))
    local there = add(seat, mulv(bx, l.side * 0.08))
    local arc = math.sin(math.pi * go)
    local p_ = add(mix(f0.p, there, go), add(mulv(bz, 0.1 * arc), mulv(bx, l.side * 0.12 * arc)))
    -- The seat slopes: his feet follow it as far as ankles go, toes out a little.
    local slope = clamp(tip, 0, rad(58)) * 0.95
    local lie = qmul(flat and qaxes(bx, by, bz) or qaxes(X, Y, Z), qmul(qexp(V(flat and 0 or slope, 0, 0)), qmul(qexp(V(0, 0, -l.side * rad(14))), l.rest)))
    local pole = norm(mix(knee, norm(add(mulv(Y, 1), add(mulv(X, l.side * 0.45), mulv(Z, 0.2)))), math.max(rise * 0.6, go)))
    if go >= 1 then
      local o_ = sub(see(l.foot).p, there)
      stand.feet = V(dot(o_, bx) * 100, dot(o_, by) * 100, dot(o_, bz) * 100)
    end
    solve_limb(g_hips, l.limb, { p = p_, q = qmix(f0.q, lie, go) }, pole, out, { l.thigh, l.calf, l.foot }, 0.07)
  end

  -- Eyes on the road ahead.
  local head = learn(HEAD, chest, see(HEAD))
  local straight = qmul(qaxes(X, Y, Z), qmul(qexp(V(0, 0, look.v)), stand.head))
  local neck = qlog(qmul(qback(on(g_chest, head).q), straight))
  local far = len(neck)
  if far > rad(55) then neck = mulv(neck, rad(55) / far) end
  out[HEAD] = qmix(out[HEAD] or ONE, qexp(neck), rise)

  -- Did he go where he was sent? If not, this isn't safe to use on him.
  local want = moved[PELVIS]
  local aims = stand.aims
  if first then aims = {}; stand.aims = aims end
  stand.miss = aims[late] and len(sub(hips.p, aims[late])) or 0
  table.insert(aims, 1, g_hips.p)
  aims[6] = nil
  if first then stand.sat = hips.p end
  stand.off = (e > 0.3 and stand.miss > 0.35) and stand.off + dt or 0
  stand.up_by = len(sub(hips.p, stand.sat))
  if stand.off > 0.6 then
    vh.log(string.format("rider: standing up went wrong (hips %.0f cm from where they should be)", stand.miss * 100))
    local function say(v) return v and string.format("%.2f %.2f %.2f", v.x, v.y, v.z) or "-" end
    vh.log("rider: hips " .. say(hips.p) .. " sat " .. say(stand.sat) .. " sent " .. say(want) .. " aim " .. say(spot) .. " base " .. tostring(stand.base))
    stand.failed = true
    if flat then -- says nothing about how he stands in a wheelie
      stand.flat_fails, stand.flat_map = (stand.flat_fails or 0) + 1, nil
      return sent
    end
    stand.fails = (stand.fails or 0) + 1
    if stand.fails >= 4 then stand.broken = true end
    if stand.fails % 2 == 0 then map, map_tries = nil, 0; vh.store.set("moves", "") end -- measure again
  end
  return sent
end

---------------------------------------------------------------- moving his hips
-- Where the game has his hips and legs, from his root: what is seen, less what was set here.
local function game_pose(ped)
  local root = frame(ped, ROOT)
  local est, first = hip.est, hip.est == nil
  if first then est = {}; hip.est = est end
  hip.root = { p = root.p, q = qaxes(root.x, root.y, root.z) }
  local was, moved = turns[math.max(1, map.hips.late)] or {}, shifts[math.max(1, map.hips.late)] or {}
  local function see(bone)
    local f = frame(ped, bone)
    return { p = into(root, sub(f.p, root.p)), q = qaxes(into(root, f.x), into(root, f.y), into(root, f.z)) }
  end
  local function learn(bone, parent, now)
    local n = from(parent, now)
    if was[bone] then n.q = qmul(n.q, qback(was[bone])) end
    if moved[bone] then n.p = sub(n.p, moved[bone]) end
    local e = est[bone]
    if not e then est[bone] = n; return end
    e.p, e.q = mix(e.p, n.p, hip.k), qmix(e.q, n.q, hip.k)
  end
  local still = { p = ZERO, q = ONE }
  local hips = see(PELVIS)
  learn(PELVIS, still, hips)
  learn(SPINE_ROOT, still, see(SPINE_ROOT))
  for _, l in ipairs(LEGS) do
    local a, b, c = see(l.thigh), see(l.calf), see(l.foot)
    learn(l.thigh, hips, a); learn(l.calf, a, b); learn(l.foot, b, c)
  end
end

-- Moves and turns his hips, and bends his legs so that his feet stay on the pegs.
-- `shift` and `turn` are in the world.
local function set_hips(shift, turn, bike_axes, frames, out, move, sent)
  local est, root = hip.est, hip.root
  local function here(v) return qturn(qback(root.q), v) end
  local d, q = here(shift), qexp(here(turn))
  local hips0, low0 = est[PELVIS], est[SPINE_ROOT]
  local g_hips = { p = add(hips0.p, d), q = qmul(q, hips0.q) }
  local low = add(g_hips.p, qturn(q, sub(low0.p, hips0.p)))
  local function lift(bone, v, m)
    sent[bone] = v
    move[bone] = as_push(m, frames, qturn(root.q, v))
  end
  lift(PELVIS, d, map.hips)
  lift(SPINE_ROOT, sub(low, low0.p), map.low)
  out[PELVIS], out[SPINE_ROOT] = qmul(qback(hips0.q), g_hips.q), qmul(qback(low0.q), qmul(q, low0.q))
  for _, l in ipairs(LEGS) do
    local limb = { est[l.thigh], est[l.calf], est[l.foot] }
    local t0 = on(hips0, limb[1]); local k0 = on(t0, limb[2]); local f0 = on(k0, limb[3])
    local line = norm(sub(f0.p, t0.p))
    local knee = sub(k0.p, t0.p)
    knee = sub(knee, mulv(line, dot(knee, line)))
    if len(knee) < 0.02 then knee = here(bike_axes.y) end
    local pole = knee
    local mine = {}
    solve_limb(g_hips, limb, f0, pole, mine, { 1, 2, 3 })
    -- A foot that is going down to the road takes over from this bit by bit.
    local e = l.down * l.down * (3 - 2 * l.down)
    for n, bone in ipairs({ l.thigh, l.calf, l.foot }) do
      local final = mine[n]
      if l.down > 0 then final = qmul(qpart(final, 1 - e), out[bone] or ONE); l.sent[#l.sent][n] = final end
      out[bone] = final
    end
  end
end

---------------------------------------------------------------- dragging a hand
-- The same buttons as in BikeLifeTricks.luau, which locks the camera and shows the popup: hold RB, push the right
-- stick back. The two scripts can't talk to each other, so the rules here and there have to stay the same.
local function drag_buttons(pad, tip, up, dt)
  -- One push, one trick. The stick counts even if it was on its way before the button was down.
  local x, y = pad.rx or 0, pad.ry or 0
  local far = sqrt(x * x + y * y)
  local after = drag.near > 0 and drag.tank -- the high chair can start
  local high = up and tip > rad(SIT.FRONT)
  local push = (high or after and drag.up ~= "chair") and pad.rb and far > 0.65 and drag.ready
  if push then drag.ready = false end
  if not up and drag.up ~= "chair" then drag.on, drag.two, drag.was_down, drag.low, drag.up = false, false, false, 0, false end
  if not DRAG or stand.on or not (up or after or drag.on) then
    drag.on, drag.two, drag.was_down, drag.low, drag.up, drag.wait = false, false, false, 0, false, nil
    return
  end
  if drag.wait then drag.wait = drag.wait + dt end
  if drag.out then drag.on, drag.two, drag.was_down, drag.low, drag.up = false, false, false, 0, false end -- a click of R3
  -- way: false the hand drag, or the name of the one it is
  local function start(way)
    if not high and way ~= "chair" then return end
    if way == false and drag.on and not drag.up then
      drag.two = true
    elseif not (drag.on and drag.up == way) and (not SIT[way] or drag.seats) then
      drag.on, drag.up = true, way
      drag.two, drag.was_down, drag.low = false, false, 0
    end
  end
  if push then
    local upright_ = math.abs(y) >= math.abs(x)
    if upright_ and y > 0 and drag.on and not drag.up and drag.two then -- from two hands down to one
      drag.two, drag.wait = false, nil
      vh.log("rider: two hand drag, back to one hand")
    elseif upright_ and y > 0 and drag.tank then -- once or twice? That shows in a moment
      if drag.wait then drag.wait = nil; start("chair") else drag.wait = 0 end
    else
      drag.wait = nil
      if upright_ then start(y > 0 and "free") else start(x < 0 and "side" or "kneel") end
    end
  end
  if drag.wait and drag.wait >= SIT.TWICE then drag.wait = nil; start("free") end
  if drag.on and drag.up == "chair" then drag.was_down, drag.low = true, 0; return end -- the front coming down doesn't end that one
  if tip > rad(drag.up and FREE.FROM or DRAG_FROM) then drag.was_down = drag.on end
  drag.low = drag.on and drag.was_down and tip < rad(drag.up and FREE.TO or DRAG_TO) and drag.low + dt or 0
  if drag.low > 0.3 then drag.on, drag.two, drag.was_down, drag.low, drag.up = false, false, false, 0, false end
end

-- The bars go over to one side and stay there, so that the grip he hangs from comes back to him. The front wheel
-- is off the road then. Seen in the game: + brings the left grip back, - the right one. They stay like that with both hands down.
local function turn_bars(bike, dt)
  local goal = drag.e > 0.12 and drag.want and not drag.free and BARS * drag.side or 0
  local straight = (stand.e > 0 or drag.e > 0 and SIT[drag.free]) and weight >= 1 and drag.lifted -- his hands stay on them
  if drag.lock == 0 and goal == 0 and not straight then return end
  local step = (goal == 0 and 5 or 2.2) * dt
  drag.lock = drag.lock + clamp(goal - drag.lock, -step, step)
  vh.native("VEHICLE::SET_VEHICLE_STEER_BIAS", bike, drag.lock)
end

-- For the log: does this bike have a part that turns with the bars, and what does it say?
local function bar_part(bike)
  local ok, n = pcall(vh.native, "ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", bike, 0xAE29F7F3) -- handlebars
  if not ok or type(n) ~= "number" or n < 0 then return "none" end
  local ok2, v = pcall(vh.native, "ENTITY::VI_GET_LOCAL_ROTATION_OF_ENTITY_BONE", bike, n, false, 2)
  if not ok2 or not v or not v.x then return "there, no answer" end
  return string.format("%.0f %.0f %.0f", v.x, v.y, v.z)
end

-- How good a way to sit and lean is, lower is better. All seen from the bike (right, ahead, up along the bike), the
-- side he drags on taken as right. w: how far he has slid back, how far over to that side, how far his back is off
-- the tank (degrees), how far he leans out to the side (degrees), how far his chest is turned out (degrees).
local function lying(c, w)
  local back_, out_, open, lean, twist = w[1], w[2], rad(w[3]), rad(w[4]), rad(w[5])
  local hx, hy, hz = out_, c.sy - back_, c.sz + 0.1 * back_
  local cl = cos(lean)
  local tx, ty, tz = sin(lean), cl * cos(open), cl * sin(open)
  -- across his shoulders, towards the hand that drags
  local n = sqrt(math.max(1e-6, 1 - tx * tx))
  local ax, ay, az = n, -tx * ty / n, -tx * tz / n
  local ox, oy, oz = ty * az - tz * ay, tz * ax - tx * az, tx * ay - ty * ax -- his front
  if oz > 0 then ox, oy, oz = -ox, -oy, -oz end -- his back: out from the bike is the other way
  local ct, st = cos(twist), sin(twist)
  local rx, ry, rz = ax * ct - ox * st, ay * ct - oy * st, az * ct - oz * st
  local mx, my, mz = hx + tx * c.body, hy + ty * c.body, hz + tz * c.body
  local h = c.wide / 2
  local ux, uy, uz = mx - rx * h, my - ry * h, mz - rz * h -- the shoulder of the arm that holds on
  local dx, dy, dz = mx + rx * h, my + ry * h, mz + rz * h -- the one that goes down
  local function high(x, y, z) return x * c.zx + y * c.zy + z * c.zz + c.o end
  local cost = 0
  local function over(v, k) if v > 0 then cost = cost + k * v * v end end
  if not c.two then over(sqrt((c.gx - ux) ^ 2 + (c.gy - uy) ^ 2 + (c.gz - uz) ^ 2) - c.arm * 0.96, 120) end
  local miss = high(dx, dy, dz) + c.under - c.reach
  -- With the bike low his hand can't get down there whatever he does: then that doesn't get to say how he lies.
  local far = c.far or 1
  over(math.min(miss, far), 100); cost = cost + 1.5 * math.max(0, miss - far); over(-miss - 0.12, 6)
  over(0.3 - high(hx, hy, hz), 40)
  over(0.32 - high(hx + tx * c.body * 1.5, hy + ty * c.body * 1.5, hz + tz * c.body * 1.5), 30)
  for i = 1, 2 do -- his legs
    local p, x = c.peg[i], i == 1 and hx - 0.09 or hx + 0.09
    over(sqrt((p.x - x) ^ 2 + (p.y - hy) ^ 2 + (p.z - hz) ^ 2) - c.leg * 0.94, 40)
  end
  -- Out of the bike: over it, or clear of its side.
  local function clear(x, y, z, thick) over(math.min(0.17 + thick - math.abs(x), c.sz - 0.04 + thick * 0.6 - z), 40) end
  clear(ux, uy, uz, 0.06); clear(dx, dy, dz, 0.08); clear(mx, my, mz, 0.12)
  -- The arm that goes down has the tail and the wheel beside it.
  local bx_, by_, bz_ = dx - c.zx * c.reach * 0.6, dy - c.zy * c.reach * 0.6, dz - c.zz * c.reach * 0.6
  over(math.min(0.3 - bx_, c.sz + 0.14 - bz_), 30)
  local q = c.quad
  if q then -- a quad's wheels stick out as well: behind them or outside them, from his shoulder to his hand
    for i = 0, 4 do
      local k = c.reach * i / 4
      local ax_, ay_, az_ = dx - c.zx * k, dy - c.zy * k, dz - c.zz * k
      over(math.min(q.out + 0.05 - ax_, q.r + 0.1 - sqrt((ay_ - q.y) ^ 2 + (az_ - q.z) ^ 2)), 60)
    end
  end
  -- Otherwise as easy on him as it can be.
  local f = c.fit
  if f then -- close to how he lies with the bike a little higher or lower
    cost = cost + c.tie * (8 * (back_ - f[1]) ^ 2 + 8 * (out_ - f[2]) ^ 2 + 0.4 * (open - rad(f[3])) ^ 2 + 0.4 * (lean - rad(f[4])) ^ 2 + 0.4 * (twist - rad(f[5])) ^ 2)
  end
  local m = c.main
  if m then -- the way he should be lying with the bike this high
    local a, b, d = open - rad(m[3]), lean - rad(m[4]), twist - rad(m[5])
    if c.two then
      over(0.2 - (tx * c.zx + ty * c.zy + tz * c.zz), 15) -- his chest over his hips
      return cost + 3 * (back_ - m[1]) ^ 2 + c.pull * a * a, high(dx, dy, dz), rx, ry, rz, tx, ty, tz, hx, hy, hz
    end
    return cost + 0.5 * back_ * back_ + 2.5 * out_ * out_ + c.pull * (a * a + b * b + 0.5 * d * d), high(dx, dy, dz), rx, ry, rz, tx, ty, tz, hx, hy, hz
  end
  return cost + 0.5 * back_ * back_ + 2.5 * out_ * out_ + 0.12 * (open - rad(55)) ^ 2 + 0.05 * (lean - rad(25)) ^ 2
    + 0.06 * (twist - rad(20)) ^ 2, high(dx, dy, dz), rx, ry, rz, tx, ty, tz, hx, hy, hz
end
local LYING = { { 0, 0.38 }, { 0, 0.2 }, { 5, 115 }, { 0, 65 }, { 0, 72 } } -- as far as each goes
local LYING_STEP = { 0.05, 0.03, 9, 9, 7 }
local FLAT = 135 -- with both hands down nothing holds him up: his back can go this far
local function better(c, w, best, size)
  for i = 1, c.two and 3 or 5, c.two and 2 or 1 do -- both hands down: straight back, not to a side
    local was = w[i]
    for way = -1, 1, 2 do
      w[i] = clamp(was + way * LYING_STEP[i] * size, LYING[i][1], c.two and i == 3 and FLAT or LYING[i][2])
      local cost = lying(c, w)
      if cost < best - 1e-4 then best, was = cost, w[i] end -- not for next to nothing, or he never sits still
    end
    w[i] = was
  end
  return best
end

-- How he lies at every angle of the bike, worked out together: each angle ties to the ones next to it, so that from a low
-- wheelie to a high one he goes over smoothly. One angle a frame, that costs next to nothing.
-- Low he folds down to the side, high he lies back over the rear wheel. Halfway he is in between.
local SIDE, REAR = { 0.25, 0, 8, 46, 8 }, { 0.2, 0, 75, 6, 60 }
-- Both hands down: straight back over the rear wheel, flatter the lower the bike is, as the road is further away then.
-- Low on the seat, so that his chest can stay up: arms don't go far behind a back that is flat.
local BOTH = { low = { 0.36, 0, 110, 0, 0 }, high = { 0.36, 0, 78, 0, 0 } }
QUADS.side = { 0.36, 0.1, 60, 55, 20 } -- on a quad: further back, so that his hand is behind the wheel
local SIDE_TO, REAR_FROM = 35, 80 -- degrees of wheelie
local PLAN = { 20, 30, 40, 50, 60, 70, 80, 90, 100 }
local function middle_height(t) return 0.68 * sin(t) + 0.21 * cos(t) + 0.33 end
local function plan_at(c, i, tip)
  local P = c.two and drag.plan2 or not c.two and drag.plan or nil
  local t, lean = rad(PLAN[i]), drag.lean
  local k = {}
  for n, v in pairs(c) do k[n] = v end
  k.zx, k.zy, k.zz = drag.side * -sin(lean), sin(t) * cos(lean), cos(t) * cos(lean)
  local x = smooth(clamp((PLAN[i] - SIDE_TO) / (REAR_FROM - SIDE_TO), 0, 1))
  -- First those two themselves, as well as this bike lets him. From then on in between the two.
  local a, b = P and P.low or c.two and BOTH.low or c.quad and QUADS.side or SIDE, P and P.high or c.two and BOTH.high or REAR
  k.far = 0.1 + 0.9 * smooth((PLAN[i] - 60) / 20)
  k.main, k.pull = {}, P and P.high and 4 or 0.6
  for j = 1, 5 do k.main[j] = a[j] + (b[j] - a[j]) * x end
  k.o = middle_height(t) + clamp(c.o - middle_height(tip), -0.1, 0.1)
  if c.quad then k.o = QUADS.high(c.quad, t) + clamp(c.o - QUADS.high(c.quad, tip), -0.1, 0.1) end
  return k
end
local function plan(c, tip, dt)
  local P
  if c.two then P = drag.plan2 else P = drag.plan end
  if not P then
    P = { n = 0, turn = 0, for_ = 0 }
    if c.two then drag.plan2 = P else drag.plan = P end
    for i, one in pairs({ [2] = c.two and BOTH.low or c.quad and QUADS.side or SIDE, [7] = c.two and BOTH.high or REAR }) do
      local k, w = plan_at(c, i, tip), { table.unpack(one) }
      local cost = lying(k, w)
      for _, size in ipairs({ 2, 1.5, 1, 1, 0.7, 0.5, 0.5 }) do cost = better(k, w, cost, size) end
      P[i] = w
    end
    P.low, P.high = { table.unpack(P[2]) }, { table.unpack(P[7]) }
    for i = 1, #PLAN do -- until each has had its turn
      local x = smooth(clamp((PLAN[i] - SIDE_TO) / (REAR_FROM - SIDE_TO), 0, 1))
      P[i] = {}
      for j = 1, 5 do P[i][j] = P.low[j] + (P.high[j] - P.low[j]) * x end
    end
    P.order = {}
    for i = 1, #PLAN do table.insert(P.order, i) end
    return P
  end
  P.n = P.n + 1
  local i = P.order[P.n]
  if i then -- the first time
    local k, w = plan_at(c, i, tip), P[i]
    local cost = lying(k, w)
    for _, size in ipairs({ 1, 0.7, 0.5 }) do cost = better(k, w, cost, size) end
  elseif P.for_ < 3 then -- then round and round for a while, a little at a time. After that it stays as it is
    P.for_ = P.for_ + dt
    for _ = 1, 3 do
      P.turn = P.turn % #PLAN + 1
      i = P.turn
      local a, b, fit = P[i - 1] or P[i + 1], P[i + 1] or P[i - 1], {}
      for j = 1, 5 do fit[j] = (a[j] + b[j]) / 2 end
      local k = plan_at(c, i, tip)
      k.fit, k.tie = fit, 2
      better(k, P[i], (lying(k, P[i])), ({ 0.7, 0.3, 0.1 })[P.n % 3 + 1])
    end
  end
  return P
end
-- How he lies with the bike this high, in between the angles that were worked out, without a kink at any of them.
local function lies(P, tip)
  local at_deg = clamp((deg(tip) - PLAN[1]) / 10, 0, #PLAN - 1)
  local near = math.floor(at_deg + 0.5)
  local d_ = at_deg - near
  local a_, b_, c_ = P[math.max(near, 1)], P[near + 1], P[math.min(near + 2, #PLAN)]
  local w = {}
  for i = 1, 5 do w[i] = 0.5 * (0.5 - d_) ^ 2 * a_[i] + (0.75 - d_ * d_) * b_[i] + 0.5 * (0.5 + d_) ^ 2 * c_[i] end
  return w
end

-- Where one of his legs goes, and how: l the leg, k what is known of the bike and of him, seen from the bike. Gives the
-- ankle, how the foot is turned, which way the knee points, and a place it goes by on the way there.
function SIT.leg(name, sit, l, k)
  local left, d = l.side < 0, l.side
  local hip_, thigh, shin = k.hip, len(l.limb[2].p), len(l.limb[3].p)
  local u, s_, front, by_, toes = nil, nil, nil, nil, rad(sit.toes)
  -- loose legs never hang quite still, and go along when he throws his weight
  local sway, along = k.wave(left and 1 or 2) * SIT.SWING, k.wave(left and 3 or 4) * SIT.SWING
  if name == "chair" then
    local rise = clamp(math.atan(k.bar.z + sit.over - hip_.z, math.max(0.08, k.bar.y - hip_.y)), -rad(8), rad(38))
    local w_ = rad(sit.wide)
    u = V(d * sin(w_) * cos(rise), cos(w_) * cos(rise), sin(rise))
    local low = clamp((0.42 - (k.bar.z - k.seat)) / 0.16, 0, 1) -- low bars have a fairing ahead of them: his feet stay up over that
    s_ = norm(add(V(d * 0.12 + 0.07 * sway + 0.5 * k.side, 0.5 + 0.24 * low + 0.10 * along + 0.4 * k.back, -0.82 + 0.2 * low), mulv(k.down, 0.15)))
    by_ = V(d * 0.2, k.bar.y - 0.08, k.bar.z + 0.3)
  elseif name == "side" then
    local yaw = rad(left and sit.turn + 10 or sit.turn - 4)
    local drop = clamp((hip_.z - k.seat - 0.08) / thigh, -0.1, 0.7) -- along the seat and over its edge
    local flat = sqrt(1 - drop * drop)
    u = V(-sin(yaw) * flat, cos(yaw) * flat, -drop)
    s_ = norm(add(V(-0.12 + 0.05 * sway + 0.3 * k.side, 0.08 * along + 0.5 * k.back + (left and -0.05 or 0.02), -1), mulv(k.down, k.quad and 0 or 0.3)))
    by_ = left and V(-0.34, k.sit.y + 0.12, k.seat - 0.2) or V(-0.05, k.sit.y + 0.4, k.seat + 0.34)
  elseif left then -- his knee on the seat, his shin back along the tail
    u, s_ = norm(sub(k.knee, hip_)), k.shin
    toes, by_ = rad(sit.toes), V(-0.3, k.sit.y - 0.22, k.seat)
    hip_ = sub(k.knee, mulv(u, thigh)) -- the knee stays there whatever his hips do
  else
    return nil -- his other foot stays on its peg
  end
  local knee = add(hip_, mulv(u, thigh))
  front = norm(sub(u, mulv(s_, dot(u, s_)))) -- where the front of his shin faces
  local tip_ = add(mulv(front, cos(toes)), mulv(s_, sin(toes)))
  local x_ = norm(cross(front, mulv(s_, -1)))
  return add(knee, mulv(s_, shin)), qaxes(x_, tip_, cross(x_, tip_)), sub(knee, mix(hip_, add(knee, mulv(s_, shin)), 0.5)), by_
end
-- How high the seat or the tail is, y ahead of the bike's middle. sit: where his hips are when he sits.
function SIT.top(key, sit, y)
  local t = SIT.TOP[key]
  if not t then return sit.z - SIT.UNDER - 0.02 + 0.12 * clamp((y - sit.y - 0.2) / 0.15, 0, 1) end
  local at_ = clamp((y + 0.85) / 0.1, 0, #t - 1.001)
  local i = math.floor(at_)
  return t[i + 1] + (t[i + 2] - t[i + 1]) * (at_ - i)
end
-- The knee knocker, seen from the bike: his hips up over the knee that is on the seat, as far as his other leg and his arms reach.
-- k: key, sit: where his hips are when he sits, side: from his hips to his left and his right leg, peg: his right foot, thigh and leg: how long.
-- Gives where his hips go (ahead, up), how far his back is off the tank, and how good that is, lower is better.
function SIT.kneel_at(c, k, knee, tip)
  local conf, best, all = SIT.kneel, nil, {}
  local up_ = sqrt(math.max(0.01, k.thigh ^ 2 - (k.side[1].x - knee.x) ^ 2))
  local function try(angle)
    local y = knee.y + up_ * cos(angle) - k.side[1].y
    local z = knee.z + up_ * sin(angle) - k.side[1].z
    local want_ = clamp(conf.back - deg(tip), conf.open[1], conf.open[2])
    local h = V(0, y, z)
    local open = math.min(want_, deg(SIT.reach(c, h, 0, rad(conf.open[1]), rad(conf.open[2]))))
    local leg = len(sub(k.peg, add(h, k.side[2]))) / k.leg
    local a_ = rad(open)
    local arm = sqrt((-c.gx - c.wide / 2) ^ 2 + (c.gy - y - c.body * cos(a_)) ^ 2 + (c.gz - z - c.body * sin(a_)) ^ 2) / c.arm
    local cost = ((deg(angle + tip) - 90 - conf.over) / 15) ^ 2 + (math.max(0, leg - 0.93) / 0.02) ^ 2 + 0.3 * ((leg - 0.86) / 0.1) ^ 2
      + ((want_ - open) / 12) ^ 2 + 5 * ((arm - 0.92) / 0.1) ^ 2 + (math.max(0, arm - SIT.LIMIT) / 0.02) ^ 2
      + (math.max(0, SIT.top(k.key, k.sit, y) + 0.15 - z) / 0.03) ^ 2
    return cost, y, z, open
  end
  for i = 0, 20 do
    all[i] = try(rad(5 + 6 * i))
    if not best or all[i] < all[best] then best = i end
  end
  local to = best
  if best > 0 and best < 20 then -- the lowest point between the ones tried, so that he glides along with the bike
    local a, b, d = all[best - 1], all[best], all[best + 1]
    to = best + clamp(0.5 * (a - d) / math.max(1e-6, a - 2 * b + d), -0.5, 0.5)
  end
  local cost, y, z, open = try(rad(5 + 6 * to))
  return y, z, open, cost
end
-- Where on the seat his knee goes: the spot he kneels best on in a wheelie at the usual height.
function SIT.knee_spot(c, k)
  local best, spot = 1e9, nil
  for i = 0, 7 do
    local y = k.sit.y - 0.28 + i * 0.04
    local knee = V(-0.05, y, SIT.top(k.key, k.sit, y) + SIT.kneel.knee)
    local _, _, _, cost = SIT.kneel_at(c, k, knee, rad(66))
    cost = cost + 0.5 * ((y - k.sit.y + 0.14) / 0.12) ^ 2
    if cost < best then best, spot = cost, knee end
  end
  local slope = -0.3 -- his shin lies on the seat and the tail, on the highest spot of them
  for i = 2, 8 do
    local back_ = k.shin * i / 8
    slope = math.max(slope, (SIT.top(k.key, k.sit, spot.y - back_) + 0.045 - spot.z) / back_)
  end
  return spot, norm(V(-0.1, -1, slope))
end
-- How far back his trunk can go with his hands still on the bars. h: his hips, both from the bike.
function SIT.reach(c, h, twist, least, most)
  local wide = c.wide / 2
  local function far(open)
    local x, y, z = c.gx * -1 - wide * cos(twist), c.gy - h.y - c.body * cos(open) + wide * math.abs(sin(twist)), c.gz - h.z - c.body * sin(open)
    return sqrt(x * x + y * y + z * z) - c.arm * SIT.LIMIT
  end
  if far(most) <= 0 then return most end
  local a, b = least, most
  for _ = 1, 9 do local m = (a + b) / 2; if far(m) <= 0 then a = m else b = m end end
  return a
end

-- Dragging a hand: he stays on the seat, slides back on it, lies back and leans out to one side from there, one arm up
-- to the bars, the other straight down behind the bike, feet on the pegs.
local WIDE = 0.2 -- with both hands down they are this much further out than his shoulders, metres
local COLLAR = rad(18) -- and his shoulders go back this far with his arms
local function hang(ped, bike, out, move, level, bike_axes, frames, tip, dt)
  local s, quad = drag.side, QUADS[vh.model_key(bike)]
  local down_, hold = ARMS[s < 0 and 1 or 2], ARMS[s < 0 and 2 or 1]
  local root = frame(ped, ROOT)
  local function see(bone)
    local f = frame(ped, bone)
    return { p = into(root, sub(f.p, root.p)), q = qaxes(into(root, f.x), into(root, f.y), into(root, f.z)) }
  end
  local est, first = drag.est, drag.est == nil
  if first then
    est = {}
    drag.plan, drag.plan2, drag.lean, drag.pulled, drag.two_e, drag.fix2 = nil, nil, nil, nil, 0, 0
    drag.est, drag.fit, drag.fix, drag.under, drag.turned, drag.o = est, nil, 0, 0, 0, nil
    drag.bones = { HEAD }
    for _, a in ipairs(ARMS) do for _, b in ipairs({ a.up, a.low, a.hand }) do table.insert(drag.bones, b) end end
    for _, b in ipairs(spines) do table.insert(drag.bones, b) end
    for _, a in ipairs(ARMS) do if a.has_collar then table.insert(drag.bones, a.collar) end end
    for bone in pairs(down_.open or {}) do table.insert(drag.bones, bone) end
    for _, one in ipairs(hold.shut or {}) do table.insert(drag.bones, one.bone) end
  end
  -- The other hand goes down once this one is there. When it is all over both go back to the bars at once.
  if drag.want then drag.two_e = clamp(drag.two_e + (drag.two and (drag.e >= 1 and 1.8 or 0) or -1.8) * dt, 0, 1) end
  local late = math.max(1, map.hips.late)
  local was, moved = turns[late] or {}, shifts[late] or {}
  local function learn(bone, parent, now)
    local r = from(parent, now)
    if was[bone] then r.q = qmul(r.q, qback(was[bone])) end
    if moved[bone] then r.p = sub(r.p, moved[bone]) end
    follow(est, bone, r, dt)
  end
  local necks = still.necks or {}
  -- What the game has him doing.
  local still = { p = ZERO, q = ONE }
  do
    local hips = see(PELVIS)
    learn(PELVIS, still, hips)
    for _, l in ipairs(LEGS) do
      local a, b, c = see(l.thigh), see(l.calf), see(l.foot)
      learn(l.thigh, hips, a); learn(l.calf, a, b); learn(l.foot, b, c)
    end
  end
  do
    local on_ = see(SPINE_ROOT)
    learn(SPINE_ROOT, still, on_)
    for _, b in ipairs(spines) do
      local now = see(b)
      learn(b, on_, now)
      on_ = now
    end
    for _, a in ipairs(ARMS) do
      local u, l, h = see(a.up), see(a.low), see(a.hand)
      if a.has_collar then -- his arm hangs from his collarbone: what was done to that is taken out as well
        local c_ = see(a.collar)
        local rel, arm_ = from(on_, c_), from(c_, u)
        if was[a.collar] then rel.q = qmul(rel.q, qback(was[a.collar])) end
        if was[a.up] then arm_.q = qmul(arm_.q, qback(was[a.up])) end
        follow(est, a.collar, rel, dt)
        follow(est, a.up, on(rel, arm_), dt)
      else
        learn(a.up, on_, u)
      end
      learn(a.low, u, l); learn(a.hand, l, h)
      if a == down_ then drag.seen = h end
      if a == hold then
        drag.seen_hold = h
        local before = h
        for _, one in ipairs(a.shut or {}) do
          if one.first then before = h end
          local now = see(one.bone)
          learn(one.bone, before, now)
          before = now
        end
      end
    end
    if first then -- the bones of his neck, if they are there and lie between his chest and his head
      drag.necks, drag.twins = {}, {}
      if drag.free then
        local function far(b) return len(sub(see(b).p, on_.p)) end
        local list, head_far = {}, far(HEAD)
        for _, b in ipairs(not drag.stiff and head_far < 0.45 and necks or {}) do
          local f = far(b)
          if f > 0.01 and f < head_far - 0.01 then list[#list + 1] = { b = b, far = f } end
        end
        table.sort(list, function(a, b) return a.far < b.far end)
        for i, n in ipairs(list) do -- two in one spot are one bone with two names
          if i > 1 and n.far - list[i - 1].far < 0.01 then drag.twins[n.b] = true else table.insert(drag.necks, n.b) end
        end
        for _, b in ipairs(drag.necks) do table.insert(drag.bones, b) end
      end
    end
    for _, b in ipairs(drag.necks) do
      local now = see(b)
      learn(b, on_, now)
      on_ = now
    end
    drag.seen_head = see(HEAD)
    learn(HEAD, on_, drag.seen_head)
  end
  for _, a in ipairs(ARMS) do
    a.limb = { est[a.up], est[a.low], est[a.hand] }
    if first then a.calm = { est[a.up].q, est[a.low].q, est[a.hand].q } end -- how it lies before the bars turn
  end
  -- The game keeps him moving about on the bike. That is taken out: he is held as he sits on average.
  local calm = smooth(drag.e)
  for _, l in ipairs(LEGS) do
    l.limb = { est[l.thigh], est[l.calf], est[l.foot] }
    l.held = { held(est, l.thigh, calm), held(est, l.calf, calm), held(est, l.foot, calm) }
  end

  local X, Y, Z = into(root, level.x), into(root, level.y), into(root, level.z)
  local bx, by, bz = into(root, bike_axes.x), into(root, bike_axes.y), into(root, bike_axes.z)
  local L = { p = ZERO, q = qaxes(X, Y, Z) } -- right, ahead and up
  local function lev(v) return V(dot(v, X), dot(v, Y), dot(v, Z)) end
  local function rooted(v) return add(add(mulv(X, v.x), mulv(Y, v.y)), mulv(Z, v.z)) end

  -- His body as the game has it.
  local hips0, low0 = held(est, PELVIS, calm), held(est, SPINE_ROOT, calm)
  local g0, prev, chest_now = {}, low0, est[SPINE_ROOT]
  for i, b in ipairs(spines) do g0[i] = on(prev, held(est, b, calm)); prev = g0[i]; chest_now = on(chest_now, est[b]) end
  local chest0 = prev

  -- How far down the road is, under his hand.
  local seen = past[1]
  local h = road_below(bike, tip)
  local ground = V(past[1].p.x, past[1].p.y, past[1].p.z - h)
  if drag.ground then -- uphill or downhill: seen from how the road under the bike changes
    local far = dot(sub(ground, drag.ground), level.y)
    if math.abs(far) > 0.6 then
      local g = (ground.z - drag.ground.z) / far
      if math.abs(g) < 0.5 and math.abs(far) < 6 then drag.slope = drag.slope + (g - drag.slope) * 0.2 end
      drag.ground = ground
    end
  else
    drag.ground, drag.slope = ground, 0
  end
  local floor = seen.p.z - h - root.p.z + drag.slope * (dot(sub(root.p, seen.p), level.y) - 0.35)
  drag.floor = drag.floor and drag.floor + (floor - drag.floor) * math.min(1, dt * 15) or floor
  floor = drag.floor


  -- The bike, from its own place, or where it was when he was seen. The game moves him about in a wheelie, so
  -- the seat and the grips are where they are in normal riding.
  -- His root stays put on the bike whatever he does, and is seen at the same moment as the rest of him, so that
  -- comes first. If it isn't where it is in normal riding (more than speed explains), the bike's own place is used.
  local n_, r_ = ARMS[1].rest.now, ARMS[1].rest.root
  local rb = sub(n_.p, qturn(qmul(n_.q, qback(r_.q)), r_.p)) -- his root, seen from the bike
  local o_ = mulv(add(add(mulv(bx, rb.x), mulv(by, rb.y)), mulv(bz, rb.z)), -1)
  local o_now = into(root, sub(past[1].p, root.p))
  local off = sub(o_now, o_)
  local ahead_ = dot(off, Y)
  drag.root_off = len(sub(off, mulv(Y, ahead_)))
  if first then drag.by_root = drag.root_off < 0.08; drag.ahead = ahead_ end
  if not drag.by_root then o_ = o_now end
  drag.o = drag.o and mix(drag.o, o_, math.min(1, dt * 15)) or o_
  local bike_ = { p = drag.o, q = qaxes(bx, by, bz) }
  local sat = sub(stand.sit.root, drag.o)
  local seat = V(0, dot(sat, by), dot(sat, bz))
  local rest_ = {}
  for i, a in ipairs(ARMS) do
    rest_[i] = { p = bars.now and add(bars.home[i], a.hold or HAND_BACK) or a.rest.now.p, q = a.rest.now.q }
    if not bars.now then -- the same way as the seat: speed can't move it
      local g = from(bike_, a.rest.root)
      rest_[i] = { p = g.p, q = g.q }
    end
  end
  -- How far the bars are really turned: the game's hands go with them, one forward and one back. Him leaning about
  -- moves both the same way, so that doesn't count.
  local hand = {}
  for i, a in ipairs(ARMS) do hand[i] = from(bike_, on(on(on(chest_now, a.limb[1]), a.limb[2]), a.limb[3])).p end
  local function yaw(a, b) return math.atan(b.y - a.y, b.x - a.x) end
  local seen_turn = deg(s * (yaw(hand[1], hand[2]) - yaw(rest_[1].p, rest_[2].p)))
  local meant = 36 * math.abs(drag.lock) -- from a clip
  local turned = BARS > 0 and clamp(seen_turn, quad and 0 or meant * 0.78, meant * 1.22) or 0 -- a quad may not turn its bars that far
  drag.turned = drag.turned + (turned - drag.turned) * math.min(1, dt * (drag.e < 1 and 6 or 0.3))
  if first then drag.sides = nil end
  if first then drag.part = bar_part(bike); drag.told = false end
  if not drag.told and math.abs(drag.lock) >= BARS and drag.e >= 1 then
    drag.told = true
    vh.log("rider: handlebar part " .. drag.part .. " with the bars straight, " .. bar_part(bike) .. " turned")
  end
  local mid_ = mulv(add(rest_[1].p, rest_[2].p), 0.5)
  local pivot = V(0, mid_.y + 0.05, mid_.z)
  local over_ = qexp(mulv(V(0, -sin(rad(25)), cos(rad(25))), s * rad(drag.turned)))
  local hold_i = s < 0 and 2 or 1
  local g_ = { p = add(pivot, qturn(over_, sub(rest_[hold_i].p, pivot))), q = qmul(over_, rest_[hold_i].q) }
  hold.grip = on(bike_, g_)
  local free = drag.free
  local sit = SIT[free]
  if free then local r = rest_[3 - hold_i]; down_.grip = on(bike_, { p = add(pivot, qturn(over_, sub(r.p, pivot))), q = qmul(over_, r.q) }) end

  -- How he lies.
  local s_hold, s_down = on(chest0, held(est, hold.up, 1)).p, on(chest0, held(est, down_.up, 1)).p
  local wide = len(sub(s_down, s_hold))
  local shoulders = mulv(add(s_hold, s_down), 0.5)
  local trunk = sub(shoulders, hips0.p)
  local arm, other = long_(est, hold.low, hold.hand), long_(est, down_.low, down_.hand)
  local long = down_.long
  for _, l in ipairs(LEGS) do l.peg = on(on(on(est[PELVIS], l.limb[1]), l.limb[2]), l.limb[3]) end
  if BICYCLES[vh.model_key(bike)] then
    if first then pedals.k, pedals.mid, pedals.told, pedals.off = 0, nil, false, nil end
    if pedals.now and pedals.was and clock - pedals.at_ < 0.2 then
      pedals.k = math.min(1, pedals.k + dt * 4)
      if not pedals.off then -- do his feet point the way they are seen here?
        pedals.off = 0
        for i, l in ipairs(LEGS) do pedals.off = math.max(pedals.off, deg(len(qlog(qmul(qback(l.peg.q), pedals.now[i].q))))) end
      end
      for i, l in ipairs(LEGS) do -- what is known is two frames old by the time he is drawn
        local go_ = sub(pedals.now[i].p, pedals.was[i].p)
        go_ = mulv(go_, math.min(2, 0.08 / math.max(1e-6, len(go_))))
        l.peg = { p = mix(l.peg.p, add(pedals.now[i].p, go_), smooth(pedals.k)), q = pedals.off < 60 and qmix(l.peg.q, pedals.now[i].q, smooth(pedals.k)) or l.peg.q }
      end
    end
    -- How he lies has to do for the pedals all the way round, so he doesn't bob with them.
    local a_, b_ = from(bike_, LEGS[1].peg).p, from(bike_, LEGS[2].peg).p
    local mid_ = V(0, (a_.y + b_.y) / 2, (a_.z + b_.z) / 2)
    local r_ = clamp(sqrt((a_.y - b_.y) ^ 2 + (a_.z - b_.z) ^ 2) / 2, 0, 0.2)
    pedals.mid = pedals.mid and mix(pedals.mid, mid_, math.min(1, dt)) or mid_
    pedals.r = first and r_ or pedals.r + (r_ - pedals.r) * math.min(1, dt)
    local out_ = norm(V(0, pedals.mid.y - seat.y, pedals.mid.z - seat.z))
    for i, l in ipairs(LEGS) do
      l.far = on(bike_, { p = add(V((i == 1 and a_ or b_).x, pedals.mid.y, pedals.mid.z), mulv(out_, pedals.r)), q = ONE })
    end
    if not pedals.told and drag.e >= 1 and drag.plan and drag.plan.n > 90 then
      pedals.told = true
      vh.log(string.format("rider: his feet %s, pedals go round %.0f cm across, feet %.0f degrees from as seen", pedals.k > 0 and "go with the pedals" or "stay where they are, nothing heard about the pedals", pedals.r * 200, pedals.off or -1))
    end
  else
    for _, l in ipairs(LEGS) do l.far = l.peg end
  end
  local far_leg, near_leg = LEGS[s < 0 and 2 or 1], LEGS[s < 0 and 1 or 2]
  local function mirrored(v) return V(s * v.x, v.y, v.z) end
  local c = { quad = quad, sy = seat.y, sz = seat.z, body = len(trunk), wide = wide, arm = arm,
    leg = long_(est, LEGS[1].calf, LEGS[1].foot),
    gx = s * g_.p.x, gy = g_.p.y, gz = g_.p.z, zx = s * dot(Z, bx), zy = dot(Z, by), zz = dot(Z, bz),
    o = dot(drag.o, Z) - floor, reach = other * 0.985 + long * sin(rad(50)) + PALM, under = drag.under,
    peg = { mirrored(from(bike_, far_leg.far).p), mirrored(from(bike_, near_leg.far).p) } }
  local leaning = math.asin(clamp(-dot(Z, bx), -1, 1))
  drag.lean = drag.lean and drag.lean + (leaning - drag.lean) * math.min(1, dt * 1.5) or leaning
  local P, next_
  if sit then
    local high = SEAT_HEIGHT[vh.model_key(bike)]
    drag.seat = high and high - stand.height or clamp(stand.sit.z - 0.39, 0.68 - stand.height, 0.98 - stand.height)
    local thigh = long_(est, LEGS[1].calf, LEGS[1].calf) / 2
    if first then -- how far up on the tank he goes: so that he sits as upright as his arms let him
      local at_y, at_z = sit.ahead, sit.up
      if free == "chair" then
        local best = 1e9
        for i = 0, 5 do for j = 0, 3 do
          local y_, z_ = 0.2 + i * 0.03, 0.05 + j * 0.03
          local open = deg(SIT.reach(c, V(0, seat.y + y_, seat.z + z_), 0, rad(20), rad(sit.open[2])))
          local cost = ((y_ - sit.ahead) / 0.08) ^ 2 + ((z_ - sit.up) / 0.04) ^ 2 + (math.max(0, 62 - open) / 12) ^ 2
          if cost < best then best, at_y, at_z = cost, y_, z_ end
        end end
      end
      drag.sat_y, drag.sat_z = at_y, at_z
    end
    local spot
    if free == "kneel" then
      local at_ = from(bike_, est[PELVIS]).p
      local function side_(i) return drag.sides and drag.sides[i] or sub(from(bike_, on(est[PELVIS], est[LEGS[i].thigh])).p, at_) end
      spot = { key = vh.model_key(bike), sit = seat, side = { side_(1), side_(2) }, peg = from(bike_, LEGS[2].peg).p, thigh = len(LEGS[1].limb[2].p), shin = len(LEGS[1].limb[3].p), leg = c.leg }
      if first then
        drag.knee, drag.shin = SIT.knee_spot(c, spot)
        vh.log(string.format("rider: knee knocker, the seat is %s: %.2f up at his knee, which goes %.2f ahead and %.2f up. He sits %.2f ahead and %.2f up",
          SIT.TOP[spot.key] and "measured" or "a guess", SIT.top(spot.key, seat, drag.knee.y), drag.knee.y, drag.knee.z, seat.y, seat.z))
      end
      local y_, z_, open_ = SIT.kneel_at(c, spot, drag.knee, tip)
      drag.sat_y, drag.sat_z, drag.open = y_ - seat.y, z_ - seat.z, open_
    end
    local t_ = clock * 1.4
    local most = SIT.reach(c, V(0, seat.y + drag.sat_y, seat.z + drag.sat_z), rad(sit.twist), rad(spot and sit.open[1] or 12), rad(sit.open[2]))
    next_ = { -drag.sat_y, sit.out or 0, math.min(clamp(sit.back - deg(tip), sit.open[1], sit.open[2]) + deg(back.v) * 0.5 + 1.2 * ON_FLAT.wave(t_, 7), deg(most)),
      s * deg(side.v) * 0.7 - 0.8 * ON_FLAT.wave(t_, 8), sit.twist + 1.5 * ON_FLAT.wave(t_, 9), drag.sat_z }
  elseif free then -- upright whatever the bike does, as far as his seat lets him, and along with the left stick
    next_ = { FREE.SLIDE, 0, clamp(FREE.BACK - deg(tip), FREE.OPEN[1], FREE.OPEN[2]) + deg(back.v) * 0.5, s * deg(side.v) * 0.7, 0 }
  else
    P = drag.two_e >= 1 and drag.plan or plan(c, tip, dt)
    next_ = lies(P, tip)
  end
  local both = smooth(drag.two_e)
  if drag.two or drag.two_e > 0 then
    c.two, c.reach = true, sqrt((other * 0.985) ^ 2 - WIDE * WIDE) + long * sin(rad(50)) + PALM
    local P2 = plan(c, tip, dt)
    local w = lies(P2, tip)
    for i = 1, 5 do next_[i] = next_[i] + (w[i] - next_[i]) * both end
    if P2.n == 60 then
      vh.log(string.format("rider: two hand drag, how he lies (slid back/back) at 30: %.0f/%.0f, 60: %.0f/%.0f, 80: %.0f/%.0f, 90: %.0f/%.0f",
        P2[2][1] * 100, P2[2][3], P2[5][1] * 100, P2[5][3], P2[7][1] * 100, P2[7][3], P2[8][1] * 100, P2[8][3]))
    end
  end
  if not drag.fit then drag.mid, drag.fit = { table.unpack(next_) }, { table.unpack(next_) } end
  if P and P.n == 60 then
    local function say(i) return string.format("%.0f/%.0f/%.0f/%.0f", P[i][1] * 100, P[i][3], P[i][4], P[i][5]) end
    vh.log(string.format("rider: hand drag, how he lies (slid back/back/lean/twist) at 30: %s, 60: %s, 80: %s, 90: %s, %s", say(2), say(5), say(7), say(8),
      is_still() and "held still" or "NOT held still"))
  end
  local f = 1 - math.exp((drag.e >= 1 and -9 or -7) * dt)
  for i = 1, #next_ do -- eased twice, so he slides into it
    drag.mid[i] = drag.mid[i] + (next_[i] - drag.mid[i]) * f
    drag.fit[i] = drag.fit[i] + (drag.mid[i] - drag.fit[i]) * f
  end
  local cost, high_, rx, ry, rz, tx, ty, tz, hx, hy, hz = lying(c, drag.fit)
  local function rooted_b(x, y, z) return add(add(mulv(bx, s * x), mulv(by, y)), mulv(bz, z)) end
  local across, up_ = rooted_b(rx, ry, rz), rooted_b(tx, ty, tz) -- to the hand that drags, and up his back
  local hips_to = add(drag.o, rooted_b(hx, hy, hz))
  if sit then hips_to = add(hips_to, mulv(bz, drag.fit[6] - 0.1 * drag.fit[1])) end

  -- Turn the game's chest onto that. His hips go some of the way, his back bends the rest.
  local r0 = norm(sub(s_down, s_hold))
  local u0 = norm(sub(trunk, mulv(r0, dot(trunk, r0))))
  up_ = norm(sub(up_, mulv(across, dot(up_, across))))
  local whole = qmul(qaxes(across, up_, cross(across, up_)), qback(qaxes(r0, u0, cross(r0, u0))))
  local e = drag.e
  local rise = smooth(e)
  local wt = smooth(weight)
  local kk = rise * wt
  local go = smooth((e - 0.1) / 0.9) * wt -- the hand on its way from the bar to the road
  local go2 = sit and 0 or free and go or go * both -- and the other one
  local hips_turn = ONE
  if sit then -- his hips turn on the seat, and tip forward with part of his back
    local tip_ = math.atan(dot(u0, by), dot(u0, bz)) - math.atan(dot(up_, by), dot(up_, bz))
    hips_turn = qmul(qexp(mulv(bz, rad(sit.turn))), qexp(mulv(bx, tip_ * sit.share)))
    drag.sides = {}
    for i, l_ in ipairs(LEGS) do drag.sides[i] = from(bike_, { p = add(drag.o, qturn(hips_turn, sub(on(hips0, l_.limb[1]).p, hips0.p))), q = ONE }).p end
  end
  local function part(i)
    if sit then return qpart(qmix(hips_turn, whole, i / #spines), kk) end
    return qpart(whole, kk * (0.5 + 0.5 * i / #spines))
  end
  local g_hips = { p = hips0.p, q = qmul(part(0), hips0.q) }
  local g_low = { p = add(hips0.p, qturn(part(0), sub(low0.p, hips0.p))), q = qmul(part(0), low0.q) }
  local at_, mine = g_low, {}
  for i, b in ipairs(spines) do
    local would = on(at_, est[b])
    local q = qunit(qmul(part(i), g0[i].q))
    mine[b] = qmul(qback(would.q), q)
    at_ = { p = would.p, q = q }
  end
  local g_chest = at_
  local shift = mulv(sub(hips_to, hips0.p), kk)
  -- His back bends, so his shoulders end up a little off: his hips make up for some of it. Then his legs and
  -- the arm he holds on with have to reach. The arm has the last word.
  local on_seat = shift
  local leg = c.leg
  for _ = 1, 6 do
    for _, l in ipairs(sit and {} or LEGS) do
      local way = sub(l.far.p, add(on(g_hips, l.limb[1]).p, shift))
      shift = add(shift, mulv(norm(way), math.max(0, len(way) - leg * 0.985)))
    end
    local way = sub(hold.grip.p, add(on(g_chest, hold.limb[1]).p, shift))
    shift = add(shift, mulv(norm(way), math.max(0, len(way) - arm * 0.985) * (1 - go2)))
    if free then -- the other one lets go with it
      way = sub(down_.grip.p, add(on(g_chest, down_.limb[1]).p, shift))
      shift = add(shift, mulv(norm(way), math.max(0, len(way) - other * 0.985) * (sit and 1 or 1 - go)))
    end
  end
  local pulled = sub(shift, on_seat)
  local far = len(pulled)
  if far > 0.12 then pulled = mulv(pulled, 0.12 / far) end -- he stays on the seat
  drag.pulled = drag.pulled and mix(drag.pulled, pulled, 1 - math.exp(-14 * dt)) or pulled -- no jolt when an arm or a leg runs out
  shift = add(on_seat, drag.pulled)
  for _, one in ipairs({ g_hips, g_low, g_chest }) do one.p = add(one.p, shift) end
  if kk > 0.95 and not free then
    local is = dot(on(g_chest, down_.limb[1]).p, Z) - floor
    drag.under = clamp(drag.under + (is - high_ - drag.under) * math.min(1, dt * 1.5), -0.25, 0.25)
  end

  local sent = {}
  local function lift(bone, to, home, m)
    local v = sub(to, home)
    local far = len(v)
    if far > 0.95 then v = mulv(v, 0.95 / far) end
    sent[bone] = v
    move[bone] = as_push(m, frames, add(add(mulv(root.x, v.x), mulv(root.y, v.y)), mulv(root.z, v.z)))
  end
  lift(PELVIS, g_hips.p, est[PELVIS].p, map.hips)
  lift(SPINE_ROOT, g_low.p, est[SPINE_ROOT].p, map.low)
  mine[PELVIS], mine[SPINE_ROOT] = qmul(qback(est[PELVIS].q), g_hips.q), qmul(qback(est[SPINE_ROOT].q), g_low.q)

  -- The arm he hangs from, elbow out and down.
  local pole = rooted_b(-0.6, -0.35, 0.3)
  local o = {}
  local aim, short = hold_bar(g_chest, hold, pole, bx, o)
  for bone, q in pairs(o) do mine[bone] = q end
  for _, one in ipairs(hold.shut or {}) do
    local shut = qmul(qback(est[one.bone].q), one.q)
    -- opened from how it lies round the grip, whatever the game has his fingers doing on the throttle
    mine[one.bone] = go2 > 0 and hold.open and hold.open[one.bone] and qmul(shut, qpart(hold.open[one.bone], go2)) or shut
  end
  -- A hand on the road: straight down, palm on the road, fingers trailing out and back. Off the bar, round the outside, down.
  -- d: which side. Also how high his fingertips end up.
  local mid_x = lev(drag.o).x
  local front = cross(up_, mulv(across, s)) -- where his chest faces
  local function short_way(a, b) -- the smallest turn from one direction to another
    local c_ = cross(a, b)
    local l_ = len(c_)
    return l_ > 1e-5 and qexp(mulv(c_, math.atan(l_, dot(a, b)) / l_)) or ONE
  end
  local function put_down(a, d, reach_, bar, pole_, go_, fix)
    local l, long_a, base = a.limb, a.long, g_chest
    local wide = WIDE * both
    if both > 0 and a.has_collar then
      -- His shoulder goes back with his arm, or it stays up by his ear and the shirt can't follow.
      local c_ = est[a.collar]
      local at_c = on(g_chest, c_)
      local way = norm(sub(on(g_chest, l[1]).p, at_c.p))
      local q = qexp(mulv(norm(cross(way, mulv(front, -1))), COLLAR * both * go_))
      base = { p = at_c.p, q = qmul(q, at_c.q) }
      mine[a.collar] = qmul(qback(at_c.q), base.q)
      l = { from(c_, l[1]), l[2], l[3] }
    end
    -- With the bars turned the game bends one arm more than the other. Both start from how they were before that.
    local undo = {}
    if both > 0 then
      local calm = {}
      for j = 1, 3 do
        local q = j == 1 and a.has_collar and qmul(qback(est[a.collar].q), a.calm[1]) or a.calm[j]
        calm[j] = { p = l[j].p, q = qmix(l[j].q, q, both) }
        undo[j] = qmul(qback(l[j].q), calm[j].q)
      end
      l = calm
      a.on_bar = l[3].q
    end
    local sh = lev(on(base, l[1]).p)
    reach_ = sqrt(reach_ * reach_ - wide * wide)
    local high = sh.z - floor - PALM - 0.01
    local tilt = math.asin(clamp((high - reach_ * 0.965) / long_a, sin(rad(30)), sin(rad(76))))
    local z = math.max(long_a * sin(tilt), high - reach_ * 0.99)
    local flat = norm(V(d * 0.8, -0.6 + 0.35 * both, 0))
    local a1 = add(mulv(flat, cos(tilt)), V(0, 0, -sin(tilt)))
    local palm_ = add(V(0, 0, -cos(tilt)), mulv(flat, -sin(tilt))) -- where his palm faces
    local x1 = cross(palm_, a1)
    local at_x = math.max(d * (sh.x - mid_x) + 0.03 + wide, 0.26) * d + mid_x
    local to = V(at_x, sh.y - 0.06 + 0.1 * both, floor + PALM + 0.01 + z + fix)
    if quad then
      -- Behind the rear wheels, not on them, as he drags it: his hand is as wide as they are.
      local w_ = lev(add(drag.o, add(mulv(by, quad.y), mulv(bz, quad.z))))
      if math.abs(at_x - mid_x) < quad.out + 0.06 then
        local clear_, high_ = quad.r + 0.09, to.z - w_.z
        to.y = math.min(to.y, w_.y - sqrt(math.max(0, clear_ * clear_ - high_ * high_)))
      end
    end
    local a1_, x1_ = rooted(a1), rooted(x1)
    local g_q = qmul(qaxes(a1_, x1_, cross(a1_, x1_)), qback(qaxes(a.along, a.across, cross(a.along, a.across))))
    local goal = { p = add(mix(bar.p, rooted(to), go_), mulv(X, d * 0.16 * sin(math.pi * go_))), q = qmix(bar.q, g_q, go_) }
    local out_, down_pole = {}, rooted(norm(V(d * 0.5, -1, 0.2)))
    if both > 0 then
      -- His elbow goes where a hanging arm has it when it is swung there: behind him and a little out, so his arm isn't wrung.
      local hang_, to_ = mulv(up_, -1), norm(sub(goal.p, on(base, l[1]).p))
      local natural = qturn(short_way(hang_, to_), norm(add(mulv(front, -1), mulv(across, s * d * 0.45))))
      down_pole = norm(mix(down_pole, natural, both))
    end
    solve_limb(base, l, goal, pole_ and mix(pole_, down_pole, go_) or down_pole, out_, { a.up, a.low, a.hand })
    for j, bone in ipairs({ a.up, a.low, a.hand }) do mine[bone] = undo[j] and qmul(undo[j], out_[bone] or ONE) or out_[bone] end
    return z - long_a * sin(tilt), goal
  end
  -- The no-hander: his arm out to the side, a little bent, palm down, fingers open. d: which side.
  local function spread(a, d, bar, pole_)
    local l = a.limb
    local out_, down, ahead = mulv(across, s * d), mulv(up_, -1), front
    local function way(w, f) w, f = rad(w), rad(f); return add(mulv(add(mulv(out_, sin(w)), mulv(down, cos(w))), cos(f)), mulv(ahead, sin(f))) end
    local s1 = on(g_chest, l[1]).p
    local fore = way(FREE.HANDS, FREE.AHEAD + FREE.BEND)
    local e1 = add(s1, mulv(way(FREE.ARMS, FREE.AHEAD), len(l[2].p)))
    local w1 = add(e1, mulv(fore, len(l[3].p)))
    local q1 = bar.q
    if a.along then
      local palm_ = add(down, mulv(ahead, 0.35))
      palm_ = norm(sub(palm_, mulv(fore, dot(palm_, fore))))
      local x1 = cross(palm_, fore)
      q1 = qmul(qaxes(fore, x1, cross(fore, x1)), qback(qaxes(a.along, a.across, cross(a.along, a.across))))
    end
    local goal = { p = mix(bar.p, w1, go), q = qmix(bar.q, q1, go) }
    local pole1 = norm(mix(pole_, norm(sub(e1, mix(s1, w1, 0.5))), go))
    solve_limb(g_chest, l, goal, pole1, mine, { a.up, a.low, a.hand })
    for bone, q in pairs(a.open or {}) do mine[bone] = qpart(q, FREE.FINGERS * go) end
    return goal
  end
  local l = down_.limb
  if sit then
    local o2 = {}
    drag.aim2 = hold_bar(g_chest, down_, rooted_b(0.6, -0.35, 0.3), bx, o2).p
    for bone, q in pairs(o2) do mine[bone] = q end
  elseif free then
    aim = spread(hold, -s, aim, pole)
    local pole2 = rooted_b(0.6, -0.35, 0.3)
    drag.aim2 = spread(down_, s, hold_bar(g_chest, down_, pole2, bx, {}), pole2).p
  else
    drag.over = put_down(down_, s, other, on(on(on(chest0, l[1]), l[2]), l[3]), nil, go, drag.fix)
  for bone, q in pairs(down_.open or {}) do mine[bone] = qpart(q, go) end
  end
  if go2 > 0 and not free then
    local over2, goal2 = put_down(hold, -s, arm, aim, pole, go2, drag.fix2)
    drag.over2, aim = over2, goal2
  end
  for _, a in ipairs(ARMS) do if a.has_collar then mine[a.collar] = mine[a.collar] or ONE end end
  for _, a in ipairs(ARMS) do a.on_low = { way = a.limb[3].p, held = a.limb[3].q, calm = both > 0 and a.on_bar or nil } end

  if sit then
    local t_ = clock * 1.6
    local k = { sit = seat, seat = drag.seat, knee = drag.knee, shin = drag.shin, bar = mulv(add(rest_[1].p, rest_[2].p), 0.5), quad = quad, side = side.v, back = back.v,
      down = V(-dot(Z, bx), -dot(Z, by), -dot(Z, bz)), wave = function(n) return ON_FLAT.wave(t_, n) end }
    for i, l_ in ipairs(LEGS) do
      k.hip = from(bike_, on(g_hips, l_.limb[1])).p
      local ankle, turned_, knee_, by_ = SIT.leg(free, sit, l_, k)
      local go_ = smooth((e - sit.from[i]) / 0.66) * wt
      if not ankle then ankle, turned_, knee_, by_ = from(bike_, l_.peg).p, nil, V(l_.side * 0.6, 1, 0.45), from(bike_, l_.peg).p end
      local f0 = from(bike_, l_.peg).p
      -- Over the tank, round the bars or up onto the seat, not through them: past one place on the way.
      local a_ = mix(f0, by_, go_)
      local p_ = mix(a_, mix(by_, ankle, go_), go_)
      local there = on(bike_, { p = p_, q = turned_ and qmul(turned_, l_.rest) or ONE })
      if not turned_ then there.q = l_.peg.q end
      local under = floor + 0.14 - dot(there.p, Z) -- never down on the road
      if turned_ and under > 0 then there.p = add(there.p, mulv(Z, under * go_)) end
      local t0 = on(hips0, l_.held[1]); local k0 = on(t0, l_.held[2])
      local line = norm(sub(l_.peg.p, t0.p))
      local knee = sub(k0.p, t0.p)
      knee = norm(sub(knee, mulv(line, dot(knee, line))))
      solve_limb(g_hips, l_.limb, { p = there.p, q = qmix(l_.peg.q, there.q, go_) }, norm(mix(knee, norm(add(add(mulv(bx, knee_.x), mulv(by, knee_.y)), mulv(bz, knee_.z))), go_)),
        mine, { l_.thigh, l_.calf, l_.foot }, 0.03)
    end
  end
  -- Feet stay on the pegs. The far knee comes over the seat.
  for _, l_ in ipairs(sit and {} or LEGS) do
    local near = l_.side == s
    local t0 = on(hips0, l_.held[1]); local k0 = on(t0, l_.held[2])
    local line = norm(sub(l_.peg.p, t0.p))
    local knee = sub(k0.p, t0.p)
    knee = norm(sub(knee, mulv(line, dot(knee, line))))
    local want = norm(add(mulv(bz, near and 0.75 or 1), add(mulv(X, s * (near and 0.55 or 0.1)), mulv(by, 0.35))))
    solve_limb(g_hips, l_.limb, l_.peg, norm(mix(knee, want, 0.35 * kk)), mine, { l_.thigh, l_.calf, l_.foot }, 0.05)
  end

  -- Eyes up the road, as far as his neck goes.
  if stand.head and free then
    local L = FREE.LOOK
    local round, high = FREE.look(level.y, dt)
    round = round + look.v * (1 - math.abs(round) / rad(L.SIDE))
    local back_ = math.atan(-dot(up_, Y), dot(up_, Z)) -- how far his back leans back: his chin stays off his chest
    high = clamp(high, back_ - rad(L.DOWN), math.max(back_ + rad(L.UP), -rad(10)))
    local to = qmul(qaxes(X, Y, Z), qmul(qmul(qexp(V(0, 0, round)), qexp(V(high, 0, 0))), stand.head))
    local links = { table.unpack(drag.necks) }
    links[#links + 1] = HEAD
    local base = { p = g_chest.p, q = g_chest.q }
    local plain = base
    for _, b in ipairs(links) do plain = on(plain, est[b]) end
    local turn_ = qmul(to, qback(plain.q)) -- shared out along his neck
    plain = base
    for i, b in ipairs(links) do
      plain = on(plain, est[b])
      local would = on(base, est[b])
      local q = qunit(qmul(qpart(turn_, i / #links), plain.q))
      mine[b] = qmul(qback(would.q), q)
      base = { p = would.p, q = q }
    end
    -- If his head doesn't end up there, his neck isn't what it looks like: only the head turns then.
    local off = drag.head_to and deg(len(qlog(qmul(qback(drag.seen_head.q), drag.head_to)))) or 0
    drag.head_off = (drag.head_off or 0) + (off - (drag.head_off or 0)) * math.min(1, dt * 2)
    if e >= 1 and #drag.necks > 0 and drag.head_off > 30 and not drag.stiff then
      drag.stiff = true
      vh.log(string.format("rider: his head is %.0f degrees off with his neck turning, next time only his head turns", drag.head_off))
    end
    drag.head_to = e >= 1 and base.q or nil
  elseif stand.head then
    local straight = qmul(qaxes(X, Y, Z), qmul(qexp(V(0, 0, look.v)), stand.head))
    local neck = qlog(qmul(qback(on(g_chest, est[HEAD]).q), straight))
    local far = len(neck)
    if far > rad(55) then neck = mulv(neck, rad(55) / far) end
    mine[HEAD] = qexp(neck)
  end
  local blend = smooth(e * 5) -- from how he was sitting
  for bone, q in pairs(mine) do out[bone] = qmix(out[bone] or ONE, q, blend) end

  if free and e >= 1 and drag.seen and drag.seen_hold and clock > drag.log_at and drag.lines < 200 then
    drag.log_at, drag.lines = clock + 2, drag.lines + 1
    vh.log("rider: " .. (sit and sit.name or "no-hander") .. string.format(", looking %.0f round and %.0f up, head off by %.0f, %d neck bones", deg(FREE.LOOK.yaw or 0), deg(FREE.LOOK.pitch or 0), drag.head_off or 0, #drag.necks) .. string.format(", front up %.0f, hands %.0f and %.0f cm from where they should be, back off the tank %.0f, lean %.0f, hips off by %.1f cm (%s), root off by %.0f cm%s, %.1f ms",
      deg(tip), len(sub(drag.seen.p, drag.aim2)) * 100, len(sub(drag.seen_hold.p, drag.aim or aim.p)) * 100, drag.fit[3], drag.fit[4],
      len(sub(see(PELVIS).p, drag.aim_hips or g_hips.p)) * 100, still.root and "held against the rocking" or is_still() and "held still" or "not held", drag.root_off * 100, drag.by_root and "" or " (not used)", vh.perf and vh.perf() or 0))
  end
  if e >= 1 and drag.seen and not free then
    -- The game moves his arms a little too. What that does to the height of his hand is taken out, slowly.
    local tip_ = lev(add(drag.seen.p, qturn(drag.seen.q, mulv(down_.along, long))))
    local is = tip_.z - floor - PALM
    drag.fix = clamp(drag.fix - (is - drag.over - 0.01) * math.min(1, dt * 2), -0.1, 0.1)
    local is2
    if go2 >= 1 and drag.seen_hold then
      is2 = lev(add(drag.seen_hold.p, qturn(drag.seen_hold.q, mulv(hold.along, hold.long)))).z - floor - PALM
      drag.fix2 = clamp(drag.fix2 - (is2 - drag.over2 - 0.01) * math.min(1, dt * 2), -0.1, 0.1)
    end
    if clock > drag.log_at and drag.lines < 200 then
      drag.log_at, drag.lines = clock + 2, drag.lines + 1
      local hips_now = from(bike_, on(still, see(PELVIS))).p
      vh.log(string.format("rider: %s, front up %.0f, fingertips %.0f cm over the road (meant %.0f), holding hand %.0f cm from the grip (short by %.0f), hips %.0f cm from the seat (slid back %.0f, out %.0f), back off the tank %.0f, lean out %.0f, chest turned %.0f, bars %.1f, turned %.0f (his hands say %.0f), the game moves his hips %.0f cm (now off by %.1f, %s), slope %.2f, root off by %.0f cm%s, %.1f ms",
        is2 and string.format("two hand drag, other fingertips %.0f cm (meant %.0f)", is2 * 100, drag.over2 * 100) or "hand drag", deg(tip), is * 100, drag.over * 100, drag.seen_hold and len(sub(drag.seen_hold.p, drag.aim or hold.grip.p)) * 100 or -1, math.max(0, short) * 100,
        len(sub(hips_now, seat)) * 100, drag.fit[1] * 100, drag.fit[2] * 100, drag.fit[3], drag.fit[4], drag.fit[5],
        drag.lock, drag.turned, seen_turn, (drag.swing or 0) * 100, len(sub(see(PELVIS).p, drag.aim_hips or g_hips.p)) * 100, still.root and "held against the rocking" or is_still() and "held still" or "not held", drag.slope, drag.root_off * 100, drag.by_root and "" or " (not used)", vh.perf and vh.perf() or 0))
    end
  end
  drag.aim, drag.aim_hips = aim.p, g_hips.p
  drag.swing = math.max((drag.swing or 0) * (1 - 0.3 * dt), len(sub(est[PELVIS].p, est[PELVIS].rp)))
  return sent
end

---------------------------------------------------------------- standing on the seat, on two wheels
-- Quick clicks of R3, which looks behind as well. The same rules as stand_or_sit in BikeLifeTricks.luau.
function stand.presses(down, bike, tip, wheels, flying, busy, dt)
  local hit = down and not stand.was
  stand.was = down
  stand.rest = math.max(0, (stand.rest or 0) - dt) -- just sat down: a tap too many doesn't count for this long
  stand.taps = stand.taps or 0
  if stand.up then -- one click, as it ends: held, it looks behind
    if hit then stand.click, stand.held = stand.rest <= 0, 0
    elseif down then stand.held = (stand.held or 0) + dt
    elseif stand.click then
      stand.click = false
      if stand.held < ON_FLAT.SHORT then
        stand.up, stand.taps, stand.rest = false, 0, ON_FLAT.GAP
        vh.log("rider: sitting down, still riding along")
      end
    end
    return
  end
  if stand.taps > 0 then
    stand.since = stand.since + dt
    if down and not hit then stand.held = stand.held + dt end
    if stand.held >= ON_FLAT.SHORT or stand.since > ON_FLAT.GAP then stand.taps = 0 end -- held, or too long ago
  end
  if drag.on and drag.up == "chair" then stand.taps, stand.rest = 0, SIT.REST end -- that click ends the high chair
  stand.calm = (not wheels and not flying and math.abs(tip) > rad(ON_FLAT.CALM_TIP)) and 0 or (stand.calm or 0) + dt
  if stand.calm < ON_FLAT.CALM then stand.taps = 0; return end
  local key = vh.model_key(bike)
  if not hit or not STAND or stand.rest > 0 or math.min(clock, clock - mounted) <= ON_FLAT.SETTLE or BICYCLES[key] or NO_STAND[key] then return end
  stand.taps, stand.since, stand.held = stand.taps + 1, 0, 0
  if stand.taps < ON_FLAT.STAND then return end
  if not (math.abs(tip) < rad(ON_FLAT.LEVEL) and wheels and not flying) then -- over a bump: the next one will do
    stand.taps = ON_FLAT.STAND - 1
    return
  end
  stand.taps = 0
  spines = spines or find_spine(vh.native("PLAYER::PLAYER_PED_ID"))
  local why = (not legs_ok or stand.broken) and "he can't be moved" or (stand.flat_fails or 0) >= 3 and "it went wrong three times"
    or busy and "still busy with the last trick" or not (shape and stand.hips and stand.head and stand.sit and stand.height) and "not seen riding for long enough yet" or #spines == 0 and "no spine"
  if why then vh.log("rider: he doesn't stand up on two wheels: " .. why); return end
  stand.click, stand.rest = false, ON_FLAT.EXTRA
  stand.up, stand.flat, stand.tipped, stand.flat_tries, stand.speeds, stand.over = true, true, 0, 0, nil, 0
  vh.log("rider: standing up, riding along" .. ((map or stand.flat_map) and "" or ", which way he moves is measured first"))
end

-- One frame of it. Nothing of a wheelie goes on meanwhile, and that starts from nothing once he sits again.
function stand.along(ped, bike, bike_axes, level, tip, lean, pad, wheels, flying, dt)
  if ped ~= rider then
    if rider then let_go(); return end
    if quiet > 8 then measure(ped, bike, bike_axes) end
    settle_grip(bike)
    rider = ped
  end
  stand.tipped = math.abs(tip) > rad(ON_FLAT.TIPPED) and not wheels and not flying and (stand.tipped or 0) + dt or 0
  if stand.up and (stand.tipped > ON_FLAT.TIPPED_FOR or air_for > ON_FLAT.AIR) then
    stand.up, stand.taps = false, 0
    vh.log(string.format("rider: sitting down, %s (front up %.0f)", air_for > ON_FLAT.AIR and "in the air" or "up on one wheel", deg(tip)))
  end
  -- A crash ends it too, by the same numbers as crashed() in BikeLifeTricks.luau.
  local now, best = vh.native("ENTITY::GET_ENTITY_SPEED", bike), 0
  if type(now) == "number" then
    local kept = { { t = 0, v = now } }
    for _, s in ipairs(stand.speeds or {}) do
      if s.t + dt <= 0.15 then best = math.max(best, s.v); kept[#kept + 1] = { t = s.t + dt, v = s.v } end
    end
    stand.speeds = kept
    stand.over = not flying and math.abs(lean) > rad(68) and (stand.over or 0) + dt or 0
    if stand.up and (best - now > ON_FLAT.HIT and best - now > best * 0.3 or stand.over > 0.25) then
      stand.up, stand.taps = false, 0
      vh.log(string.format("rider: sitting down, he hit something (%.1f to %.1f m/s, over %.0f)", best, now, deg(lean)))
    end
  end
  local frames = { root = frame(ped, ROOT), bike = bike_axes, road = level }
  local out, move, sent = {}, {}, {}
  local ready = map or stand.flat_map
  if not ready and stand.up then
    run_probe(ped, frames, move)
    if not probe and not stand.flat_map then
      stand.flat_tries = stand.flat_tries + 1
      if stand.flat_tries >= 3 then
        stand.up = false
        vh.log("rider: he doesn't stand up on two wheels: can't tell which way he moves")
      end
    end
  elseif probe then
    probe = nil
    vh.bone_transform_clear(ped)
  end
  -- Along with the bike and the stick, a little.
  spring(back, rad(5) * (pad.ly or 0), dt, 5)
  spring(side, clamp(lean, -rad(45), rad(45)) * 0.85 + rad(5) * (pad.lx or 0), dt, 7)
  spring(look, -rad(20) * (pad.lx or 0), dt, 8)
  stand.time = (stand.time or 0) + dt
  -- How hard he works it round: the stick first, then what the bike does. It goes a bit too far and comes back, like a body does.
  spring(stand.turn, clamp(0.65 * (pad.lx or 0) + 0.5 * clamp(lean, -rad(25), rad(25)) / rad(25), -1, 1), dt, 5)
  if ready then stand.e = clamp(stand.e + (stand.up and ON_FLAT.UP or -ON_FLAT.DOWN) * dt, 0, 1) end
  stand.free = smooth(stand.e / ON_FLAT.HANDS) -- his hands let go first, and are back last
  if stand.e <= 0 and not stand.up then
    vh.bone_transform_clear(ped)
    let_go()
    return
  end
  if stand.e > 0 then
    vh.emit("bikelifevice.hands_off", 1) -- sound.lua: nobody on the throttle
    sent = stand_up(ped, bike, out, move, level, bike_axes, frames, tip, dt)
    if stand.failed then stand.failed = nil; vh.bone_transform_clear(ped); let_go(); return end
    for _, a in ipairs(ARMS) do roll_forearm(out, a, a.on_low.way, a.on_low.held, a.on_low.calm) end
    hold_still(stand.up and 1 or smooth(stand.e))
    for _, b_ in ipairs(STILL_TOO) do out[b_] = out[b_] or ONE end
    for _, b_ in ipairs(still.necks or {}) do out[b_] = out[b_] or ONE end
    push_there(frames.root, ped, sent, math.max(1, ready.hips.late), move)
  end
  for bone, q in pairs(out) do set(ped, bone, q) end
  for bone, v in pairs(move) do vh.bone_transform(ped, bone, v.x, v.y, v.z, 1, 1, 1) end
  table.insert(turns, 1, out)
  table.insert(shifts, 1, sent)
  turns[6], shifts[6] = nil, nil
end

---------------------------------------------------------------- every frame
local watch_at, arms_at = -99, -99
local slow_told = {}
part.on_frame(function()
  local t = vh.game_time() / 1000
  local dt = t - clock_was
  clock_was = t
  if dt <= 0 then return end        -- paused
  dt = clamp(dt, 0.001, 0.05)
  clock = clock + dt

  local ped = vh.native("PLAYER::PLAYER_PED_ID")
  local bike = ped and vh.native("PED::GET_VEHICLE_PED_IS_USING", ped, false)
  local other = bike and stand.bike and stand.bike ~= tostring(bike) -- straight from one bike onto the next: nothing of the last one counts
  stand.bike = bike and tostring(bike) or nil
  -- While nothing of ours is on him BikeRiderStill notes how the small bones around his shoulders sit, on foot too.
  if clock - arms_at > 0.15 and not rider and not stand.flat and weight <= 0 and (not bike or quiet > 8) then
    arms_at = clock
    vh.emit("bikelifevice.arms", 1)
  end
  if not bike or other or not BIKES[vh.model_key(bike)] then
    if rider then let_go() end
    stand.near = nil
    stand.was, stand.taps, stand.rest, stand.flat, stand.up = true, 0, 0, false, false
    shape, stand.hips, past, stand.sit, stand.height, looks = nil, nil, {}, nil, nil, {}
    bars = { tries = 0 }
    mounted, known_for = clock, nil
    for _, a in ipairs(ARMS) do a.hold = nil end
    return
  end
  quiet = quiet + 1
  bars.bike = bike
  -- BikeRiderCloth puts his watch back on his wrist in a trick, but first it has to see him ride for a moment, and it only
  -- looks at him once a bone of his was set. So one is set to nothing and let go straight away, from when he gets on.
  if clock - watch_at > 0.5 then
    watch_at = clock
    if not rider and vh.bone_rotation(ped, HEAD, 0, 0, 0) then vh.bone_rotation_clear(ped) end
    vh.emit("bikelifevice.watch", 1) -- BikeRiderStill remembers where it goes, for when there was no such moment
  end
  if (rider or (stand.taps or 0) > 0) and vh.native("PED::IS_PED_RAGDOLL", ped) then -- he's falling: hands off
    if rider then let_go() end
    stand.taps, stand.calm, stand.was = 0, 0, true
    return
  end

  -- For the log: which trick is on when this takes over 5 ms a frame, once for each and again when it got a good deal worse.
  if rider and vh.perf then
    local ms = vh.perf()
    if ms > 5 then
      local sit = SIT[drag.free]
      local what = drag.e > 0 and (sit and sit.name or drag.free and "no-hander" or drag.two_e > 0 and "two hand drag" or "hand drag") or stand.e > 0 and "standing" or "plain wheelie or stoppie"
      if ms > (slow_told[what] or 0) * 1.3 then
        slow_told[what] = ms
        vh.log(string.format("rider: over 5 ms: %s, %.1f ms a frame on average, front up %.0f", what, ms, deg(drag.tip or 0)))
      end
    end
  end

  -- Never drag the game down: if this gets slow, leave him alone for a while.
  if resting > 0 then resting = resting - dt; return end
  if rider and vh.perf then
    slow_time = vh.perf() > (drag.e > 0 and 10 or 6) and slow_time + dt or 0
    if slow_time > 1.5 then
      vh.log(string.format("rider: too slow (%.0f ms a frame), left alone for 20 s", vh.perf()))
      let_go()
      slow_time, resting = 0, 20
      return
    end
  end

  -- The bike as the rider sees it: how far it's up, leaning and pointing.
  local r = vh.native("ENTITY::GET_ENTITY_ROTATION", bike, 2)
  local cy, sy, cp, sp, cr, sr = cos(r.z), sin(r.z), cos(r.x), sin(r.x), cos(r.y), sin(r.y)
  local rx, ry, rz = cy * cr - sy * sp * sr, sy * cr + cy * sp * sr, -cp * sr
  local tip, lean, head = math.atan(sp, cp * cr), math.asin(clamp(-rz, -1, 1)), math.atan(ry, rx)
  drag.tip = tip
  local right, ahead = V(cos(head), sin(head), 0), V(-sin(head), cos(head), 0)
  local bike_y = V(-sy * cp, cy * cp, sp)
  local bike_axes = { x = V(rx, ry, rz), y = bike_y, z = cross(V(rx, ry, rz), bike_y) }

  if not known_for then
    known_for = vh.model_key(bike)
    local k = known[known_for]
    if k and k.sit then stand.sit, stand.height, stand.hips = k.sit, k.height, true end
  end
  remember(bike, bike_axes)
  find_bars(bike, bike_axes, dt)
  if QUADS[known_for] then QUADS.look(QUADS[known_for], bike, bike_axes, tip) end
  local flat = vh.native("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", bike)
  local flying = vh.native("ENTITY::IS_ENTITY_IN_AIR", bike)
  air_for = flying and air_for + dt or 0
  -- A bump that lifts the back wheel for a moment doesn't end a trick.
  local bump = (stand.on or drag.on) and weight > 0.5 and air_for < 0.3
  local up = math.abs(tip) > rad(weight > 0 and 6 or 10) and math.abs(tip) < rad(112) and (not flying or bump)
    and (not flat or math.abs(tip) > rad(20))
  if up and flat then -- both wheels on a steep hill is just riding: up on one wheel the bike's middle is higher
    local h = vh.native("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", bike, false)
    if type(h) == "number" and h < 0.45 + 0.55 * math.abs(sin(tip)) then up = false end
  end
  -- Standing up while just riding along. Until he sits again nothing else is done with him.
  do
    local pad = vh.pad() or { lx = 0, ly = 0 }
    if (pad.rx or 0) ^ 2 + (pad.ry or 0) ^ 2 < 0.35 ^ 2 then drag.ready = true end -- the stick was let go: the next push counts
    stand.presses(pad.rs and true or false, bike, tip, flat, flying, not stand.flat and (up or weight > 0 or rider ~= nil), dt)
    if stand.flat then
      drag.wait = nil
      stand.along(ped, bike, bike_axes, { x = right, y = ahead, z = V(0, 0, 1) }, tip, lean, pad, flat, flying, dt)
      return
    end
  end
  drag.tank = SIT.TANK[vh.model_key(bike)]
  drag.near = up and SIT.AFTER or math.max(0, drag.near - dt)
  drag.lifted = up and tip > 0
  -- The high chair is his whatever the bike does, until he is back from it.
  local chair = drag.on and drag.up == "chair" or drag.e > 0 and drag.free == "chair"
  weight = clamp(weight + ((up or chair) and 3 or -4) * dt, 0, 1)
  if weight <= 0 and (stand.e <= 0 or flying) then
    local waited = drag.wait
    if rider then let_go() end
    if drag.near > 0 then -- just down again: only the high chair can start
      drag.wait = waited
      drag_buttons(vh.pad() or {}, tip, false, dt)
      if drag.on then vh.log("rider: high chair on") end
    end
    -- Riding normally: note his pose now and then, once nothing of ours is left on him.
    local settled = clock - mounted > 1.5 -- before that he is still getting on
    if quiet > 8 and flat and math.abs(tip) < rad(8) and (settled or not known[known_for]) then
      if settled and not known[known_for] then stand.sit = nil; known[known_for] = {} end -- start again, sitting down
      find_seat(ped, bike, bike_axes, tip)
      if settled and stand.hips then known[known_for] = { sit = stand.sit, height = stand.height } end
    end
    if quiet > 8 and flat and clock - shape_at > 3 and (shape or clock - mounted > 1.5) then
      spines = spines or find_spine(ped)
      measure(ped, bike, bike_axes, true)
    end
    if quiet > 8 and flat and math.abs(tip) < rad(8) then look_at_grip(ped, bike_axes, past[2] and len(sub(past[1].p, past[2].p)) / dt or 0) end
    return
  end

  if ped ~= rider then
    if rider then let_go(); weight = 0.01 end
    spines = spines or find_spine(ped)
    if quiet > 8 or not shape then measure(ped, bike, bike_axes) end -- his pose as the wheelie starts
    settle_grip(bike)
    rider = ped
  end

  local pad = vh.pad() or { lx = 0, ly = 0 }

  -- A quick tap of R3 is the trick button. Holding it still looks behind.
  tapped = false
  if pad.rs then
    rs_held = rs_held + dt
  else
    tapped = rs_held > 0 and rs_held < 0.35
    rs_held = 0
  end
  if tapped then drag.wait = nil end
  drag.out = tapped and drag.on -- that click ends the trick and doesn't stand him up
  if drag.out then tapped = false end
  local may_stand = STAND and legs_ok and not stand.broken and not BICYCLES[vh.model_key(bike)] and not NO_STAND[vh.model_key(bike)]
  drag.seats = not BICYCLES[vh.model_key(bike)] and not NO_STAND[vh.model_key(bike)] -- the ones where he leaves his seat: not on every bike
  if may_stand then
    local ready = weight > 0.5 and tip > rad(14) and tip < rad(104)
    if tapped and (stand.on or ready) then
      stand.on = not stand.on
      vh.log("rider: " .. (stand.on and "standing up" or "sitting down"))
      if stand.on and stand.sit and stand.height then
        local seat = SEAT_HEIGHT[vh.model_key(bike)] or stand.height + clamp(stand.sit.z - 0.39, 0.68 - stand.height, 0.98 - stand.height)
        vh.log(string.format("rider: he sits %.2f over the bike's middle, which is %.2f up: %.2f ahead, seat taken as %.2f over the road", stand.sit.z, stand.height, stand.sit.y, seat))
      end
    end
    if stand.on and (weight < 0.5 or tip < rad(12)) then
      stand.on = false
      vh.log(string.format("rider: sitting down, the wheelie is ending (front up %.0f, in the air %.1f s)", deg(tip), air_for))
    end
  end
  local was_dragging, was_two, was_up = drag.on, drag.two, drag.up
  drag_buttons(pad, tip, drag.lifted, dt)
  -- From one trick into the other his hands go by the bars first, and the bars are straight again before he goes on.
  drag.rest = drag.e <= 0 and drag.free ~= drag.up and (drag.rest or 0) + dt or 0
  if drag.e <= 0 and (weight < 0.5 or drag.quiet or drag.rest > 0.2 and drag.lock == 0) then drag.free = drag.up end
  if drag.e <= 0 and SIT[drag.up] then drag.side = -1 end -- worked out for the left
  drag.quiet = drag.e <= 0 and not drag.on -- nothing of one was on him the frame before
  if drag.on and drag.up and drag.up ~= was_up or was_up and not drag.on then
    drag.log_at = clock + 1.5
    local sit_ = SIT[drag.on and drag.up or was_up]
    vh.log("rider: " .. (sit_ and sit_.name or "no-hander") .. (drag.on and " on" or " over"))
  elseif drag.on ~= was_dragging or was_up and not drag.up then
    if drag.on and drag.e <= 0 then -- the side the bike leans to, or he steers to. Straight up: left, his right hand has the throttle
      drag.side = (lean > rad(3) or (lean > -rad(3) and pad.lx > 0.35)) and 1 or -1
    end
    drag.log_at = clock + 1.5
    vh.log("rider: hand drag " .. (drag.on and (drag.side < 0 and "on, left hand" or "on, right hand") or "over"))
  elseif drag.two and not was_two then
    drag.log_at = clock + 1.5
    vh.log("rider: two hand drag on")
  end
  if drag.two or drag.two_e > 0 or drag.free == "free" and (drag.on or drag.e > 0) or drag.up == "free" then vh.emit("bikelifevice.hands_off", 1) end -- sound.lua: nobody on the throttle
  drag.want = drag.on and drag.free == drag.up and drag.was_down and drag.low <= 0 and weight > 0.5 and map and legs_ok and not stand.broken and #spines > 0
  local w = weight * weight * (3 - 2 * weight) * MOVE

  -- Forward and back: he throws his weight with the stick, and leans in over the bars
  -- as the bike stands up so he isn't hanging off the back of it.
  local sit = -rad(12) * clamp((deg(tip) - 15) / 55, -0.5, 1)
  spring(back, (sit + rad(13) * -pad.ly) * w, dt, 7)
  -- Side to side: into the turn, a little ahead of the bike.
  spring(side, (lean * 0.3 + rad(10) * pad.lx) * w, dt, 6)
  spring(look, -rad(20) * pad.lx * w, dt, 8)
  local b, s = back.v, side.v

  -- Directions as seen from his hips, which stay with the bike.
  local hips = frame(ped, PELVIS)
  local seat = hips -- his hips as the game has them, without what is done to them here
  local h_shift, h_tip = ZERO, ZERO
  local can = map and not probe and legs_ok and not stand.broken and HANDS_ON
  local was_on = hip.on > 0
  if hip.on <= 0 then hip_moved = nil end
  local footing = LEGS[1].down > 0 or LEGS[2].down > 0 or (hip.slide or 0) < -0.002
  hip.on = clamp(hip.on + ((can and footing and not stand.on and stand.e <= 0 and not drag.want and drag.e <= 0) and 2.5 or -5) * dt, 0, 1)
  if not can then hip.on = 0 end
  if hip.on > 0 then
    hip.k = hip.est and math.min(1, dt * 6) or 1
    game_pose(ped)
    local q = qmul(hip.root.q, hip.est[PELVIS].q)
    seat = { p = hips.p, x = qturn(q, V(1, 0, 0)), y = qturn(q, V(0, 1, 0)), z = qturn(q, V(0, 0, 1)) }
    -- With a foot down he slides back on the seat, which is down in a wheelie, until it reaches the road.
    local goal = 0
    for _, leg in ipairs(LEGS) do
      if leg.down > 0 and leg.over_by then
        goal = clamp(-leg.over_by / math.max(0.5, sin(tip)) - 0.03, -0.11, 0) * smooth(leg.down)
      end
    end
    hip.slide = (hip.slide or 0) + (goal - (hip.slide or 0)) * math.min(1, dt * 5)
    local hy = hip.slide * smooth(hip.on) * smooth(weight)
    h_shift = mulv(bike_axes.y, hy)
    h_tip = mulv(right, hy * 0.8)
    b = b + hy * 0.5
  end
  local h_right, h_ahead, h_up = into(seat, right), into(seat, ahead), into(seat, V(0, 0, 1))
  local l_shift, l_tip = into(seat, h_shift), into(seat, h_tip)

  local out, chest, short = {}, nil, 0
  local reach = 1
  local function lean_by(k)
    reach = k
    local start
    if hip.on > 0 then
      start = swing({ rot = ONE, off = ZERO }, mulv(l_tip, k), ZERO)
      start.off = add(start.off, mulv(l_shift, k))
    end
    chest = bend_spine(mulv(add(mulv(h_right, b), mulv(h_ahead, s)), k / math.max(#spines, 1)), out, start)
    if not HANDS_ON then return true end
    short = -1
    for _, a in ipairs(ARMS) do short = math.max(short, solve_arm(chest, a, out)) end
    return short <= 0
  end
  if not lean_by(1) then -- arms at full stretch: as far as he can lean and still hold on, without steps
    local low, high = 0, 1
    for _ = 1, 7 do
      local mid = (low + high) / 2
      if lean_by(mid) then low = mid else high = mid end
    end
    lean_by(low)
  end
  -- Head: eyes on the road, level, looking into the turn.
  local nod = -clamp(tip * 0.4, -rad(15), rad(26)) * w - b * reach * 0.6
  local h_turn = add(add(mulv(h_right, nod), mulv(h_ahead, -(s * reach + lean * w) * 0.6)), mulv(h_up, look.v))
  h_turn = add(h_turn, mulv(l_tip, -0.8 * reach)) -- his head stays level over it all
  out[HEAD] = qexp(into(axes(chest, shape[HEAD]), h_turn))
  if hip.on > 0 and turns[1] then
    for _, leg in ipairs(LEGS) do
      if not leg.sent and turns[1][leg.thigh] then
        local now = { turns[1][leg.thigh], turns[1][leg.calf] or ONE, turns[1][leg.foot] or ONE }
        leg.sent = { now, now }
      end
    end
  end
  feet(ped, bike, hips, out, tip, lean, pad.lx, { x = right, y = ahead, z = V(0, 0, 1) }, dt)
  -- Standing up waits for a foot that is down to come back first.
  local move = {}
  local idle = LEGS[1].down <= 0 and LEGS[2].down <= 0
  local sent = {}
  local frames = { root = frame(ped, ROOT), bike = bike_axes, road = { x = right, y = ahead, z = V(0, 0, 1) } }
  if hip.on > 0 then
    hip_moved = mulv(h_shift, reach)
    set_hips(hip_moved, mulv(h_tip, reach), bike_axes, frames, out, move, sent)
  elseif was_on then
    hip_moved, hip.slide = nil, 0
    vh.bone_transform_clear(ped)
    for _, l in ipairs(LEGS) do out[l.thigh], out[l.calf], out[l.foot] = ONE, ONE, ONE end
    out[PELVIS], out[SPINE_ROOT], hip.est = ONE, ONE, nil
  end
  if stand.e <= 0 and drag.e <= 0 and weight >= 1 and (may_stand or DRAG and legs_ok and not stand.broken) then
    if not map and tip > rad(22) and tip < rad(78) then
      run_probe(ped, frames, move)
      watch_grip(ped)
    elseif probe then
      probe = nil
      vh.bone_transform_clear(ped)
    else
      watch_grip(ped)
    end
  elseif probe then
    probe = nil
    vh.bone_transform_clear(ped)
  end
  if stand.e > 0 or (stand.on and idle and drag.e <= 0 and hip.on <= 0 and map and stand.base and stand.sit and stand.height) then
    stand.e = clamp(stand.e + (stand.on and 0.95 or weight < 0.9 and -2.6 or -1.1) * dt, 0, 1)
    if stand.e > 0 then
      sent = stand_up(ped, bike, out, move, frames.road, bike_axes, frames, tip, dt)
      if stand.failed then stand.failed = nil; let_go(); return end
      foot_note = string.format(", standing %.1f, hips up %.0f cm (off by %.0f), hands off the bars L %.0f R %.0f, moved over %.0f, arms short %.0f cm, bent %.0f, fixed to %s (%.0f), game grip off by %.0f cm, foot from its spot %.0f %.0f %.0f, seat %.2f (sat at %.2f %.2f, bike %.2f up, toes %.0f)",
        stand.e, stand.up_by * 100, stand.miss * 100, stand.hands and stand.hands[1] or -1, stand.hands and stand.hands[2] or -1, (stand.shift or 0) * 100, math.max(0, stand.arms) * 100, deg(stand.fit.bend), stand.base, stand.err[stand.base] * 100, stand.grip_off * 100,
        stand.feet and stand.feet.x or 0, stand.feet and stand.feet.y or 0, stand.feet and stand.feet.z or 0,
        stand.seat, stand.sit.y, stand.sit.z, stand.height, deg(LEGS[1].hang or -9))
    else
      vh.bone_transform_clear(ped)
      for _, l in ipairs(LEGS) do out[l.thigh], out[l.calf], out[l.foot] = ONE, ONE, ONE end
      out[PELVIS], out[SPINE_ROOT] = ONE, ONE
      stand.est, stand.fit = nil, nil
    end
  elseif drag.e > 0 or (drag.want and idle and hip.on <= 0 and stand.sit and stand.hips) then
    local sit_ = SIT[drag.free]
    drag.e = clamp(drag.e + (drag.want and (sit_ and SIT.UP or 1.5) or weight < 1 and -4 or sit_ and -SIT.DOWN or -1.6) * dt, 0, 1)
    if drag.e > 0 then
      sent = hang(ped, bike, out, move, frames.road, bike_axes, frames, tip, dt)
    else
      vh.bone_transform_clear(ped)
      for _, b_ in ipairs(drag.bones) do out[b_] = out[b_] or ONE end
      for _, l in ipairs(LEGS) do out[l.thigh], out[l.calf], out[l.foot] = ONE, ONE, ONE end
      out[PELVIS], out[SPINE_ROOT] = ONE, ONE
      drag.est, drag.floor, drag.ground, drag.two_e = nil, nil, nil, 0
    end
  elseif stand.err then
    foot_note = foot_note .. string.format(", grip from root %.0f, now %.0f, ago %.0f %.0f %.0f cm", stand.err.root * 100, stand.err.now * 100,
      stand.err.ago1 * 100, stand.err.ago2 * 100, stand.err.ago3 * 100)
  end
  for _, a in ipairs(ARMS) do
    local on_low = (stand.e > 0 or drag.e > 0) and a.on_low
    if not on_low then
      local low, hand = shape[a.low], shape[a.hand]
      local back_ = qback(qaxes(low.x, low.y, low.z))
      on_low = { way = qturn(back_, sub(hand.p, low.p)), held = qmul(back_, qaxes(hand.x, hand.y, hand.z)) }
    end
    roll_forearm(out, a, on_low.way, on_low.held, on_low.calm)
  end
  local e_ = math.max(drag.e, stand.e)
  if e_ > 0 then
    -- Held while he does it. On his way back the game takes him over again bit by bit.
    hold_still((drag.want or stand.on) and 1 or smooth(e_))
    for _, b_ in ipairs(STILL_TOO) do out[b_] = out[b_] or ONE end
    for _, b_ in ipairs(still.necks or {}) do -- so that his clothes go with these too
      if not (drag.e > 0 and drag.twins[b_]) then out[b_] = out[b_] or ONE end
    end
  else
    hold_still(0)
  end
  if e_ > 0 then push_there(frames.root, ped, sent, math.max(1, map and map.hips.late or 1), move) end
  for bone, q in pairs(out) do set(ped, bone, q) end
  for bone, v in pairs(move) do vh.bone_transform(ped, bone, v.x, v.y, v.z, 1, 1, 1) end
  table.insert(turns, 1, out)
  table.insert(shifts, 1, sent)
  turn_bars(bike, dt)
  if #turns > 5 then turns[6], shifts[6] = nil, nil end

  log_wait = log_wait - dt
  if LOG and log_wait <= 0 then
    log_wait = stand.e > 0 and 0.25 or 1
    if bars.now then
      local d = {}
      for i, a in ipairs(ARMS) do d[i] = sub(into(bike_axes, sub(place(ped, a.hand), past[1].p)), bars.now[i]) end
      foot_note = foot_note .. string.format(", wrists from the real grips L %.0f (%.2f %.2f %.2f) R %.0f (%.2f %.2f %.2f), grips read %.0f cm from home",
        len(d[1]) * 100, d[1].x, d[1].y, d[1].z, len(d[2]) * 100, d[2].x, d[2].y, d[2].z, len(sub(bars.seen[1], bars.home[1])) * 100)
    end
    foot_note = foot_note .. string.format(", forearms rolled %.0f %.0f, wrists wanted %.0f %.0f", ARMS[1].roll or 0, ARMS[2].roll or 0, ARMS[1].bend or 0, ARMS[2].bend or 0)
    local moved = {}
    for i, a in ipairs(ARMS) do
      moved[i] = len(sub(into(hips, sub(place(ped, a.hand), hips.p)), shape[a.hand].p)) * 100
    end
    vh.log(string.format("rider: tip %.0f lean %.0f stick %.1f %.1f body back %.0f side %.0f reach %.1f, hands moved L %.0f R %.0f cm, %.1f ms%s",
      deg(tip), deg(lean), pad.lx, pad.ly, deg(b), deg(s), reach, moved[1], moved[2], vh.perf and vh.perf() or 0, foot_note))
  end
end)

part.on_unload(function() let_go() end)
