-- BikeLifeVice 1.1.2 by DatSavageCactus: the rider
-- Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
-- Moves the rider's body during wheelies and stoppies.
-- Goes with bike_tricks.luau, which handles the bike. This only touches the rider.
-- Needs BikeRiderFast.asi in the mods folder, or moving him is very slow.
-- Saving this file while the game runs reloads it.

local MOVE = 1.0        -- how much he moves. 0.5 = calmer, 1.5 = wilder
local LOG = false         -- a line a second in ViceHook.log while he moves
local HANDS_ON = true   -- keeps his hands on the bars while his body moves
local FOOT_DOWN = 1.5   -- puts a foot down in wheelies slower than this, m/s (1.5 is about 3 mph). 0 = never
local STAND = true      -- tap the right stick (R3) in a wheelie: he stands up on the seat. Again: sits down

local SEAT = 0          -- moves his feet when he stands on the seat, metres. Lower (-0.05) if they float
-- How high the seat is over the road. Bikes not listed use the lowest he has sat while riding.
local SEAT_HEIGHT = {
  [0x10D323D555AC74DB] = 0.83, -- sanchez
}

local BIKES = {
  [0x10D323D555AC74DB] = true, -- sanchez
  [0x502184DCCEADEC47] = true, -- manchez
  [0xC63881012176A9D4] = true, -- enduro
  [0x0664E3ECEF2012C2] = true, -- cliffhanger
  [0xBBE573F0B7DA49A8] = true, -- double
  [0x736D06980A834213] = true, -- carbonrs
  [0x3E6C5CF47EB6609D] = true, -- lectro
  [0xC7F646CD87F9A2F4] = true, -- fcr
  [0x87B6C9B709DD0B2F] = true, -- esskey
  [0x64C00B97DCD65192] = true, -- aphid
}

