-- Behaviour of v1.0: loading, nameplates, alerts, tank detection, meter and slash commands.

---------------------------------------------------------------------------
-- Loading and settings
---------------------------------------------------------------------------
test("saved settings survive and missing keys get defaults", function()
  local h = H.new().boot({ plates = false, maxRows = 3 })
  local db = h.env.ForeverAggroDB
  eq(db.plates, false, "saved plates")
  eq(db.maxRows, 3, "saved maxRows")
  eq(db.meter, true, "default meter")
  eq(db.tank, "auto", "default tank")
  eq(db.locked, true, "default locked")
end)

test("events and frames before ADDON_LOADED do nothing and do not error", function()
  local h = H.new().load()
  h.addPlate("nameplate1")
  h.fire("PLAYER_LOGIN")
  h.tick()
  eq(h.W.cvars.threatShowNumeric, nil, "no CVar before load")
  eq(h.env.ForeverAggroDB, nil, "no DB yet")
end)

test("ADDON_LOADED for another addon is ignored", function()
  local h = H.new().load()
  h.fire("ADDON_LOADED", "SomeOtherAddon")
  eq(h.env.ForeverAggroDB, nil, "DB must stay uninitialised")
end)

test("login turns on Blizzard's numeric threat and threat warning", function()
  local h = H.new().boot()
  eq(h.W.cvars.threatShowNumeric, "1", "threatShowNumeric")
  eq(h.W.cvars.threatWarning, "3", "threatWarning")
end)

test("native numeric off writes 0 and leaves threatWarning alone", function()
  local h = H.new().boot({ numeric = false })
  eq(h.W.cvars.threatShowNumeric, "0", "threatShowNumeric")
  eq(h.W.cvars.threatWarning, nil, "threatWarning")
end)

test("no CVar writes during combat lockdown", function()
  local h = H.new()
  h.W.lockdown = true
  h.boot()
  eq(h.W.cvars.threatShowNumeric, nil, "threatShowNumeric")
end)

test("an event unknown to this client does not stop the addon loading", function()
  local h = H.new()
  h.W.unknownEvents.PLAYER_ROLES_ASSIGNED = true
  h.boot()
  ok(h.env.ForeverAggroDB, "addon initialised")
end)

test("works on a client without issecretvalue", function()
  local h = H.new({ secretsApi = false }).boot()
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  ok(w:IsShown(), "widget shown")
end)

---------------------------------------------------------------------------
-- Nameplates
---------------------------------------------------------------------------
test("plate: DPS holding aggro shows a steady red border and 100% bar", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  ok(w:IsShown(), "widget shown")
  ok(w.glow:IsShown(), "glow shown")
  color(glow(w), RED, "glow")
  color(w.bar._barColor, RED, "bar")
  eq(w.bar:GetValue(), 100, "bar value")
  eq(w.text:GetText(), "100%", "text")
  no(w.pulse:IsPlaying(), "pulse")
end)

test("plate: DPS about to pull is yellow and pulses", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 1, 97.4)
  h.refresh()
  color(glow(w), YELLOW, "glow")
  ok(w.pulse:IsPlaying(), "pulse")
  eq(w.text:GetText(), "97%", "rounded text")
end)

test("plate: DPS with low threat shows the bar but no border", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 0, 40)
  h.refresh()
  ok(w:IsShown(), "widget shown")
  no(w.glow:IsShown(), "glow hidden")
  eq(w.bar:GetValue(), 40, "bar value")
end)

test("plate: mob not on your threat table hides the widget", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  h.setThreat("player", "nameplate1", nil, nil)
  h.refresh()
  no(w:IsShown(), "widget hidden")
end)

test("plate: status without a percentage shows an empty 0 bar instead of erroring", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 3, nil)
  h.refresh()
  eq(w.bar:GetValue(), 0, "bar value")
  eq(w.text:GetText(), "", "text")
end)

