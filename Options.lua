local _, ns = ...

local function L(key)
  if ns and ns.L and ns.L[key] ~= nil then
    return ns.L[key]
  end
  return key
end

local function formatInt(v)
  return tostring(math.floor(v + 0.5))
end

local function formatPct(v)
  return string.format("%d%%", math.floor(v * 100 + 0.5))
end

local CHAT_PREFIX = "|cffFFD700Forever|r|cffFF3B3BAggro|r: "

local function say(msg)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. msg)
  end
end

local function sayProfileError(err)
  say(string.format(L("MSG_PROFILE_ERROR"), err and L(err) or ""))
end

local function getEditBox(dialog)
  return dialog and (dialog.editBox or (dialog.GetEditBox and dialog:GetEditBox()))
end

local function notifyProfileSettings()
  if Settings and Settings.NotifyUpdate then
    Settings.NotifyUpdate("FOREVERAGGRO_PROFILE")
    Settings.NotifyUpdate("FOREVERAGGRO_PROFILE_TANK")
    Settings.NotifyUpdate("FOREVERAGGRO_PROFILE_DPS")
  end
end

local function hidePopupDialog(dialog)
  if StaticPopup_Hide and dialog and dialog.which then
    StaticPopup_Hide(dialog.which)
  elseif dialog and dialog.Hide then
    dialog:Hide()
  end
end

local function hideParentOnEscape(self)
  hidePopupDialog(self and self.GetParent and self:GetParent())
end

local function enterAccepts(onAccept)
  return function(self)
    local dialog = self and self.GetParent and self:GetParent() or self
    onAccept(dialog, dialog and dialog.data)
    hidePopupDialog(dialog)
  end
end

local function clearAndFocusEditBox(self)
  local box = getEditBox(self)
  if box then
    box:SetText("")
    box:SetFocus()
  end
end

local popupsRegistered = false

local function registerProfilePopups()
  if popupsRegistered or not StaticPopupDialogs then return end
  popupsRegistered = true

  local function onAcceptNew(dialog)
    local box = getEditBox(dialog)
    local text = box and box:GetText() or ""
    local ok, err = ns.Profiles.Create(text, false)
    if ok == false or (not ok and err) then
      sayProfileError(err)
    else
      notifyProfileSettings()
    end
  end

  local function onAcceptCopy(dialog)
    local box = getEditBox(dialog)
    local text = box and box:GetText() or ""
    local ok, err = ns.Profiles.Create(text, true)
    if ok == false or (not ok and err) then
      sayProfileError(err)
    else
      notifyProfileSettings()
    end
  end

  -- data is the profile named in the confirmation, even if a role switch changed the active one since
  local function onAcceptReset(_, data)
    local ok, err = ns.Profiles.Reset(data)
    if ok == false or (not ok and err) then
      sayProfileError(err)
    else
      notifyProfileSettings()
    end
  end

  local function onAcceptDelete(_, data)
    local target = data or ns.Profiles.Current()
    local ok, err = ns.Profiles.Delete(target)
    if ok == false or (not ok and err) then
      sayProfileError(err)
    else
      notifyProfileSettings()
    end
  end

  local function onAcceptImport(dialog)
    local box = getEditBox(dialog)
    local text = box and box:GetText() or ""
    local name, err = ns.Profiles.Import(text)
    if name then
      say(string.format(L("MSG_IMPORTED"), name))
      notifyProfileSettings()
    else
      sayProfileError(err)
    end
  end

  StaticPopupDialogs["FOREVERAGGRO_PROFILE_NEW"] = {
    text = L("POPUP_NEW"),
    button1 = OKAY,
    button2 = CANCEL,
    hasEditBox = true,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnShow = clearAndFocusEditBox,
    OnAccept = onAcceptNew,
    EditBoxOnEnterPressed = enterAccepts(onAcceptNew),
    EditBoxOnEscapePressed = hideParentOnEscape,
  }

  StaticPopupDialogs["FOREVERAGGRO_PROFILE_COPY"] = {
    text = L("POPUP_NEW"),
    button1 = OKAY,
    button2 = CANCEL,
    hasEditBox = true,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnShow = clearAndFocusEditBox,
    OnAccept = onAcceptCopy,
    EditBoxOnEnterPressed = enterAccepts(onAcceptCopy),
    EditBoxOnEscapePressed = hideParentOnEscape,
  }

  StaticPopupDialogs["FOREVERAGGRO_PROFILE_RESET"] = {
    text = L("POPUP_RESET"),
    button1 = YES,
    button2 = NO,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnAccept = onAcceptReset,
  }

  StaticPopupDialogs["FOREVERAGGRO_PROFILE_DELETE"] = {
    text = L("POPUP_DELETE"),
    button1 = YES,
    button2 = NO,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnAccept = onAcceptDelete,
  }

  StaticPopupDialogs["FOREVERAGGRO_PROFILE_EXPORT"] = {
    text = L("POPUP_EXPORT"),
    button1 = CLOSE,
    hasEditBox = true,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnShow = function(self)
      local box = getEditBox(self)
      if box then
        box:SetText(ns.Profiles.Export() or "")
        box:HighlightText()
        box:SetFocus()
      end
    end,
    EditBoxOnEscapePressed = hideParentOnEscape,
  }

  StaticPopupDialogs["FOREVERAGGRO_PROFILE_IMPORT"] = {
    text = L("POPUP_IMPORT"),
    button1 = OKAY,
    button2 = CANCEL,
    hasEditBox = true,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnShow = clearAndFocusEditBox,
    OnAccept = onAcceptImport,
    EditBoxOnEnterPressed = enterAccepts(onAcceptImport),
    EditBoxOnEscapePressed = hideParentOnEscape,
  }