-- Bicycles: he rides them the same way, but doesn't stand on the seat.
local BICYCLES = {
  [0x70D54E4D43616BCB] = true, -- bmx
  [0xC90B5928E300DA7F] = true, -- cruiser
  [0x475005FA83394E3E] = true, -- crusher
  [0x80E3E11FE143AFD4] = true, -- erode
  [0x51FE21298AB08763] = true, -- lombike
  [0xB8A9409BD69C586C] = true, -- scorcher
  [0xC6886898E7AAE4AF] = true, -- tribike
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
local function frame(ped, bone)
  local p = place(ped, bone)
  return {
    p = p,
    x = norm(sub(place(ped, bone, V(0.3, 0, 0)), p)),
    y = norm(sub(place(ped, bone, V(0, 0.3, 0)), p)),
    z = norm(sub(place(ped, bone, V(0, 0, 0.3)), p)),
  }
end
local function into(f, v) return V(dot(v, f.x), dot(v, f.y), dot(v, f.z)) end
local PELVIS = tag("SKEL_PELVIS")
local HEAD = tag("SKEL_HEAD")
local ROOT, SPINE_ROOT = tag("SKEL_ROOT"), tag("SKEL_SPINE_ROOT")
local SPINES = { "SKEL_SPINE0", "SKEL_SPINE1", "SKEL_SPINE2", "SKEL_SPINE3" }
local ARMS = {}
for _, s in ipairs({ "L", "R" }) do
  ARMS[#ARMS + 1] = { side = s, up = tag("SKEL_" .. s .. "_UPPERARM"), low = tag("SKEL_" .. s .. "_FOREARM"),
    hand = tag("SKEL_" .. s .. "_HAND") }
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
local stand = { on = false, e = 0, broken = false, off = 0 } -- standing on the seat; e: 0 sitting, 1 up
local rs_held, tapped = 0, false      -- how long R3 has been down
local probe, map, map_tries = nil, nil, 0 -- which way the game moves him, measured once
local turns, shifts = {}, {} -- what was set on him the last few frames, newest first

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

local function let_go()
  if rider then
    vh.bone_rotation_clear(rider)
    if stand.e > 0 or probe then vh.bone_transform_clear(rider) end
  end
  rider, weight, quiet = nil, 0, 0
  for _, leg in ipairs(LEGS) do leg.down, leg.pose, leg.sent = 0, nil, nil end
  slow_for, side_for, foot_note = 0, 0, ""
  stand.on, stand.e, stand.off, stand.est, stand.fit, stand.o = false, 0, 0, nil, nil, nil
  turns, shifts, probe = {}, {}, nil
  back, side, look = { v = 0, s = 0 }, { v = 0, s = 0 }, { v = 0, s = 0 }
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
  local a, b = frame(ped, ROOT), place(ped, PELVIS)
  local lifts = vh.bone_transform and vh.bone_transform(ped, PELVIS, 0, 0, 0, 1, 1, 1)
    and vh.bone_transform(ped, SPINE_ROOT, 0, 0, 0, 1, 1, 1) and vh.bone_rotation(ped, SPINE_ROOT, 0, 0, 0)
    and vh.bone_rotation(ped, PELVIS, 0, 0, 0)
  if vh.bone_transform_clear then vh.bone_transform_clear(ped) end
  stand.broken = not lifts or len(a.x) < 0.5 or len(sub(b, a.p)) > 1.4
  vh.log(string.format("rider can stand up: %s (root to hips %.0f cm)", stand.broken and "NO" or "yes", len(sub(b, a.p)) * 100))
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
  if not stand.sit or hips.z < stand.sit.z then
    stand.sit = hips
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

-- His grip on the bars, from many looks while he rides with both hands on them. The middle one
-- of each number is used, so a moment with a hand off or the bars turned doesn't count.
local looks, look_at, mounted = {}, -99, -99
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
  for _, a in ipairs(ARMS) do take(a.up); take(a.low); take(a.hand) end
  shape, shape_at = got, clock
  -- How his feet sit on the pegs, from the bike: on the ground they lie the same way.
  for _, leg in ipairs(LEGS) do
    local f = frame(ped, leg.foot)
    leg.rest = qaxes(into(bike_axes, f.x), into(bike_axes, f.y), into(bike_axes, f.z))
    -- On the peg his toes hang down. Level the sole: with it flat the toe bone is some 25
    -- degrees under the ankle.
    local toe = into(bike_axes, sub(place(ped, leg.toe), f.p))
    local l = len(toe)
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

local function bend_spine(turn, out)
  local m = { rot = ONE, off = ZERO }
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
-- How high the bike's middle is over the road. The rear wheel is on it, so there is a
-- good guess to check the game's own answer against.
local function road_below(bike, tip)
  local guess = 0.68 * sin(tip) + 0.21 * cos(tip) + 0.33
  local h = vh.native("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", bike, false)
  if type(h) == "number" and math.abs(h - guess) < 0.4 then return h, "" end
  return guess, " (guessed)"
end

local ANKLE = 0.09       -- ankle over the road with the foot flat
local TOES = 0.21        -- and up on his toes

-- Turns one leg so its foot is on the road beside the bike. `leg.down` is how far along
-- that is, 0 to 1. The game moves his legs about in a wheelie, so where it has them is
-- worked out as he goes: what is seen, less what was turned here.
local function solve_leg(ped, leg, hips, out, road, level, dt)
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
  local spot = add(hip, add(mulv(level.x, leg.side * 0.2), mulv(level.y, 0.1 + 0.03 * sin(clock * 3.1))))
  local upper, lower = len(leg.knee), len(leg.ankle)
  local most = upper + lower - 0.012
  local flat = 0.2 * 0.2 + 0.1 * 0.1
  local reach = sqrt(math.max(0.01, most * most - flat))
  local need = hip.z - road - reach             -- how high his ankle ends up at full stretch
  local ankle = clamp(need, ANKLE, TOES)
  leg.short = need - TOES                        -- over 0: he can't touch
  spot.z = road + ankle + 0.008 * (1 + sin(clock * 6.3))
  local goal = into(hips, sub(spot, hip))
  local d, far = norm(goal), clamp(len(goal), math.abs(upper - lower) + 0.02, most)

  -- Knee forward and out.
  local pole = into(hips, add(mulv(level.y, 1), mulv(level.x, leg.side * 0.45)))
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
  -- Foot level with the road, up on the toes when it's a stretch, pointing out a little.
  local point = math.asin(clamp((ankle - ANKLE) / 0.2, 0, 0.7))
  local lie = qmul(qexp(V(0, 0, -leg.side * rad(12))), qmul(qexp(V(-point, 0, 0)), leg.rest))
  local g_foot = qmul(qaxes(into(hips, level.x), into(hips, level.y), into(hips, level.z)), lie)

  local e = leg.down * leg.down * (3 - 2 * leg.down)
  local q = {
    qpart(qmul(qback(a_thigh), g_thigh), e),
    qpart(qmul(qback(leg.pose[2]), qmul(qback(g_thigh), g_calf)), e),
    qpart(qmul(qback(leg.pose[3]), qmul(qback(g_calf), g_foot)), e),
  }
  out[leg.thigh], out[leg.calf], out[leg.foot] = q[1], q[2], q[3]
  leg.sent = leg.sent or { { ONE, ONE, ONE } }
  leg.sent[#leg.sent + 1] = q
  if #leg.sent > 2 then table.remove(leg.sent, 1) end -- what is seen is a frame or so old
  leg.over = ff.p.z - road
end

local function feet(ped, bike, hips, out, tip, lean, stick, level, dt)
  local speed = vh.native("ENTITY::GET_ENTITY_SPEED", bike) or 99
  local good = legs_ok and not stand.on and stand.e <= 0 and FOOT_DOWN > 0 and tip > rad(14) and tip < rad(78) and math.abs(lean) < rad(35)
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
      solve_leg(ped, leg, hips, out, road, level, dt)
      foot_note = string.format(", %s foot down %.1f, ankle %.0f cm over the road%s", leg.name, leg.down, leg.over * 100, how)
    elseif leg.sent then
      out[leg.thigh], out[leg.calf], out[leg.foot] = ONE, ONE, ONE
      leg.sent, leg.pose = nil, nil
    end
  end
end

---------------------------------------------------------------- standing on the seat
-- Everything here is measured from his root, which the game keeps fixed to the bike.
-- A piece is { p = place, q = which way it's turned }.
local function on(a, b) return { p = add(a.p, qturn(a.q, b.p)), q = qmul(a.q, b.q) } end -- b given from a
local function from(a, b) return { p = qturn(qback(a.q), sub(b.p, a.p)), q = qmul(qback(a.q), b.q) } end
local function mix(a, b, k) return add(a, mulv(sub(b, a), k)) end
local function qmix(a, b, k) return qunit(qmul(qpart(qmul(b, qback(a)), k), a)) end
local function smooth(k) k = clamp(k, 0, 1); return k * k * (3 - 2 * k) end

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
local function roll_forearm(out, arm, way, held)
  local h = out[arm.hand]
  if not h or len(way) < 0.05 then return 0 end
  if LOG then arm.bent = deg(len(qlog(h))) end
  local along = norm(way)
  local mine = qturn(qback(held), along) -- the same line, as the hand sees it
  local roll = 2 * math.atan(h[1] * mine.x + h[2] * mine.y + h[3] * mine.z, h[4])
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
  if good then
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
local function stand_spot(root, bx, by, bz, bike, dt)
  local high = SEAT_HEIGHT[vh.model_key(bike)]
  local seat = high and high - stand.height or clamp(stand.sit.z - 0.39, 0.68 - stand.height, 0.98 - stand.height)
  stand.seat = seat
  -- From the bike's own place, or where it was when he was seen.
  local i = ({ now = 1, ago1 = 2, ago2 = 3, ago3 = 4 })[stand.base] or 1
  local at_ = past[i] or past[1]
  local o = into(root, sub(at_.p, root.p))
  stand.o = stand.o and mix(stand.o, o, math.min(1, dt * 15)) or o
  return add(stand.o, add(mulv(by, stand.sit["y" .. i] - 0.1), mulv(bz, seat + 0.1 + SEAT)))
end

local BEND_FREE, BEND_MORE = rad(10), rad(12) -- how far a wrist bends freely, and how much more at the very most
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
  local late = math.max(1, map.hips.late)
  local was, moved = turns[late] or {}, shifts[late] or {}
  local function learn(bone, parent, now)
    local r = from(parent, now)
    if was[bone] then r.q = qmul(r.q, qback(was[bone])) end
    if moved[bone] then r.p = sub(r.p, moved[bone]) end
    local e = est[bone]
    if not e then est[bone] = r; return r end
    e.p, e.q = mix(e.p, r.p, k), qmix(e.q, r.q, k)
    return e
  end
  local still = { p = ZERO, q = ONE }
  local hips, low = see(PELVIS), see(SPINE_ROOT)
  local hips0, low0 = learn(PELVIS, still, hips), learn(SPINE_ROOT, still, low)
  local top = spines[#spines]
  local chest = see(top)
  local c = from(low, chest) -- his spine as it is, with whatever bend is on it
  stand.chest = first and c or { p = mix(stand.chest.p, c.p, k), q = qmix(stand.chest.q, c.q, k) }
  local function limb(parent, a, b, d)
    local fa, fb, fd = see(a), see(b), see(d)
    return { learn(a, parent, fa), learn(b, fa, fb), learn(d, fb, fd) }
  end

  local X, Y, Z = into(root, level.x), into(root, level.y), into(root, level.z)
  local bx, by, bz = into(root, bike_axes.x), into(root, bike_axes.y), into(root, bike_axes.z)
  for _, a in ipairs(ARMS) do a.limb = limb(chest, a.up, a.low, a.hand) end
  for _, l in ipairs(LEGS) do l.limb = limb(hips, l.thigh, l.calf, l.foot) end

  -- Where the seat and bars are, from whatever is fixed to the bike.
  local base = bases(ped)[stand.base]
  local r_q = qaxes(root.x, root.y, root.z)
  local fixed = from({ p = root.p, q = r_q }, base)
  stand.fixed = first and fixed or { p = mix(stand.fixed.p, fixed.p, math.min(1, dt * 15)), q = qmix(stand.fixed.q, fixed.q, math.min(1, dt * 15)) }
  for _, a in ipairs(ARMS) do a.grip = on(stand.fixed, a.rest[stand.base]) end
  if bars.now then -- the grips are known: nothing to work out
    for i, a in ipairs(ARMS) do
      local v = add(bars.now[i], a.hold or HAND_BACK)
      local w_ = add(past[1].p, add(add(mulv(bike_axes.x, v.x), mulv(bike_axes.y, v.y)), mulv(bike_axes.z, v.z)))
      a.grip.p = into(root, sub(w_, root.p))
    end
  end

  -- His feet on the seat, towards the back of it, and the bars.
  local seat = stand_spot(root, bx, by, bz, bike, dt) -- an ankle's height over it
  local chest0 = on(low0, stand.chest)
  local shoulders = mulv(add(on(chest0, ARMS[1].limb[1]).p, on(chest0, ARMS[2].limb[1]).p), 0.5)
  local trunk = sub(shoulders, hips0.p)
  local bars = sub(mulv(add(ARMS[1].grip.p, ARMS[2].grip.p), 0.5), seat)
  local tall = sqrt(dot(trunk, Y) ^ 2 + dot(trunk, Z) ^ 2)
  local arm = len(ARMS[1].limb[2].p) + len(ARMS[1].limb[3].p)
  local leg = len(LEGS[1].limb[2].p) + len(LEGS[1].limb[3].p)
  -- Shoulders and grips are further out than his middle: take that off the arm's reach.
  local wide = 0
  for _, a_ in ipairs(ARMS) do wide = math.max(wide, math.abs(dot(sub(a_.grip.p, on(chest0, a_.limb[1]).p), X))) end
  local h, a, bend = posture(dot(bars, Y), dot(bars, Z), tall, sqrt(math.max(0.04, arm * arm - wide * wide)), leg)
  local fit = stand.fit
  if fit then
    -- Eased twice, so a new best pose is slid into and never stepped into.
    local f, g = math.min(1, dt * 7), fit.next
    g.h, g.a, g.bend = g.h + (h - g.h) * f, g.a + (a - g.a) * f, g.bend + (bend - g.bend) * f
    fit.h, fit.a, fit.bend = fit.h + (g.h - fit.h) * f, fit.a + (g.a - fit.a) * f, fit.bend + (g.bend - fit.bend) * f
  else
    fit = { h = h, a = a, bend = bend, next = { h = h, a = a, bend = bend } }
    stand.fit = fit
  end

  -- Up off the seat first, then one foot after the other.
  local e = stand.e
  local rise = smooth(e / 0.95)
  local sway = rise * rad(1.6)
  local spot = add(seat, add(mulv(Z, fit.h), mulv(Y, fit.a)))
  local lean_now = math.atan(dot(trunk, Y), dot(trunk, Z))
  local over = (fit.bend - lean_now) * rise + sway * sin(clock * 2.3)
  local tilt = (side.v * 0.7 + sway * sin(clock * 1.7)) * rise
  local turn = qmul(qexp(mulv(Y, tilt)), qexp(mulv(X, -over)))
  local at_hips = add(mix(hips0.p, spot, rise), mulv(X, tilt * 0.25))
  local g_hips = { p = at_hips, q = qmul(turn, hips0.q) }
  local g_low = { p = add(at_hips, qturn(turn, sub(low0.p, hips0.p))), q = qmul(turn, low0.q) }
  -- That was worked out for the middle of his shoulders. One is always a bit further off, and he
  -- sways, so now each arm is checked by itself and he moves over until both hands reach.
  local g_chest = on(g_low, stand.chest)
  local shift = ZERO
  for _ = 1, 8 do
    for _, l in ipairs(LEGS) do -- his feet stay on the seat
      local way = sub(add(seat, mulv(bx, l.side * 0.08)), add(on(g_hips, l.limb[1]).p, shift))
      shift = add(shift, mulv(norm(way), math.max(0, len(way) - leg * 0.985)))
    end
    for _, a_ in ipairs(ARMS) do -- last, so the hands win
      local way = sub(a_.grip.p, add(on(g_chest, a_.limb[1]).p, shift))
      shift = add(shift, mulv(norm(way), math.max(0, len(way) - arm * 0.97)))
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
  lift(PELVIS, g_hips.p, hips0.p, map.hips)
  lift(SPINE_ROOT, g_low.p, low0.p, map.low)
  out[PELVIS], out[SPINE_ROOT] = qmul(qback(hips0.q), g_hips.q), qmul(qback(low0.q), g_low.q)
  for _, b in ipairs(spines) do out[b] = qpart(out[b] or ONE, 1 - rise) end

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
    arm_.aim = goal.p
    stand.arms = math.max(stand.arms, short)
    for bone, q in pairs(o) do out[bone] = qmix(out[bone] or ONE, q, blend) end
    arm_.on_low = { way = l[3].p, held = l[3].q }
  end

  -- Legs: from the pegs onto the seat, left then right, each lifted clear on the way.
  for i, l in ipairs(LEGS) do
    local t0 = on(hips0, l.limb[1]); local k0 = on(t0, l.limb[2]); local f0 = on(k0, l.limb[3])
    local go = smooth((e - (i == 1 and 0.12 or 0.4)) / 0.45)
    local line = norm(sub(f0.p, t0.p))
    local knee = sub(k0.p, t0.p)
    knee = norm(sub(knee, mulv(line, dot(knee, line))))
    local there = add(seat, mulv(bx, l.side * 0.08))
    local arc = math.sin(math.pi * go)
    local p_ = add(mix(f0.p, there, go), add(mulv(bz, 0.1 * arc), mulv(bx, l.side * 0.12 * arc)))
    -- The seat slopes: his feet follow it as far as ankles go, toes out a little.
    local slope = clamp(tip, 0, rad(58)) * 0.95
    local lie = qmul(qaxes(X, Y, Z), qmul(qexp(V(slope, 0, 0)), qmul(qexp(V(0, 0, -l.side * rad(14))), l.rest)))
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
    stand.fails = (stand.fails or 0) + 1
    stand.failed = true
    if stand.fails >= 4 then stand.broken = true end
    if stand.fails % 2 == 0 then map, map_tries = nil, 0; vh.store.set("moves", "") end -- measure again
  end
  return sent
end

---------------------------------------------------------------- every frame
vh.on_frame(function()
  local t = vh.game_time() / 1000
  local dt = t - clock_was
  clock_was = t
  if dt <= 0 then return end        -- paused
  dt = clamp(dt, 0.001, 0.05)
  clock = clock + dt

  local ped = vh.native("PLAYER::PLAYER_PED_ID")
  local bike = ped and vh.native("PED::GET_VEHICLE_PED_IS_USING", ped, false)
  if not bike or not BIKES[vh.model_key(bike)] then
    if rider then let_go() end
    shape, stand.hips, past, stand.sit, stand.height, looks = nil, nil, {}, nil, nil, {}
    bars = { tries = 0 }
    mounted = clock
    for _, a in ipairs(ARMS) do a.hold = nil end
    return
  end
  quiet = quiet + 1
  bars.bike = bike
  if rider and vh.native("PED::IS_PED_RAGDOLL", ped) then let_go(); return end -- he's falling: hands off

  -- Never drag the game down: if this gets slow, leave him alone for a while.
  if resting > 0 then resting = resting - dt; return end
  if rider and vh.perf then
    slow_time = vh.perf() > 6 and slow_time + dt or 0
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
  local right, ahead = V(cos(head), sin(head), 0), V(-sin(head), cos(head), 0)
  local bike_y = V(-sy * cp, cy * cp, sp)
  local bike_axes = { x = V(rx, ry, rz), y = bike_y, z = cross(V(rx, ry, rz), bike_y) }

  remember(bike, bike_axes)
  find_bars(bike, bike_axes, dt)
  local flat = vh.native("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", bike)
  local flying = vh.native("ENTITY::IS_ENTITY_IN_AIR", bike)
  local up = math.abs(tip) > rad(weight > 0 and 6 or 10) and math.abs(tip) < rad(95) and not flying
    and (not flat or math.abs(tip) > rad(20))
  weight = clamp(weight + (up and 3 or -4) * dt, 0, 1)
  if weight <= 0 and (stand.e <= 0 or flying) then
    if rider then let_go() end
    -- Riding normally: note his pose now and then, once nothing of ours is left on him.
    if quiet > 8 and flat and math.abs(tip) < rad(8) then find_seat(ped, bike, bike_axes, tip) end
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
  local may_stand = STAND and legs_ok and not stand.broken and not BICYCLES[vh.model_key(bike)]
  if may_stand then
    local ready = weight > 0.5 and tip > rad(14) and tip < rad(82)
    if tapped and (stand.on or ready) then
      stand.on = not stand.on
      vh.log("rider: " .. (stand.on and "standing up" or "sitting down"))
    end
    if stand.on and (weight < 0.5 or tip < rad(12) or tip > rad(86)) then
      stand.on = false
      vh.log("rider: sitting down, the wheelie is ending")
    end
  end
  local w = weight * weight * (3 - 2 * weight) * MOVE

  -- Forward and back: he throws his weight with the stick, and leans in over the bars
  -- as the bike stands up so he isn't hanging off the back of it.
  local sit = -rad(12) * clamp((deg(tip) - 15) / 55, -0.5, 1)
  spring(back, (sit + rad(13) * -pad.ly) * w, dt, 7)
  -- Side to side: into the turn, a little ahead of the bike.
  spring(side, (lean * 0.3 + rad(10) * pad.lx) * w, dt, 6)
  spring(look, -rad(20) * pad.lx * w, dt, 8)
  -- Never quite still: small balancing movements.
  local fidget = w * rad(1.3)
  local b = back.v + fidget * sin(clock * 2.9)
  local s = side.v + fidget * (sin(clock * 2.1) + 0.6 * sin(clock * 4.7))

  -- Directions as seen from his hips, which stay with the bike.
  local hips = frame(ped, PELVIS)
  local h_right, h_ahead, h_up = into(hips, right), into(hips, ahead), into(hips, V(0, 0, 1))

  local out, chest, short = {}, nil, 0
  local reach = 1
  for _ = 1, 7 do
    chest = bend_spine(mulv(add(mulv(h_right, b), mulv(h_ahead, s)), reach / math.max(#spines, 1)), out)
    if not HANDS_ON then break end
    short = -1
    for _, a in ipairs(ARMS) do short = math.max(short, solve_arm(chest, a, out)) end
    if short <= 0 then break end
    reach = reach * 0.8 -- arms at full stretch: he can't lean that far and hold on
  end
  -- Head: eyes on the road, level, looking into the turn.
  local nod = -clamp(tip * 0.4, -rad(15), rad(26)) * w - b * reach * 0.6
  local h_turn = add(add(mulv(h_right, nod), mulv(h_ahead, -(s * reach + lean * w) * 0.6)), mulv(h_up, look.v))
  out[HEAD] = qexp(into(axes(chest, shape[HEAD]), h_turn))
  feet(ped, bike, hips, out, tip, lean, pad.lx, { x = right, y = ahead, z = V(0, 0, 1) }, dt)
  -- Standing up waits for a foot that is down to come back first.
  local move = {}
  local idle = LEGS[1].down <= 0 and LEGS[2].down <= 0
  local sent = {}
  local frames = { root = frame(ped, ROOT), bike = bike_axes, road = { x = right, y = ahead, z = V(0, 0, 1) } }
  if stand.e <= 0 and weight >= 1 and may_stand then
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
  if stand.e > 0 or (stand.on and idle and map and stand.base and stand.sit and stand.height) then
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
      stand.est, stand.fit, stand.o = nil, nil, nil
    end
  elseif stand.err then
    foot_note = foot_note .. string.format(", grip from root %.0f, now %.0f, ago %.0f %.0f %.0f cm", stand.err.root * 100, stand.err.now * 100,
      stand.err.ago1 * 100, stand.err.ago2 * 100, stand.err.ago3 * 100)
  end
  for _, a in ipairs(ARMS) do
    local on_low = stand.e > 0 and a.on_low
    if not on_low then
      local low, hand = shape[a.low], shape[a.hand]
      local back_ = qback(qaxes(low.x, low.y, low.z))
      on_low = { way = qturn(back_, sub(hand.p, low.p)), held = qmul(back_, qaxes(hand.x, hand.y, hand.z)) }
    end
    roll_forearm(out, a, on_low.way, on_low.held)
  end
  for bone, q in pairs(out) do set(ped, bone, q) end
  for bone, v in pairs(move) do vh.bone_transform(ped, bone, v.x, v.y, v.z, 1, 1, 1) end
  table.insert(turns, 1, out)
  table.insert(shifts, 1, sent)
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

vh.on_unload(function() let_go() end)
vh.log("BikeLifeVice rider 1.1.2 ready")