test("plate: tank colours are inverted", function()
  local h, _, w = grouped({ tank = "on" })
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  color(glow(w), GREEN, "secure tank")
  no(w.pulse:IsPlaying(), "no pulse while secure")
  h.setThreat("player", "nameplate1", 2, 100)
  h.refresh()
  color(glow(w), TANK_YELLOW, "insecure tank")
  ok(w.pulse:IsPlaying(), "pulse while insecure")
  h.setThreat("player", "nameplate1", 0, 60)
  h.refresh()
  color(glow(w), RED, "lost aggro")
  ok(w.glow:IsShown(), "tank sees status 0 border")
end)

test("plate: solo without a pet shows nothing; a pet or /aggro solo turns it on", function()
  local h = H.new().boot()
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  no(w:IsShown(), "solo hidden")
  h.W.units.pet = { name = "Lobo", class = "WARRIOR" }
  h.refresh()
  ok(w:IsShown(), "shown with pet")
  h.W.units.pet = nil
  h.refresh()
  no(w:IsShown(), "hidden again without pet")
  h.slash("solo")
  ok(w:IsShown(), "shown with /aggro solo")
end)

test("plate: /aggro placas hides all plate widgets", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  h.slash("placas")
  no(w:IsShown(), "hidden")
end)

test("plate: secret threat is displayed (purple) without comparing it", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", H.secret(), H.secret())
  h.refresh()
  ok(w:IsShown(), "widget shown")
  color(glow(w), PURPLE, "glow")
  ok(H.issecret(w.bar:GetValue()), "secret passed to SetValue")
  ok(H.issecret(w.text:GetText()), "secret passed to the text")
  no(h.alert:IsShown(), "no alert from a secret")
end)

test("plate: forbidden plates are left alone", function()
  local h = H.new().boot()
  local plate = h.addPlate("nameplate1", { forbidden = true })
  eq(h.widgetCount(plate), 0, "widgets on forbidden plate")
end)

