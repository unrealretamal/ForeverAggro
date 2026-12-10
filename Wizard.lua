-- First-run setup wizard. See docs/ARCHITECTURE.md (v1.2).
local _, ns = ...

local L = ns.L
local TOTAL_STEPS = 4
local MAX_SOUNDS = 8
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local COLOR_SELECTED = { 1, 0.82, 0 }
local COLOR_NORMAL = { 1, 1, 1 }

local ROLE_CHOICES = {
  { value = "auto", key = "OPT_ROLE_AUTO" },
  { value = "on", key = "OPT_ROLE_TANK" },
  { value = "off", key = "OPT_ROLE_DPS" },
}
local STEP_HEADINGS = { "WIZ_LANGUAGE", "WIZ_ROLE", "WIZ_SOUND", "WIZ_DONE" }

local frame
local currentStep = 1
local pendingAutoOpen = false
local autoOpened = false

local function clampStep(step)
  local n = math.floor(tonumber(step) or 1)
  if n < 1 then return 1 end
  if n > TOTAL_STEPS then return TOTAL_STEPS end
  return n
end

local function setFont(fs, size, flags)
  if not (fs and fs.SetFont) then return end
  -- the core picks the right font for the chosen language's alphabet
  if ns.SetFont then ns.SetFont(fs, size, flags) else fs:SetFont(FONT, size, flags) end
end

local function styleChoice(btn, selected)
  local c = selected and COLOR_SELECTED or COLOR_NORMAL
  local fs = btn.GetFontString and btn:GetFontString()
  if fs and fs.SetTextColor then
    fs:SetTextColor(c[1], c[2], c[3])
  elseif btn.SetTextColor then
    btn:SetTextColor(c[1], c[2], c[3])
  end
end

local function registerSpecialFrame(name)
  local special = _G.UISpecialFrames
  if type(special) ~= "table" then return end
  for _, existing in ipairs(special) do
    if existing == name then return end
  end
  table.insert(special, name)
end

local function finishWizard()
  if ns.MarkWizardDone then ns.MarkWizardDone() end
  if frame then frame:Hide() end
end

local render

local function renderLanguage()
  local current = ns.Get("locale")
  for _, btn in ipairs(frame.langBtns) do
    local code = btn.localeCode
    if code == "auto" then
      btn:SetText(L.OPT_LANGUAGE_AUTO)
    else
      btn:SetText(btn.localeName)
    end
    styleChoice(btn, current == code)
  end
end

local function renderRole()
  local current = ns.Get("tank")
  for _, btn in ipairs(frame.roleBtns) do
    btn:SetText(L[btn.roleKey])
    styleChoice(btn, current == btn.roleValue)
  end
end

local function createSoundRow(parent, idx)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(388, 20)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -((idx - 1) * 22))

  local selectBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
  selectBtn:SetSize(296, 20)
  selectBtn:SetPoint("LEFT", row, "LEFT", 0, 0)
  selectBtn:SetScript("OnClick", function()
    if row.soundKey then
      ns.Set("sounds.aggro", row.soundKey)
      render(currentStep)
    end
  end)

  local listenBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
  listenBtn:SetSize(84, 20)
  listenBtn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  listenBtn:SetScript("OnClick", function()
    if row.soundKey and ns.PreviewSound then
      ns.PreviewSound(row.soundKey)
    end
  end)

  row.selectBtn = selectBtn
  row.listenBtn = listenBtn
  return row
end