end

function ForeverAggro_OnAddonCompartmentClick()
  if ns and ns.OpenOptions then
    ns.OpenOptions()
  end
end

local function registerPanel()
  if not Settings
    or not Settings.RegisterVerticalLayoutCategory
    or not Settings.RegisterAddOnCategory
    or not Settings.RegisterProxySetting
    or not ns or not ns.Get or not ns.Set then
    return
  end

  local category, layout = Settings.RegisterVerticalLayoutCategory("ForeverAggro")
  if not category then return end
  if category.SetShouldSortAlphabetically then
    category:SetShouldSortAlphabetically(false)
  end

  layout = layout or (SettingsPanel and SettingsPanel.GetLayout and SettingsPanel:GetLayout(category))
  local createCheckbox = Settings.CreateCheckbox or Settings.CreateCheckBox
  local createDropdown = Settings.CreateDropdown or Settings.CreateDropDown

  local function registerProxy(key, varType, label, default, path)
    return Settings.RegisterProxySetting(
      category,
      "FOREVERAGGRO_" .. key,
      varType,
      label,
      default,
      function() return ns.Get(path) end,
      function(value) ns.Set(path, value) end
    )
  end

  local function addHeader(text)
    if CreateSettingsListSectionHeaderInitializer and layout and layout.AddInitializer then
      layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
    end
  end

  local function addButton(label, buttonText, callback, tooltip)
    if CreateSettingsButtonInitializer and layout and layout.AddInitializer then
      layout:AddInitializer(CreateSettingsButtonInitializer(label, buttonText, callback, tooltip, true))
    end
  end

  local function addCheckbox(key, path, label, default, tooltip)
    local setting = registerProxy(key, Settings.VarType.Boolean, label, default, path)
    if createCheckbox then
      createCheckbox(category, setting, tooltip)
    end
  end

  local function addSlider(key, path, label, default, minVal, maxVal, step, tooltip, formatter)
    local setting = registerProxy(key, Settings.VarType.Number, label, default, path)
    if Settings.CreateSlider and Settings.CreateSliderOptions then
      local options = Settings.CreateSliderOptions(minVal, maxVal, step)
      if formatter and options and options.SetLabelFormatter
        and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
      end
      Settings.CreateSlider(category, setting, options, tooltip)
    end
  end

  local function addDropdown(key, path, label, default, getOptions, tooltip)
    local setting = registerProxy(key, Settings.VarType.String, label, default, path)
    if createDropdown then
      createDropdown(category, setting, getOptions, tooltip)
    end
  end

  local function addCustomDropdown(key, label, default, getter, setter, getOptions, tooltip)
    local setting = Settings.RegisterProxySetting(
      category,
      "FOREVERAGGRO_" .. key,
      Settings.VarType.String,
      label,
      default,
      getter,
      setter
    )
    if createDropdown then
      createDropdown(category, setting, getOptions, tooltip)
    end
  end

  local function staticOptions(items)
    return function()
      local container = Settings.CreateControlTextContainer()
      for _, item in ipairs(items) do
        container:Add(item[1], item[2])
      end
      return container:GetData()
    end
  end

  -- General
  addHeader(L("OPT_SECTION_GENERAL"))
  addDropdown(
    "LOCALE",
    "locale",
    L("OPT_LANGUAGE"),
    "auto",
    function()
      local container = Settings.CreateControlTextContainer()
      container:Add("auto", L("OPT_LANGUAGE_AUTO"))
      for _, entry in ipairs(ns.LOCALES or {}) do
        container:Add(entry.code, entry.name)
      end
      return container:GetData()
    end,
    L("OPT_LANGUAGE_DESC") .. " (/reload)"
  )
  addDropdown(
    "TANK",
    "tank",
    L("OPT_ROLE"),
    "auto",
    staticOptions({
      { "auto", L("OPT_ROLE_AUTO") },
      { "on", L("OPT_ROLE_TANK") },
      { "off", L("OPT_ROLE_DPS") },
    }),
    L("OPT_ROLE_DESC")
  )
  addCheckbox("SOLO", "solo", L("LABEL_SOLO"), false, L("OPT_SOLO_DESC"))
  addCheckbox("NUMERIC", "numeric", L("LABEL_NUMERIC"), true, L("OPT_NUMERIC_DESC"))

  -- Nameplates
  addHeader(L("OPT_SECTION_PLATES"))
  addCheckbox("PLATES", "plates", L("LABEL_PLATES"), true, L("OPT_PLATES_DESC"))
  addCheckbox("ZERO_IN_COMBAT", "zeroInCombat", L("LABEL_ZERO"), true, L("OPT_ZERO_DESC"))
  addCheckbox("GRADIENT", "gradient", L("LABEL_GRADIENT"), false, L("OPT_GRADIENT_DESC"))
  addCheckbox("BORDER", "border", L("LABEL_BORDER"), true, L("OPT_BORDER_DESC"))
  addDropdown(
    "PLATE_POSITION",
    "plate.position",
    L("OPT_PLATE_POSITION"),
    "BELOW",
    staticOptions({
      { "BELOW", L("POS_BELOW") },
      { "ABOVE", L("POS_ABOVE") },
    }),
    nil
  )
  addSlider("PLATE_X", "plate.x", L("OPT_PLATE_X"), 0, -50, 50, 1, nil, formatInt)
  addSlider("PLATE_Y", "plate.y", L("OPT_PLATE_Y"), 0, -50, 50, 1, nil, formatInt)
  addSlider("PLATE_HEIGHT", "plate.height", L("OPT_PLATE_HEIGHT"), 5, 2, 12, 1, nil, formatInt)
  addSlider("PLATE_TEXT_SIZE", "plate.textSize", L("OPT_PLATE_TEXT_SIZE"), 10, 7, 18, 1, nil, formatInt)
  addDropdown(
    "PLATE_TEXT",
    "plate.text",
    L("OPT_PLATE_TEXT"),
    "LEFT",
    staticOptions({
      { "LEFT", L("TEXT_LEFT") },
      { "RIGHT", L("TEXT_RIGHT") },
      { "INSIDE", L("TEXT_INSIDE") },
      { "NONE", L("TEXT_NONE") },
    }),
    nil
  )
  addCheckbox("LEAD", "lead", L("LABEL_LEAD"), true, L("OPT_LEAD_DESC"))
  addCheckbox("LOOSE", "loose", L("LABEL_LOOSE"), true, L("OPT_LOOSE_DESC"))

  -- Target meter
  addHeader(L("OPT_SECTION_METER"))
  addCheckbox("METER", "meter", L("LABEL_METER"), true, L("OPT_METER_DESC"))
  addCheckbox("LOCKED", "locked", L("OPT_METER_LOCK"), true, L("OPT_METER_LOCK_DESC"))
  addSlider("METER_SCALE", "meterScale", L("OPT_METER_SCALE"), 1, 0.5, 2, 0.05, nil, formatPct)
  addSlider("METER_WIDTH", "meterWidth", L("OPT_METER_WIDTH"), 220, 140, 400, 10, nil, formatInt)
  addSlider("MAX_ROWS", "maxRows", L("OPT_METER_ROWS"), 6, 1, 25, 1, nil, formatInt)
  addButton("", L("OPT_METER_RESET"), function()
    if ns.ResetMeter then
      ns.ResetMeter()
    end
  end, nil)
  addDropdown(
    "METER_SHOW",
    "meterShow",
    L("OPT_METER_SHOW"),
    "always",
    staticOptions({
      { "always", L("METER_SHOW_ALWAYS") },
      { "combat", L("METER_SHOW_COMBAT") },
    }),
    L("OPT_METER_SHOW_DESC")
  )
  addCheckbox("CLASS_ICONS", "classIcons", L("LABEL_CLASS_ICONS"), true, nil)

  -- Alerts and sounds
  addHeader(L("OPT_SECTION_ALERTS"))
  addCheckbox("ALERT", "alert", L("LABEL_ALERT"), true, L("OPT_ALERT_DESC"))
  addCheckbox("SOUND", "sound", L("LABEL_SOUND"), true, L("OPT_SOUND_DESC"))
  addDropdown(
    "SOUND_CHANNEL",
    "soundChannel",
    L("OPT_SOUND_CHANNEL"),
    "Master",
    staticOptions({
      { "Master", L("CHANNEL_MASTER") },
      { "SFX", L("CHANNEL_SFX") },
      { "Dialog", L("CHANNEL_DIALOG") },
    }),
    nil
  )

  local function soundGetOptions()
    local container = Settings.CreateControlTextContainer()
    local items = ns.SoundOptions and ns.SoundOptions() or {}
    for _, opt in ipairs(items) do
      container:Add(opt.key, opt.label)
    end
    return container:GetData()
  end

  local alertSounds = {
    { key = "SOUNDS_AGGRO", alert = "aggro", labelKey = "OPT_SOUND_AGGRO" },
    { key = "SOUNDS_WARN", alert = "warn", labelKey = "OPT_SOUND_WARN" },
    { key = "SOUNDS_LOST", alert = "lost", labelKey = "OPT_SOUND_LOST" },
    { key = "SOUNDS_SLIP", alert = "slip", labelKey = "OPT_SOUND_SLIP" },
  }
  for _, entry in ipairs(alertSounds) do
    local path = "sounds." .. entry.alert
    addDropdown(entry.key, path, L(entry.labelKey), "raidwarning", soundGetOptions, nil)
    addButton("", L("OPT_PREVIEW"), function()
      if ns.PreviewSound then
        ns.PreviewSound(ns.Get(path))
      end
    end, nil)
  end

  addButton("", L("OPT_TEST"), function()
    if ns.ToggleTest then
      ns.ToggleTest()
    end
  end, nil)

  -- Profiles
  if ns.Profiles then
    registerProfilePopups()
    addHeader(L("OPT_SECTION_PROFILES"))

    local function profileOptions()
      local container = Settings.CreateControlTextContainer()
      for _, name in ipairs(ns.Profiles.List() or {}) do
        container:Add(name, name)
      end
      return container:GetData()
    end

    addCustomDropdown(
      "PROFILE",
      L("OPT_PROFILE"),
      "Default",
      function() return ns.Profiles.Current() end,
      function(value)
        local ok, err = ns.Profiles.Use(value)
        if ok then
          say(string.format(L("MSG_PROFILE"), value))
        else
          sayProfileError(err)
        end
      end,
      profileOptions,
      L("OPT_PROFILE_DESC")
    )

    addButton("", L("OPT_PROFILE_NEW"), function()
      if StaticPopup_Show then
        StaticPopup_Show("FOREVERAGGRO_PROFILE_NEW")
      end
    end, nil)
    addButton("", L("OPT_PROFILE_COPY"), function()
      if StaticPopup_Show then
        StaticPopup_Show("FOREVERAGGRO_PROFILE_COPY")
      end
    end, nil)
    addButton("", L("OPT_PROFILE_RESET"), function()
      if StaticPopup_Show then
        local current = ns.Profiles.Current()
      StaticPopup_Show("FOREVERAGGRO_PROFILE_RESET", current, nil, current)
      end
    end, nil)
    addButton("", L("OPT_PROFILE_DELETE"), function()
      if StaticPopup_Show then
        local current = ns.Profiles.Current()
        StaticPopup_Show("FOREVERAGGRO_PROFILE_DELETE", current, nil, current)
      end
    end, nil)

    local function roleProfileOptions()
      local container = Settings.CreateControlTextContainer()
      container:Add("", L("OPT_PROFILE_ROLE_NONE"))
      for _, name in ipairs(ns.Profiles.List() or {}) do
        container:Add(name, name)
      end
      return container:GetData()
    end

    local function addRoleDropdown(key, role, labelKey)
      addCustomDropdown(
        key,
        L(labelKey),
        "",
        function() return ns.Profiles.GetRoleProfile(role) or "" end,
        function(value)
          local target = value ~= "" and value or nil
          local ok, err = ns.Profiles.SetRoleProfile(role, target)
          if ok == false or (not ok and err) then
            sayProfileError(err)
          end
        end,
        roleProfileOptions,
        L("OPT_PROFILE_ROLE_DESC")
      )
    end

    addRoleDropdown("PROFILE_TANK", "tank", "OPT_PROFILE_TANK")
    addRoleDropdown("PROFILE_DPS", "dps", "OPT_PROFILE_DPS")

    addButton("", L("OPT_EXPORT"), function()
      if StaticPopup_Show then
        StaticPopup_Show("FOREVERAGGRO_PROFILE_EXPORT")
      end
    end, nil)
    addButton("", L("OPT_IMPORT"), function()
      if StaticPopup_Show then
        StaticPopup_Show("FOREVERAGGRO_PROFILE_IMPORT")
      end
    end, nil)
  end

  Settings.RegisterAddOnCategory(category)

  ns.OpenOptions = function()
    if Settings and Settings.OpenToCategory and category and category.GetID then
      Settings.OpenToCategory(category:GetID())
    end
  end
end

local registered = false
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event)
  if event ~= "PLAYER_LOGIN" or registered then return end
  registered = true
  self:UnregisterEvent("PLAYER_LOGIN")
  registerPanel()
end)
