-- BikeLifeVice Tail Tidy by DatSavageCactus: the mod shop side. BikeTailTidy.asi does the work on the bike.
-- Copyright (c) 2026 DatSavageCactus. All rights reserved. No edits or re-uploads without permission: see LICENSE.
-- The shop's "Street Plate Position" for the Double-T becomes "Tail Tidy". This file only changes its name.
local NAME = "Tail Tidy"
local LABELS = { "vehiclemod_double_fairing_r_sprtbk_03", "double_fairing_r_sprtbk_03",
  "vehiclemod_double_plate_position", "vehiclemod_double_plate_position_01", "vehiclemod_double_plate_position_02",
  "vehiclemod_double_plate_position_03", "vehiclemod_double_plate_position_04" }

local named, tries, seen, wait = false, 0, {}, 0
local function rename()
  tries = tries + 1
  for i, label in ipairs(LABELS) do
    local id = vh.joaat(label)
    local ok, old = pcall(vh.text_label_get, id)
    if ok and type(old) == "string" and old ~= "" and old ~= NAME then
      if not seen[label] then seen[label] = true; vh.log(string.format("tidy: %s is '%s' in the shop", label, old)) end
      if old:lower():find("street", 1, true) then -- never another option's name
        named = vh.text_label(id, NAME) or named
        vh.log("tidy: it is now '" .. NAME .. "': " .. tostring(named))
      end
    end
  end
  if not named and tries == 60 then vh.log("tidy: the shop option's name was not found yet, still looking") end
end

vh.on_frame(function() -- the shop may only load its names when you go in
  if named then return end
  wait = wait - 1
  if wait <= 0 then wait = 60; rename() end
end)
vh.log("tidy: ready")
