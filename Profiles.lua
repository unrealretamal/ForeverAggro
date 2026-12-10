-- Profiles: per-character profiles, automatic switching by role, and import/export.
-- SavedVariables v3 layout and the public API are documented in docs/ARCHITECTURE.md (v1.2).
-- Import never runs the text as code: it is parsed field by field and every value goes through
-- the same settings schema as the options panel.

local _, ns = ...

local Profiles = {}
ns.Profiles = Profiles

local DEFAULT = "Default"
local PREFIX = "FAGGRO1"
local MAX_NAME = 32
local ROOT_KEYS = { dbVersion = true, profiles = true, chars = true, wizardDone = true }

local root, charKey

local function S() return ns._settings end

local function say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffFFD700Forever|r|cffFF3B3BAggro|r: " .. msg)
end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

local function currentCharKey()
  local name = UnitName and UnitName("player")
  local realm = GetRealmName and GetRealmName()
  if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return nil end
  if type(realm) ~= "string" or realm == "" then return name end
  return name .. "-" .. realm
end

local function entry()
  local e = root.chars[charKey]
  if type(e) ~= "table" then
    e = { profile = DEFAULT }
    root.chars[charKey] = e
  end
  return e
end

local function exists(name) return type(name) == "string" and type(root.profiles[name]) == "table" end

-- Repairs dangling references: every character points at an existing profile, role profiles exist.
local function repairRefs()
  for key, e in pairs(root.chars) do
    if type(e) ~= "table" then
      root.chars[key] = { profile = DEFAULT }
    else
      if not exists(e.profile) then e.profile = DEFAULT end
      if e.tank ~= nil and not exists(e.tank) then e.tank = nil end
      if e.dps ~= nil and not exists(e.dps) then e.dps = nil end
    end
  end
end

-- Called by the core at ADDON_LOADED with the SavedVariables root; returns the active settings table.
function Profiles.Init(savedRoot)
  root = savedRoot
  if type(root.profiles) ~= "table" then
    -- v1/v2: flat settings at the root become the Default profile
    local flat = {}
    for k, v in pairs(root) do
      if not ROOT_KEYS[k] then flat[k] = v end
    end
    for k in pairs(flat) do root[k] = nil end
    root.profiles = { [DEFAULT] = flat }
  end
  for name, p in pairs(root.profiles) do
    if type(name) ~= "string" or type(p) ~= "table" then root.profiles[name] = nil end
  end
  if type(root.profiles[DEFAULT]) ~= "table" then root.profiles[DEFAULT] = {} end
  if type(root.chars) ~= "table" then root.chars = {} end
  root.dbVersion = 3
  charKey = currentCharKey() or "?"
  repairRefs()
  return root.profiles[entry().profile]
end

-- The player's name may not be known at ADDON_LOADED; rebind once it is.
local binder = CreateFrame("Frame")
binder:RegisterEvent("PLAYER_LOGIN")
binder:SetScript("OnEvent", function()
  if not root or charKey ~= "?" then return end
  local key = currentCharKey()
  if not key then return end
  local temp = root.chars["?"]
  root.chars["?"] = nil
  charKey = key
  if type(root.chars[key]) ~= "table" then root.chars[key] = temp or { profile = DEFAULT } end
  repairRefs()
  S().activate(root.profiles[entry().profile])
  -- the role may have been detected while the character was still unknown
  if ns.TankDetected then ns.OnRoleChanged(ns.TankDetected()) end
end)

function Profiles.Current()
  return root and entry().profile or DEFAULT
end

function Profiles.List()
  local out = {}
  if not root then return { DEFAULT } end
  for name in pairs(root.profiles) do
    if name ~= DEFAULT then out[#out + 1] = name end
  end
  table.sort(out, function(a, b) return a:lower() < b:lower() end)
  table.insert(out, 1, DEFAULT)
  return out
end

-- Exact name, or a case-insensitive match (slash commands arrive lowercased).
local function resolve(name)
  if type(name) ~= "string" then return nil end
  name = trim(name)
  if exists(name) then return name end
  local lower = name:lower()
  for n in pairs(root.profiles) do
    if n:lower() == lower then return n end
  end
end

function Profiles.Use(name)
  if not root then return nil, "ERR_NOT_FOUND" end
  local real = resolve(name)
  if not real then return nil, "ERR_NOT_FOUND" end
  entry().profile = real
  S().activate(root.profiles[real])
  return true
end

local function cleanName(name)
  if type(name) ~= "string" then return nil, "ERR_NAME_EMPTY" end
  name = trim(name:gsub("[%c|]", ""))
  if name == "" then return nil, "ERR_NAME_EMPTY" end
  if #name > MAX_NAME then name = trim(name:sub(1, MAX_NAME)) end
  if resolve(name) then return nil, "ERR_NAME_EXISTS" end
  return name
end

local function copySettings(src)
  local out = {}
  for _, path in ipairs(S().paths()) do
    local v = S().getPath(src, path)
    if v ~= nil then S().setPath(out, path, v) end
  end
  -- the meter position is not a schema setting but belongs to a copy too
  local p = src.meterPoint
  if type(p) == "table" then out.meterPoint = { p[1], p[2], p[3], p[4] } end
  return out
end

function Profiles.Create(name, copyActive)
  if not root then return nil, "ERR_NOT_FOUND" end
  local clean, err = cleanName(name)
  if not clean then return nil, err end
  root.profiles[clean] = copyActive and copySettings(root.profiles[Profiles.Current()]) or {}
  return Profiles.Use(clean)
end

function Profiles.Delete(name)
  if not root then return nil, "ERR_NOT_FOUND" end
  local real = resolve(name)
  if not real then return nil, "ERR_NOT_FOUND" end
  if real == DEFAULT then return nil, "ERR_DEFAULT" end
  local wasActive = Profiles.Current() == real
  root.profiles[real] = nil
  repairRefs()
  if wasActive then S().activate(root.profiles[DEFAULT]) end
  return true
end

-- Resets the named profile (default: the active one); only the active one is re-applied.
function Profiles.Reset(name)
  if not root then return nil, "ERR_NOT_FOUND" end
  local real = name == nil and Profiles.Current() or resolve(name)
  if not real then return nil, "ERR_NOT_FOUND" end
  root.profiles[real] = {}
  if real == Profiles.Current() then S().activate(root.profiles[real]) end
  return true
end

local ROLES = { tank = true, dps = true }

function Profiles.GetRoleProfile(role)
  if not root or not ROLES[role] then return nil end
  return entry()[role]
end

function Profiles.SetRoleProfile(role, name)
  if not root or not ROLES[role] then return nil, "ERR_NOT_FOUND" end
  if name == nil or name == "" then
    entry()[role] = nil
    return true
  end
  local real = resolve(name)
  if not real then return nil, "ERR_NOT_FOUND" end
  entry()[role] = real
  return true
end

-- The core calls this when automatic role detection changes (not when the tank mode setting does).
function ns.OnRoleChanged(isTank)
  if not root then return end
  local target = entry()[isTank and "tank" or "dps"]
  if target and exists(target) and target ~= Profiles.Current() then
    Profiles.Use(target)
    say(string.format(ns.L.MSG_PROFILE, target))
  end
end

---------------------------------------------------------------------------
-- Export / import: "FAGGRO1;name=...;path=<type><value>;...;sum=<n>"
-- types: b (1/0), n (number), s (percent-encoded string)
---------------------------------------------------------------------------
local function encode(s)
  return (s:gsub("[^%w%.%-_:]", function(c) return string.format("%%%02X", c:byte()) end))
end

-- Returns the decoded string and true when the input has a stray % (damaged text).
local function decode(s)
  if s:gsub("%%%x%x", ""):find("%%") then return s, true end
  return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)), false
