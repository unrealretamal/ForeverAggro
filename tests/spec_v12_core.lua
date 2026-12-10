local function leadFixture()
  local h, p, w = grouped({ tank = "on" })
  h.setThreat("player", "nameplate1", 3, 100, true, 150)
  h.refresh()
  return h, p, w
end

test("lead displays colors text and follows plate position", function()
  local h, p, w = leadFixture()
  ok(w.lead:IsShown()); eq(w.lead._h, 2); eq(w.lead._min, 100); eq(w.lead._max, 200)
  color(w.lead._barColor, TANK_YELLOW); eq(w.text._text, "150%")
  eq(w.lead._points[1][1], "TOPLEFT"); eq(w.lead._points[1][3], "BOTTOMLEFT")
  h.ns.Set("plate.position", "ABOVE"); h.tick()
  eq(w.lead._points[1][1], "BOTTOMLEFT"); eq(w.lead._points[1][3], "TOPLEFT")
  for _, pair in ipairs({ {105, RED}, {200, GREEN}, {250, GREEN} }) do
    h.setThreat("player", "nameplate1", 3, 100, true, pair[1]); h.refresh()
    color(w.lead._barColor, pair[2])
  end
end)

test("lead hides for zero DPS disabled unheld and secret status", function()
  local h, p, w = leadFixture()
  h.setThreat("player", "nameplate1", 3, 100, true, 0); h.refresh(); no(w.lead:IsShown())
  h.setThreat("player", "nameplate1", 3, 100, true, 150)
  h.ns.Set("tank", "off"); h.refresh(); no(w.lead:IsShown())
  h.ns.Set("tank", "on"); h.ns.Set("lead", false); h.refresh(); no(w.lead:IsShown())
  h.ns.Set("lead", true)
  h.setThreat("player", "nameplate1", 1, 80, false, 150); h.refresh(); no(w.lead:IsShown())
  h.setThreat("player", "nameplate1", H.secret(), 100, true, 150); h.refresh(); no(w.lead:IsShown())
end)

test("secret lead passes to bar and text in purple", function()
  local h, p, w = leadFixture()
  local secret = H.secret()
  h.setThreat("player", "nameplate1", 3, 100, true, secret); h.refresh()
  ok(w.lead:IsShown()); ok(H.issecret(w.lead._value)); ok(H.issecret(w.text._text))
  color(w.lead._barColor, PURPLE)
end)

test("lead text preserves tank alert transitions", function()
  local h, p, w = leadFixture()
  h.setThreat("player", "nameplate1", 2, 100, true, 105); h.refresh()
  eq(h.alertText(), h.ns.L.ALERT_SLIP); eq(w.text._text, "105%")
  h.setThreat("player", "nameplate1", 1, 90, false, 0); h.refresh()
  eq(h.alertText(), h.ns.L.ALERT_LOST)
end)

local function looseFixture()
  local h, p, w = grouped({ tank = "off" })
  h.party({{name="Tank",class="WARRIOR"},{name="Healer",class="PRIEST"}})
  h.W.units.party1.role = "TANK"
  h.W.units.party2.role = "HEALER"
  h.W.units.nameplate1target = h.W.units.party2
  h.setThreat("player", "nameplate1", 0, 20)
  h.refresh()
  return h, p, w
end

test("loose healer marked and UNIT_TARGET updates tank victim", function()
  local h, p, w = looseFixture(); ok(w.loose:IsShown())
  eq(w.loose._w, 14); eq(w.loose._h, 14)
  ok(h.driver._events.UNIT_TARGET)
  h.W.units.nameplate1target = h.W.units.party1
  h.fire("UNIT_TARGET", "nameplate1"); h.tick(); no(w.loose:IsShown())
  h.W.units.nameplate1target = h.W.units.party2
  h.fire("UNIT_TARGET", "nameplate1"); h.tick(); ok(w.loose:IsShown())
end)

test("loose requires known tank", function()
  local h, p, w = looseFixture()
  h.W.units.party1.role = "NONE"; h.refresh(); no(w.loose:IsShown())
  h.W.units.party1.mainTank = true; h.refresh(); ok(w.loose:IsShown())
end)

test("loose hides for secret identity roles assignment solo and disabled", function()
  local h, p, w = looseFixture()
  h.W.secretUnitIsUnit = true; h.refresh(); no(w.loose:IsShown())
  h.W.secretUnitIsUnit = false; h.W.units.party2.role = H.secret(); h.refresh(); no(w.loose:IsShown())
  h.W.units.party2.role = "HEALER"; h.W.units.party2.mainTank = H.secret(); h.refresh(); no(w.loose:IsShown())
  h.W.units.party2.mainTank = false; h.ns.Set("loose", false); h.refresh(); no(w.loose:IsShown())
  h.ns.Set("loose", true); h.W.inGroup = false; h.refresh(); no(w.loose:IsShown()); no(w:IsShown())
end)

