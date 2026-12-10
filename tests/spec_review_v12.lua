-- Findings from the independent review (Codex) before the v1.2 PR.

local function v3(profiles, chars)
  return { dbVersion = 3, profiles = profiles, chars = chars or {} }
end

test("review v1.2: Reset resets the profile the player confirmed, even after a role switch", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 17
  h.boot(v3({ Default = {}, A = { plates = false }, B = { gradient = true } },
    { ["Diego-Stitches"] = { profile = "A", tank = "B" } }))
  local reset
  for _, b in ipairs(h.settingsOfKind("button")) do
    if b.data.buttonText == "Restablecer el perfil activo" then reset = b end
  end
  reset.data.callback()                      -- confirmation for A
  h.W.form = 18                              -- defensive stance while the popup is open
  h.fire("UPDATE_SHAPESHIFT_FORM")
  h.tick()
  eq(h.ns.Profiles.Current(), "B", "switched to B")
  h.popupAccept("FOREVERAGGRO_PROFILE_RESET")
  eq(h.env.ForeverAggroDB.profiles.A.plates, nil, "A reset")
  eq(h.ns.Get("gradient"), true, "B untouched and still active")
end)

test("review v1.2: an imported name cut at a space is trimmed and the profile becomes active", function()
  local h = H.new().boot()
  h.ns.Profiles.Create(string.rep("a", 28) .. " b", false)
  local text = h.ns.Profiles.Export()
  local name = h.ns.Profiles.Import(text)
  eq(name, string.rep("a", 28), "cut at the space and trimmed")
  eq(h.ns.Profiles.Current(), name, "active")
end)

test("review v1.2: a character bound late gets its role profile", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 18
  h.load(v3({ Default = {}, Tank = { plates = false }, Dps = {} },
    { ["Diego-Stitches"] = { profile = "Dps", tank = "Tank", dps = "Dps" } }))
  local name = h.W.units.player.name
  h.W.units.player.name = nil
  h.fire("ADDON_LOADED", "ForeverAggro")
  h.W.units.player.name = name
  h.fire("PLAYER_LOGIN")
  eq(h.ns.Profiles.Current(), "Tank", "tank profile after binding")
  eq(h.ns.Get("plates"), false, "its settings")
end)

test("review v1.2: the wizard switches to the alphabet font of the chosen language", function()
  local h = H.new({ locale = "enUS" }).boot()
  local wiz = h.env.ForeverAggroWizard
  ok(wiz and wiz:IsShown(), "wizard open on first run")
  eq(wiz.title._font[1], "Fonts\\FRIZQT__.TTF", "standard font first")
  h.ns.Set("locale", "koKR")
  eq(wiz.title._font[1], "Fonts\\2002.TTF", "Korean font after choosing Korean")
end)

test("review v1.2: group roles are not scanned while loose marks are off", function()
  local h = grouped({ loose = false })
  local calls = 0
  h.env.GetPartyAssignment = function() calls = calls + 1; return false end
  h.fire("PLAYER_REGEN_DISABLED")
  for _ = 1, 5 do h.tick() end
  eq(calls, 0, "no scans")
  h.ns.Set("loose", true)
  h.tick()
  ok(calls > 0, "scans once enabled")
end)
