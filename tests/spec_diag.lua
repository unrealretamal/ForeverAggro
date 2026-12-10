-- Tests for Diag.lua (/aggro diag).

local function deepCopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, val in pairs(v) do out[deepCopy(k)] = deepCopy(val) end
  return out
end

local function deepEq(a, b, path)
  path = path or "root"
  if type(a) ~= type(b) then
    return false, string.format("%s: type %s vs %s", path, type(a), type(b))
  end
  if type(a) ~= "table" then
    if a ~= b then return false, string.format("%s: %s vs %s", path, tostring(a), tostring(b)) end
    return true
  end
  for k, v in pairs(a) do
    local same, err = deepEq(v, b[k], path .. "." .. tostring(k))
    if not same then return false, err end
  end
  for k in pairs(b) do
    if a[k] == nil then return false, string.format("%s.%s: extra key", path, tostring(k)) end
  end
  return true
end

local function countMatching(lines, pattern)
  local n = 0
  for _, line in ipairs(lines) do
    if type(line) == "string" and line:find(pattern) then n = n + 1 end
  end
  return n
end

test("diag: header, client and state lines appear with build, locale and state", function()
  local h = H.new().boot()
  h.slash("diag")
  contains(h.chat, h.ns.L.DIAG_HEADER, "header")
  contains(h.chat, "Cliente 1.60.1 (compilación 71346), interfaz 16001, idioma del juego esES, addon 1.1.0", "client")
  contains(h.chat, "Estancia: none · en combate: no · grupo: solo · rol: dps · API de valores secretos: sí", "solo state")

  h.chat = {}
  h.W.instance = "party"
  h.W.lockdown = true
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  h.ns.Set("tank", "on")
  h.tick()
  h.slash("diag")
  contains(h.chat, "Estancia: party · en combate: sí · grupo: party · rol: tank · API de valores secretos: sí", "party combat tank state")

  h.chat = {}
  h.W.inRaid = true
  h.slash("diag")
  contains(h.chat, "grupo: raid", "raid group")
end)

test("diag: readable threat formats integers without .0 and decimals with one digit", function()
  local h = H.new().boot()
  h.target("Jabalí")
  h.setThreat("player", "target", 2, 100, false, 150, 97.5)
  h.slash("diag")
  contains(h.chat, "target: estado=2 escalado=100 bruto=97.5 ventaja=150 atacable=true", "formatted numbers")
  for _, line in ipairs(h.chat) do
    no(line:find("100.0", 1, true), "no trailing .0 on 100")
  end
end)

test("diag: secret threat and attackable values print secreto without raising", function()
  local h = H.new().boot()
  h.target("Jefe")
  h.W.units.target.hostile = H.secret()
  h.setThreat("player", "target", H.secret(), H.secret(), H.secret(), H.secret(), H.secret())
  h.slash("diag")
  contains(h.chat, "target: estado=secreto escalado=secreto bruto=secreto ventaja=secreto atacable=secreto", "all secret")
end)

test("diag: missing threat prints nada", function()
  local h = H.new().boot()
  h.target("SinAmenaza")
  h.slash("diag")
  contains(h.chat, "target: estado=nada escalado=nada bruto=nada", "missing threat")

  h.chat = {}
  h.env.UnitThreatPercentageOfLead = function() return nil end
  h.slash("diag")
  contains(h.chat, "target: estado=nada escalado=nada bruto=nada ventaja=nada atacable=true", "nil lead")
end)

test("diag: lists at most 5 nameplates even when 7 are active", function()
  local h = H.new().boot()
  for i = 1, 7 do h.addPlate("nameplate" .. i) end
  h.slash("diag")
  eq(countMatching(h.chat, "nameplate%d+: estado="), 5, "5 plates cap")
  contains(h.chat, "Placas vigiladas: 7", "watched plate count")
end)

