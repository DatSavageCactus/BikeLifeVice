-- BikeLifeVice Wheelie Sound by DatSavageCactus: tells BikeWheelieSound.asi when you are in a wheelie, and
-- revs the engine while brake and throttle are held in one: the clutch is in, bike_tricks takes the drive away.
-- Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
local BIKES = {}
for _, n in ipairs({ "sanchez", "manchez", "enduro", "cliffhanger", "double", "carbonrs", "alvinov1", "lectro", "esskey", "aphid",
  -- off until their plates are done: "nimbe", "ragno". Out for now: "fcr"
  "sfb1000", "mobilityscooter", "bmx", "crusher", "scorcher", "erode", "cruiser", "lombike", "blazer4" }) do BIKES[n] = true end
local PEDALS = {} -- no engine to play with
for _, n in ipairs({ "mobilityscooter", "bmx", "crusher", "scorcher", "erode", "cruiser", "lombike" }) do PEDALS[n] = true end
-- In case ViceHook doesn't know these by name
local NEW = { [0x303FCE14BF767611] = "alvinov1", [0xA4E829B7E368EF47] = "nimbe", [0x5CC62112F58B4E42] = "ragno", [0x074C429DDE950BC5] = "sfb1000", [0x3CBD42C50F146E14] = "mobilityscooter", [0xF72D33977C9E3BBB] = "blazer4" }
-- Four wheels: over bumps and on a slope one of them is often off the ground, so a trick has to be tipped further to count as one
local QUADS = { blazer4 = true }
local quad = false
local on, left, bike, ours, engine = false, 0, nil, false, false
local STICK = 0.25 -- a trick starts with the stick, as in bike_tricks. A jump or a bump in normal riding is left alone
local flew, flew_at = 0, nil -- how long it has been in the air

local function in_wheelie()
  local me = vh.native("PLAYER::PLAYER_PED_ID")
  local b = me and vh.native("PED::GET_VEHICLE_PED_IS_USING", me, false)
  if not b then bike = nil return false end
  if tostring(b) ~= tostring(bike) then 
    local name = NEW[vh.model_key(b)] or vh.model_name(vh.model_key(b))
    bike, ours, engine = b, BIKES[name] == true, BIKES[name] == true and not PEDALS[name]
    quad = QUADS[name] == true
  end
  if not ours then return false end
  local r = vh.native("ENTITY::GET_ENTITY_ROTATION", b, 2)
  local tip = math.atan(math.sin(r.x), math.cos(r.x) * math.cos(r.y)) -- goes on past straight up
  if not (tip > math.rad(12) and tip < math.rad(130)) or vh.native("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", b) then return false end
  local air, t = vh.native("ENTITY::IS_ENTITY_IN_AIR", b), vh.game_time() / 1000
  flew = air and flew + (flew_at and math.max(0, math.min(t - flew_at, 0.1)) or 0) or 0
  flew_at = t
  if on then return flew < 0.7 or tip > math.rad(65) end -- a hop, or the tail holding the wheel up
  local pad = vh.pad()
  return not air and pad ~= nil and pad.ly < -STICK and not (quad and tip < math.rad(20))
end

-- The clutch. The revs climb and drop on their own, like an engine with nothing to push.
local revs, was, pulls, before = nil, nil, 0, 0

-- Up by the tail bike_tricks keeps the throttle from the game, so the back wheel doesn't spin. The engine still sounds like
-- you are on it: only the sound gets these revs, the engine itself is left alone.
local tail, loud = false, nil
vh.on("bikelifevice.tail", function(_, v) tail = v == true or v == 1 end)
-- With both his hands on the road, or standing up on two wheels, there is nobody on the throttle: no revs from it either and
-- no prespinning. bike_rider says so every frame. (Just riding, the engine is quiet as bike_tricks keeps the throttle from the game.)
local hands_off = 0
vh.on("bikelifevice.hands_off", function() hands_off = 3 end)
local function tail_sound(pad)
  if not (tail and pad and pad.rt > 0.06) then
    if loud then loud = nil; vh.emit("bikelifevice.revs", 0) end
    return
  end
  if not loud then
    local now, idle, top = vh.game_field(bike, "vehicle.engine.speed"), vh.game_field(bike, "vehicle.engine.idle_speed"), vh.game_field(bike, "vehicle.engine.redline_speed")
    loud = now and idle and top and top > idle and math.max(0.1, math.min(1, (now - idle) / (top - idle))) or 0.4
  end
  loud = loud + (0.3 + 0.45 * pad.rt - loud) * 0.06
  vh.emit("bikelifevice.revs", loud)
end
local function clutch()
  local pad = on and engine and bike and hands_off <= 0 and vh.pad()
  local need = revs and 0.06 or 0.12
  if not pad or pad.lt <= need or pad.rt <= need then
    if revs and pulls <= 5 then vh.log(string.format("bike_sound: clutch out, revs were at %.0f, the game had them at %.0f", revs * 9.549, before * 9.549)) end
    if revs then vh.emit("bikelifevice.revs", 0) end
    revs, was = nil, nil
    tail_sound(pad)
    return
  end
  local now, idle, top = vh.game_field(bike, "vehicle.engine.speed"), vh.game_field(bike, "vehicle.engine.idle_speed"), vh.game_field(bike, "vehicle.engine.redline_speed")
  if not (now and idle and top) or top <= idle or top > 3000 then
    if pulls == 0 then pulls = 1; vh.log("bike_sound: this bike's revs can't be read") end
    return
  end
  local t = vh.game_time() / 1000
  local dt = was and math.max(0, math.min(t - was, 0.05)) or 0
  was, before = t, now
  if not revs then
    revs = math.max(idle, math.min(now, top))
    pulls = pulls + 1
    if pulls <= 5 then vh.log(string.format("bike_sound: clutch in at %.0f rpm (idle %.0f, redline %.0f)", now * 9.549, idle * 9.549, top * 9.549)) end
  end
  local gas = math.min(1, (pad.rt - 0.06) / 0.9)
  local goal = idle + (top - idle) * 0.98 * gas
  if gas > 0.97 and revs > top * 0.95 then goal = top * (0.93 + 0.05 * math.sin(t * 70)) end -- on the limiter
  local step = (top - idle) * (goal > revs and 2.6 or 1.5) * dt
  revs = goal > revs and math.min(goal, revs + step) or math.max(goal, revs - step)
  vh.game_field_set(bike, "vehicle.engine.speed", revs)
  vh.emit("bikelifevice.revs", math.max(0.001, math.min(1, (revs - idle) / (top - idle)))) -- for the sound
