-- Profiles (v1.2): SavedVariables v3, per-character profiles, role switching, import/export.

local KEY = "Diego-Stitches"

local function root(h) return h.env.ForeverAggroDB end
local function P(h) return h.ns.Profiles end

local function v3(profiles, chars, extra)
  local t = { dbVersion = 3, profiles = profiles, chars = chars or {} }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

local function lines(h)
  local out = {}
  for _, l in ipairs(h.chat) do out[#out + 1] = l end
  return out
end

---------------------------------------------------------------------------
-- Layout and migration
---------------------------------------------------------------------------
test("profiles: a new install gets a v3 root with a Default profile for this character", function()
  local h = H.new().boot()
  local r = root(h)
  eq(r.dbVersion, 3, "dbVersion")
  ok(type(r.profiles.Default) == "table", "Default profile")
  eq(r.chars[KEY].profile, "Default", "character entry")
  eq(P(h).Current(), "Default", "current")
  eq(r.profiles.Default.plates, true, "defaults filled in the profile")
  eq(r.plates, nil, "no settings at the root")
end)

test("profiles: a v2 save moves into Default, the wizard flag stays at the root", function()
  local h = H.new().boot({
    dbVersion = 2, plates = false, maxRows = 3, wizardDone = true,
    meterPoint = { "TOPLEFT", "TOPLEFT", 10, -20 }, sounds = { aggro = "uwu" },
  })
  local r, d = root(h), root(h).profiles.Default
  eq(d.plates, false, "plates moved")
  eq(d.maxRows, 3, "maxRows moved")
  eq(d.sounds.aggro, "uwu", "nested moved")
  eq(d.meterPoint[1], "TOPLEFT", "meter position moved")
  eq(r.plates, nil, "root cleaned")
  eq(r.wizardDone, true, "wizard flag kept at root")
  eq(d.wizardDone, nil, "not copied into the profile")
  ok(h.ns.IsWizardDone(), "IsWizardDone reads the root")
  eq((h.meter:GetPoint()), "TOPLEFT", "position applied")
  eq(r.dbVersion, 3, "dbVersion")
end)

test("profiles: a v3 save loads this character's profile", function()
  local h = H.new().boot(v3({ Default = {}, Tank = { plates = false, meterScale = 1.5 } }, { [KEY] = { profile = "Tank" } }))
  eq(P(h).Current(), "Tank", "current")
  eq(h.ns.Get("plates"), false, "setting from Tank")
  eq(h.meter:GetScale(), 1.5, "applied to the meter")
end)

test("profiles: broken references and junk are repaired on load", function()
  local h = H.new().boot(v3(
    { Default = {}, Tank = {}, [5] = {}, Junk = "x" },
    { [KEY] = { profile = "Gone", tank = "Gone", dps = "Tank" }, Other = "x" }))
  local r = root(h)
  eq(P(h).Current(), "Default", "missing profile → Default")
  eq(r.chars[KEY].tank, nil, "missing role profile cleared")
  eq(r.chars[KEY].dps, "Tank", "valid role profile kept")
  eq(r.profiles.Junk, nil, "non-table profile dropped")
  eq(r.profiles[5], nil, "non-string name dropped")
  eq(type(r.chars.Other), "table", "non-table char entry rebuilt")
end)

test("profiles: a missing Default profile is recreated", function()
  local h = H.new().boot(v3({ Tank = {} }, { [KEY] = { profile = "Tank" } }))
  ok(type(root(h).profiles.Default) == "table", "Default exists")
  eq(P(h).Current(), "Tank", "still on Tank")
end)

test("profiles: when the player name is unknown at load, the character is bound at login", function()
  local h = H.new()
  h.load(v3({ Default = {}, Tank = { plates = false } }, { [KEY] = { profile = "Tank" } }))
  local name = h.W.units.player.name
  h.W.units.player.name = nil
  h.fire("ADDON_LOADED", "ForeverAggro")
  eq(P(h).Current(), "Default", "temporary entry")
  h.W.units.player.name = name
  h.fire("PLAYER_LOGIN")
  eq(P(h).Current(), "Tank", "bound to the saved profile")
  eq(h.ns.Get("plates"), false, "its settings active")
  eq(root(h).chars["?"], nil, "temporary entry removed")
end)

---------------------------------------------------------------------------
-- Create, use, delete, reset
---------------------------------------------------------------------------
test("profiles: Create makes a default or copied profile and switches to it", function()
  local h = H.new().boot()
  h.ns.Set("plates", false)
  h.ns.Set("plate.height", 9)
  h.slash("mover")
  h.meter:ClearAllPoints()
  h.meter:SetPoint("TOP", h.env.UIParent, "TOP", 0, -10)
  h.meter._scripts.OnDragStop(h.meter)

  ok(P(h).Create("Blank", false), "create blank")
  eq(P(h).Current(), "Blank", "switched")
  eq(h.ns.Get("plates"), true, "defaults")

  P(h).Use("Default")
  ok(P(h).Create("Copy", true), "create copy")
  eq(h.ns.Get("plates"), false, "copied flat setting")
  eq(h.ns.Get("plate.height"), 9, "copied nested setting")
  eq(h.db().meterPoint[1], "TOP", "copied meter position")
  h.ns.Set("plate.height", 4)
  eq(root(h).profiles.Default.plate.height, 9, "the copy is independent")
end)

test("profiles: Create rejects empty and duplicate names, cleans and shortens names", function()
  local h = H.new().boot()
  local okC, err = P(h).Create("   ", false)
  no(okC, "empty"); eq(err, "ERR_NAME_EMPTY", "empty error")
  okC, err = P(h).Create("default", false)
  no(okC, "duplicate ignoring case"); eq(err, "ERR_NAME_EXISTS", "exists error")
  ok(P(h).Create("  My|cff00ff00 Tank  ", false), "with pipes")
  eq(P(h).Current(), "Mycff00ff00 Tank", "pipes removed and trimmed")
  ok(P(h).Create(string.rep("x", 50), false), "long")
  eq(#P(h).Current(), 32, "shortened to 32")
end)

test("profiles: Use switches live settings and frames; unknown names fail", function()
  local h = H.new().boot(v3({ Default = {}, Big = { meterScale = 2, plate = { height = 11 } } }, {}))
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  local w = h.widgetOf(h.addPlate("nameplate1"))
  eq(w.bar._h, 5, "default layout")
  ok(P(h).Use("big"), "case-insensitive")
  eq(P(h).Current(), "Big", "real name")
  eq(h.meter:GetScale(), 2, "meter scale applied")
  eq(w.bar._h, 11, "plate layout applied")
  local okU, err = P(h).Use("Nope")
  no(okU, "unknown"); eq(err, "ERR_NOT_FOUND", "error")
  eq(P(h).Current(), "Big", "unchanged")
end)

test("profiles: settings are written to the active profile only", function()
  local h = H.new().boot(v3({ Default = {}, B = {} }, {}))
  P(h).Use("B")
  h.ns.Set("gradient", true)
  eq(root(h).profiles.B.gradient, true, "B changed")
  eq(root(h).profiles.Default.gradient, false, "Default untouched")
end)

test("profiles: List puts Default first, then names alphabetically", function()
  local h = H.new().boot(v3({ Default = {}, zeta = {}, Alpha = {}, beta = {} }, {}))
  eq(table.concat(P(h).List(), ","), "Default,Alpha,beta,zeta", "order")
end)

test("profiles: Delete protects Default, falls back from the active profile, clears references", function()
  local h = H.new().boot(v3({ Default = {}, Tank = { plates = false }, Heal = {} },
    { [KEY] = { profile = "Tank", tank = "Tank", dps = "Heal" }, ["Alt-Stitches"] = { profile = "Tank" } }))
  local okD, err = P(h).Delete("Default")
  no(okD, "Default"); eq(err, "ERR_DEFAULT", "error")
  okD, err = P(h).Delete("Nope")
  no(okD, "unknown"); eq(err, "ERR_NOT_FOUND", "error")
  ok(P(h).Delete("tank"), "delete active, case-insensitive")
  eq(P(h).Current(), "Default", "back to Default")
  eq(h.ns.Get("plates"), true, "Default settings active")
  eq(root(h).chars[KEY].tank, nil, "role reference cleared")
  eq(root(h).chars[KEY].dps, "Heal", "other role reference kept")
  eq(root(h).chars["Alt-Stitches"].profile, "Default", "other characters repointed")
end)

test("profiles: Reset puts the active profile back to defaults", function()
  local h = H.new().boot(v3({ Default = {}, T = { plates = false, maxRows = 2 } }, { [KEY] = { profile = "T" } }))
  ok(P(h).Reset(), "reset")
  eq(P(h).Current(), "T", "same profile")
  eq(h.ns.Get("plates"), true, "default plates")
  eq(h.ns.Get("maxRows"), 6, "default rows")
end)

---------------------------------------------------------------------------
-- Role profiles
---------------------------------------------------------------------------
test("profiles: role profiles switch on stance changes and announce it", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 17
  h.boot(v3({ Default = {}, Tank = { plates = false }, Dps = { gradient = true } }, {}))
  ok(P(h).SetRoleProfile("tank", "Tank"), "set tank")
  ok(P(h).SetRoleProfile("dps", "dps"), "set dps, case-insensitive")
  eq(P(h).GetRoleProfile("dps"), "Dps", "stored real name")

  h.chat = {}
  h.W.form = 18
  h.fire("UPDATE_SHAPESHIFT_FORM")
  h.tick()
  eq(P(h).Current(), "Tank", "switched to Tank")
  eq(h.ns.Get("plates"), false, "Tank settings")
  contains(lines(h), "Perfil: Tank", "announced")

  h.W.form = 17
  h.fire("UPDATE_SHAPESHIFT_FORM")
  h.tick()
  eq(P(h).Current(), "Dps", "switched to Dps")
end)

test("profiles: a role profile whose own tank mode disagrees does not loop", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 17
  h.boot(v3({ Default = {}, Tank = { tank = "off" }, Dps = { tank = "on" } }, {}))
  P(h).SetRoleProfile("tank", "Tank")
  P(h).SetRoleProfile("dps", "Dps")
  h.W.form = 18
  h.fire("UPDATE_SHAPESHIFT_FORM")
  h.tick()
  eq(P(h).Current(), "Tank", "the legitimate switch")
  local switches = 0
  local use = P(h).Use
  P(h).Use = function(...) switches = switches + 1; return use(...) end
  h.fire("PLAYER_REGEN_DISABLED")
  for _ = 1, 20 do h.tick() end
  eq(P(h).Current(), "Tank", "stays on Tank")
  eq(switches, 0, "no further switches")
end)

test("profiles: without role profiles a role change keeps the profile; invalid roles fail", function()
  local h = H.new()
  h.W.units.player.class = "DRUID"
  h.boot(v3({ Default = {}, Other = {} }, { [KEY] = { profile = "Other" } }))
  h.W.form = 5
  h.fire("UPDATE_SHAPESHIFT_FORM")
  h.tick()
  eq(P(h).Current(), "Other", "unchanged")
  no(P(h).SetRoleProfile("healer", "Other"), "unknown role")
  local okS, err = P(h).SetRoleProfile("tank", "Nope")
  no(okS, "unknown profile"); eq(err, "ERR_NOT_FOUND", "error")
  ok(P(h).SetRoleProfile("tank", ""), "empty clears")
  eq(P(h).GetRoleProfile("tank"), nil, "cleared")
end)

---------------------------------------------------------------------------
-- Export / import
---------------------------------------------------------------------------
test("profiles: export and import round-trip every setting into a new profile", function()
  local h = H.new().boot()
  P(h).Create("Raid Tank", false)
  h.ns.Set("plates", false)
  h.ns.Set("plate.height", 7.5)
  h.ns.Set("plate.position", "ABOVE")
  h.ns.Set("locale", "deDE")
  h.ns.Set("sounds.aggro", "lsm:Boop; =%Loud")
  local text = P(h).Export()
  ok(text:find("^FAGGRO1;name=Raid%%20Tank;"), "prefix and encoded name: " .. text:sub(1, 40))
  ok(text:find(";sum=%d+$"), "checksum at the end")

  local name = P(h).Import("  " .. text .. "\n")
  eq(name, "Raid Tank 2", "free name")
  eq(P(h).Current(), "Raid Tank 2", "switched")
  eq(h.ns.Get("plates"), false, "bool")
  eq(h.ns.Get("plate.height"), 7.5, "number")
  eq(h.ns.Get("plate.position"), "ABOVE", "enum")
  eq(h.ns.Get("locale"), "deDE", "locale")
  eq(h.ns.Get("sounds.aggro"), "lsm:Boop; =%Loud", "string with separators")
  eq(h.ns.Get("meter"), true, "untouched defaults")
end)

test("profiles: import rejects foreign, tampered, truncated and damaged text", function()
  local h = H.new().boot()
  local text = P(h).Export()
  local cases = {
    { "hello", "ERR_BAD_STRING" },
    { "", "ERR_BAD_STRING" },
    { text:gsub("plates=b1", "plates=b0"), "ERR_CORRUPT" },
    { text:sub(1, #text - 10), "ERR_CORRUPT" },
  }
  for i, c in ipairs(cases) do
    local name, err = P(h).Import(c[1])
    eq(name, nil, "case " .. i)
    eq(err, c[2], "case " .. i .. " error")
  end
  eq(#P(h).List(), 1, "nothing created")
  no(P(h).Import(nil), "nil")
end)

-- builds a valid import text from raw fields, with a correct checksum, using the addon's own format
local function forge(h, fields)
  local body = "FAGGRO1;" .. table.concat(fields, ";")
  local sum = 0
  for i = 1, #body do sum = (sum * 31 + body:byte(i)) % 65521 end
  return body .. ";sum=" .. sum
end

test("profiles: import ignores unknown keys and invalid values, never runs code", function()
  local h = H.new().boot()
  local name = P(h).Import(forge(h, {
    "name=Evil",
    "future.option=b1",
    "maxRows=n999",
    "tank=sroot",
    "plates=b0",
    "meter=sos.exit()",
    "locale=s%28function%28%29%20end%29",
  }))
  eq(name, "Evil", "imported")
  eq(h.ns.Get("plates"), false, "valid value applied")
  eq(h.ns.Get("maxRows"), 6, "out-of-range number ignored")
  eq(h.ns.Get("tank"), "auto", "invalid enum ignored")
  eq(h.ns.Get("meter"), true, "wrong type ignored")
  eq(h.ns.Get("locale"), "auto", "code-like string rejected by the schema")
  eq(h.ns.Get("future.option"), nil, "unknown key ignored")
end)

test("profiles: import with a stray % or no name is handled", function()
  local h = H.new().boot()
  local _, err = P(h).Import(forge(h, { "name=Bad%ZZ" }))
  eq(err, "ERR_CORRUPT", "stray %")
  local name = P(h).Import(forge(h, { "plates=b0" }))
  eq(name, "Imported", "default name")
  eq(P(h).Import(forge(h, { "plates=b0" })), "Imported 2", "second import")
  local _, err2 = P(h).Import(forge(h, { "garbage" }))
  eq(err2, "ERR_CORRUPT", "field without =")
end)

---------------------------------------------------------------------------
-- Slash command and wizard flag
---------------------------------------------------------------------------
test("profiles: /aggro perfil lists, switches (lowercased input) and reports errors", function()
  local h = H.new().boot(v3({ Default = {}, ["Raid Tank"] = {} }, {}))
  h.chat = {}
  h.slash("perfil")
  contains(lines(h), "Perfil: Default", "current")
  contains(lines(h), "Default, Raid Tank", "list")
  contains(lines(h), "Uso: /aggro perfil", "usage")
  h.slash("profile Raid Tank")
  eq(P(h).Current(), "Raid Tank", "switched")
  h.chat = {}
  h.slash("perfil nope")
  contains(lines(h), "no hay ningún perfil", "error")
end)

test("profiles: the wizard flag is account-wide and survives profile switches", function()
  local h = H.new().boot()
  h.ns.MarkWizardDone()
  P(h).Create("Other", false)
  ok(h.ns.IsWizardDone(), "still done")
  eq(root(h).wizardDone, true, "at the root")
  eq(h.db().wizardDone, nil, "not in the profile")
end)
