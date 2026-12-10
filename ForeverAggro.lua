-- ForeverAggro: retail-style threat display for WoW Forever.
-- WoW Forever runs Midnight's addon rules: threat numbers may arrive as secret values. Secrets can be
-- handed to widgets (StatusBar:SetValue, FontString text) but never compared or used in arithmetic,
-- so every branch checks issecretvalue before looking at a value.

local ADDON = ...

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
}

local DB
local inCombat = false
local testMode = false
local testToken

local issecret = _G.issecretvalue or function() return false end
local function readable(v) return v ~= nil and not issecret(v) end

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
local BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local function say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffFFD700Forever|r|cffFF3B3BAggro|r: " .. msg)
end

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

---------------------------------------------------------------------------
-- Role: tank colours are inverted (green = you hold the mob)
---------------------------------------------------------------------------
local tankCache = false
local rfName

local function computeTank()
  if DB.tank == "on" then return true end
  if DB.tank == "off" then return false end

  if UnitGroupRolesAssigned then
    local ok, role = pcall(UnitGroupRolesAssigned, "player")
    if ok and readable(role) and role == "TANK" then return true end
  end

  local _, class = UnitClass("player")
  if class == "WARRIOR" or class == "DRUID" then
    local ok, form = pcall(GetShapeshiftFormID)
    if not ok or issecret(form) then return tankCache end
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
    return tankCache
  end

  return false
end

local function refreshTank()
  tankCache = computeTank() and true or false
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
alert.text:SetFont(FONT, 30, "THICKOUTLINE")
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

-- Throttled per message, so "almost pulling" never swallows the "you pulled" that follows it.
local lastAlert = {}
local function showAlert(msg, color, force)
  if not force and not DB.alert then return end
  local now = GetTime()
  if not force and now - (lastAlert[msg] or 0) < 2 then return end
  lastAlert[msg] = now
  alert.text:SetText(msg)
  alert.text:SetTextColor(color[1], color[2], color[3])
  alertAnim:Stop()
  alert:Show()
  alertAnim:Play()
  if DB.sound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
    pcall(PlaySound, SOUNDKIT.RAID_WARNING, "Master")
  end
end

-- prev and status are readable numbers (or nil).
local function checkTransition(prev, status)
  if status == nil or not threatMatters() then return end
  if tankCache then
    if prev and prev >= 2 and status <= 1 then
      showAlert("¡PERDISTE AGGRO!", TANK_COLORS[0])
    elseif prev == 3 and status == 2 then
      showAlert("¡Vas a perder aggro!", TANK_COLORS[2])
    end
  else
    if status >= 2 and (prev == nil or prev < 2) then
      showAlert("¡TIENES AGGRO!", DPS_COLORS[3])
    elseif status == 1 and (prev == nil or prev < 1) then
      showAlert("¡Cuidado, casi pillas aggro!", DPS_COLORS[1])
    end
  end
end

---------------------------------------------------------------------------
-- Nameplates: coloured border around the health bar + threat bar under it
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
  w.bar:SetHeight(5)
  w.bar:SetPoint("TOPLEFT", w, "BOTTOMLEFT", 0, -3)
  w.bar:SetPoint("TOPRIGHT", w, "BOTTOMRIGHT", 0, -3)
  w.bar.bg = w.bar:CreateTexture(nil, "BACKGROUND")
  w.bar.bg:SetAllPoints()
  w.bar.bg:SetColorTexture(0, 0, 0, 0.7)

  w.text = w:CreateFontString(nil, "OVERLAY")
  w.text:SetFont(FONT, 10, "OUTLINE")
  w.text:SetPoint("RIGHT", w, "LEFT", -5, 0)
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
  w:Hide()
  w.last = nil
end