end

-- The throttle in a stoppie, in a hop out of one and while rolling backwards after one: it spins the back wheel up, ready for
-- the wheelie. BikeWheelSpin.asi turns the wheel, BikeWheelieSound.asi lets you hear it. This is here and not in bike_tricks
-- because a VISE script's events don't reach a ViceHook plugin.
local SPIN_FULL = 75 -- radians a second, about 90 km/h at the tread
local spin, since, clock, spinning, spins = 0, 0, nil, false, 0
local place, along, broken = nil, 0, false
local catch, slip = 0, 0 -- the wheel is down and catching the road: how much longer, and how much faster than the road it still turns
local WHEEL = 0.31 -- the size of the back wheel, metres
local function prespin()
  local t = vh.game_time() / 1000
  local dt = clock and math.max(0, math.min(t - clock, 0.1)) or 0
  clock = t
  local pad = bike and engine and vh.pad()
  local r = pad and vh.native("ENTITY::GET_ENTITY_ROTATION", bike, 2)
  local at = pad and vh.native("ENTITY::GET_ENTITY_COORDS", bike, false)
  local ready = false
  local gas = pad and hands_off <= 0 and pad.rt or 0
  if r and at then
    local tip = math.atan(math.sin(r.x), math.cos(r.x) * math.cos(r.y))
    -- How fast it goes the way it points, from where it was a frame ago: ViceHook's Lua can't call the native for speed on a bike.
    if place and place.bike == bike and dt > 0 then
      local now = ((at.y - place.y) * math.cos(r.z) - (at.x - place.x) * math.sin(r.z)) / dt
      if math.abs(now) < 150 then along = along + (now - along) * math.min(1, dt * 15) end
    elseif not place or place.bike ~= bike then
      along = 0
    end
    if not place or dt > 0 then place = { bike = bike, x = at.x, y = at.y } end
    local up = tip < -math.rad(8) and not vh.native("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", bike)
    local back = along < -0.4 and tip < math.rad(12)
    if up and since <= 0 and (pad.ly < STICK or vh.native("ENTITY::IS_ENTITY_IN_AIR", bike)) then up = false end -- nose down over a bump or in a jump
    if up and since <= 0 and quad and tip > -math.rad(15) then up = false end
    since = up and 1 or math.max(0, since - dt) -- how much longer it still counts as coming out of the stoppie
    if since > 0 and back then since = 1 end
    if spinning and catch == 0 and tip >= math.rad(8) and gas > 0.06 then catch, slip = 1.2, spin end -- into the wheelie with it
    if tip < math.rad(8) then catch = 0 end
    ready = up or (since > 0 and (back or vh.native("ENTITY::IS_ENTITY_IN_AIR", bike)))
  else
    since, place, along, catch = 0, nil, 0, 0
  end
  if ready then
    spin = gas > spin and math.min(gas, spin + 2 * dt) or math.max(gas, spin - dt)
  else
    spin = 0
  end
  local now = spin > 0.02
  if not now and catch > 0 then
    -- Out of the roll the wheel pulls the bike forward and slows down to the speed of the road. Left to the game it would stop
    -- dead first, and the bike with it.
    catch = math.max(0, catch - dt)
    slip = math.max(0, slip - 2.5 * dt)
    local turn = math.max(1, math.max(0, along) / WHEEL, slip * SPIN_FULL)
    now = catch > 0
    if now then
      vh.emit("bikelifevice.spin", math.min(turn, 190))
      if not revs then vh.emit("bikelifevice.revs", math.max(0.25, math.min(0.9, 0.1 + 0.8 * turn / SPIN_FULL))) end
    end
  elseif now then
    catch = 0
    vh.emit("bikelifevice.spin", spin * SPIN_FULL)
    vh.emit("bikelifevice.revs", 0.1 + 0.8 * spin)
    if not spinning and spins < 10 then spins = spins + 1; vh.log("bike_sound: throttle on with the back wheel up or rolling backwards, spinning it") end
  end
  if spinning and not now then
    vh.emit("bikelifevice.spin", 0)
    if not revs then vh.emit("bikelifevice.revs", 0) end
  end
  spinning = now
end

vh.on_frame(function()
  if in_wheelie() then left = 12 else left = left - 1 end -- a few frames more, so a bump doesn't switch it
  local now = left > 0
  if now ~= on then on = now; vh.emit("bikelifevice.wheelie", on) end
  hands_off = math.max(0, hands_off - 1)
  clutch()
  if not broken then -- a mistake in here must not take the rest of the sound with it
    local fine, why = pcall(prespin)
    if not fine then broken = true; vh.log("bike_sound: the prespin is off: " .. tostring(why)) end
  end
end)
vh.log("bike_sound: ready")
