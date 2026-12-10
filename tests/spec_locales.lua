-- Locale completeness, placeholder parity and command-word checks.
-- Loads only Locales/*.lua into an empty environment (never loads core/Options).

local CODES = {
  "enUS", "esES", "esMX", "deDE", "frFR", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW",
}
local SPANISH = { esES = true, esMX = true }
local ENGLISH_HELP_WORDS = {
  "options", "move", "tank", "auto|on|off", "plates", "meter",
  "alert", "sound", "solo", "native", "rows", "test", "reset",
}

local function rootDir()
  local r = H.ROOT or "./"
  if r:match("[/\\]$") then return r end
  return r .. "/"
end

local function loadAllLocales()
  local ns = {}
  local registeredBy = {}
  local root = rootDir()
  for _, code in ipairs(CODES) do
    local path = root .. "Locales/" .. code .. ".lua"
    local chunk, err = loadfile(path)
    ok(chunk, "failed to load " .. path .. ": " .. tostring(err))
    local before = {}
    if ns.locales then
      for k in pairs(ns.locales) do before[k] = true end
    end
    setfenv(chunk, {})
    chunk("ForeverAggro", ns)
    ok(type(ns.locales) == "table", code .. ": did not initialize ns.locales")
    local added = {}
    for k in pairs(ns.locales) do
      if not before[k] then added[#added + 1] = k end
    end
    registeredBy[code] = added
  end
  return ns.locales, registeredBy
end

local function placeholderSeq(s)
  local out = {}
  for ph in s:gmatch("%%[sd]") do
    out[#out + 1] = ph
  end
  return table.concat(out, ",")
end

test("locales: all 11 codes register under their own code", function()
  local locales, registeredBy = loadAllLocales()
  local count = 0
  for _ in pairs(locales) do count = count + 1 end
  eq(count, #CODES, "total registered locale count")
  for _, code in ipairs(CODES) do
    local added = registeredBy[code]
    eq(#added, 1, code .. " should register exactly one locale key")
    eq(added[1], code, code .. " file must register under ns.locales." .. code)
    eq(type(locales[code]), "table", "ns.locales." .. code .. " must be a table")
  end
end)

test("locales: every locale has exactly the keys of enUS", function()
  local locales = loadAllLocales()
  local ref = locales.enUS
  for _, code in ipairs(CODES) do
    if code ~= "enUS" then
      local loc = locales[code]
      local missing, extra = {}, {}
      for k in pairs(ref) do
        if loc[k] == nil then missing[#missing + 1] = k end
      end
      for k in pairs(loc) do
        if ref[k] == nil then extra[#extra + 1] = k end
      end
      if #missing > 0 then
        table.sort(missing)
        fail(code .. " missing keys: " .. table.concat(missing, ", "))
      end
      if #extra > 0 then
        table.sort(extra)
        fail(code .. " extra keys: " .. table.concat(extra, ", "))
      end
    end
  end
end)

test("locales: placeholder sequences match enUS for every key", function()
  local locales = loadAllLocales()
  local ref = locales.enUS
  for _, code in ipairs(CODES) do
    if code ~= "enUS" then
      local loc = locales[code]
      for k, refVal in pairs(ref) do
        eq(placeholderSeq(loc[k]), placeholderSeq(refVal), code .. "." .. k .. " placeholders")
      end
    end
  end
end)

test("locales: no empty strings in any locale", function()
  local locales = loadAllLocales()
  for _, code in ipairs(CODES) do
    for k, v in pairs(locales[code]) do
      eq(type(v), "string", code .. "." .. k .. " must be a string")
      ok(v:match("%S") ~= nil, code .. "." .. k .. " must not be empty")
    end
  end
end)

test("locales: non-Spanish locales keep English command words in HELP", function()
  local locales = loadAllLocales()
  for _, code in ipairs(CODES) do
    if not SPANISH[code] then
      local loc = locales[code]
      for _, word in ipairs(ENGLISH_HELP_WORDS) do
        ok(loc.HELP:find(word, 1, true) ~= nil, code .. ".HELP missing English command word: " .. word)
      end
      ok(loc.HELP:find("·", 1, true) ~= nil, code .. ".HELP missing · separator")
      ok(loc.USAGE_TANK:find("/aggro tank auto|on|off", 1, true) ~= nil, code .. ".USAGE_TANK must keep English command")
      ok(loc.USAGE_ROWS:find("/aggro rows 1-25", 1, true) ~= nil, code .. ".USAGE_ROWS must keep English command")
      ok(loc.MSG_UNLOCKED:find("/aggro move", 1, true) ~= nil, code .. ".MSG_UNLOCKED must keep /aggro move")
      ok(loc.MSG_TEST:find("/aggro test", 1, true) ~= nil, code .. ".MSG_TEST must keep /aggro test")
    end
  end
end)

test("locales: no key in enUS lacks a translation in esES", function()
  local locales = loadAllLocales()
  local ref = locales.enUS
  local es = locales.esES
  for k in pairs(ref) do
    eq(type(es[k]), "string", "esES." .. k .. " missing")
    ok(es[k]:match("%S") ~= nil, "esES." .. k .. " empty")
  end
end)

test("locales: SOUND_UWU stays unchanged in every locale", function()
  local locales = loadAllLocales()
  for _, code in ipairs(CODES) do
    eq(locales[code].SOUND_UWU, "uwu onii-chan", code .. ".SOUND_UWU")
  end
end)