local function updatePlate(unit)
  local w = widgets[unit]
  if not w then return end
  if not DB.plates or not threatMatters() then hideWidget(w) return end

  local status = threatStatus("player", unit)
  local _, _, scaled = threatDetail("player", unit)

  if issecret(status) then
    colorEdges(w.glow, SECRET_COLOR, 0.9)
    w.glow:Show()
    w.pulse:Stop()
    w.bar:SetStatusBarColor(SECRET_COLOR[1], SECRET_COLOR[2], SECRET_COLOR[3])
    w.text:SetTextColor(1, 1, 1)
    w.last = nil
  elseif status == nil then
    hideWidget(w)
    return
  else
    local c = (tankCache and TANK_COLORS or DPS_COLORS)[status] or DPS_COLORS[0]
    colorEdges(w.glow, c)
    w.glow:SetShown(tankCache or status > 0)
    w.bar:SetStatusBarColor(c[1], c[2], c[3])
    w.text:SetTextColor(c[1], c[2], c[3])
    local warn = (tankCache and status < 3) or (not tankCache and status == 1)
    if warn then
      if not w.pulse:IsPlaying() then w.pulse:Play() end
    else
      w.pulse:Stop()
    end
    checkTransition(w.last, status)
    w.last = status
  end

  setBarValue(w.bar, scaled)
  setPct(w.text, scaled)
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
meter:SetSize(220, 24)
meter:SetPoint("CENTER", UIParent, "CENTER", 320, -140)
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
meter.title:SetFont(FONT, 11, "OUTLINE")
meter.title:SetPoint("TOPLEFT", 6, -5)
meter.title:SetPoint("TOPRIGHT", -6, -5)
meter.title:SetJustifyH("LEFT")
meter.title:SetTextColor(1, 0.82, 0)

meter:SetScript("OnDragStart", function(self) if not DB.locked then self:StartMoving() end end)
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
  r.name = r:CreateFontString(nil, "OVERLAY")
  r.name:SetFont(FONT, 10, "OUTLINE")
  r.name:SetPoint("LEFT", 4, 0)
  r.name:SetPoint("RIGHT", -44, 0)
  r.name:SetJustifyH("LEFT")
  r.pct = r:CreateFontString(nil, "OVERLAY")
  r.pct:SetFont(FONT, 10, "OUTLINE")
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
  table.sort(entries, function(a, b)
    local at, bt = a.tanking == true, b.tanking == true
    if at ~= bt then return at end
    return (a.pct or 0) > (b.pct or 0)
  end)
  return n
end

local function fillTest()
  local fake = {
    { name = "Tanque", tanking = true, status = 3, pct = 100, r = 0.78, g = 0.61, b = 0.43 },
    { name = UnitName("player") or "Tú", status = 1, pct = 94, r = 0.25, g = 0.78, b = 0.92 },
    { name = "Pícaro", status = 0, pct = 71, r = 1.00, g = 0.96, b = 0.41 },
    { name = "Mascota", status = 0, pct = 38, r = 0.45, g = 0.70, b = 0.45 },
  }
  for i, f in ipairs(fake) do entries[i] = f end
  for i = #entries, #fake + 1, -1 do entries[i] = nil end
  return #fake
end

local targetLast

local function targetAttackable()
  if not UnitExists("target") then return false end
  local ok, can = pcall(UnitCanAttack, "player", "target")
  if not ok then return false end
  if issecret(can) then return true end
  return can and true or false
end

local function updateMeter()
  if not DB.meter then meter:Hide() return end

  local n = 0
  if testMode then
    n = fillTest()
    meter.title:SetText("Aggro: Jabalí de prueba")
  elseif targetAttackable() and threatMatters() then
    n = collect()
    if not pcall(meter.title.SetText, meter.title, (UnitName("target"))) then meter.title:SetText("Aggro") end
  end

  if n == 0 then
    if DB.locked then meter:Hide() return end
    meter.title:SetText("ForeverAggro: arrástrame")
  end

  local shown = math.min(n, DB.maxRows)
  for i = 1, shown do
    local e, r = entries[i], getRow(i)
    local name = e.name
    if e.unit then
      name = (UnitName(e.unit))
      r:SetStatusBarColor(unitColor(e.unit))
    else
      r:SetStatusBarColor(e.r, e.g, e.b)
    end
    local tanking = readable(e.tanking) and e.tanking
    local ok = pcall(function()
      if tanking then
        r.name:SetText("|cffFFD700»|r " .. name)
      else
        r.name:SetText(name)
      end
    end)
    if not ok then r.name:SetText(e.unit or "?") end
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
  meter:Show()
end

local function updateTargetAlert()
  if not targetAttackable() then targetLast = nil return end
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

local function applyNative()
  if InCombatLockdown() then return end
  local set = (C_CVar and C_CVar.SetCVar) or SetCVar
  if not set then return end
  pcall(set, "threatShowNumeric", DB.numeric and "1" or "0")
  if DB.numeric then pcall(set, "threatWarning", "3") end
end

local function restoreMeter()
  local p = DB.meterPoint
  if p then
    meter:ClearAllPoints()
    meter:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  meter:EnableMouse(not DB.locked)
