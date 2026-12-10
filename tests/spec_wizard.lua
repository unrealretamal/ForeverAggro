-- First-run setup wizard (Wizard.lua) tests.

local function buttonText(btn)
  local t = btn:GetText()
  if t ~= nil and t ~= "" then return t end
  if btn._fs then
    local ft = btn._fs:GetText()
    if ft ~= nil and ft ~= "" then return ft end
  end
  for _, c in ipairs(btn._children or {}) do
    if c._type == "FontString" then
      local ct = c:GetText()
      if ct ~= nil and ct ~= "" then return ct end
    end
  end
  return nil
end

local function findButtons(root, label, includeHidden)
  local out = {}
  local function walk(node)
    if not node or not node._children then return end
    for _, c in ipairs(node._children) do
      if c._type == "Button" then
        if includeHidden or c:IsVisible() then
          if label == nil or buttonText(c) == label then
            out[#out + 1] = c
          end
        end
      end
      walk(c)
    end
  end
  walk(root)
  return out
end

local function findButton(root, label)
  local list = findButtons(root, label, false)
  ok(#list > 0, "button not found: " .. tostring(label))
  return list[1]
end

local function findTexts(root)
  local out = {}
  local function walk(node)
    if not node or not node._children then return end
    for _, c in ipairs(node._children) do
      if c._type == "FontString" and c:IsVisible() then
        local t = c:GetText()
        if t ~= nil and t ~= "" then out[#out + 1] = t end
      end
      walk(c)
    end
  end
  walk(root)
  return out
end

local function textColor(btn)
  return (btn._fs and btn._fs._textColor) or btn._textColor
end

local function colorsEqual(a, b)
  if not a or not b then return false end
  for i = 1, 3 do
    if math.abs(a[i] - b[i]) > 1e-6 then return false end
  end
  return true
end

local function hideLikeEscape(wiz)
  wiz:Hide()
  local onHide = wiz:GetScript("OnHide")
  if onHide then onHide(wiz) end
end

test("wizard: opens automatically at step 1 on a first run", function()
  local h = H.new().boot()
  local wiz = h.env.ForeverAggroWizard
  ok(wiz, "wizard frame created")
  ok(wiz:IsShown(), "wizard shown on first run")
  eq(wiz._strata, "DIALOG", "DIALOG strata")
  contains(findTexts(wiz), "Paso 1 de 4", "starts on step 1 in esES")
end)

test("wizard: does not auto-open when saved variables already exist", function()
  local h = H.new().boot({})
  eq(h.env.ForeverAggroWizard, nil, "wizard frame stays lazy when not a first run")
end)

test("wizard: does not auto-open when wizardDone is true", function()
  -- First-run session where wizard is already marked done before PLAYER_LOGIN
  local h1 = H.new().load(nil)
  h1.fire("ADDON_LOADED", "ForeverAggro")
  h1.ns.MarkWizardDone()
  ok(h1.ns.IsFirstRun(), "is still a first run")
  ok(h1.ns.IsWizardDone(), "wizard marked done before login")
  h1.fire("PLAYER_LOGIN")
  h1.fire("PLAYER_ENTERING_WORLD")
  h1.tick()
  local wiz1 = h1.env.ForeverAggroWizard
  no(wiz1 and wiz1:IsShown(), "must not auto-open when already marked done")

  -- Saved table with wizardDone = true
  local h2 = H.new().boot(nil)
  h2.ns.MarkWizardDone()
  ok(h2.ns.IsWizardDone(), "MarkWizardDone sets flag")
  local h3 = H.new().boot({ wizardDone = true })
  eq(h3.env.ForeverAggroWizard, nil, "does not auto-open when saved wizardDone is true")
end)

test("wizard: waits for PLAYER_REGEN_ENABLED when in combat at login", function()
  local h = H.new()
  h.W.lockdown = true
  h.boot()
  local wiz = h.env.ForeverAggroWizard
  no(wiz and wiz:IsShown(), "must not open during combat lockdown")

  h.W.lockdown = false
  h.fire("PLAYER_REGEN_ENABLED")
  wiz = h.env.ForeverAggroWizard
  ok(wiz and wiz:IsShown(), "opens once combat ends")
  contains(findTexts(wiz), "Paso 1 de 4", "opens at step 1")

  h.ns.CloseWizard()
  no(wiz:IsShown(), "closed")
  h.fire("PLAYER_REGEN_ENABLED")
  no(wiz:IsShown(), "only auto-opens once")
end)

test("wizard: language step sets locale and re-renders immediately", function()
  local h = H.new().boot()
  local wiz = h.env.ForeverAggroWizard
  local L = h.ns.L

  -- 1 auto + 11 LOCALES = 12 language buttons on step 1
  local autoBtn = findButton(wiz, L.OPT_LANGUAGE_AUTO)
  local enBtn = findButton(wiz, "English")
  local deBtn = findButton(wiz, "Deutsch")
  ok(autoBtn, "auto button")
  ok(enBtn, "English button")
  ok(not colorsEqual(textColor(autoBtn), textColor(enBtn)), "auto highlighted initially")

  enBtn:Click()
  eq(h.ns.Get("locale"), "enUS", "locale set to enUS")
  ok(colorsEqual(textColor(enBtn), textColor(autoBtn)) == false, "English differs from unselected auto")
  ok(not colorsEqual(textColor(enBtn), textColor(deBtn)), "English highlighted vs Deutsch")

  local texts = findTexts(wiz)
  contains(texts, "Welcome to ForeverAggro", "title switched to English")
  contains(texts, "Step 1 of 4", "step label switched to English")
  contains(texts, "Choose the language", "heading switched to English")
  ok(findButton(wiz, "Next"), "Next button switched to English")
end)

test("wizard: role step sets tank mode and highlights selection", function()
  local h = H.new().boot()
  local wiz = h.env.ForeverAggroWizard
  local L = h.ns.L

  findButton(wiz, L.WIZ_NEXT):Click()
  contains(findTexts(wiz), "Paso 2 de 4", "step 2 label in esES")

  local tankBtn = findButton(wiz, L.OPT_ROLE_TANK)
  local dpsBtn = findButton(wiz, L.OPT_ROLE_DPS)
  local autoBtn = findButton(wiz, L.OPT_ROLE_AUTO)

  tankBtn:Click()
  eq(h.ns.Get("tank"), "on", "tank set to on")
  ok(not colorsEqual(textColor(tankBtn), textColor(dpsBtn)), "tank highlighted")

  dpsBtn:Click()
  eq(h.ns.Get("tank"), "off", "tank set to off")
  ok(not colorsEqual(textColor(dpsBtn), textColor(tankBtn)), "dps highlighted")

  autoBtn:Click()
  eq(h.ns.Get("tank"), "auto", "tank set to auto")
end)

test("wizard: sound step sets sounds.aggro, caps at 8 rows, and Listen ignores mute", function()
  local h = H.new().boot()
  h.W.libs["LibSharedMedia-3.0"] = {
    List = function() return { "One", "Two", "Three", "Four", "Five" } end,
    Fetch = function(_, _, name) return "Interface\\AddOns\\X\\" .. name .. ".ogg" end,
  }

  local wiz = h.env.ForeverAggroWizard
  local L = h.ns.L
  findButton(wiz, L.WIZ_NEXT):Click()
  findButton(wiz, L.WIZ_NEXT):Click()
  contains(findTexts(wiz), "Paso 3 de 4", "on sound step")

  local listenBtns = findButtons(wiz, L.OPT_PREVIEW, false)
  eq(#listenBtns, 8, "at most 8 sound rows shown")

  local alarmBtn = findButton(wiz, L.SOUND_ALARM)
  local noneBtn = findButton(wiz, L.SOUND_NONE)
  alarmBtn:Click()
  eq(h.ns.Get("sounds.aggro"), "alarm", "sounds.aggro set to alarm")
  ok(not colorsEqual(textColor(alarmBtn), textColor(noneBtn)), "alarm highlighted")

  h.ns.Set("sound", false)
  local before = #h.sounds
  local rowListen = findButton(alarmBtn:GetParent(), L.OPT_PREVIEW)
  rowListen:Click()
  eq(#h.sounds, before + 1, "Listen plays sound even with master sound off")
  eq(h.sounds[#h.sounds][1], 12889, "alarm kit played")
end)

test("wizard: done step Try toggles test mode and Finish marks done and hides", function()
  local h = H.new().boot()
  local wiz = h.env.ForeverAggroWizard
  local L = h.ns.L

  for _ = 1, 3 do findButton(wiz, L.WIZ_NEXT):Click() end
  contains(findTexts(wiz), "Paso 4 de 4", "on step 4")

  findButton(wiz, L.WIZ_TRY):Click()
  h.tick()
  eq(#h.meterRows(), 4, "Try toggles test mode and shows 4 rows")

  local finishBtn = findButton(wiz, L.WIZ_FINISH)
  finishBtn:Click()
  ok(h.ns.IsWizardDone(), "Finish marks wizard done")
  no(wiz:IsShown(), "Finish hides the wizard")
end)

test("wizard: Skip marks done while Escape/Hide does not", function()
  local h1 = H.new().boot()
  local wiz1 = h1.env.ForeverAggroWizard
  hideLikeEscape(wiz1)
  no(wiz1:IsShown(), "hidden on Escape/Hide")
  no(h1.ns.IsWizardDone(), "Escape/Hide must not mark wizard done")

  local h2 = H.new().boot()
  h2.ns.CloseWizard()
  no(h2.env.ForeverAggroWizard:IsShown(), "CloseWizard hides frame")
  no(h2.ns.IsWizardDone(), "CloseWizard does not mark done")

  local h3 = H.new().boot()
  local wiz3 = h3.env.ForeverAggroWizard
  findButton(wiz3, h3.ns.L.WIZ_SKIP):Click()
  no(wiz3:IsShown(), "Skip hides wizard")
  ok(h3.ns.IsWizardDone(), "Skip marks wizard done")
end)

test("wizard: Back and Next move between steps, stop at ends, and format esES step label", function()
  local h = H.new().boot()
  local wiz = h.env.ForeverAggroWizard
  local L = h.ns.L

  local backBtn = findButton(wiz, L.WIZ_BACK)
  local nextBtn = findButton(wiz, L.WIZ_NEXT)

  contains(findTexts(wiz), "Paso 1 de 4", "step 1")
  no(backBtn:IsEnabled(), "Back disabled on step 1")
  backBtn:Click()
  contains(findTexts(wiz), "Paso 1 de 4", "Back stops at step 1")

  nextBtn:Click()
  contains(findTexts(wiz), "Paso 2 de 4", "step 2 in esES")
  ok(backBtn:IsEnabled(), "Back enabled on step 2")

  backBtn:Click()
  contains(findTexts(wiz), "Paso 1 de 4", "Back returns to step 1")

  nextBtn:Click()
  nextBtn:Click()
  contains(findTexts(wiz), "Paso 3 de 4", "step 3")

  nextBtn:Click()
  contains(findTexts(wiz), "Paso 4 de 4", "step 4")
  eq(buttonText(nextBtn), L.WIZ_FINISH, "Next becomes Finish on step 4")

  backBtn:Click()
  contains(findTexts(wiz), "Paso 3 de 4", "Back from step 4 returns to step 3")
  eq(buttonText(nextBtn), L.WIZ_NEXT, "Next label restored on step 3")
end)

test("wizard: /aggro asistente, setup and wizard reopen at step 1 after done", function()
  local h = H.new().boot()
  local wiz = h.env.ForeverAggroWizard
  local L = h.ns.L

  findButton(wiz, L.WIZ_SKIP):Click()
  ok(h.ns.IsWizardDone(), "done after skip")
  no(wiz:IsShown(), "hidden")

  h.slash("asistente")
  ok(wiz:IsShown(), "/aggro asistente reopens wizard")
  contains(findTexts(wiz), "Paso 1 de 4", "reopened at step 1")

  findButton(wiz, L.WIZ_NEXT):Click()
  findButton(wiz, L.WIZ_NEXT):Click()
  contains(findTexts(wiz), "Paso 3 de 4", "advanced to step 3")
  h.ns.CloseWizard()

  h.slash("setup")
  ok(wiz:IsShown(), "/aggro setup reopens wizard")
  contains(findTexts(wiz), "Paso 1 de 4", "setup resets to step 1")

  findButton(wiz, L.WIZ_NEXT):Click()
  h.ns.CloseWizard()
  h.slash("wizard")
  ok(wiz:IsShown(), "/aggro wizard reopens wizard")
  contains(findTexts(wiz), "Paso 1 de 4", "wizard resets to step 1")
end)

test("wizard: handles missing UISpecialFrames and BackdropTemplateMixin, and registers when present", function()
  local h1 = H.new()
  h1.env.UISpecialFrames = nil
  h1.env.BackdropTemplateMixin = nil
  h1.boot()
  local wiz1 = h1.env.ForeverAggroWizard
  ok(wiz1 and wiz1:IsShown(), "wizard opens without UISpecialFrames or BackdropTemplateMixin")
  findButton(wiz1, h1.ns.L.WIZ_NEXT):Click()
  contains(findTexts(wiz1), "Paso 2 de 4", "navigation works without backdrop mixin")

  local h2 = H.new()
  h2.env.UISpecialFrames = {}
  h2.boot()
  eq(#h2.env.UISpecialFrames, 1, "registered in UISpecialFrames")
  eq(h2.env.UISpecialFrames[1], "ForeverAggroWizard", "frame name inserted")
  h2.ns.CloseWizard()
  h2.ns.OpenWizard()
  eq(#h2.env.UISpecialFrames, 1, "not duplicated on reopen")
end)
