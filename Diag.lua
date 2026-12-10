-- /aggro diag: what the client exposes, for bug reports. See docs/ARCHITECTURE.md (v1.2).
local _, ns = ...

local L = ns.L
local PREFIX = "|cffFFD700Forever|r|cffFF3B3BAggro|r: "
local POPUP_ID = "FOREVERAGGRO_DIAG"
local MAX_PLATES = 5

local function isSecret(v)
  local fn = _G.issecretvalue
  if not fn then return false end
  local ok, res = pcall(fn, v)
  return ok and res == true
end

local function describe(v)
  if isSecret(v) then return L.DIAG_SECRET end
  if v == nil then return L.DIAG_NIL end
  local t = type(v)
  if t == "number" then
    return (string.format("%.1f", v):gsub("%.0$", ""))
  end
  if t == "boolean" then return v and "true" or "false" end
  return t
end

local function yesno(v)
  return v and L.YES or L.NO
end

local function clientInfo()
  local version, build, interface
  if _G.GetBuildInfo then
    local ok, v, b, _, iface = pcall(_G.GetBuildInfo)
    if ok then
      if not isSecret(v) and v ~= nil then version = tostring(v) end
      if not isSecret(b) and b ~= nil then build = tostring(b) end
      if not isSecret(iface) and iface ~= nil then interface = tostring(iface) end
    end
  end
  local locale
  if _G.GetLocale then
    local ok, loc = pcall(_G.GetLocale)
    if ok and not isSecret(loc) and loc ~= nil then locale = tostring(loc) end
  end
  return version or "?", build or "?", interface or "?", locale or "?"
end

local function instanceType()
  if not _G.IsInInstance then return "none" end
  local ok, _, inst = pcall(_G.IsInInstance)
  if not ok or isSecret(inst) or type(inst) ~= "string" or inst == "" then return "none" end
  return inst
end

local function inCombat()
  if _G.InCombatLockdown then
    local ok, v = pcall(_G.InCombatLockdown)
    if ok and not isSecret(v) and v then return true end
  end
  if _G.UnitAffectingCombat then
    local ok, v = pcall(_G.UnitAffectingCombat, "player")
    if ok and not isSecret(v) and v then return true end
  end
  return false
end

local function groupType()
  if _G.IsInRaid then
    local ok, v = pcall(_G.IsInRaid)
    if ok and not isSecret(v) and v then return "raid" end
  end
  if _G.IsInGroup then
    local ok, v = pcall(_G.IsInGroup)
    if ok and not isSecret(v) and v then return "party" end
  end
  return "solo"
end

local function unitExists(u)
  if not _G.UnitExists then return false end
  local ok, exists = pcall(_G.UnitExists, u)
  return ok and not isSecret(exists) and exists and true or false
end

local function isSameAsTarget(u)
  if not _G.UnitIsUnit then return false end
  local ok, same = pcall(_G.UnitIsUnit, u, "target")
  if not ok or isSecret(same) then return false end
  return same and true or false
end

local function plateUnit(plate)
  if not plate then return nil end
  local ok, unit = pcall(function()
    return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
  end)
  if not ok or isSecret(unit) or type(unit) ~= "string" or unit == "" then return nil end
  return unit
end

local function inspectUnit(u)
  local status, scaled, raw, lead, attackable
  if _G.UnitThreatSituation then
    local ok, s = pcall(_G.UnitThreatSituation, "player", u)
    if ok then status = s end
  end
  if _G.UnitDetailedThreatSituation then
    local ok, _, _, sc, rw = pcall(_G.UnitDetailedThreatSituation, "player", u)
    if ok then scaled, raw = sc, rw end
  end
  if _G.UnitThreatPercentageOfLead then
    local ok, l = pcall(_G.UnitThreatPercentageOfLead, "player", u)
    if ok then lead = l end
  end
  if _G.UnitCanAttack then
    local ok, a = pcall(_G.UnitCanAttack, "player", u)
    if ok then attackable = a end
  end
  return string.format(L.DIAG_UNIT, u, describe(status), describe(scaled), describe(raw), describe(lead), describe(attackable))
end

local function hasSharedMedia()
  if not _G.LibStub then return false end
  local ok, lsm = pcall(_G.LibStub, "LibSharedMedia-3.0", true)
  return ok and lsm ~= nil
end

local function currentProfile()
  if ns.Profiles and ns.Profiles.Current then
    local ok, name = pcall(ns.Profiles.Current)
    if ok and not isSecret(name) and type(name) == "string" and name ~= "" then
      return name
    end
  end
  return "Default"
end

local lastReport = ""

local function showCopyPopup(reportText)
  local dialogs = _G.StaticPopupDialogs
  local show = _G.StaticPopup_Show
  if type(dialogs) ~= "table" or not show then return end
  lastReport = reportText
  dialogs[POPUP_ID] = {
    text = L.DIAG_COPY,
    hasEditBox = true,
    editBoxWidth = 350,
    button1 = _G.CLOSE or "Close",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnShow = function(self)
      local eb = self.editBox or (self.GetEditBox and self:GetEditBox())
      if eb then
        eb:SetText(lastReport)
        if eb.HighlightText then eb:HighlightText() end
        if eb.SetFocus then eb:SetFocus() end
      end
    end,
  }
  pcall(show, POPUP_ID)
end

local function run()
  local lines = {}
  local chat = _G.DEFAULT_CHAT_FRAME
  local function add(line)
    lines[#lines + 1] = line
    if chat and chat.AddMessage then
      chat:AddMessage(PREFIX .. line)
    end
  end

  local info = (ns.DebugInfo and ns.DebugInfo()) or {}
  local version, build, interface, locale = clientInfo()

  add(L.DIAG_HEADER)
  add(string.format(L.DIAG_CLIENT, version, build, interface, locale, ns.VERSION or "dev"))
  add(string.format(
    L.DIAG_STATE,
    instanceType(),
    yesno(inCombat()),
    groupType(),
    info.tank and "tank" or "dps",
    yesno(_G.issecretvalue ~= nil)
  ))

  local listed = 0
  local hasTarget = unitExists("target")
  if hasTarget then
    add(inspectUnit("target"))
    listed = listed + 1
  end

  if _G.C_NamePlate and _G.C_NamePlate.GetNamePlates then
    local ok, plates = pcall(_G.C_NamePlate.GetNamePlates)
    if ok and type(plates) == "table" then
      local shownPlates = 0
      for _, plate in ipairs(plates) do
        if shownPlates >= MAX_PLATES then break end
        local unit = plateUnit(plate)
        if unit and not (hasTarget and isSameAsTarget(unit)) then
          add(inspectUnit(unit))
          shownPlates = shownPlates + 1
          listed = listed + 1
        end
      end
    end
  end

  if listed == 0 then
    add(L.DIAG_NONE)
  end

  add(string.format(
    L.DIAG_FRAMES,
    info.plates or 0,
    yesno(ns.OpenOptions ~= nil),
    yesno(hasSharedMedia()),
    currentProfile()
  ))

  showCopyPopup(table.concat(lines, " || "))
end

ns.RegisterSlash({ "diag", "diagnostico", "diagnóstico" }, run)
