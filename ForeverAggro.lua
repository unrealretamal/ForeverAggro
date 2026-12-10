-- ForeverAggro: retail-style threat display for WoW Forever.
-- WoW Forever runs Midnight's addon rules: threat numbers may arrive as secret values. Secrets can be
-- handed to widgets (StatusBar:SetValue, FontString text) but never compared or used in arithmetic,
-- so every branch checks issecretvalue before looking at a value.
-- The public ns API used by Options.lua is documented in docs/ARCHITECTURE.md.

local ADDON, ns = ...
ns = ns or {}
ns.locales = ns.locales or {}

local DEFAULTS = {
  plates = true,
  meter = true,
  alert = true,
  sound = true,
  solo = false,
  numeric = true,
  locked = true,
  tank = "auto",
  maxRows = 6,
  locale = "auto",
  zeroInCombat = true,
  gradient = false,
  border = true,
  plate = { position = "BELOW", x = 0, y = 0, height = 5, text = "LEFT", textSize = 10 },
  meterScale = 1,
  meterWidth = 220,
  soundChannel = "Master",
  sounds = { aggro = "raidwarning", warn = "raidwarning", lost = "raidwarning", slip = "raidwarning" },
  -- v1.2
  lead = true,          -- tank lead bar on nameplates
  loose = true,         -- mark enemies attacking a non-tank group member
  meterShow = "always", -- "always" (with a hostile target) or "combat"
  classIcons = true,    -- class icons in meter rows
}
ns.DEFAULTS = DEFAULTS

local DB
local firstRun = false -- no SavedVariables existed at ADDON_LOADED
local inCombat = false
local testMode = false
local testToken

local issecret = _G.issecretvalue or function() return false end
local function readable(v) return not issecret(v) and v ~= nil end

local DPS_COLORS = {
  [0] = { 0.55, 0.55, 0.55 },
  [1] = { 1.00, 1.00, 0.47 },
  [2] = { 1.00, 0.60, 0.00 },
  [3] = { 1.00, 0.10, 0.10 },
}
local TANK_COLORS = {
  [0] = { 1.00, 0.10, 0.10 },
  [1] = { 1.00, 0.60, 0.00 },
  [2] = { 1.00, 1.00, 0.30 },
  [3] = { 0.20, 0.90, 0.30 },
}
local SECRET_COLOR = { 0.80, 0.35, 0.95 }
local ZERO_COLOR = DPS_COLORS[0]
local BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local METER_DEFAULT = { "CENTER", "CENTER", 320, -140 }

---------------------------------------------------------------------------
-- Localization
---------------------------------------------------------------------------
ns.LOCALES = {
  { code = "enUS", name = "English" },
  { code = "esES", name = "Español (España)" },
  { code = "esMX", name = "Español (México)" },
  { code = "deDE", name = "Deutsch" },
  { code = "frFR", name = "Français" },
  { code = "itIT", name = "Italiano" },
  { code = "ptBR", name = "Português (Brasil)" },
  { code = "ruRU", name = "Русский" },
  { code = "koKR", name = "한국어" },
  { code = "zhCN", name = "简体中文" },
  { code = "zhTW", name = "繁體中文" },
}
local KNOWN_LOCALE = {}
for _, l in ipairs(ns.LOCALES) do KNOWN_LOCALE[l.code] = true end

local activeLocale = "enUS"
local function lookup(code, key)
  local t = ns.locales[code]
  return t and t[key]
end

-- ns.L is one stable table; its contents follow the active language.
ns.L = setmetatable({}, {
  __index = function(_, key)
    local v = lookup(activeLocale, key)
    if v == nil and activeLocale == "esMX" then v = lookup("esES", key) end
    if v == nil then v = lookup("enUS", key) end
    return v or key
  end,
  __newindex = function() error("ns.L is read-only") end,
})
local L = ns.L

local function resolveLocale(code)
  if code == nil or code == "auto" then code = GetLocale and GetLocale() or "enUS" end
  if not KNOWN_LOCALE[code] then code = "enUS" end
  return code
end

-- The default font only covers Latin; a language picked in the options that differs from the
-- client's needs the game font for its alphabet. Every FontString goes through setFont.
local LOCALE_FONTS = {
  koKR = "Fonts\\2002.TTF",
  zhCN = "Fonts\\ARKai_T.ttf",
  zhTW = "Fonts\\blei00d.TTF",
  ruRU = "Fonts\\FRIZQT___CYR.TTF",
}
local fontStrings = setmetatable({}, { __mode = "k" })

local function currentFont()
  local client = GetLocale and GetLocale()
  if activeLocale ~= client and LOCALE_FONTS[activeLocale] then return LOCALE_FONTS[activeLocale] end
  return FONT
end

local function setFont(fs, size, flags)
  fontStrings[fs] = { size, flags }
  local font = currentFont()
  if fs:SetFont(font, size, flags) == false and font ~= FONT then fs:SetFont(FONT, size, flags) end
end

-- Other files register their FontStrings here so a language switch updates them too.
function ns.SetFont(fs, size, flags) setFont(fs, size, flags) end

local function refreshFonts()
  for fs, f in pairs(fontStrings) do setFont(fs, f[1], f[2]) end
end

local function applyLocale()
  activeLocale = resolveLocale(DB and DB.locale)
  refreshFonts()
end
applyLocale()

function ns.ActiveLocale() return activeLocale end

local function say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffFFD700Forever|r|cffFF3B3BAggro|r: " .. msg)
end

---------------------------------------------------------------------------
-- Settings: defaults, validation, Get/Set
---------------------------------------------------------------------------
local function enum(...)
  local set = {}
  for i = 1, select("#", ...) do set[(select(i, ...))] = true end
  return { kind = "enum", values = set }
end
local function num(min, max, int) return { kind = "number", min = min, max = max, int = int } end
local BOOL = { kind = "bool" }
local SOUND = { kind = "sound" }