end

driver:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    ForeverAggroDB = ForeverAggroDB or {}
    DB = ForeverAggroDB
    for k, v in pairs(DEFAULTS) do
      if DB[k] == nil then DB[k] = v end
    end
    restoreMeter()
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
  elseif event == "PLAYER_TARGET_CHANGED" then
    -- a new target starts from its current state, so switching targets never fires an alert
    local status = threatStatus("player", "target")
    targetLast = readable(status) and status or nil
  elseif event == "PLAYER_ENTERING_WORLD" then
    attachAll()
  end
  dirty = true
end)

for _, e in ipairs({
  "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD",
  "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
  "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE",
  "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
  "GROUP_ROSTER_UPDATE", "UNIT_PET", "UPDATE_SHAPESHIFT_FORM", "PLAYER_ROLES_ASSIGNED",
}) do
  pcall(driver.RegisterEvent, driver, e)
end
pcall(driver.RegisterUnitEvent, driver, "UNIT_AURA", "player")

---------------------------------------------------------------------------
-- /aggro
---------------------------------------------------------------------------
local function onoff(v) return v and "|cff00ff00sí|r" or "|cffff4040no|r" end

local TOGGLES = {
  placas = "plates", plates = "plates",
  medidor = "meter", meter = "meter",
  aviso = "alert", alert = "alert",
  sonido = "sound", sound = "sound",
  solo = "solo",
  nativo = "numeric", numeric = "numeric",
}
local LABELS = {
  plates = "Barras en placas", meter = "Medidor del objetivo", alert = "Aviso en pantalla",
  sound = "Sonido del aviso", solo = "Mostrar también en solitario", numeric = "% nativo de Blizzard",
}

local function status()
  refreshTank()
  say("v1.0.0  —  rol: " .. (tankCache and "|cff33e64dtanque|r" or "|cffff4040daño/sanador|r")
    .. " (modo " .. DB.tank .. ")")
  for _, key in ipairs({ "plates", "meter", "alert", "sound", "solo", "numeric" }) do
    say("  " .. LABELS[key] .. ": " .. onoff(DB[key]))
  end
  say("Comandos: /aggro mover · tanque auto|on|off · placas · medidor · aviso · sonido · solo · nativo · filas N · test · reset")
end

SLASH_FOREVERAGGRO1 = "/aggro"
SLASH_FOREVERAGGRO2 = "/faggro"
SlashCmdList.FOREVERAGGRO = function(msg)
  local cmd, rest = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  if cmd == "" or cmd == "help" or cmd == "ayuda" then
    status()
  elseif TOGGLES[cmd] then
    local key = TOGGLES[cmd]
    DB[key] = not DB[key]
    say(LABELS[key] .. ": " .. onoff(DB[key]))
    if key == "numeric" then applyNative() end
  elseif cmd == "mover" or cmd == "move" or cmd == "lock" or cmd == "unlock" then
    DB.locked = not DB.locked
    meter:EnableMouse(not DB.locked)
    say(DB.locked and "Medidor bloqueado." or "Medidor desbloqueado: arrástralo y vuelve a escribir /aggro mover.")
  elseif cmd == "tanque" or cmd == "tank" then
    if rest == "on" or rest == "off" or rest == "auto" then
      DB.tank = rest
      refreshTank()
      say("Modo tanque: " .. rest .. " (ahora " .. (tankCache and "tanque" or "daño/sanador") .. ")")
    else
      say("Uso: /aggro tanque auto|on|off")
    end
  elseif cmd == "filas" or cmd == "rows" then
    local n = tonumber(rest)
    if n and n >= 1 and n <= 25 then
      DB.maxRows = math.floor(n)
      say("Filas del medidor: " .. DB.maxRows)
    else
      say("Uso: /aggro filas 1-25")
    end
  elseif cmd == "test" or cmd == "prueba" then
    testMode = not testMode
    if testMode then
      showAlert("¡TIENES AGGRO!", DPS_COLORS[3], true)
      say("Modo prueba 15 s (o /aggro test para salir).")
      local token = {}
      testToken = token
      C_Timer.After(15, function()
        if testToken == token then testMode = false; dirty = true end
      end)
    end
  elseif cmd == "reset" then
    DB.meterPoint = nil
    meter:ClearAllPoints()
    meter:SetPoint("CENTER", UIParent, "CENTER", 320, -140)
    say("Posición del medidor restablecida.")
  else
    status()
  end
  dirty = true
end
