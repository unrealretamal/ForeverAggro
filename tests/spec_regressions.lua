-- Regression coverage for alerts, registered events, secrets, raid pets, test mode and stale plates.

local function fireRegistered(h, event, ...)
  local reg = h.driver._events[event]
  ok(reg, "event registered: " .. event)
  if type(reg) == "table" then
    local unit = select(1, ...)
    local found = false
    for _, u in ipairs(reg) do
      if u == unit then found = true break end
    end
    ok(found, "unit registered for " .. event .. ": " .. tostring(unit))
  end
  h.fire(event, ...)
end

---------------------------------------------------------------------------
-- Alerts and combat baseline
---------------------------------------------------------------------------
test("alert: tank killing a mob on a plate does not fire a lost-aggro alert", function()
  local h, _, w = grouped({ tank = "on" })
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  h.setThreat("player", "nameplate1", nil, nil)
  h.refresh()
  no(w:IsShown(), "widget hidden")
  no(h.alert:IsShown(), "no lost-aggro alert")
  eq(#h.sounds, 0, "no sound")
end)

test("alert: tank killing the target does not fire a lost-aggro alert", function()
  local h = H.new().boot({ plates = false, tank = "on" })
  h.party({ { name = "Curita", class = "PRIEST" } })
  h.target("Jabalí")
  h.setThreat("player", "target", 3, 100, true)
  h.refresh()
  no(h.alert:IsShown(), "no alert while tanking")
  h.setThreat("player", "target", nil, nil)
  h.refresh()
  no(h.alert:IsShown(), "no lost-aggro alert when target dies")
  eq(#h.sounds, 0, "no sound")
end)

test("alert: leaving combat resets the target threat baseline", function()
  local h = H.new().boot({ plates = false })
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  h.target("Jabalí")
  h.setThreat("player", "target", 0, 20)
  h.refresh()
  h.setThreat("player", "target", 3, 100)
  h.refresh()
  eq(h.alertText(), "¡TIENES AGGRO!", "first pull alerts")
  eq(#h.sounds, 1, "first pull sound")

  h.fire("PLAYER_REGEN_ENABLED")
  h.advance(3)
  h.alert:Hide()
  h.setThreat("player", "target", 0, 20)
  h.setThreat("player", "target", 3, 100)
  h.refresh()
  eq(h.alertText(), "¡TIENES AGGRO!", "new pull after combat alerts again")
  eq(#h.sounds, 2, "second pull sound")
end)

---------------------------------------------------------------------------
-- Registered events trigger refreshes
---------------------------------------------------------------------------
test("events: GROUP_ROSTER_UPDATE refreshes plates when joining a party", function()
  local h = H.new().boot()
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.setThreat("player", "nameplate1", 3, 100)
  h.tick()
  no(w:IsShown(), "hidden while solo")
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  fireRegistered(h, "GROUP_ROSTER_UPDATE")
  h.tick()
  ok(w:IsShown(), "shown after joining party")
end)

test("events: UNIT_PET shows plates when summoning a pet and hides them on dismiss", function()
  local h = H.new().boot()
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.setThreat("player", "nameplate1", 3, 100)
  h.tick()
  no(w:IsShown(), "hidden solo without pet")
  h.W.units.pet = { name = "Lobo", class = "WARRIOR", isPlayer = false }
  fireRegistered(h, "UNIT_PET", "player")
  h.tick()
  ok(w:IsShown(), "shown after summoning pet")
  h.W.units.pet = nil
  fireRegistered(h, "UNIT_PET", "player")
  h.tick()
  no(w:IsShown(), "hidden after dismissing pet")
end)

test("events: UNIT_AURA on player recolours plates when a paladin gains Righteous Fury", function()
  local h = H.new()
  h.W.units.player.class = "PALADIN"
  h.boot()
  h.party({ { name = "Curita", class = "PRIEST" } })
  h.setThreat("player", "nameplate1", 3, 100)
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.fire("PLAYER_REGEN_DISABLED")
  h.tick()
  ok(w:IsShown(), "widget shown")
  color(glow(w), RED, "DPS colour without Righteous Fury")
  h.W.auras["Righteous Fury"] = { name = "Righteous Fury" }
  fireRegistered(h, "UNIT_AURA", "player")
  h.tick()
  color(glow(w), GREEN, "tank colour with Righteous Fury")
  color(w.bar._barColor, GREEN, "bar tank colour")
end)

test("events: UPDATE_SHAPESHIFT_FORM recolours plates when a druid shifts into bear", function()
  local h = H.new()
  h.W.units.player.class = "DRUID"
  h.boot()
  h.party({ { name = "Curita", class = "PRIEST" } })
  h.setThreat("player", "nameplate1", 3, 100)
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.tick()
  color(glow(w), RED, "caster form uses DPS colour")
  h.W.form = 5
  fireRegistered(h, "UPDATE_SHAPESHIFT_FORM")
  h.tick()
  color(glow(w), GREEN, "bear form switches to tank colour")
end)

test("events: PLAYER_ROLES_ASSIGNED recolours plates when assigned TANK", function()
  local h = H.new().boot()
  h.party({ { name = "Curita", class = "PRIEST" } })
  h.setThreat("player", "nameplate1", 3, 100)
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.tick()
  color(glow(w), RED, "DPS colour before role assignment")
  h.W.role = "TANK"
  fireRegistered(h, "PLAYER_ROLES_ASSIGNED")
  h.tick()
  color(glow(w), GREEN, "tank colour after role assignment")
end)

---------------------------------------------------------------------------
-- Secrets, raid pets, test mode, stale plates and solo meter
---------------------------------------------------------------------------
test("meter: a secret attackable answer on the target still shows the meter", function()
  local h = H.new().boot()
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  h.target("Jabalí")
  h.W.units.target.hostile = H.secret()
  h.setThreat("player", "target", 0, 60)
  h.setThreat("party1", "target", 3, 100, true)
  h.refresh()
  ok(h.meter:IsShown(), "meter shown")
  eq(#h.meterRows(), 2, "rows")
end)

test("meter: raid pets appear once with the pet colour", function()
  local h = H.new().boot()
  h.W.inRaid = true
  h.W.numGroup = 2
  h.W.units.raid1 = { name = "Cazador", class = "HUNTER", isPlayer = true }
  h.W.units.raidpet1 = { name = "Lobo", class = "WARRIOR", isPlayer = false }
  h.W.units.raid2 = { name = "Tanky", class = "WARRIOR", isPlayer = true }
  h.W.units.pet = { name = "Lobo", class = "WARRIOR", isPlayer = false }
  h.target("Ragnaros")
  h.setThreat("raid1", "target", 0, 50)
  h.setThreat("raidpet1", "target", 0, 80)
  h.setThreat("pet", "target", 0, 80)
  h.setThreat("raid2", "target", 3, 100, true)
  h.refresh()
  local rows = h.meterRows()
  eq(#rows, 3, "tank, raidpet1 and raid1")
  local petCount, petRow = 0, nil
  for _, r in ipairs(rows) do
    if r.name:GetText() == "Lobo" then
      petCount = petCount + 1
      petRow = r
    end
  end
  eq(petCount, 1, "raidpet1 appears exactly once")
  color(petRow._barColor, PET, "raid pet colour")
end)

test("plate: test mode shows solo plate widgets temporarily and hides them after 15 s", function()
  local h = H.new().boot()
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  no(w:IsShown(), "hidden while solo")
  h.slash("test")
  ok(w:IsShown(), "shown during test mode")
  h.advance(15)
  h.tick()
  no(w:IsShown(), "hidden again after test mode ends")
end)

test("plate: a plate added while plates are off shows once plates are turned back on", function()
  local h = H.new().boot()
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  h.slash("placas")
  local w = h.widgetOf(h.addPlate("nameplate1"))
  ok(w, "widget created while plates off")
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  no(w:IsShown(), "hidden while plates off")
  h.slash("placas")
  h.refresh()
  ok(w:IsShown(), "shown once plates are turned back on")
  eq(w.bar:GetValue(), 100, "bar value updated")
end)

test("meter: without a group, only player and pet rows appear in tank-then-pct order", function()
  local h = H.new().boot()
  h.W.units.pet = { name = "Lobo", class = "WARRIOR", isPlayer = false }
  h.target("Jabalí")
  h.setThreat("pet", "target", 3, 80, true)
  h.setThreat("player", "target", 1, 95, false)
  h.refresh()
  local rows = h.meterRows()
  eq(#rows, 2, "only player and pet")
  eq(rows[1].name:GetText(), "|cffFFD700»|r Lobo", "tank first")
  eq(rows[2].name:GetText(), "Diego", "player second")
  color(rows[1]._barColor, PET, "pet colour")

  h.setThreat("player", "target", 0, 90, false)
  h.setThreat("pet", "target", 0, 40, false)
  h.refresh()
  rows = h.meterRows()
  eq(#rows, 2, "still only player and pet")
  eq(rows[1].name:GetText(), "Diego", "higher pct first")
  eq(rows[2].name:GetText(), "Lobo", "lower pct second")
end)