end

local function checksum(s)
  local sum = 0
  for i = 1, #s do sum = (sum * 31 + s:byte(i)) % 65521 end
  return sum
end

local function encodeValue(v)
  local t = type(v)
  if t == "boolean" then return "b" .. (v and "1" or "0") end
  if t == "number" then return "n" .. string.format("%.10g", v) end
  if t == "string" then return "s" .. encode(v) end
end

function Profiles.Export()
  if not root then return "" end
  local name = Profiles.Current()
  local profile = root.profiles[name]
  local parts = { PREFIX, "name=" .. encode(name) }
  for _, path in ipairs(S().paths()) do
    local v = encodeValue(S().getPath(profile, path))
    if v then parts[#parts + 1] = path .. "=" .. v end
  end
  local body = table.concat(parts, ";")
  return body .. ";sum=" .. checksum(body)
end

local function decodeValue(raw)
  local t, rest = raw:sub(1, 1), raw:sub(2)
  if t == "b" then
    if rest == "1" then return true elseif rest == "0" then return false end
  elseif t == "n" then
    local n = tonumber(rest)
    if n and n == n then return n end
  elseif t == "s" then
    local s, bad = decode(rest)
    if not bad then return s end
  end
  return nil
end

-- Returns the new profile's name, or nil and an error key.
function Profiles.Import(text)
  if not root then return nil, "ERR_NOT_FOUND" end
  if type(text) ~= "string" then return nil, "ERR_BAD_STRING" end
  text = trim(text)
  if text:sub(1, #PREFIX + 1) ~= PREFIX .. ";" then return nil, "ERR_BAD_STRING" end
  local body, sum = text:match("^(.*);sum=(%d+)$")
  if not body or tonumber(sum) ~= checksum(body) then return nil, "ERR_CORRUPT" end

  local name, settings = nil, {}
  local valid = {}
  for _, path in ipairs(S().paths()) do valid[path] = true end
  for field in body:sub(#PREFIX + 2):gmatch("[^;]+") do
    local key, raw = field:match("^([^=]+)=(.*)$")
    if not key then return nil, "ERR_CORRUPT" end
    if key == "name" then
      local n, bad = decode(raw)
      if bad then return nil, "ERR_CORRUPT" end
      name = n
    elseif valid[key] then
      local v = S().validate(key, decodeValue(raw))
      if v ~= nil then S().setPath(settings, key, v) end
    end
    -- unknown keys (from a newer version) are ignored
  end

  -- a free name: the exported one, or "Imported", with " 2", " 3"... when taken
  local base = trim(((name or ""):gsub("[%c|]", "")):sub(1, MAX_NAME - 3))
  if base == "" then base = "Imported" end
  local candidate, n = base, 1
  while resolve(candidate) do
    n = n + 1
    candidate = base .. " " .. n
  end
  root.profiles[candidate] = settings
  local used, err = Profiles.Use(candidate)
  if not used then return nil, err end
  return candidate
end

---------------------------------------------------------------------------
-- /aggro profile [name]
---------------------------------------------------------------------------
local function profileCommand(rest)
  local L = ns.L
  if rest == nil or rest == "" then
    say(string.format(L.MSG_PROFILE, Profiles.Current()) .. "  (" .. table.concat(Profiles.List(), ", ") .. ")")
    say(L.USAGE_PROFILE)
    return
  end
  local ok, err = Profiles.Use(rest)
  if ok then
    say(string.format(L.MSG_PROFILE, Profiles.Current()))
  else
    say(string.format(L.MSG_PROFILE_ERROR, L[err]))
  end
end

if ns.RegisterSlash then ns.RegisterSlash({ "profile", "perfil" }, profileCommand) end