test("loose player victim respects tank mode and widget hiding", function()
  local h, p, w = looseFixture()
  h.W.units.nameplate1target = h.W.units.player; h.refresh(); ok(w.loose:IsShown())
  h.ns.Set("tank", "on"); h.refresh(); no(w.loose:IsShown())
  h.ns.Set("tank", "off"); h.refresh(); ok(w.loose:IsShown())
  h.ns.Set("plates", false); h.refresh(); no(w.loose:IsShown()); no(w.lead:IsShown())
end)

local function fadeGroup(h)
  for _, c in ipairs(h.meter._children) do if c._type == "AnimationGroup" then return c end end
end

test("combat meter hides target fades on exit and restores full alpha", function()
  local h = partyFight({meterShow="combat"})
  no(h.meter:IsShown())
  h.fire("PLAYER_REGEN_DISABLED"); h.tick(); ok(h.meter:IsShown()); eq(h.meter._alpha, 1)
  h.fire("PLAYER_REGEN_ENABLED"); h.tick()
  local fade = fadeGroup(h); ok(fade:IsPlaying()); ok(h.meter:IsShown())
  fade._scripts.OnFinished(); no(h.meter:IsShown())
  h.fire("PLAYER_REGEN_DISABLED"); h.tick(); ok(h.meter:IsShown()); no(fade:IsPlaying())
  h.fire("PLAYER_REGEN_ENABLED"); h.tick()
  h.ns.ToggleTest(); h.tick(); ok(h.meter:IsShown()); no(fade:IsPlaying())
  h.ns.ToggleTest(); h.ns.Set("locked", false); h.tick(); ok(h.meter:IsShown())
end)

test("class icons use atlas coords and hide pets secrets disabled and test rows", function()
  local h = partyFight()
  local r = h.meterRows()[1]; ok(r.icon:IsShown())
  local coords = h.env.CLASS_ICON_TCOORDS.WARRIOR
  for i=1,4 do eq(r.icon._texCoord[i], coords[i]) end
  eq(r.name._points[1][2], r.icon)
  h.W.units.party1.isPlayer = false; h.refresh(); no(r.icon:IsShown())
  h.W.units.party1.isPlayer = true; h.W.units.party1.class = H.secret(); h.refresh(); no(r.icon:IsShown())
  h.W.units.party1.class = "UNKNOWN"; h.refresh(); no(r.icon:IsShown())
  h.W.units.party1.class = "WARRIOR"; h.ns.Set("classIcons", false); h.refresh(); no(r.icon:IsShown())
  eq(r.name._points[1][2], r)
  h.ns.Set("classIcons", true); h.ns.ToggleTest(); h.tick()
  for _, row in ipairs(h.meterRows()) do no(row.icon:IsShown()) end
end)

test("Edit Mode overrides lock shows overlay and saves position", function()
  local h = H.new().boot({locked=true,meterShow="combat"})
  h.editMode(true); ok(h.meter:IsShown()); ok(h.meter.selection:IsShown()); ok(h.meter:IsMouseEnabled())
  eq(h.meter.title._text, h.ns.L.METER_EDITMODE)
  color(h.meter.selection._color, {0.2,0.6,1}); eq(h.meter.selection._color[4],0.35)
  h.meter._scripts.OnDragStart(h.meter); ok(h.meter._moving)
  h.ns.Apply(); h.tick(); ok(h.meter:IsMouseEnabled())
  h.meter:ClearAllPoints(); h.meter:SetPoint("TOP",h.env.UIParent,"TOP",25,-45)
  h.editMode(false); no(h.meter.selection:IsShown()); no(h.meter:IsMouseEnabled()); no(h.meter._moving)
  local point=h.ns.Get("meterPoint")
  eq(point[1],"TOP"); eq(point[3],25); eq(point[4],-45)
end)

test("integration v1.2: UNIT_TARGET from group members does not trigger refreshes, from nameplates it does", function()
  local h = grouped()
  h.setThreat("player", "nameplate1", 0, 40)
  h.refresh()
  local calls = 0
  local real = h.env.UnitThreatSituation
  h.env.UnitThreatSituation = function(...) calls = calls + 1; return real(...) end
  h.fire("UNIT_TARGET", "party1")
  h.tick()
  eq(calls, 0, "party target change ignored out of combat")
  h.fire("UNIT_TARGET", "nameplate1")
  h.tick()
  ok(calls > 0, "nameplate target change refreshes")
end)