test("plate: when the health bar refuses anchors the widget falls back to the plate", function()
  local h = H.new().boot()
  local plate = h.addPlate("nameplate1", { refuseAnchor = true })
  local w = h.widgetOf(plate)
  eq(#w._points, 1, "one anchor")
  local p, rel = w:GetPoint()
  eq(p, "CENTER", "point")
  eq(rel, plate, "anchored to plate")
  eq(w._w, 120, "fallback width")
end)

test("plate: anchors to the health bar when it can", function()
  local h = H.new().boot()
  local plate = h.addPlate("nameplate1")
  local w = h.widgetOf(plate)
  eq(#w._points, 2, "two anchors")
  eq(w._points[1][2], plate.UnitFrame.healthBar, "anchored to health bar")
end)

test("plate: a plate without UnitFrame (other nameplate addons) still gets a widget", function()
  local h = H.new().boot()
  local plate = h.addPlate("nameplate1", { noUnitFrame = true })
  local w = h.widgetOf(plate)
  ok(w, "widget created")
  eq(w._points[1][2], plate, "anchored to plate")
end)

test("plate: removed plates hide and stop updating", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  h.removePlate("nameplate1")
  no(w:IsShown(), "hidden on removal")
  h.W.plates.nameplate1 = nil
  h.refresh()
  no(w:IsShown(), "still hidden after refresh")
end)

test("plate: a recycled plate reuses its widget", function()
  local h, plate = grouped()
  h.removePlate("nameplate1")
  h.W.plates.nameplate2 = plate
  plate.namePlateUnitToken = "nameplate2"
  h.W.units.nameplate2 = { name = "Lobo", hostile = true }
  h.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
  eq(h.widgetCount(plate), 1, "widgets on the plate")
end)

test("plate: plates that existed before login are picked up", function()
  local h = H.new().load()
  h.W.inGroup = true
  local plate = H.newObject(h, "Frame")
  plate.namePlateUnitToken = "nameplate7"
  h.W.plates.nameplate7 = plate
  h.W.units.nameplate7 = { name = "Lobo", hostile = true }
  h.fire("ADDON_LOADED", "ForeverAggro")
  h.fire("PLAYER_LOGIN")
  eq(h.widgetCount(plate), 1, "widget attached on login")
end)

test("plate: a failing threat API hides the widget instead of erroring", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  h.W.threatError = true
  h.refresh()
  no(w:IsShown(), "hidden")
end)

test("plate: in combat threat refreshes on its own; out of combat only on events", function()
  local h, _, w = grouped()
  h.setThreat("player", "nameplate1", 0, 10)
  h.refresh()
  h.setThreat("player", "nameplate1", 0, 50)
  h.tick(); h.tick(); h.tick()
  eq(w.bar:GetValue(), 10, "no polling out of combat")
  h.fire("PLAYER_REGEN_DISABLED")
  h.tick()
  h.setThreat("player", "nameplate1", 0, 70)
  h.tick(); h.tick(); h.tick()
  eq(w.bar:GetValue(), 70, "polled in combat")
end)

---------------------------------------------------------------------------
-- Alerts
---------------------------------------------------------------------------
test("alert: DPS gaining aggro shows the warning and plays the raid warning sound", function()
  local h = grouped()
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  eq(h.alertText(), "¡TIENES AGGRO!", "alert")
  eq(#h.sounds, 1, "sounds")
  eq(h.sounds[1][1], 8959, "sound id")
  eq(h.sounds[1][2], "Master", "channel")
end)

test("alert: DPS reaching yellow threat gets the softer warning", function()
  local h = grouped()
  h.setThreat("player", "nameplate1", 0, 50)
  h.refresh()
  h.setThreat("player", "nameplate1", 1, 100)
  h.refresh()
  eq(h.alertText(), "¡Cuidado, casi pillas aggro!", "alert")
end)

test("alert: the same alert repeats at most every 2 seconds", function()
  local h = grouped()
  h.addPlate("nameplate2")
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  h.setThreat("player", "nameplate2", 3, 100)
  h.refresh()
  eq(#h.sounds, 1, "second mob within 2 s is throttled")
  h.addPlate("nameplate3")
  h.advance(2.5)
  h.setThreat("player", "nameplate3", 3, 100)
  h.refresh()
  eq(#h.sounds, 2, "alert again after 2 s")
end)

test("alert: the warning escalating to real aggro is not swallowed by the throttle", function()
  local h = grouped()
  h.setThreat("player", "nameplate1", 1, 100)
  h.refresh()
  eq(h.alertText(), "¡Cuidado, casi pillas aggro!", "first warning")
  h.advance(0.5)
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  eq(h.alertText(), "¡TIENES AGGRO!", "escalation must show")
end)

test("alert: tank losing and slipping on a mob", function()
  local h = grouped({ tank = "on" })
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  no(h.alert:IsShown(), "no alert while securely tanking")
  h.setThreat("player", "nameplate1", 2, 100)
  h.refresh()
  eq(h.alertText(), "¡Vas a perder aggro!", "slipping")
  h.advance(3)
  h.setThreat("player", "nameplate1", 0, 80)
  h.refresh()
  eq(h.alertText(), "¡PERDISTE AGGRO!", "lost")
end)

test("alert: tank picking up a mob does not alert", function()
  local h = grouped({ tank = "on" })
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  eq(#h.sounds, 0, "sounds")
end)

test("alert: never fires solo without a pet", function()
  local h = H.new().boot()
  h.addPlate("nameplate1")
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  no(h.alert:IsShown(), "alert")
end)

test("alert: switching to a target you already hold does not alert", function()
  local h = H.new().boot({ plates = false })
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  h.target("Jabalí A")
  h.setThreat("player", "target", 0, 20)
  h.refresh()
  h.target("Jabalí B")
  h.setThreat("player", "target", 3, 100)
  h.fire("PLAYER_TARGET_CHANGED")
  h.tick()
  no(h.alert:IsShown(), "no alert on target switch")
  h.target("Jabalí C")
  h.setThreat("player", "target", 0, 30)
  h.fire("PLAYER_TARGET_CHANGED")
  h.tick()
  h.setThreat("player", "target", 3, 100)
  h.refresh()
  eq(h.alertText(), "¡TIENES AGGRO!", "real gain on the target alerts")
end)

test("alert: /aggro aviso turns alerts off; /aggro sonido mutes only the sound", function()
  local h = grouped({ alert = false })
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  no(h.alert:IsShown(), "alerts off")
  h = grouped({ sound = false })
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  ok(h.alert:IsShown(), "alert shown")
  eq(#h.sounds, 0, "muted")
end)

test("alert: a secret status on the target never alerts", function()
  local h = H.new().boot({ plates = false })
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  h.target("Jabalí")
  h.setThreat("player", "target", H.secret(), H.secret())
  h.refresh()
  no(h.alert:IsShown(), "alert")
end)

test("alert: the alert frame hides when its animation ends", function()
  local h = grouped()
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  local anim
  for _, c in ipairs(h.alert._children) do
    if c._type == "AnimationGroup" then anim = c end
  end
  ok(anim:IsPlaying(), "animation playing")
  anim._scripts.OnFinished(anim)
  no(h.alert:IsShown(), "hidden after animation")
end)

---------------------------------------------------------------------------
-- Tank detection
---------------------------------------------------------------------------
test("tank: warrior only in Defensive Stance", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 18
  h.boot()
  eq(role(h), "tank", "defensive")
  h.W.form = 17
  h.fire("UPDATE_SHAPESHIFT_FORM")
  eq(role(h), "dps", "battle stance")
end)

test("tank: druid in bear or dire bear, not in caster form", function()
  local h = H.new()
  h.W.units.player.class = "DRUID"
  h.W.form = 5
  h.boot()
  eq(role(h), "tank", "bear")
  h.W.form = 8
  eq(role(h), "tank", "dire bear")
  h.W.form = nil
  eq(role(h), "dps", "caster")
end)

test("tank: paladin with Righteous Fury", function()
  local h = H.new()
  h.W.units.player.class = "PALADIN"
  h.W.auras["Righteous Fury"] = { name = "Righteous Fury" }
  h.boot()
  eq(role(h), "tank", "with RF")
  h.W.auras["Righteous Fury"] = nil
  eq(role(h), "dps", "without RF")
end)

test("tank: /aggro reports the current role, not the one from the last refresh", function()
  local h = H.new()
  h.W.units.player.class = "DRUID"
  h.boot()
  h.W.form = 5
  eq(role(h), "tank", "role right after shifting to bear, before any refresh")
end)

test("tank: changing stance mid-fight recolours the plates", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 17
  h.boot()
  h.party({ { name = "Curita", class = "PRIEST" } })
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  color(glow(w), RED, "battle stance: you pulled it")
  h.W.form = 18
  h.fire("UPDATE_SHAPESHIFT_FORM")
  h.tick()
  color(glow(w), GREEN, "defensive stance: you hold it")
end)

test("tank: assigned TANK role counts for any class", function()
  local h = H.new()
  h.W.role = "TANK"
  h.boot()
  eq(role(h), "tank", "role")
end)

test("tank: manual on/off overrides detection", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 18
  h.boot()
  h.slash("tanque off")
  eq(role(h), "dps", "forced off")
  eq(h.env.ForeverAggroDB.tank, "off", "saved")
  h.W.form = 17
  h.slash("tanque on")
  eq(role(h), "tank", "forced on")
  h.slash("tanque auto")
  eq(role(h), "dps", "back to auto")
end)

test("tank: a secret stance or aura keeps the last known role", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 18
  h.boot()
  eq(role(h), "tank", "before")
  h.W.form = H.secret()
  eq(role(h), "tank", "secret stance keeps tank")

  local p = H.new()
  p.W.units.player.class = "PALADIN"
  p.W.auras["Righteous Fury"] = {}
  p.boot()
  p.W.auras["Righteous Fury"] = H.secret()
  eq(role(p), "tank", "secret aura keeps tank")
end)

---------------------------------------------------------------------------

test("meter: tank first, then by threat; units without threat are skipped", function()
  local h = partyFight()
  ok(h.meter:IsShown(), "meter shown")
  eq(h.meter.title:GetText(), "Jabalí", "title")
  local rows = h.meterRows()
  eq(#rows, 3, "rows")
  eq(rows[1].name:GetText(), "|cffFFD700»|r Tanky", "row 1")
  eq(rows[2].name:GetText(), "Sombra", "row 2")
  eq(rows[3].name:GetText(), "Diego", "row 3")
  eq(rows[2].pct:GetText(), "95%", "row 2 pct")
  color(rows[1]._barColor, { 0.78, 0.61, 0.43 }, "warrior colour")
  color(rows[2].pct._textColor, H.THREAT_COLORS[1], "status colour")
end)

test("meter: pets get the pet colour", function()
  local h = H.new().boot()
  h.W.units.pet = { name = "Lobo", class = "WARRIOR", isPlayer = false }
  h.target("Jabalí")
  h.setThreat("pet", "target", 3, 100, true)
  h.setThreat("player", "target", 0, 50)
  h.refresh()
  local rows = h.meterRows()
  eq(#rows, 2, "rows")
  color(rows[1]._barColor, PET, "pet colour")
end)

test("meter: in a raid each member appears once", function()
  local h = H.new().boot()
  h.W.inRaid = true
  h.W.numGroup = 2
  h.W.units.raid1 = { name = "Diego", class = "MAGE", isPlayer = true }
  h.W.units.raid2 = { name = "Tanky", class = "WARRIOR", isPlayer = true }
  h.target("Ragnaros")
  h.setThreat("player", "target", 0, 60)
  h.setThreat("raid1", "target", 0, 60)
  h.setThreat("raid2", "target", 3, 100, true)
  h.refresh()
  eq(#h.meterRows(), 2, "rows")
end)

test("meter: /aggro filas caps the rows and the frame height", function()
  local h = partyFight()
  h.slash("filas 2")
  eq(#h.meterRows(), 2, "rows")
  eq(h.meter._h, 20 + 2 * 16 + 3, "height")
end)

test("meter: rows left over from a bigger fight are hidden", function()
  local h = partyFight()
  h.setThreat("party1", "target", nil, nil)
  h.setThreat("party2", "target", nil, nil)
  h.refresh()
  eq(#h.meterRows(), 1, "rows")
  eq(h.meterRows()[1].name:GetText(), "Diego", "remaining row")
end)

test("meter: secret threat is shown unsorted without comparisons", function()
  local h = H.new().boot()
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  h.target("Jabalí")
  h.setThreat("player", "target", H.secret(), H.secret(), H.secret())
  h.setThreat("party1", "target", H.secret(), H.secret(), H.secret())
  h.refresh()
  local rows = h.meterRows()
  eq(#rows, 2, "rows")
  eq(rows[1].name:GetText(), "Diego", "iteration order kept")
  ok(H.issecret(rows[1]:GetValue()), "secret bar value")
  color(rows[1].pct._textColor, { 1, 1, 1 }, "neutral pct colour")
end)

test("meter: secret names and classes fall back safely", function()
  local h = H.new().boot()
  h.party({ { name = "x", class = "WARRIOR" } })
  h.W.units.party1.name = H.secret()
  h.W.units.party1.class = H.secret()
  h.target("Jabalí")
  h.setThreat("party1", "target", 3, 100, true)
  h.refresh()
  local row = h.meterRows()[1]
  ok(H.issecret(row.name:GetText()), "the secret name is displayed as it is, never concatenated")
  color(row.name._textColor, { 1, 0.84, 0 }, "tank shown in gold instead of the marker")
  color(row._barColor, GRAY, "secret class colour")
end)

test("meter: hidden without a hostile target, solo, or when turned off", function()
  local h = partyFight()
  h.W.units.target = nil
  h.refresh()
  no(h.meter:IsShown(), "no target")
  h.target("Aliado", { hostile = false })
  h.refresh()
  no(h.meter:IsShown(), "friendly target")

  h = partyFight()
  h.slash("medidor")
  no(h.meter:IsShown(), "meter off")

  h = H.new().boot()
  h.target("Jabalí")
  h.setThreat("player", "target", 3, 100, true)
  h.refresh()
  no(h.meter:IsShown(), "solo")
end)

test("meter: unlocked and empty it stays visible so it can be dragged", function()
  local h = H.new().boot()
  h.slash("mover")
  ok(h.meter:IsShown(), "visible")
  ok(h.meter:IsMouseEnabled(), "mouse on")
  eq(h.meter.title:GetText(), "ForeverAggro: arrástrame", "title")
  h.slash("mover")
  no(h.meter:IsShown(), "hidden when locked again")
  no(h.meter:IsMouseEnabled(), "mouse off")
end)

test("meter: dragging saves the position, reload restores it, reset clears it", function()
  local h = H.new().boot()
  h.slash("mover")
  h.meter._scripts.OnDragStart(h.meter)
  ok(h.meter._moving, "moving")
  h.meter:ClearAllPoints()
  h.meter:SetPoint("TOPLEFT", h.env.UIParent, "TOPLEFT", 50, -60)
  h.meter._scripts.OnDragStop(h.meter)
  local saved = h.env.ForeverAggroDB
  eq(saved.meterPoint[1], "TOPLEFT", "saved point")
  eq(saved.meterPoint[3], 50, "saved x")

  local h2 = H.new().boot(saved)
  local p, _, rp, x, y = h2.meter:GetPoint()
  eq(p, "TOPLEFT", "restored point")
  eq(x, 50, "restored x")
  eq(y, -60, "restored y")

  h2.slash("reset")
  eq(h2.env.ForeverAggroDB.meterPoint, nil, "cleared")
  eq((h2.meter:GetPoint()), "CENTER", "default point")
end)

test("meter: locked meter cannot be dragged", function()
  local h = H.new().boot()
  h.meter._scripts.OnDragStart(h.meter)
  no(h.meter._moving, "moving while locked")
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
test("slash: toggles flip settings and report the new state", function()
  local h = H.new().boot()
  for cmd, key in pairs({ placas = "plates", medidor = "meter", aviso = "alert", sonido = "sound", solo = "solo" }) do
    local before = h.env.ForeverAggroDB[key]
    h.slash(cmd)
    eq(h.env.ForeverAggroDB[key], not before, cmd)
  end
  h.slash("PLACAS")
  eq(h.env.ForeverAggroDB.plates, true, "case insensitive")
end)

test("slash: /aggro nativo applies the CVar immediately", function()
  local h = H.new().boot()
  h.slash("nativo")
  eq(h.W.cvars.threatShowNumeric, "0", "off")
  h.slash("nativo")
  eq(h.W.cvars.threatShowNumeric, "1", "on")
end)

test("slash: invalid tank mode and row counts are rejected", function()
  local h = H.new().boot()
  h.chat = {}
  h.slash("tanque siempre")
  eq(h.env.ForeverAggroDB.tank, "auto", "tank mode unchanged")
  contains(h.chat, "Uso: /aggro tanque", "usage")
  for _, bad in ipairs({ "filas 0", "filas 26", "filas muchas", "filas" }) do
    h.slash(bad)
    eq(h.env.ForeverAggroDB.maxRows, 6, bad)
  end
  h.slash("filas 3.7")
  eq(h.env.ForeverAggroDB.maxRows, 3, "floored")
end)

test("slash: unknown command prints help", function()
  local h = H.new().boot()
  h.chat = {}
  h.slash("qwerty")
  contains(h.chat, "Comandos:", "help")
end)

test("slash: /aggro test shows fake rows and a forced alert, then ends after 15 s", function()
  local h = H.new().boot({ alert = false })
  h.slash("test")
  ok(h.meter:IsShown(), "meter shown")
  eq(#h.meterRows(), 4, "fake rows")
  eq(h.alertText(), "¡TIENES AGGRO!", "forced alert even with alerts off")
  h.advance(15)
  h.tick()
  no(h.meter:IsShown(), "test mode over")
end)

test("slash: restarting test mode is not cut short by the previous timer", function()
  local h = H.new().boot()
  h.slash("test")
  h.advance(10)
  h.slash("test")
  h.slash("test")
  h.advance(6)
  h.tick()
  ok(h.meter:IsShown(), "second session still running")
  h.advance(10)
  h.tick()
  no(h.meter:IsShown(), "second session ends")
end)

---------------------------------------------------------------------------