test("diag: target is not duplicated when it is nameplate1, unless UnitIsUnit is secret", function()
  local h = H.new().boot()
  h.target("Jabalí")
  h.addPlate("nameplate1")
  h.W.units.nameplate1 = h.W.units.target
  h.addPlate("nameplate2")
  h.slash("diag")
  eq(countMatching(h.chat, "target: estado="), 1, "target listed once")
  eq(countMatching(h.chat, "nameplate1: estado="), 0, "duplicate nameplate1 skipped")
  eq(countMatching(h.chat, "nameplate2: estado="), 1, "other plate listed")

  -- Duplicate plate does not count toward the 5-plate cap
  for i = 3, 6 do h.addPlate("nameplate" .. i) end
  h.chat = {}
  h.slash("diag")
  eq(countMatching(h.chat, "nameplate%d+: estado="), 5, "5 non-duplicate plates listed")
  eq(countMatching(h.chat, "nameplate1: estado="), 0, "duplicate still skipped")

  -- Secret UnitIsUnit treats plate as non-duplicate and does not raise
  h.chat = {}
  h.W.secretUnitIsUnit = true
  h.slash("diag")
  eq(countMatching(h.chat, "nameplate%d+: estado="), 5, "5 plates when UnitIsUnit is secret")
end)

test("diag: prints DIAG_NONE when there is no target and no nameplates", function()
  local h = H.new().boot()
  h.slash("diag")
  contains(h.chat, h.ns.L.DIAG_NONE, "no target or plates")
end)

test("diag: opens copy popup with prefix-stripped lines joined by || and highlighted", function()
  local h = H.new().boot()
  h.target("Jabalí")
  h.setThreat("player", "target", 3, 100, true, 200, 100)
  h.slash("diag")

  local d = h.popups.FOREVERAGGRO_DIAG
  ok(d, "popup opened")
  ok(d:IsShown(), "popup shown")
  local eb = d.editBox
  ok(eb, "editBox present")

  local prefix = "|cffFFD700Forever|r|cffFF3B3BAggro|r: "
  local stripped = {}
  for _, line in ipairs(h.chat) do
    eq(line:sub(1, #prefix), prefix, "chat line prefix")
    stripped[#stripped + 1] = line:sub(#prefix + 1)
  end
  eq(eb:GetText(), table.concat(stripped, " || "), "popup editBox text")
  no(eb:GetText():find("|cff", 1, true), "no colour prefix in editBox")
  ok(eb._highlighted, "editBox highlighted")
  ok(eb:HasFocus(), "editBox focused")

  -- Missing StaticPopup_Show is skipped safely
  h.env.StaticPopup_Show = nil
  h.chat = {}
  h.slash("diag")
  contains(h.chat, h.ns.L.DIAG_HEADER, "still prints chat when popup API missing")
end)

test("diag: works with ns.Profiles absent and when issecretvalue is missing", function()
  local h = H.new({ secretsApi = false }).boot()
  h.ns.Profiles = nil
  h.target("Jabalí")
  h.setThreat("player", "target", 1, 50)
  h.slash("diag")
  contains(h.chat, "API de valores secretos: no", "secrets api missing")
  contains(h.chat, "target: estado=1 escalado=50 bruto=50", "target threat printed")
  contains(h.chat, "SharedMedia: no · perfil: Default", "default profile fallback")

  h.chat = {}
  h.W.libs["LibSharedMedia-3.0"] = {}
  h.ns.Profiles = { Current = function() return "MiTanque" end }
  h.slash("diag")
  contains(h.chat, "SharedMedia: sí · perfil: MiTanque", "LSM and custom profile")
end)

test("diag: aliases diag, diagnostico and diagnóstico all run diagnostics", function()
  local h = H.new().boot()
  for _, alias in ipairs({ "diag", "diagnostico", "diagnóstico" }) do
    h.chat = {}
    h.slash(alias)
    contains(h.chat, h.ns.L.DIAG_HEADER, "alias " .. alias)
  end
end)

test("diag: running diag does not modify ForeverAggroDB or CVars", function()
  local h = H.new().boot()
  h.target("Jabalí")
  h.setThreat("player", "target", 3, 100, true, 120, 100)
  h.addPlate("nameplate1")
  local beforeDB = deepCopy(h.env.ForeverAggroDB)
  local beforeCVars = deepCopy(h.W.cvars)

  h.slash("diag")

  local sameDB, errDB = deepEq(beforeDB, h.env.ForeverAggroDB)
  ok(sameDB, errDB)
  local sameCVars, errCVars = deepEq(beforeCVars, h.W.cvars)
  ok(sameCVars, errCVars)
end)
