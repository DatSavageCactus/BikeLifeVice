-- BikeLifeVice by DatSavageCactus: what rider.lua and sound.lua run in
-- Copyright (c) 2026 DatSavageCactus. MIT License, see LICENSE.
-- Both do nothing until BikeLifeVice.asi has said it is there, so with the plugin off they are off too. And a mistake in one
-- only stops that one: ViceHook would turn both off.
local here, asked, frames = false, 0, 0
vh.on("bikelifevice.here", function() here = true end)
vh.on_frame(function()
  if here then return end
  frames = frames + 1
  if frames % 30 == 1 then asked = asked + 1; vh.emit("bikelifevice.hello", 1) end
  if asked == 20 and frames % 30 == 1 then vh.log("BikeLifeVice.asi isn't on, so the rider and the sound are off too") end
end)

return function(name)
  local part, off, broken = {}, nil, false
  local function safe(f)
    return function(...)
      if broken or not here then return end
      local fine, why = pcall(f, ...)
      if fine then return end
      broken = true
      vh.log(name .. ": a mistake, so this part is off: " .. tostring(why))
      pcall(vh.notify, "BikeLifeVice: the " .. name .. " part had an error and is off")
      if off then pcall(off) end
    end
  end
  function part.on(event, f) return vh.on(event, safe(f)) end
  function part.on_frame(f) return vh.on_frame(safe(f)) end
  function part.on_unload(f) off = f; return vh.on_unload(f) end
  return part
end