local SCHEMA = {
  plates = BOOL, meter = BOOL, alert = BOOL, sound = BOOL, solo = BOOL, numeric = BOOL, locked = BOOL,
  zeroInCombat = BOOL, gradient = BOOL, border = BOOL,
  tank = enum("auto", "on", "off"),
  maxRows = num(1, 25, true),
  locale = { kind = "locale" },
  ["plate.position"] = enum("BELOW", "ABOVE"),
  ["plate.x"] = num(-50, 50),
  ["plate.y"] = num(-50, 50),
  ["plate.height"] = num(2, 12),
  ["plate.text"] = enum("LEFT", "RIGHT", "INSIDE", "NONE"),
  ["plate.textSize"] = num(7, 18),
  meterScale = num(0.5, 2),
  meterWidth = num(140, 400),
  soundChannel = enum("Master", "SFX", "Dialog"),
  ["sounds.aggro"] = SOUND, ["sounds.warn"] = SOUND, ["sounds.lost"] = SOUND, ["sounds.slip"] = SOUND,
  lead = BOOL, loose = BOOL, classIcons = BOOL,
  meterShow = enum("always", "combat"),
}

local function fillDefaults(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      fillDefaults(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
end

local function splitPath(path)
  local head, tail = path:match("^([^.]+)%.(.+)$")
  return head, tail
end

local function getPath(t, path)
  local head, tail = splitPath(path)
  if head then
    local sub = t[head]
    return type(sub) == "table" and sub[tail] or nil
  end
  return t[path]
end

local function setPath(t, path, value)
  local head, tail = splitPath(path)
  if head then
    if type(t[head]) ~= "table" then t[head] = {} end
    t[head][tail] = value
  else
    t[path] = value
  end
end

function ns.Get(path)
  if DB then return getPath(DB, path) end
  return getPath(DEFAULTS, path)
end

local SOUND_KEYS -- filled below

local function validate(path, value)
  local rule = SCHEMA[path]
  if not rule then return nil end
  if rule.kind == "bool" then
    if type(value) == "boolean" then return value end
  elseif rule.kind == "enum" then
    if rule.values[value] then return value end
  elseif rule.kind == "number" then
    local n = tonumber(value)
    if n and n == n and n >= rule.min and n <= rule.max then
      return rule.int and math.floor(n) or n
    end
  elseif rule.kind == "locale" then
    if value == "auto" or KNOWN_LOCALE[value] then return value end
  elseif rule.kind == "sound" then
    if type(value) == "string" and (SOUND_KEYS[value] or value:find("^lsm:")) then return value end
  end
  return nil
end

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\" .. (ADDON or "ForeverAggro") .. "\\Media\\"
local SOUNDS = {
  { key = "none", label = "SOUND_NONE" },
  { key = "raidwarning", label = "SOUND_RAIDWARNING", kit = "RAID_WARNING" },
  { key = "readycheck", label = "SOUND_READYCHECK", kit = "READY_CHECK" },
  { key = "alarm", label = "SOUND_ALARM", kit = "ALARM_CLOCK_WARNING_3" },
  { key = "bosswhisper", label = "SOUND_BOSSWHISPER", kit = "UI_RAID_BOSS_WHISPER_WARNING" },
  { key = "uwu", label = "SOUND_UWU", file = MEDIA .. "uwu.ogg" },
}
SOUND_KEYS = {}
for _, s in ipairs(SOUNDS) do SOUND_KEYS[s.key] = s end

local function sharedMedia()
  if not LibStub then return nil end
  local ok, lsm = pcall(LibStub, "LibSharedMedia-3.0", true)
  if ok then return lsm end
end

-- Ordered { key, label } list for dropdowns; LibSharedMedia sounds are read at call time.
function ns.SoundOptions()
  local out = {}
  for _, s in ipairs(SOUNDS) do out[#out + 1] = { key = s.key, label = L[s.label] } end
  local lsm = sharedMedia()
  if lsm and lsm.List then
    local ok, list = pcall(lsm.List, lsm, "sound")
    if ok and type(list) == "table" then
      for _, name in ipairs(list) do
        if name ~= "None" then out[#out + 1] = { key = "lsm:" .. name, label = name .. " (SharedMedia)" } end
      end
    end
  end
  return out
end

local function channel()
  return DB and DB.soundChannel or "Master"
end

local function playKit(kitName)
  local id = SOUNDKIT and SOUNDKIT[kitName]
  if not id then return false end
  local ok, willPlay = pcall(PlaySound, id, channel())
  return ok and willPlay and true or false
end

local function playFile(path)
  if not (PlaySoundFile and path) then return false end
  local ok, willPlay = pcall(PlaySoundFile, path, channel())
  return ok and willPlay and true or false
end

-- Plays a sound key now; a broken or unknown sound falls back to the raid warning.
local function playSoundKey(key)
  if key == "none" then return false end
  local s = SOUND_KEYS[key]
  local played = false
  if s and s.kit then
    played = playKit(s.kit)
  elseif s and s.file then
    played = playFile(s.file)
  elseif type(key) == "string" and key:find("^lsm:") then
    local lsm = sharedMedia()
    if lsm and lsm.Fetch then
      local ok, path = pcall(lsm.Fetch, lsm, "sound", key:sub(5), true)
      if ok then played = playFile(path) end
    end
  end
  if not played and key ~= "raidwarning" then played = playKit("RAID_WARNING") end
  return played
end

function ns.PlayAlertSound(alertKey)
  if not DB or not DB.sound then return false end
  return playSoundKey(DB.sounds[alertKey] or "raidwarning")
end

function ns.PreviewSound(key)
  return playSoundKey(key or "raidwarning")
end

---------------------------------------------------------------------------
-- Threat helpers
---------------------------------------------------------------------------
local function threatStatus(unit, mob)
  if not UnitThreatSituation then return nil end
  local ok, status = pcall(UnitThreatSituation, unit, mob)
  if ok then return status end
end

local function threatDetail(unit, mob)
  if not UnitDetailedThreatSituation then return nil end
  local ok, isTanking, status, scaled = pcall(UnitDetailedThreatSituation, unit, mob)
  if ok then return isTanking, status, scaled end
end

local function setPct(fs, v)
  if issecret(v) then
    if not pcall(fs.SetFormattedText, fs, "%.0f%%", v) then pcall(fs.SetText, fs, v) end
  elseif v == nil then
    fs:SetText("")
  else
    fs:SetFormattedText("%.0f%%", v)
  end
end

local function setBarValue(bar, v)
  if not issecret(v) and v == nil then v = 0 end
  if not pcall(bar.SetValue, bar, v) then bar:SetValue(0) end
end

-- Green at 0 %, yellow at 50 %, red at 100 %. Only for readable numbers.
local function gradientColor(pct)
  local t = math.max(0, math.min(1, pct / 100))
  return math.min(1, 2 * t), math.min(1, 2 * (1 - t)), 0.1
end
ns.GradientColor = gradientColor

-- An enemy you could fight; secret answers count as yes (they are only displayed).
local function attackable(unit)
  if not UnitExists(unit) then return false end
  local ok, can = pcall(UnitCanAttack, "player", unit)
  if not ok then return false end
  if issecret(can) then return true end
  if not can then return false end
  if UnitIsDead then
    local okD, dead = pcall(UnitIsDead, unit)
    if okD and readable(dead) and dead then return false end
  end
  return true
end

---------------------------------------------------------------------------
-- Role: tank colours are inverted (green = you hold the mob)
---------------------------------------------------------------------------
local tankCache = false
local rfName

-- Automatic detection only (stance, form, aura or group role), independent of the tank mode setting,
-- so role-based profile switching cannot loop on a profile whose own tank mode says otherwise.
local detected = false
local function detectTank()

  if UnitGroupRolesAssigned then
    local ok, role = pcall(UnitGroupRolesAssigned, "player")
    if ok and readable(role) and role == "TANK" then return true end
  end

  local _, class = UnitClass("player")
  if class == "WARRIOR" or class == "DRUID" then
    local ok, form = pcall(GetShapeshiftFormID)
    if not ok or issecret(form) then return detected end
    if class == "WARRIOR" then return form == 18 end -- Defensive Stance
    return form == 5 or form == 8 -- Bear / Dire Bear
  end

  if class == "PALADIN" and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellName then
    if not rfName then
      if C_Spell and C_Spell.GetSpellName then
        rfName = C_Spell.GetSpellName(25780)
      elseif GetSpellInfo then
        rfName = GetSpellInfo(25780)
      end
    end
    if rfName then
      local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellName, rfName)
      if ok and not issecret(aura) then return aura ~= nil end
    end
    return detected
  end

  return false
end

local function refreshTank()
  local now = detectTank() and true or false
  local changed = now ~= detected
  detected = now
  if DB.tank == "on" then
    tankCache = true
  elseif DB.tank == "off" then
    tankCache = false
  else
    tankCache = detected
  end
  if changed and ns.OnRoleChanged then ns.OnRoleChanged(detected) end
end

-- Solo without a pet you always hold aggro, so the display is noise unless asked for.
local function threatMatters()
  if DB.solo or testMode then return true end
  if IsInGroup and IsInGroup() then return true end
  return UnitExists("pet") and true or false
end

---------------------------------------------------------------------------
-- Centre-screen alert
---------------------------------------------------------------------------
local alert = CreateFrame("Frame", "ForeverAggroAlert", UIParent)
alert:SetSize(700, 60)
alert:SetPoint("CENTER", UIParent, "CENTER", 0, 210)
alert:SetFrameStrata("HIGH")
alert:Hide()
alert.text = alert:CreateFontString(nil, "OVERLAY")
setFont(alert.text, 30, "THICKOUTLINE")
alert.text:SetPoint("CENTER")

local alertAnim = alert:CreateAnimationGroup()
do
  local fadeIn = alertAnim:CreateAnimation("Alpha")
  fadeIn:SetFromAlpha(0); fadeIn:SetToAlpha(1); fadeIn:SetDuration(0.12); fadeIn:SetOrder(1)
  local hold = alertAnim:CreateAnimation("Alpha")
  hold:SetFromAlpha(1); hold:SetToAlpha(1); hold:SetDuration(1.2); hold:SetOrder(2)
  local fadeOut = alertAnim:CreateAnimation("Alpha")
  fadeOut:SetFromAlpha(1); fadeOut:SetToAlpha(0); fadeOut:SetDuration(0.6); fadeOut:SetOrder(3)
  alertAnim:SetScript("OnFinished", function() alert:Hide() end)
end

local ALERTS = {
  aggro = { text = "ALERT_AGGRO", color = DPS_COLORS[3] },
  warn = { text = "ALERT_WARN", color = DPS_COLORS[1] },
  lost = { text = "ALERT_LOST", color = TANK_COLORS[0] },
  slip = { text = "ALERT_SLIP", color = TANK_COLORS[2] },
}

-- Throttled per alert, so "almost pulling" never swallows the "you pulled" that follows it.
local lastAlert = {}
local function showAlert(key, force)
  if not force and not DB.alert then return end
  local now = GetTime()
  if not force and now - (lastAlert[key] or 0) < 2 then return end
  lastAlert[key] = now
  local a = ALERTS[key]
  alert.text:SetText(L[a.text])
  alert.text:SetTextColor(a.color[1], a.color[2], a.color[3])
  alertAnim:Stop()
  alert:Show()
  alertAnim:Play()
  ns.PlayAlertSound(key)
end

-- prev and status are readable numbers (or nil). nil = not on the threat table (mob dead, reset, new).
local function checkTransition(prev, status)
  if status == nil or not threatMatters() then return end
  if tankCache then
    if prev and prev >= 2 and status <= 1 then
      showAlert("lost")
    elseif prev == 3 and status == 2 then
      showAlert("slip")
    end
  else
    if status >= 2 and (prev == nil or prev < 2) then
      showAlert("aggro")
    elseif status == 1 and (prev == nil or prev < 1) then
      showAlert("warn")
    end
  end
end

---------------------------------------------------------------------------
-- Nameplates: coloured border around the health bar + threat bar next to it
---------------------------------------------------------------------------
local widgets = {} -- unit token -> widget
local pool = setmetatable({}, { __mode = "k" }) -- nameplate -> widget

local function makeEdges(f, size)
  f.edges = {}
  for i = 1, 4 do
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(1, 1, 1, 1)
    f.edges[i] = t
  end
  local top, bottom, left, right = f.edges[1], f.edges[2], f.edges[3], f.edges[4]
  top:SetPoint("TOPLEFT", -size, size); top:SetPoint("TOPRIGHT", size, size); top:SetHeight(size)
  bottom:SetPoint("BOTTOMLEFT", -size, -size); bottom:SetPoint("BOTTOMRIGHT", size, -size); bottom:SetHeight(size)
  left:SetPoint("TOPLEFT", -size, size); left:SetPoint("BOTTOMLEFT", -size, -size); left:SetWidth(size)
  right:SetPoint("TOPRIGHT", size, size); right:SetPoint("BOTTOMRIGHT", size, -size); right:SetWidth(size)
end

local function colorEdges(f, c, a)
  for _, e in ipairs(f.edges) do e:SetVertexColor(c[1], c[2], c[3], a or 1) end
end

-- Bar and % placement from the plate.* settings.
local function layoutWidget(w)
  local p = DB and DB.plate or DEFAULTS.plate
  local x, y = p.x or 0, p.y or 0
  w.bar:ClearAllPoints()
  w.bar:SetHeight(p.height)
  if p.position == "ABOVE" then
    w.bar:SetPoint("BOTTOMLEFT", w, "TOPLEFT", x, 3 + y)
    w.bar:SetPoint("BOTTOMRIGHT", w, "TOPRIGHT", x, 3 + y)
  else
    w.bar:SetPoint("TOPLEFT", w, "BOTTOMLEFT", x, -3 + y)
    w.bar:SetPoint("TOPRIGHT", w, "BOTTOMRIGHT", x, -3 + y)
  end
  w.lead:ClearAllPoints()
  local above = p.position == "ABOVE"
  w.lead:SetPoint(above and "BOTTOMLEFT" or "TOPLEFT", w.bar, above and "TOPLEFT" or "BOTTOMLEFT", 0, 0)
  w.lead:SetPoint(above and "BOTTOMRIGHT" or "TOPRIGHT", w.bar, above and "TOPRIGHT" or "BOTTOMRIGHT", 0, 0)
  w.text:ClearAllPoints()
  setFont(w.text, p.textSize, "OUTLINE")
  if p.text == "RIGHT" then
    w.text:SetPoint("LEFT", w, "RIGHT", 5, 0)
  elseif p.text == "INSIDE" then
    w.text:SetPoint("CENTER", w.bar, "CENTER", 0, 0)
  else
    w.text:SetPoint("RIGHT", w, "LEFT", -5, 0)
  end
  w.text:SetShown(p.text ~= "NONE")
end

local function createWidget(plate)
  local w = CreateFrame("Frame", nil, plate)
  w:SetFrameLevel((plate:GetFrameLevel() or 1) + 20)

  w.glow = CreateFrame("Frame", nil, w)
  w.glow:SetAllPoints(w)
  makeEdges(w.glow, 2)
  w.pulse = w.glow:CreateAnimationGroup()
  w.pulse:SetLooping("BOUNCE")
  local a = w.pulse:CreateAnimation("Alpha")
  a:SetFromAlpha(1); a:SetToAlpha(0.2); a:SetDuration(0.4)

  w.bar = CreateFrame("StatusBar", nil, w)
  w.bar:SetStatusBarTexture(BAR_TEXTURE)
  w.bar:SetMinMaxValues(0, 100)
  w.bar.bg = w.bar:CreateTexture(nil, "BACKGROUND")
  w.bar.bg:SetAllPoints()
  w.bar.bg:SetColorTexture(0, 0, 0, 0.7)

  w.lead = CreateFrame("StatusBar", nil, w)
  w.lead:SetStatusBarTexture(BAR_TEXTURE)
  w.lead:SetHeight(2)
  w.lead:SetMinMaxValues(100, 200)
  w.lead:Hide()
  w.loose = w:CreateTexture(nil, "OVERLAY")
  w.loose:SetSize(14, 14)
  w.loose:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
  w.loose:SetPoint("LEFT", w, "RIGHT", 4, 0)
  w.loose:Hide()
  w.text = w:CreateFontString(nil, "OVERLAY")
  layoutWidget(w)
  return w
end

local function healthBarOf(plate)
  local ok, bar = pcall(function()
    local uf = plate.UnitFrame
    if not uf then return nil end
    return uf.healthBar or uf.HealthBar or (uf.HealthBarsContainer and uf.HealthBarsContainer.healthBar)
  end)
  if ok then return bar end
end

-- Another nameplate addon's frames may refuse anchors; fall back to the plate itself.
local function anchorWidget(w, plate)
  w:ClearAllPoints()
  local hb = healthBarOf(plate)
  if hb then
    local ok = pcall(w.SetPoint, w, "TOPLEFT", hb, "TOPLEFT", 0, 0)
      and pcall(w.SetPoint, w, "BOTTOMRIGHT", hb, "BOTTOMRIGHT", 0, 0)
    if ok then return end
    w:ClearAllPoints()
  end
  w:SetSize(120, 10)
  w:SetPoint("CENTER", plate, "CENTER", 0, -4)
end

local function hideWidget(w)
  w.pulse:Stop()
  w.lead:Hide()
  w.loose:Hide()
  w:Hide()
  w.last = nil
end

local function setGlow(w, show)
  show = show and DB.border
  w.glow:SetShown(show and true or false)
  if not show then w.pulse:Stop() end
end

local members, knownTank, unknownGroup = {}, false, false
local function buildMembers()
  members, knownTank, unknownGroup = {}, false, false
  if not (IsInGroup and IsInGroup()) then return end
  local tokens = { "player" }
  local raid = IsInRaid and IsInRaid()
  local count = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
  for i = 1, count do tokens[#tokens + 1] = (raid and "raid" or "party") .. i end
  for _, unit in ipairs(tokens) do
    local okR, role = pcall(UnitGroupRolesAssigned, unit)
    local okA, assigned = pcall(GetPartyAssignment, "MAINTANK", unit)
    if not okR or not okA or issecret(role) or issecret(assigned) then
      unknownGroup = true
    else
      local tank = (unit == "player" and tankCache) or role == "TANK" or assigned == true
      members[#members + 1] = { unit = unit, tank = tank }
      if tank then knownTank = true end
    end
  end
end

local function updateLoose(w, unit)
  w.loose:Hide()
  if not DB.loose or not threatMatters() or not knownTank or unknownGroup or not attackable(unit) then return end
  local target = unit .. "target"
  local okE, exists = pcall(UnitExists, target)
  if not okE or not readable(exists) or not exists then return end
  local victim, tank = false, false
  for _, member in ipairs(members) do
    local ok, same = pcall(UnitIsUnit, target, member.unit)
    if not ok or issecret(same) then return end
    if same == true then
      victim = true
      if member.tank then tank = true end
    end
  end
  w.loose:SetShown(victim and not tank)
end

local function updateLead(w, unit, status, tanking, scaled)
  w.lead:Hide()
  if not DB.lead or not tankCache or issecret(status) then return scaled end
  if not ((readable(tanking) and tanking == true) or (readable(status) and status >= 2)) then return scaled end
  local ok, lead = pcall(UnitThreatPercentageOfLead, "player", unit)
  if not ok then return scaled end
  if issecret(lead) then
    w.lead:SetStatusBarColor(unpack(SECRET_COLOR))
  else
    if not readable(lead) or lead == 0 then return scaled end
    local c1, c2, t
    if lead <= 150 then
      c1, c2 = TANK_COLORS[0], TANK_COLORS[2]
      t = math.max(0, math.min(1, (lead - 110) / 40))
    else
      c1, c2 = TANK_COLORS[2], TANK_COLORS[3]
      t = math.max(0, math.min(1, (lead - 150) / 50))
    end
    w.lead:SetStatusBarColor(c1[1] + (c2[1] - c1[1]) * t, c1[2] + (c2[2] - c1[2]) * t, c1[3] + (c2[3] - c1[3]) * t)
  end
  setBarValue(w.lead, lead)
  w.lead:Show()
  return lead
end

local function updatePlate(unit)
  local w = widgets[unit]
  if not w then return end
  if not DB.plates or not threatMatters() then hideWidget(w) return end

  local status = threatStatus("player", unit)
  w.lead:Hide()
  updateLoose(w, unit)
  local tanking, _, scaled = threatDetail("player", unit)

  if issecret(status) then
    colorEdges(w.glow, SECRET_COLOR, 0.9)
    setGlow(w, true)
    w.pulse:Stop()
    w.bar:SetStatusBarColor(SECRET_COLOR[1], SECRET_COLOR[2], SECRET_COLOR[3])
    w.text:SetTextColor(1, 1, 1)
    w.last = nil
  elseif status == nil then
    -- not on this mob's threat table: in combat that is a plain 0 %, otherwise nothing to show
    if not (DB.zeroInCombat and inCombat and attackable(unit)) then
      hideWidget(w)
      return
    end
    setGlow(w, false)
    w.bar:SetStatusBarColor(ZERO_COLOR[1], ZERO_COLOR[2], ZERO_COLOR[3])
    w.text:SetTextColor(ZERO_COLOR[1], ZERO_COLOR[2], ZERO_COLOR[3])
    w.last = nil
    w.bar:SetValue(0)
    w.text:SetText("0%")
    w:Show()
    return
  else
    local c = (tankCache and TANK_COLORS or DPS_COLORS)[status] or DPS_COLORS[0]
    colorEdges(w.glow, c)
    setGlow(w, tankCache or status > 0)
    if DB.gradient and readable(scaled) then
      w.bar:SetStatusBarColor(gradientColor(scaled))
    else
      w.bar:SetStatusBarColor(c[1], c[2], c[3])
    end
    w.text:SetTextColor(c[1], c[2], c[3])
    local warn = (tankCache and status < 3) or (not tankCache and status == 1)
    if warn and DB.border then
      if not w.pulse:IsPlaying() then w.pulse:Play() end
    else
      w.pulse:Stop()
    end
    checkTransition(w.last, status)
    w.last = status
  end

  setBarValue(w.bar, scaled)
  setPct(w.text, updateLead(w, unit, status, tanking, scaled))
  w:Show()
end

local function attach(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if not ok or not plate then return end
  if plate.IsForbidden and plate:IsForbidden() then return end
  local w = pool[plate]
  if not w then
    w = createWidget(plate)
    pool[plate] = w
  else
    layoutWidget(w)
  end
  anchorWidget(w, plate)
  w.last = nil
  widgets[unit] = w
  updatePlate(unit)
end

local function detach(unit)
  local w = widgets[unit]
  if w then hideWidget(w) end
  widgets[unit] = nil
end

local function attachAll()
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
    local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    if unit and not widgets[unit] then attach(unit) end
  end
end

---------------------------------------------------------------------------
-- Target meter: group threat on the current target
---------------------------------------------------------------------------
local meter = CreateFrame("Frame", "ForeverAggroMeter", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
meter:SetSize(DEFAULTS.meterWidth, 24)
meter:SetPoint(METER_DEFAULT[1], UIParent, METER_DEFAULT[2], METER_DEFAULT[3], METER_DEFAULT[4])
meter:SetClampedToScreen(true)
meter:SetMovable(true)
meter:RegisterForDrag("LeftButton")
meter:Hide()
if meter.SetBackdrop then
  meter:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
  meter:SetBackdropColor(0.04, 0.04, 0.06, 0.82)
  meter:SetBackdropBorderColor(0, 0, 0, 1)
end

meter.title = meter:CreateFontString(nil, "OVERLAY")
setFont(meter.title, 11, "OUTLINE")
meter.title:SetPoint("TOPLEFT", 6, -5)
meter.title:SetPoint("TOPRIGHT", -6, -5)
meter.title:SetJustifyH("LEFT")
meter.title:SetTextColor(1, 0.82, 0)

local editMode = false
meter.selection = meter:CreateTexture(nil, "OVERLAY")
meter.selection:SetAllPoints(meter)
meter.selection:SetColorTexture(0.2, 0.6, 1, 0.35)
meter.selection:Hide()

meter:SetScript("OnDragStart", function(self) if editMode or not DB.locked then self:StartMoving() end end)
meter:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local p, _, rp, x, y = self:GetPoint()
  DB.meterPoint = { p, rp, x, y }
end)

local rows = {}
local ROW_H, ROW_GAP, HEADER = 15, 1, 20

local function getRow(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("StatusBar", nil, meter)
  r:SetStatusBarTexture(BAR_TEXTURE)
  r:SetMinMaxValues(0, 100)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", meter, "TOPLEFT", 4, -(HEADER + (i - 1) * (ROW_H + ROW_GAP)))
  r:SetPoint("TOPRIGHT", meter, "TOPRIGHT", -4, -(HEADER + (i - 1) * (ROW_H + ROW_GAP)))
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.bg:SetColorTexture(0.15, 0.15, 0.15, 0.8)
  r.icon = r:CreateTexture(nil, "OVERLAY")
  r.icon:SetSize(14, 14)
  r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
  r.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
  r.icon:Hide()
  r.name = r:CreateFontString(nil, "OVERLAY")
  setFont(r.name, 10, "OUTLINE")
  r.name:SetPoint("LEFT", 4, 0)
  r.name:SetPoint("RIGHT", -44, 0)
  r.name:SetJustifyH("LEFT")
  r.pct = r:CreateFontString(nil, "OVERLAY")
  setFont(r.pct, 10, "OUTLINE")
  r.pct:SetPoint("RIGHT", -4, 0)
  rows[i] = r
  return r
end

local function unitColor(unit)
  local okP, isPlayer = pcall(UnitIsPlayer, unit)
  if okP and readable(isPlayer) and not isPlayer then return 0.45, 0.70, 0.45 end
  local ok, _, class = pcall(UnitClass, unit)
  if ok and readable(class) then
    local c = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
    if c then return c.r, c.g, c.b end
  end
  return 0.6, 0.6, 0.6
end

local entries = {}

local function addEntry(unit, n)
  if not UnitExists(unit) then return n end
  local isTanking, status, scaled = threatDetail(unit, "target")
  if not issecret(scaled) and scaled == nil then return n end
  n = n + 1
  local e = entries[n] or {}
  entries[n] = e
  e.unit, e.tanking, e.status, e.pct, e.name = unit, isTanking, status, scaled, nil
  return n
end

-- only called once every value is known to be readable
local function byThreat(a, b)
  local at, bt = a.tanking == true, b.tanking == true
  if at ~= bt then return at end
  return (a.pct or 0) > (b.pct or 0)
end

local function collect()
  local n = 0
  if IsInRaid and IsInRaid() then
    for i = 1, GetNumGroupMembers() do
      n = addEntry("raid" .. i, n)
      n = addEntry("raidpet" .. i, n)
    end
  else
    n = addEntry("player", n)
    n = addEntry("pet", n)
    for i = 1, GetNumSubgroupMembers() do
      n = addEntry("party" .. i, n)
      n = addEntry("partypet" .. i, n)
    end
  end
  for i = #entries, n + 1, -1 do entries[i] = nil end

  for i = 1, n do
    local e = entries[i]
    if issecret(e.pct) or issecret(e.tanking) then return n end
  end
  table.sort(entries, byThreat)

  return n
end

local function fillTest()
  local fake = {
    { name = L.TEST_TANK, tanking = true, status = 3, pct = 100, r = 0.78, g = 0.61, b = 0.43 },
    { name = UnitName("player") or L.TEST_YOU, status = 1, pct = 94, r = 0.25, g = 0.78, b = 0.92 },
    { name = L.TEST_ROGUE, status = 0, pct = 71, r = 1.00, g = 0.96, b = 0.41 },
    { name = L.TEST_PET, status = 0, pct = 38, r = 0.45, g = 0.70, b = 0.45 },
  }
  for i, f in ipairs(fake) do entries[i] = f end
  for i = #entries, #fake + 1, -1 do entries[i] = nil end
  return #fake
end

local targetLast

local meterFading = false
local meterFade = meter:CreateAnimationGroup()
local fade = meterFade:CreateAnimation("Alpha")
fade:SetFromAlpha(1); fade:SetToAlpha(0); fade:SetDuration(0.5)
meterFade:SetScript("OnFinished", function()
  if meterFading then meterFading = false; meter:Hide() end
end)
local function showMeter()
  meterFading = false
  meterFade:Stop()
  meter:SetAlpha(1)
  meter:Show()
end

local function updateMeter()
  if not DB.meter and not editMode then meterFading = false; meterFade:Stop(); meter:Hide() return end
  if DB.meterShow == "combat" and not inCombat and not testMode and DB.locked and not editMode then
    if meter:IsShown() and not meterFading then meterFading = true; meterFade:Play() end
    return
  end

  local n = 0
  if testMode then
    n = fillTest()
    meter.title:SetText(L.METER_TEST_TITLE)
  elseif UnitExists("target") and attackable("target") and threatMatters() then
    n = collect()
    if not pcall(meter.title.SetText, meter.title, (UnitName("target"))) then meter.title:SetText(L.METER_TITLE) end
  end

  if n == 0 then
    if DB.locked and not editMode then meterFading = false; meterFade:Stop(); meter:Hide() return end
    meter.title:SetText(editMode and L.METER_EDITMODE or L.METER_DRAG)
  end

  local shown = math.min(n, DB.maxRows)
  for i = 1, shown do
    local e, r = entries[i], getRow(i)
    r.icon:Hide()
    r.name:ClearAllPoints()
    local coords
    if DB.classIcons and e.unit then
      local okP, player = pcall(UnitIsPlayer, e.unit)
      local okC, _, class = pcall(UnitClass, e.unit)
      if okP and readable(player) and player == true and okC and readable(class) and CLASS_ICON_TCOORDS then
        coords = CLASS_ICON_TCOORDS[class]
      end
    end
    if coords then
      r.icon:SetTexCoord(unpack(coords))
      r.icon:Show()
      r.name:SetPoint("LEFT", r.icon, "RIGHT", 3, 0)
    else
      r.name:SetPoint("LEFT", r, "LEFT", 4, 0)
    end
    r.name:SetPoint("RIGHT", r, "RIGHT", -44, 0)
    local name = e.name
    if e.unit then
      name = (UnitName(e.unit))
      r:SetStatusBarColor(unitColor(e.unit))
    else
      r:SetStatusBarColor(e.r, e.g, e.b)
    end
    -- the tank is gold; a secret name can only be displayed as it is, so it gets no marker
    local tanking = readable(e.tanking) and e.tanking
    if tanking then r.name:SetTextColor(1, 0.84, 0) else r.name:SetTextColor(1, 1, 1) end
    if issecret(name) then
      r.name:SetText(name)
    elseif name == nil then
      r.name:SetText(e.unit or "?")
    elseif tanking then
      r.name:SetText("|cffFFD700»|r " .. name)
    else
      r.name:SetText(name)
    end
    setBarValue(r, e.pct)
    setPct(r.pct, e.pct)
    if readable(e.status) and GetThreatStatusColor then
      r.pct:SetTextColor(GetThreatStatusColor(e.status))
    else
      r.pct:SetTextColor(1, 1, 1)
    end
    r:Show()
  end
  for i = shown + 1, #rows do rows[i]:Hide() end

  meter:SetHeight(HEADER + math.max(shown, 0) * (ROW_H + ROW_GAP) + 3)
  showMeter()
end

local function updateTargetAlert()
  if not (UnitExists("target") and attackable("target")) then targetLast = nil return end
  local status = threatStatus("player", "target")
  if issecret(status) then return end
  checkTransition(targetLast, status)
  targetLast = status
end

---------------------------------------------------------------------------
-- Refresh loop
---------------------------------------------------------------------------
local dirty = true

local function refreshAll()
  refreshTank()
  if DB.loose then buildMembers() end
  for unit in pairs(widgets) do updatePlate(unit) end
  updateTargetAlert()
  updateMeter()
end

local driver = CreateFrame("Frame")
local elapsed, sinceFull = 0, 0
driver:SetScript("OnUpdate", function(_, dt)
  if not DB then return end
  elapsed = elapsed + dt
  if elapsed < 0.1 then return end
  sinceFull = sinceFull + elapsed
  elapsed = 0
  if dirty or ((inCombat or testMode) and sinceFull >= 0.3) then
    dirty = false
    sinceFull = 0
    refreshAll()
  end
end)

if EventRegistry then
  EventRegistry:RegisterCallback("EditMode.Enter", function()
    if not DB then return end
    editMode = true
    meter.selection:Show()
    meter:EnableMouse(true)
    refreshAll()
  end, meter)
  EventRegistry:RegisterCallback("EditMode.Exit", function()
    if not DB then return end
    editMode = false
    meter.selection:Hide()
    meter:EnableMouse(not DB.locked)
    meter:GetScript("OnDragStop")(meter)
    refreshAll()
  end, meter)
end

-- CVars cannot change in combat; a change made there is applied when combat ends.
local nativePending = false
local function applyNative()
  if InCombatLockdown() then nativePending = true return end
  nativePending = false
  local set = (C_CVar and C_CVar.SetCVar) or SetCVar
  if not set then return end
  pcall(set, "threatShowNumeric", DB.numeric and "1" or "0")
  if DB.numeric then pcall(set, "threatWarning", "3") end
end

local POINTS = {
  CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
  TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true,
}
local function validPoint(p)
  return type(p) == "table" and POINTS[p[1]] and POINTS[p[2]]
    and type(p[3]) == "number" and type(p[4]) == "number"
end

-- Fill defaults and repair values a hand-edited or older SavedVariables file may carry.
local function prepareProfile(t)
  fillDefaults(t, DEFAULTS)
  for path in pairs(SCHEMA) do
    local v = validate(path, getPath(t, path))
    if v == nil then v = getPath(DEFAULTS, path) end
    setPath(t, path, v)
  end
end

local function placeMeter()
  if DB.meterPoint ~= nil and not validPoint(DB.meterPoint) then DB.meterPoint = nil end
  local p = DB.meterPoint or METER_DEFAULT
  meter:ClearAllPoints()
  meter:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

local function applyMeter()
  meter:SetScale(DB.meterScale)
  meter:SetWidth(DB.meterWidth)
  meter:EnableMouse(editMode or not DB.locked)
end

---------------------------------------------------------------------------
-- Public API (Options.lua, slash commands)
---------------------------------------------------------------------------
function ns.Apply()
  if not DB then return end
  applyLocale()
  applyNative()
  applyMeter()
  for _, w in pairs(widgets) do layoutWidget(w) end
  refreshTank()
  dirty = true
end

-- Returns the stored value, or nil when the path is unknown or the value invalid.
function ns.Set(path, value)
  if not DB then return nil end
  local v = validate(path, value)
  if v == nil then return nil end
  setPath(DB, path, v)
  ns.Apply()
  return v
end

-- For Profiles.lua only: settings helpers and switching the active profile table.
ns._settings = {
  defaults = DEFAULTS,
  validate = validate,
  getPath = getPath,
  setPath = setPath,
  prepare = function(t) prepareProfile(t) end,
  paths = function()
    local out = {}
    for path in pairs(SCHEMA) do out[#out + 1] = path end
    table.sort(out)
    return out
  end,
  activate = function(t)
    DB = t
    prepareProfile(DB)
    placeMeter()
    ns.Apply()
  end,
}

function ns.ResetMeter()
  if not DB then return end
  DB.meterPoint = nil
  placeMeter()
end

function ns.ToggleTest()
  testMode = not testMode
  if testMode then
    showAlert("aggro", true)
    local token = {}
    testToken = token
    C_Timer.After(15, function()
      if testToken == token then testMode = false; dirty = true end
    end)
  end
  dirty = true
  return testMode
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
driver:SetScript("OnEvent", function(_, event, arg1)
  -- every unit fires UNIT_TARGET; only a nameplate changing target can change a loose mark
  if event == "UNIT_TARGET" and not (type(arg1) == "string" and arg1:find("^nameplate")) then return end
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    firstRun = type(ForeverAggroDB) ~= "table"
    if firstRun then ForeverAggroDB = {} end
    -- with Profiles.lua the settings live in the active profile; without it, at the root
    DB = ns.Profiles and ns.Profiles.Init(ForeverAggroDB) or ForeverAggroDB
    prepareProfile(DB)
    ForeverAggroDB.dbVersion = ForeverAggroDB.dbVersion or 2
    local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")
    ns.VERSION = (version and not version:find("@", 1, true)) and version or "dev"
    applyLocale()
    placeMeter()
    applyMeter()
  elseif not DB then
    return
  elseif event == "PLAYER_LOGIN" then
    applyNative()
    refreshTank()
    attachAll()
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    attach(arg1)
  elseif event == "NAME_PLATE_UNIT_REMOVED" then
    detach(arg1)
  elseif event == "PLAYER_REGEN_DISABLED" then
    inCombat = true
  elseif event == "PLAYER_REGEN_ENABLED" then
    inCombat = false
    targetLast = nil
    if nativePending then applyNative() end
  elseif event == "PLAYER_TARGET_CHANGED" then
    -- a new target starts from its current state, so switching targets never fires an alert
    local status = threatStatus("player", "target")
    targetLast = readable(status) and status or nil
  elseif event == "PLAYER_ENTERING_WORLD" then
    inCombat = InCombatLockdown() and true or false
    attachAll()
  end
  dirty = true
end)

for _, e in ipairs({
  "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD",
  "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
  "UNIT_TARGET", "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE",
  "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
  "GROUP_ROSTER_UPDATE", "UNIT_PET", "UPDATE_SHAPESHIFT_FORM", "PLAYER_ROLES_ASSIGNED",
}) do
  pcall(driver.RegisterEvent, driver, e)
end
pcall(driver.RegisterUnitEvent, driver, "UNIT_AURA", "player")

---------------------------------------------------------------------------
-- /aggro
---------------------------------------------------------------------------
local function onoff(v) return v and ("|cff00ff00" .. L.YES .. "|r") or ("|cffff4040" .. L.NO .. "|r") end

local TOGGLES = {
  placas = "plates", plates = "plates",
  medidor = "meter", meter = "meter",
  aviso = "alert", alert = "alert",
  sonido = "sound", sound = "sound",
  solo = "solo",
  nativo = "numeric", numeric = "numeric", native = "numeric",
  cero = "zeroInCombat", zero = "zeroInCombat",
  degradado = "gradient", gradient = "gradient",
  borde = "border", border = "border",
}
local LABELS = {
  plates = "LABEL_PLATES", meter = "LABEL_METER", alert = "LABEL_ALERT", sound = "LABEL_SOUND",
  solo = "LABEL_SOLO", numeric = "LABEL_NUMERIC", zeroInCombat = "LABEL_ZERO",
  gradient = "LABEL_GRADIENT", border = "LABEL_BORDER",
}

local MODE_LABEL = { auto = "MODE_AUTO", on = "MODE_ON", off = "MODE_OFF" }
local function roleLabel() return tankCache and L.ROLE_TANK or L.ROLE_DPS end

local function status()
  refreshTank()
  local role = tankCache and ("|cff33e64d" .. L.ROLE_TANK .. "|r") or ("|cffff4040" .. L.ROLE_DPS .. "|r")
  say(string.format(L.STATUS_LINE, ns.VERSION or "dev", role, L[MODE_LABEL[DB.tank]]))
  for _, key in ipairs({ "plates", "meter", "alert", "sound", "solo", "numeric", "zeroInCombat", "gradient", "border" }) do
    say("  " .. string.format(L.SETTING_LINE, L[LABELS[key]], onoff(DB[key])))
  end
  say(L.HELP)
end

-- Other files add subcommands with ns.RegisterSlash({ "word", "palabra" }, function(rest) ... end).
local slashExtensions = {}
function ns.RegisterSlash(words, fn)
  for _, w in ipairs(words) do slashExtensions[w:lower()] = fn end
end

-- True when this session started without any saved settings (a new install).
function ns.IsFirstRun() return firstRun end
-- the wizard flag belongs to the whole account, not to a profile
function ns.IsWizardDone() return type(ForeverAggroDB) == "table" and ForeverAggroDB.wizardDone == true end
function ns.MarkWizardDone() if type(ForeverAggroDB) == "table" then ForeverAggroDB.wizardDone = true end end

-- Automatic role detection, for profiles bound after the role was first seen.
function ns.TankDetected() return detected end

-- Read-only snapshot for /aggro diag.
function ns.DebugInfo()
  local plates = 0
  for _ in pairs(widgets) do plates = plates + 1 end
  return { plates = plates, tank = tankCache, inCombat = inCombat, locale = activeLocale, testMode = testMode }
end

SLASH_FOREVERAGGRO1 = "/aggro"
SLASH_FOREVERAGGRO2 = "/faggro"
SlashCmdList.FOREVERAGGRO = function(msg)
  local cmd, rest = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  if cmd == "" or cmd == "help" or cmd == "ayuda" then
    status()
  elseif TOGGLES[cmd] then
    local key = TOGGLES[cmd]
    ns.Set(key, not DB[key])
    say(string.format(L.SETTING_LINE, L[LABELS[key]], onoff(DB[key])))
  elseif cmd == "opciones" or cmd == "options" or cmd == "config" then
    if ns.OpenOptions then ns.OpenOptions() else say(L.MSG_NO_OPTIONS) end
  elseif cmd == "mover" or cmd == "move" or cmd == "lock" or cmd == "unlock" then
    ns.Set("locked", not DB.locked)
    say(DB.locked and L.MSG_LOCKED or L.MSG_UNLOCKED)
  elseif cmd == "tanque" or cmd == "tank" then
    if ns.Set("tank", rest) then
      say(string.format(L.MSG_TANK_MODE, L[MODE_LABEL[rest]], roleLabel()))
    else
      say(L.USAGE_TANK)
    end
  elseif cmd == "filas" or cmd == "rows" then
    if ns.Set("maxRows", tonumber(rest)) then
      say(string.format(L.MSG_ROWS, DB.maxRows))
    else
      say(L.USAGE_ROWS)
    end
  elseif cmd == "test" or cmd == "prueba" then
    if ns.ToggleTest() then say(L.MSG_TEST) end
  elseif slashExtensions[cmd] then
    slashExtensions[cmd](rest)
  elseif cmd == "reset" then
    ns.ResetMeter()
    say(L.MSG_RESET)
  else
    status()
  end
  dirty = true
end
