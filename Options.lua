local ADDON, ns = ...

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
