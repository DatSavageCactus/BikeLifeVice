-- BikeLifeVice 1.0.0 by DatSavageCactus: the rider
-- Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
-- Moves the rider's body during wheelies and stoppies.
-- Goes with bike_tricks.luau, which handles the bike. This only touches the rider.
-- Needs BikeRiderFast.asi in the mods folder, or moving him is very slow.
-- Saving this file while the game runs reloads it.

local MOVE = 1.0        -- how much he moves. 0.5 = calmer, 1.5 = wilder
local LOG = false         -- a line a second in ViceHook.log while he moves
local HANDS_ON = true   -- keeps his hands on the bars while his body moves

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
}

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
local SPINES = { "SKEL_SPINE0", "SKEL_SPINE1", "SKEL_SPINE2", "SKEL_SPINE3" }
local ARMS = {}
for _, s in ipairs({ "L", "R" }) do
  ARMS[#ARMS + 1] = { side = s, up = tag("SKEL_" .. s .. "_UPPERARM"), low = tag("SKEL_" .. s .. "_FOREARM"),
    hand = tag("SKEL_" .. s .. "_HAND") }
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
  if rider then vh.bone_rotation_clear(rider) end
  rider, weight, quiet = nil, 0, 0
  back, side, look = { v = 0, s = 0 }, { v = 0, s = 0 }, { v = 0, s = 0 }
end

local function find_spine(ped)
  local got, names = {}, {}
  for _, n in ipairs(SPINES) do
    if vh.bone_rotation(ped, tag(n), 0, 0, 0) then got[#got + 1] = tag(n); names[#names + 1] = n end
  end
  vh.bone_rotation_clear(ped)
  vh.log("rider bones: " .. (#names > 0 and table.concat(names, " ") or "NO SPINE FOUND"))
  return got
end

-- Measures his pose while the game has him to itself: where each bone is and how its
-- axes point, from his hips. After this nothing has to be read back while he moves.
local function measure(ped)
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
    shape = nil
    return
  end
  quiet = quiet + 1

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

  local flat = vh.native("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", bike)
  local flying = vh.native("ENTITY::IS_ENTITY_IN_AIR", bike)
  local up = math.abs(tip) > rad(weight > 0 and 6 or 10) and math.abs(tip) < rad(95) and not flying
    and (not flat or math.abs(tip) > rad(20))
  weight = clamp(weight + (up and 3 or -4) * dt, 0, 1)
  if weight <= 0 then
    if rider then let_go() end
    -- Riding normally: note his pose now and then, once nothing of ours is left on him.
    if quiet > 8 and flat and clock - shape_at > 3 then
      spines = spines or find_spine(ped)
      measure(ped)
    end
    return
  end

  if ped ~= rider then
    if rider then let_go(); weight = 0.01 end
    spines = spines or find_spine(ped)
    if quiet > 8 or not shape then measure(ped) end -- his pose as the wheelie starts
    rider = ped
  end

  local pad = vh.pad() or { lx = 0, ly = 0 }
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
  for bone, q in pairs(out) do set(ped, bone, q) end

  log_wait = log_wait - dt
  if LOG and log_wait <= 0 then
    log_wait = 1
    local moved = {}
    for i, a in ipairs(ARMS) do
      moved[i] = len(sub(into(hips, sub(place(ped, a.hand), hips.p)), shape[a.hand].p)) * 100
    end
    vh.log(string.format("rider: tip %.0f lean %.0f stick %.1f %.1f body back %.0f side %.0f reach %.1f, hands moved L %.0f R %.0f cm, %.1f ms",
      deg(tip), deg(lean), pad.lx, pad.ly, deg(b), deg(s), reach, moved[1], moved[2], vh.perf and vh.perf() or 0))
  end
end)

vh.on_unload(function() let_go() end)
vh.log("BikeLifeVice rider 1.0.0 ready")