local function renderSound()
  local current = ns.Get("sounds.aggro")
  local options = ns.SoundOptions and ns.SoundOptions() or {}
  local count = math.min(#options, MAX_SOUNDS)
  local parent = frame.steps[3]

  for i = 1, count do
    local row = frame.soundRows[i]
    if not row then
      row = createSoundRow(parent, i)
      frame.soundRows[i] = row
    end
    local opt = options[i]
    row.soundKey = opt.key
    row.selectBtn:SetText(opt.label)
    styleChoice(row.selectBtn, current == opt.key)
    row.listenBtn:SetText(L.OPT_PREVIEW)
    row:Show()
  end

  for i = count + 1, #frame.soundRows do
    frame.soundRows[i]:Hide()
  end
end

local function renderDone()
  frame.tryBtn:SetText(L.WIZ_TRY)
end

render = function(step)
  currentStep = clampStep(step or currentStep)
  if not frame then return end

  frame.title:SetText(L.WIZ_TITLE)
  frame.stepText:SetText(string.format(L.WIZ_STEP, currentStep, TOTAL_STEPS))
  frame.heading:SetText(L[STEP_HEADINGS[currentStep]])

  frame.skipBtn:SetText(L.WIZ_SKIP)
  frame.backBtn:SetText(L.WIZ_BACK)
  frame.backBtn:SetEnabled(currentStep > 1)
  frame.nextBtn:SetText(currentStep == TOTAL_STEPS and L.WIZ_FINISH or L.WIZ_NEXT)

  for i = 1, TOTAL_STEPS do
    if i == currentStep then
      frame.steps[i]:Show()
    else
      frame.steps[i]:Hide()
    end
  end

  if currentStep == 1 then
    renderLanguage()
  elseif currentStep == 2 then
    renderRole()
  elseif currentStep == 3 then
    renderSound()
  elseif currentStep == 4 then
    renderDone()
  end
end

local function ensureFrame()
  if frame then return frame end

  local template = BackdropTemplateMixin and "BackdropTemplate" or nil
  frame = CreateFrame("Frame", "ForeverAggroWizard", UIParent, template)
  frame:SetSize(420, 320)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:SetClampedToScreen(true)
  frame:SetFrameStrata("DIALOG")
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  -- Closing via Escape/Hide intentionally does not mark the wizard done.
  frame:SetScript("OnHide", function() end)

  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
    frame:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
    frame:SetBackdropBorderColor(0.35, 0.35, 0.4, 1)
  end

  registerSpecialFrame("ForeverAggroWizard")

  frame.title = frame:CreateFontString(nil, "OVERLAY")
  setFont(frame.title, 15, "OUTLINE")
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -14)
  frame.title:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -14)
  frame.title:SetJustifyH("LEFT")
  frame.title:SetTextColor(1, 0.82, 0)

  frame.stepText = frame:CreateFontString(nil, "OVERLAY")
  setFont(frame.stepText, 11)
  frame.stepText:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -34)
  frame.stepText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -34)
  frame.stepText:SetJustifyH("LEFT")
  frame.stepText:SetTextColor(0.75, 0.75, 0.75)

  frame.heading = frame:CreateFontString(nil, "OVERLAY")
  setFont(frame.heading, 13)
  frame.heading:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -54)
  frame.heading:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -54)
  frame.heading:SetJustifyH("LEFT")
  frame.heading:SetTextColor(1, 1, 1)
  if frame.heading.SetWordWrap then frame.heading:SetWordWrap(true) end

  frame.content = CreateFrame("Frame", nil, frame)
  frame.content:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -84)
  frame.content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 46)

  frame.steps = {}
  for i = 1, TOTAL_STEPS do
    local s = CreateFrame("Frame", nil, frame.content)
    s:SetAllPoints(frame.content)
    s:Hide()
    frame.steps[i] = s
  end

  -- Step 1: Language grid (auto + ns.LOCALES, 3 columns)
  frame.langBtns = {}
  local langChoices = { { code = "auto", name = nil } }
  for _, entry in ipairs(ns.LOCALES or {}) do
    langChoices[#langChoices + 1] = entry
  end
  for idx, entry in ipairs(langChoices) do
    local col = (idx - 1) % 3
    local row = math.floor((idx - 1) / 3)
    local btn = CreateFrame("Button", nil, frame.steps[1], "UIPanelButtonTemplate")
    btn:SetSize(124, 28)
    btn:SetPoint("TOPLEFT", frame.steps[1], "TOPLEFT", col * 130, -(row * 36))
    btn.localeCode = entry.code
    btn.localeName = entry.name
    btn:SetScript("OnClick", function()
      ns.Set("locale", entry.code)
      render(currentStep)
    end)
    frame.langBtns[idx] = btn
  end

  -- Step 2: Role choices
  frame.roleBtns = {}
  for idx, choice in ipairs(ROLE_CHOICES) do
    local btn = CreateFrame("Button", nil, frame.steps[2], "UIPanelButtonTemplate")
    btn:SetSize(360, 30)
    btn:SetPoint("TOP", frame.steps[2], "TOP", 0, -((idx - 1) * 40))
    btn.roleValue = choice.value
    btn.roleKey = choice.key
    btn:SetScript("OnClick", function()
      ns.Set("tank", choice.value)
      render(currentStep)
    end)
    frame.roleBtns[idx] = btn
  end

  -- Step 3: Sound list pool
  frame.soundRows = {}

  -- Step 4: Try it button
  frame.tryBtn = CreateFrame("Button", nil, frame.steps[4], "UIPanelButtonTemplate")
  frame.tryBtn:SetSize(160, 30)
  frame.tryBtn:SetPoint("CENTER", frame.steps[4], "CENTER", 0, 0)
  frame.tryBtn:SetScript("OnClick", function()
    if ns.ToggleTest then ns.ToggleTest() end
  end)

  -- Navigation buttons
  frame.skipBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.skipBtn:SetSize(88, 24)
  frame.skipBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 14)
  frame.skipBtn:SetScript("OnClick", function() finishWizard() end)

  frame.nextBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.nextBtn:SetSize(96, 24)
  frame.nextBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 14)
  frame.nextBtn:SetScript("OnClick", function()
    if currentStep < TOTAL_STEPS then
      render(currentStep + 1)
    else
      finishWizard()
    end
  end)

  frame.backBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.backBtn:SetSize(88, 24)
  frame.backBtn:SetPoint("RIGHT", frame.nextBtn, "LEFT", -8, 0)
  frame.backBtn:SetScript("OnClick", function()
    if currentStep > 1 then render(currentStep - 1) end
  end)

  frame:Hide()
  return frame
end

function ns.OpenWizard(step)
  ensureFrame()
  render(step or 1)
  frame:Show()
end

function ns.CloseWizard()
  if frame then frame:Hide() end
end

if ns.RegisterSlash then
  ns.RegisterSlash({ "setup", "asistente", "wizard" }, function()
    ns.OpenWizard(1)
  end)
end

local function shouldAutoOpen()
  return not autoOpened
    and ns.IsFirstRun and ns.IsFirstRun()
    and not (ns.IsWizardDone and ns.IsWizardDone())
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    if not shouldAutoOpen() then return end
    if InCombatLockdown and InCombatLockdown() then
      pendingAutoOpen = true
      events:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
      autoOpened = true
      ns.OpenWizard(1)
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if not pendingAutoOpen then return end
    pendingAutoOpen = false
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if shouldAutoOpen() then
      autoOpened = true
      ns.OpenWizard(1)
    end
  end
end)
pcall(events.RegisterEvent, events, "PLAYER_LOGIN")
