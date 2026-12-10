-- Findings from the independent review (Codex) before the v1.1 PR.

test("review: the native % toggled in combat is applied when combat ends", function()
  local h = H.new().boot()
  eq(h.W.cvars.threatShowNumeric, "1", "on at login")
  h.W.lockdown = true
  h.fire("PLAYER_REGEN_DISABLED")
  h.slash("nativo")
  eq(h.env.ForeverAggroDB.numeric, false, "setting saved")
  eq(h.W.cvars.threatShowNumeric, "1", "CVar untouched in combat")
  h.W.lockdown = false
  h.fire("PLAYER_REGEN_ENABLED")
  eq(h.W.cvars.threatShowNumeric, "0", "applied after combat")
end)

test("review: a corrupt SavedVariables root or meter position does not break loading", function()
  local h = H.new().boot("garbage")
  eq(type(h.env.ForeverAggroDB), "table", "root replaced")
  eq(h.env.ForeverAggroDB.plates, true, "defaults")
  for _, bad in ipairs({ 7, { "CENTER" }, { "NOWHERE", "CENTER", 1, 2 }, { "TOP", "TOP", "x", 0 } }) do
    local b = H.new().boot({ meterPoint = bad })
    eq(b.env.ForeverAggroDB.meterPoint, nil, "bad meterPoint dropped")
    eq((b.meter:GetPoint()), "CENTER", "default position")
  end
  local good = H.new().boot({ meterPoint = { "TOPLEFT", "TOPLEFT", 10, -20 } })
  eq((good.meter:GetPoint()), "TOPLEFT", "valid position kept")
end)

test("review: repair stores normalized values (integers floored, numeric strings converted)", function()
  local h = H.new().boot({ maxRows = 4.9, meterWidth = "300", plate = { height = "7" } })
  local db = h.env.ForeverAggroDB
  eq(db.maxRows, 4, "floored")
  eq(db.meterWidth, 300, "string to number")
  eq(type(db.meterWidth), "number", "type")
  eq(db.plate.height, 7, "nested string to number")
end)

test("review: a built-in sound the client refuses falls back to the raid warning", function()
  local h = H.new().boot()
  h.W.mutedKits[8960] = true
  ok(h.ns.PreviewSound("readycheck"), "something played")
  eq(h.sounds[#h.sounds][1], 8959, "raid warning")
  h.W.mutedKits[8959] = true
  no(h.ns.PreviewSound("raidwarning"), "reports false when nothing could play")
end)

test("review: a secret % with a readable status keeps status colours and passes the secret through", function()
  local h, _, w = grouped({ gradient = true })
  h.setThreat("player", "nameplate1", 3, H.secret())
  h.refresh()
  ok(w:IsShown(), "shown")
  color(w.bar._barColor, RED, "status colour, no gradient arithmetic")
  ok(H.issecret(w.bar:GetValue()), "secret bar value")
  ok(H.issecret(w.text:GetText()), "secret text")
  eq(h.alertText(), "¡TIENES AGGRO!", "readable status still alerts")
end)

test("review: a readable tank name keeps the marker and the gold colour", function()
  local h = partyFight()
  local row = h.meterRows()[1]
  eq(row.name:GetText(), "|cffFFD700»|r Tanky", "marker")
  color(row.name._textColor, { 1, 0.84, 0 }, "gold")
  color(h.meterRows()[2].name._textColor, { 1, 1, 1 }, "others white")
end)