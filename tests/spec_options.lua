-- Native Settings panel (Options.lua) tests against the ns contract in docs/ARCHITECTURE.md.

local function defaultDB()
  return {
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
    plate = {
      position = "BELOW",
      x = 0,
      y = 0,
      height = 5,
      text = "LEFT",
      textSize = 10,
    },
    meterScale = 1,
    meterWidth = 220,
    meterPoint = nil,
    soundChannel = "Master",
    sounds = {
      aggro = "raidwarning",
      warn = "raidwarning",
      lost = "raidwarning",
      slip = "raidwarning",
    },
    lead = true,
    loose = true,
    meterShow = "always",
    classIcons = true,
  }
end

local LOCALES = {
  { code = "enUS", name = "English" },
  { code = "esES", name = "Español (España)" },
  { code = "esMX", name = "Español (México)" },
  { code = "deDE", name = "Deutsch" },
  { code = "frFR", name = "Français" },
  { code = "itIT", name = "Italiano" },
  { code = "ptBR", name = "Português" },
  { code = "ruRU", name = "Русский" },
  { code = "koKR", name = "한국어" },
  { code = "zhCN", name = "简体中文" },
  { code = "zhTW", name = "繁體中文" },
}

local function getByPath(root, path)
  local cur = root
  for part in path:gmatch("[^%.]+") do
    if type(cur) ~= "table" then return nil end
    cur = cur[part]
  end
  return cur
end

local function setByPath(root, path, value)
  local parts = {}
  for part in path:gmatch("[^%.]+") do
    parts[#parts + 1] = part
  end
  local cur = root
  for i = 1, #parts - 1 do
    cur = cur[parts[i]]
  end
  cur[parts[#parts]] = value
end

local function makeFakeProfiles(cfg)
  cfg = cfg or {}
  local state = {
    current = cfg.current or "Default",
    list = cfg.list or { "Default", "Raid", "Mythic+" },
    roles = cfg.roles or { tank = nil, dps = nil },
    exportText = cfg.exportText or "FAGGRO1;lead=1;loose=1",
    useCalls = {},
    createCalls = {},
    resetCalls = 0,
    deleteCalls = {},
    setRoleCalls = {},
    importCalls = {},
    failUse = cfg.failUse,
    failCreate = cfg.failCreate,
    failReset = cfg.failReset,
    failDelete = cfg.failDelete,
    failImport = cfg.failImport,
    importResultName = cfg.importResultName,
  }

  local api = {
    Current = function()
      return state.current
    end,
    List = function()
      local out = {}
      for i, name in ipairs(state.list) do
        out[i] = name
      end
      return out
    end,
    Use = function(name)
      table.insert(state.useCalls, name)
      if state.failUse then
        return nil, state.failUse
      end
      state.current = name
      return true
    end,
    Create = function(name, copyActive)
      table.insert(state.createCalls, { name = name, copy = copyActive })
      if state.failCreate then
        return nil, state.failCreate
      end
      state.current = name
      table.insert(state.list, name)
      return true
    end,
    Reset = function()
      state.resetCalls = state.resetCalls + 1
      if state.failReset then
        return nil, state.failReset
      end
      return true
    end,
    Delete = function(name)
      table.insert(state.deleteCalls, name)
      if state.failDelete then
        return nil, state.failDelete
      end
      return true
    end,
    GetRoleProfile = function(role)
      return state.roles[role]
    end,
    SetRoleProfile = function(role, name)
      table.insert(state.setRoleCalls, { role = role, name = name })
      state.roles[role] = name
      return true
    end,
    Export = function()
      return state.exportText
    end,
    Import = function(text)
      table.insert(state.importCalls, text)
      if state.failImport then
        return nil, state.failImport
      end
      local imported = state.importResultName or "Imported"
      state.current = imported
      return imported
    end,
  }

  return api, state
end

local function mountOptions(opts)
  opts = opts or {}
  local h = H.new(opts)
  if opts.setupEnv then
    opts.setupEnv(h.env)
  end

  local db = defaultDB()
  local soundOptions = {
    { key = "none", label = "None" },
    { key = "raidwarning", label = "Raid warning (default)" },
    { key = "uwu", label = "uwu onii-chan" },
  }
  local calls = { apply = 0, preview = {}, test = 0, reset = 0 }
  local profilesApi, profilesState
  if opts.profiles then
    profilesApi, profilesState = makeFakeProfiles(type(opts.profiles) == "table" and opts.profiles or nil)
  end

  local fakeNs = {
    VERSION = "1.1.0",
    LOCALES = LOCALES,
    locales = {},
    Profiles = profilesApi,
    Get = function(path)
      return getByPath(db, path)
    end,
    Set = function(path, value)
      setByPath(db, path, value)
      calls.apply = calls.apply + 1
    end,
    Apply = function()
      calls.apply = calls.apply + 1
    end,
    SoundOptions = function()
      local out = {}
      for i, item in ipairs(soundOptions) do
        out[i] = item
      end
      return out
    end,
    PreviewSound = function(key)
      table.insert(calls.preview, key)
    end,
    ToggleTest = function()
      calls.test = calls.test + 1
    end,
    ResetMeter = function()
      calls.reset = calls.reset + 1
    end,
  }

  local locChunk = assert(loadfile(H.ROOT .. "Locales/enUS.lua"))
  setfenv(locChunk, h.env)
  locChunk("ForeverAggro", fakeNs)
  fakeNs.L = setmetatable({}, {
    __index = function(_, k)
      return fakeNs.locales.enUS[k] or k
    end,
  })

  local chunk = assert(loadfile(H.ROOT .. "Options.lua"))
  setfenv(chunk, h.env)
  chunk("ForeverAggro", fakeNs)

  local loginFrame
  for _, f in ipairs(h.frames) do
    if f._events.PLAYER_LOGIN then
      loginFrame = f
      break
    end
  end
  assert(loginFrame, "Options.lua must register PLAYER_LOGIN on a frame")

  if not opts.skipLogin then
    loginFrame._scripts.OnEvent(loginFrame, "PLAYER_LOGIN")
  end

  return h, fakeNs, calls, soundOptions, loginFrame, db, profilesState
end

test("options: registers one ForeverAggro addon category", function()
  local h = mountOptions()
  eq(#h.settings.categories, 1, "category count")
  local cat = h.settings.categories[1]
  eq(cat.name, "ForeverAggro", "category name")
  eq(cat.registered, true, "registered as addon category")
  eq(cat.sorted, false, "should not sort alphabetically")
end)

test("options: every documented setting has a proxy that round-trips through ns.Get and ns.Set", function()
  local h, fakeNs, calls = mountOptions()
  local specs = {
    { var = "FOREVERAGGRO_LOCALE", path = "locale", default = "auto", updated = "esES" },
    { var = "FOREVERAGGRO_TANK", path = "tank", default = "auto", updated = "on" },
    { var = "FOREVERAGGRO_SOLO", path = "solo", default = false, updated = true },
    { var = "FOREVERAGGRO_NUMERIC", path = "numeric", default = true, updated = false },
    { var = "FOREVERAGGRO_PLATES", path = "plates", default = true, updated = false },
    { var = "FOREVERAGGRO_ZERO_IN_COMBAT", path = "zeroInCombat", default = true, updated = false },
    { var = "FOREVERAGGRO_GRADIENT", path = "gradient", default = false, updated = true },
    { var = "FOREVERAGGRO_BORDER", path = "border", default = true, updated = false },
    { var = "FOREVERAGGRO_PLATE_POSITION", path = "plate.position", default = "BELOW", updated = "ABOVE" },
    { var = "FOREVERAGGRO_PLATE_X", path = "plate.x", default = 0, updated = 15 },
    { var = "FOREVERAGGRO_PLATE_Y", path = "plate.y", default = 0, updated = -12 },
    { var = "FOREVERAGGRO_PLATE_HEIGHT", path = "plate.height", default = 5, updated = 9 },
    { var = "FOREVERAGGRO_PLATE_TEXT_SIZE", path = "plate.textSize", default = 10, updated = 14 },
    { var = "FOREVERAGGRO_PLATE_TEXT", path = "plate.text", default = "LEFT", updated = "INSIDE" },
    { var = "FOREVERAGGRO_METER", path = "meter", default = true, updated = false },
    { var = "FOREVERAGGRO_LOCKED", path = "locked", default = true, updated = false },
    { var = "FOREVERAGGRO_METER_SCALE", path = "meterScale", default = 1, updated = 1.35 },
    { var = "FOREVERAGGRO_METER_WIDTH", path = "meterWidth", default = 220, updated = 300 },
    { var = "FOREVERAGGRO_MAX_ROWS", path = "maxRows", default = 6, updated = 12 },
    { var = "FOREVERAGGRO_ALERT", path = "alert", default = true, updated = false },
    { var = "FOREVERAGGRO_SOUND", path = "sound", default = true, updated = false },
    { var = "FOREVERAGGRO_SOUND_CHANNEL", path = "soundChannel", default = "Master", updated = "SFX" },
    { var = "FOREVERAGGRO_SOUNDS_AGGRO", path = "sounds.aggro", default = "raidwarning", updated = "uwu" },
    { var = "FOREVERAGGRO_SOUNDS_WARN", path = "sounds.warn", default = "raidwarning", updated = "none" },
    { var = "FOREVERAGGRO_SOUNDS_LOST", path = "sounds.lost", default = "raidwarning", updated = "uwu" },
    { var = "FOREVERAGGRO_SOUNDS_SLIP", path = "sounds.slip", default = "raidwarning", updated = "none" },
    { var = "FOREVERAGGRO_LEAD", path = "lead", default = true, updated = false },
    { var = "FOREVERAGGRO_LOOSE", path = "loose", default = true, updated = false },
    { var = "FOREVERAGGRO_METER_SHOW", path = "meterShow", default = "always", updated = "combat" },
    { var = "FOREVERAGGRO_CLASS_ICONS", path = "classIcons", default = true, updated = false },
  }

  local count = 0
  for _ in pairs(h.settings.byVariable) do count = count + 1 end
  eq(count, #specs, "total registered proxy settings")

  for _, s in ipairs(specs) do
    local proxy = h.setting(s.var)
    ok(proxy, "missing proxy setting " .. s.var)
    eq(proxy.default, s.default, s.var .. " default")
    eq(proxy:GetValue(), s.default, s.var .. " initial GetValue")
    local applyBefore = calls.apply
    proxy:SetValue(s.updated)
    eq(fakeNs.Get(s.path), s.updated, s.var .. " written to ns.Get")
    eq(proxy:GetValue(), s.updated, s.var .. " round-trip GetValue")
    eq(calls.apply, applyBefore + 1, s.var .. " triggered ns.Set")
  end
end)

test("options: slider ranges and percentage formatter match specification", function()
  local h = mountOptions()
  local sliders = h.settingsOfKind("slider")
  local byVar = {}
  for _, init in ipairs(sliders) do
    byVar[init.data.setting:GetVariable()] = init.data
  end

  local expected = {
    FOREVERAGGRO_PLATE_X = { -50, 50, 1 },
    FOREVERAGGRO_PLATE_Y = { -50, 50, 1 },
    FOREVERAGGRO_PLATE_HEIGHT = { 2, 12, 1 },
    FOREVERAGGRO_PLATE_TEXT_SIZE = { 7, 18, 1 },
    FOREVERAGGRO_METER_SCALE = { 0.5, 2, 0.05 },
    FOREVERAGGRO_METER_WIDTH = { 140, 400, 10 },
    FOREVERAGGRO_MAX_ROWS = { 1, 25, 1 },
  }

  eq(#sliders, 7, "slider count")
  for var, range in pairs(expected) do
    local data = byVar[var]
    ok(data, "missing slider " .. var)
    eq(data.options.min, range[1], var .. " min")
    eq(data.options.max, range[2], var .. " max")
    eq(data.options.step, range[3], var .. " step")
  end

  local scaleFmt = byVar.FOREVERAGGRO_METER_SCALE.options.formatter
  ok(scaleFmt, "meterScale formatter")
  eq(scaleFmt(1), "100%", "100% format")
  eq(scaleFmt(0.55), "55%", "55% format")
end)

test("options: sound dropdowns evaluate ns.SoundOptions lazily", function()
  local h, _, _, soundOptions = mountOptions()
  local soundDropdowns = {}
  for _, d in ipairs(h.settingsOfKind("dropdown")) do
    local var = d.data.setting:GetVariable()
    if var:find("^FOREVERAGGRO_SOUNDS_") then
      soundDropdowns[var] = d.data
    end
  end

  for _, var in ipairs({
    "FOREVERAGGRO_SOUNDS_AGGRO",
    "FOREVERAGGRO_SOUNDS_WARN",
    "FOREVERAGGRO_SOUNDS_LOST",
    "FOREVERAGGRO_SOUNDS_SLIP",
  }) do
    local d = soundDropdowns[var]
    ok(d, "missing sound dropdown " .. var)
    eq(#d.options(), 3, var .. " initial options")
  end

  table.insert(soundOptions, { key = "lsm:Airhorn", label = "Airhorn" })

  for var, d in pairs(soundDropdowns) do
    local list = d.options()
    eq(#list, 4, var .. " updated options")
    eq(list[4].value, "lsm:Airhorn", var .. " lazy LSM key")
    eq(list[4].label, "Airhorn", var .. " lazy LSM label")
  end
end)

test("options: preview buttons call ns.PreviewSound with selected key even when sound is false", function()
  local h, fakeNs, calls = mountOptions()
  fakeNs.Set("sound", false)
  fakeNs.Set("sounds.aggro", "uwu")
  fakeNs.Set("sounds.warn", "none")
  fakeNs.Set("sounds.lost", "raidwarning")
  fakeNs.Set("sounds.slip", "lsm:Airhorn")

  local inits = h.settings.initializers
  local previews = {}
  for idx, init in ipairs(inits) do
    if init.kind == "dropdown" then
      local var = init.data.setting:GetVariable()
      if var:find("^FOREVERAGGRO_SOUNDS_") then
        local nextInit = inits[idx + 1]
        ok(nextInit and nextInit.kind == "button", var .. " followed by preview button")
        eq(nextInit.data.buttonText, fakeNs.L.OPT_PREVIEW, var .. " button text")
        previews[var] = nextInit.data.callback
      end
    end
  end

  previews.FOREVERAGGRO_SOUNDS_AGGRO()
  previews.FOREVERAGGRO_SOUNDS_WARN()
  previews.FOREVERAGGRO_SOUNDS_LOST()
  previews.FOREVERAGGRO_SOUNDS_SLIP()

  eq(#calls.preview, 4, "preview call count")
  eq(calls.preview[1], "uwu", "aggro preview")
  eq(calls.preview[2], "none", "warn preview")
  eq(calls.preview[3], "raidwarning", "lost preview")
  eq(calls.preview[4], "lsm:Airhorn", "slip preview")
end)

test("options: reset and test buttons call ns.ResetMeter and ns.ToggleTest", function()
  local h, fakeNs, calls = mountOptions()
  local byText = {}
  for _, b in ipairs(h.settingsOfKind("button")) do
    if b.data.buttonText ~= fakeNs.L.OPT_PREVIEW then
      byText[b.data.buttonText] = b.data.callback
    end
  end

  ok(byText[fakeNs.L.OPT_METER_RESET], "reset button present")
  ok(byText[fakeNs.L.OPT_TEST], "test button present")

  byText[fakeNs.L.OPT_METER_RESET]()
  byText[fakeNs.L.OPT_TEST]()
  eq(calls.reset, 1, "ResetMeter called")
  eq(calls.test, 1, "ToggleTest called")
end)

test("options: section headers appear in expected order", function()
  local h, fakeNs = mountOptions()
  local headers = h.settingsOfKind("header")
  eq(#headers, 4, "header count")
  eq(headers[1].data.name, fakeNs.L.OPT_SECTION_GENERAL, "header 1")
  eq(headers[2].data.name, fakeNs.L.OPT_SECTION_PLATES, "header 2")
  eq(headers[3].data.name, fakeNs.L.OPT_SECTION_METER, "header 3")
  eq(headers[4].data.name, fakeNs.L.OPT_SECTION_ALERTS, "header 4")
end)

test("options: missing Settings global does not error and leaves ns.OpenOptions nil", function()
  local h, fakeNs = mountOptions({ settingsApi = false })
  eq(fakeNs.OpenOptions, nil, "OpenOptions stays nil")
  eq(type(h.env.ForeverAggro_OnAddonCompartmentClick), "function", "compartment func defined")
  h.env.ForeverAggro_OnAddonCompartmentClick()
end)

test("options: OpenOptions and addon compartment handler open the category", function()
  local h, fakeNs = mountOptions()
  ok(type(fakeNs.OpenOptions) == "function", "OpenOptions set")
  fakeNs.OpenOptions()
  eq(h.settings.opened, h.settings.categories[1]:GetID(), "OpenOptions opens category")

  h.settings.opened = nil
  h.env.ForeverAggro_OnAddonCompartmentClick()
  eq(h.settings.opened, h.settings.categories[1]:GetID(), "compartment opens category")
end)

test("options: panel registers only once if PLAYER_LOGIN fires twice", function()
  local h, _, _, _, loginFrame = mountOptions()
  local beforeCats = #h.settings.categories
  local beforeInits = #h.settings.initializers
  loginFrame._scripts.OnEvent(loginFrame, "PLAYER_LOGIN")
  eq(#h.settings.categories, beforeCats, "no duplicate category")
  eq(#h.settings.initializers, beforeInits, "no duplicate initializers")
end)

test("options: language dropdown lists auto + all 11 locales with /reload tooltip and supports CreateDropDown", function()
  local h, fakeNs = mountOptions({
    setupEnv = function(env)
      env.Settings.CreateDropDown = env.Settings.CreateDropdown
      env.Settings.CreateDropdown = nil
    end,
  })

  local langInit
  for _, d in ipairs(h.settingsOfKind("dropdown")) do
    if d.data.setting:GetVariable() == "FOREVERAGGRO_LOCALE" then
      langInit = d
      break
    end
  end
  ok(langInit, "language dropdown created via CreateDropDown fallback")
  eq(langInit.data.tooltip, fakeNs.L.OPT_LANGUAGE_DESC .. " (/reload)", "language tooltip")

  local opts = langInit.data.options()
  eq(#opts, 12, "auto + 11 locales")
  eq(opts[1].value, "auto", "first option is auto")
  eq(opts[1].label, fakeNs.L.OPT_LANGUAGE_AUTO, "auto label")
  eq(opts[2].value, "enUS", "second option enUS")
  eq(opts[12].value, "zhTW", "last option zhTW")
end)

local CHAT_PREFIX = "|cffFFD700Forever|r|cffFF3B3BAggro|r: "

local function findInitializerByVar(h, var)
  for _, init in ipairs(h.settings.initializers) do
    if init.data and init.data.setting and init.data.setting:GetVariable() == var then
      return init
    end
  end
end

local function findButtonCallback(h, text)
  for _, init in ipairs(h.settingsOfKind("button")) do
    if init.data.buttonText == text then
      return init.data.callback
    end
  end
end

test("options: v1.2 settings placed at end of Nameplates and Meter sections with expected options and tooltips", function()
  local h, fakeNs = mountOptions()
  local inits = h.settings.initializers
  local idxByVar = {}
  local headerIdx = {}
  for idx, init in ipairs(inits) do
    if init.kind == "header" then
      headerIdx[init.data.name] = idx
    elseif init.data and init.data.setting then
      idxByVar[init.data.setting:GetVariable()] = idx
    end
  end

  ok(idxByVar.FOREVERAGGRO_LEAD > idxByVar.FOREVERAGGRO_PLATE_TEXT, "lead after plate.text")
  ok(idxByVar.FOREVERAGGRO_LOOSE > idxByVar.FOREVERAGGRO_LEAD, "loose after lead")
  ok(idxByVar.FOREVERAGGRO_LOOSE < headerIdx[fakeNs.L.OPT_SECTION_METER], "loose before meter header")

  ok(idxByVar.FOREVERAGGRO_METER_SHOW > idxByVar.FOREVERAGGRO_MAX_ROWS, "meterShow after meter controls")
  ok(idxByVar.FOREVERAGGRO_CLASS_ICONS > idxByVar.FOREVERAGGRO_METER_SHOW, "classIcons after meterShow")
  ok(idxByVar.FOREVERAGGRO_CLASS_ICONS < headerIdx[fakeNs.L.OPT_SECTION_ALERTS], "classIcons before alerts header")

  eq(findInitializerByVar(h, "FOREVERAGGRO_LEAD").data.tooltip, fakeNs.L.OPT_LEAD_DESC, "lead tooltip")
  eq(findInitializerByVar(h, "FOREVERAGGRO_LOOSE").data.tooltip, fakeNs.L.OPT_LOOSE_DESC, "loose tooltip")

  local meterShow = findInitializerByVar(h, "FOREVERAGGRO_METER_SHOW")
  eq(meterShow.data.tooltip, fakeNs.L.OPT_METER_SHOW_DESC, "meterShow tooltip")
  local opts = meterShow.data.options()
  eq(#opts, 2, "meterShow option count")
  eq(opts[1].value, "always", "meterShow opt 1 value")
  eq(opts[1].label, fakeNs.L.METER_SHOW_ALWAYS, "meterShow opt 1 label")
  eq(opts[2].value, "combat", "meterShow opt 2 value")
  eq(opts[2].label, fakeNs.L.METER_SHOW_COMBAT, "meterShow opt 2 label")
end)

test("options: Profiles section is absent when ns.Profiles is nil and present last when defined", function()
  local hNil = mountOptions()
  eq(#hNil.settingsOfKind("header"), 4, "4 headers without Profiles")
  eq(#hNil.settingsOfKind("button"), 6, "6 buttons without Profiles")
  eq(hNil.setting("FOREVERAGGRO_PROFILE"), nil, "no profile setting")
  eq(hNil.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_NEW, nil, "no profile popups")

  local h, fakeNs, _, _, loginFrame = mountOptions({ profiles = true })
  local headers = h.settingsOfKind("header")
  eq(#headers, 5, "5 headers with Profiles")
  eq(headers[5].data.name, fakeNs.L.OPT_SECTION_PROFILES, "Profiles header is last")
  ok(h.setting("FOREVERAGGRO_PROFILE"), "profile dropdown registered")
  ok(h.setting("FOREVERAGGRO_PROFILE_TANK"), "tank role dropdown registered")
  ok(h.setting("FOREVERAGGRO_PROFILE_DPS"), "dps role dropdown registered")

  local popupRef = h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_NEW
  ok(popupRef, "profile popups created")
  loginFrame._scripts.OnEvent(loginFrame, "PLAYER_LOGIN")
  eq(h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_NEW, popupRef, "popups created once only")
end)

test("options: active profile dropdown lists lazily and prints MSG_PROFILE or MSG_PROFILE_ERROR", function()
  local h, fakeNs, _, _, _, _, state = mountOptions({ profiles = true })
  local init = findInitializerByVar(h, "FOREVERAGGRO_PROFILE")
  eq(init.data.tooltip, fakeNs.L.OPT_PROFILE_DESC, "profile tooltip")
  eq(init.data.setting:GetValue(), "Default", "initial current profile")

  local opts = init.data.options()
  eq(#opts, 3, "initial profile count")
  table.insert(state.list, "Arena")
  opts = init.data.options()
  eq(#opts, 4, "lazy profile count")
  eq(opts[4].value, "Arena", "lazy profile value")
  eq(opts[4].label, "Arena", "lazy profile label")

  h.chat = {}
  init.data.setting:SetValue("Raid")
  eq(#state.useCalls, 1, "Use called")
  eq(state.useCalls[1], "Raid", "Use arg")
  eq(init.data.setting:GetValue(), "Raid", "Current reflects switched profile")
  eq(h.chat[1], CHAT_PREFIX .. string.format(fakeNs.L.MSG_PROFILE, "Raid"), "success chat message")

  state.failUse = "ERR_NOT_FOUND"
  h.chat = {}
  init.data.setting:SetValue("Missing")
  eq(h.chat[1], CHAT_PREFIX .. string.format(fakeNs.L.MSG_PROFILE_ERROR, fakeNs.L.ERR_NOT_FOUND), "error chat message")
end)

test("options: New and Copy popups call Create(false/true), accept on Enter, and report errors", function()
  local h, fakeNs, _, _, _, _, state = mountOptions({ profiles = true })
  local newBtn = findButtonCallback(h, fakeNs.L.OPT_PROFILE_NEW)
  local copyBtn = findButtonCallback(h, fakeNs.L.OPT_PROFILE_COPY)
  ok(newBtn and copyBtn, "new and copy buttons present")

  newBtn()
  local dNew = h.popups.FOREVERAGGRO_PROFILE_NEW
  ok(dNew, "new popup shown")
  eq(h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_NEW.text, fakeNs.L.POPUP_NEW, "new popup text")
  h.popupAccept("FOREVERAGGRO_PROFILE_NEW", "Solo")
  eq(state.createCalls[1].name, "Solo", "new profile name")
  eq(state.createCalls[1].copy, false, "new copy=false")

  -- Enter in editBox also accepts and works via GetEditBox() when .editBox is nil
  copyBtn()
  local dCopy = h.popups.FOREVERAGGRO_PROFILE_COPY
  ok(dCopy, "copy popup shown")
  eq(h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_COPY.text, fakeNs.L.POPUP_NEW, "copy popup text")
  local box = dCopy:GetEditBox()
  dCopy.editBox = nil
  dCopy.GetEditBox = function() return box end
  box:SetText("SoloCopy")
  h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_COPY.EditBoxOnEnterPressed(box)
  eq(state.createCalls[2].name, "SoloCopy", "copy profile name")
  eq(state.createCalls[2].copy, true, "copy copy=true")
  eq(dCopy._shown, false, "Enter hides popup")

  state.failCreate = "ERR_NAME_EXISTS"
  h.chat = {}
  newBtn()
  h.popupAccept("FOREVERAGGRO_PROFILE_NEW", "Solo")
  eq(h.chat[1], CHAT_PREFIX .. string.format(fakeNs.L.MSG_PROFILE_ERROR, fakeNs.L.ERR_NAME_EXISTS), "create error")
end)

test("options: Reset and Delete popups pass current profile text and act only on accept", function()
  local h, fakeNs, _, _, _, _, state = mountOptions({ profiles = { current = "Raid" } })
  local resetBtn = findButtonCallback(h, fakeNs.L.OPT_PROFILE_RESET)
  local deleteBtn = findButtonCallback(h, fakeNs.L.OPT_PROFILE_DELETE)
  ok(resetBtn and deleteBtn, "reset and delete buttons present")

  resetBtn()
  local dReset = h.popups.FOREVERAGGRO_PROFILE_RESET
  ok(dReset, "reset popup shown")
  eq(dReset.text_arg1, "Raid", "reset text arg")
  eq(string.format(h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_RESET.text, dReset.text_arg1),
    string.format(fakeNs.L.POPUP_RESET, "Raid"), "reset confirmation text")
  h.popupCancel("FOREVERAGGRO_PROFILE_RESET")
  eq(state.resetCalls, 0, "cancel does not reset")

  resetBtn()
  h.popupAccept("FOREVERAGGRO_PROFILE_RESET")
  eq(state.resetCalls, 1, "accept resets")

  deleteBtn()
  local dDel = h.popups.FOREVERAGGRO_PROFILE_DELETE
  ok(dDel, "delete popup shown")
  eq(dDel.text_arg1, "Raid", "delete text arg")
  eq(string.format(h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_DELETE.text, dDel.text_arg1),
    string.format(fakeNs.L.POPUP_DELETE, "Raid"), "delete confirmation text")
  h.popupCancel("FOREVERAGGRO_PROFILE_DELETE")
  eq(#state.deleteCalls, 0, "cancel does not delete")

  deleteBtn()
  h.popupAccept("FOREVERAGGRO_PROFILE_DELETE")
  eq(#state.deleteCalls, 1, "accept deletes")
  eq(state.deleteCalls[1], "Raid", "deletes current profile")

  state.failDelete = "ERR_DEFAULT"
  state.current = "Default"
  h.chat = {}
  deleteBtn()
  h.popupAccept("FOREVERAGGRO_PROFILE_DELETE")
  eq(h.chat[1], CHAT_PREFIX .. string.format(fakeNs.L.MSG_PROFILE_ERROR, fakeNs.L.ERR_DEFAULT), "delete error")
end)

test("options: role dropdowns list none + lazy profiles and map empty string to nil", function()
  local h, fakeNs, _, _, _, _, state = mountOptions({ profiles = { roles = { tank = "Raid", dps = nil } } })
  local tankInit = findInitializerByVar(h, "FOREVERAGGRO_PROFILE_TANK")
  local dpsInit = findInitializerByVar(h, "FOREVERAGGRO_PROFILE_DPS")
  eq(tankInit.data.tooltip, fakeNs.L.OPT_PROFILE_ROLE_DESC, "tank role tooltip")
  eq(dpsInit.data.tooltip, fakeNs.L.OPT_PROFILE_ROLE_DESC, "dps role tooltip")

  eq(tankInit.data.setting:GetValue(), "Raid", "tank initial value")
  eq(dpsInit.data.setting:GetValue(), "", "dps nil maps to empty string")

  local opts = dpsInit.data.options()
  eq(#opts, 4, "none + 3 profiles")
  eq(opts[1].value, "", "first option is empty string")
  eq(opts[1].label, fakeNs.L.OPT_PROFILE_ROLE_NONE, "first option label")

  table.insert(state.list, "Solo")
  eq(#dpsInit.data.options(), 5, "role options read lazily")

  dpsInit.data.setting:SetValue("Mythic+")
  eq(state.roles.dps, "Mythic+", "dps set to Mythic+")
  tankInit.data.setting:SetValue("")
  eq(state.roles.tank, nil, "empty string maps to nil")
  eq(tankInit.data.setting:GetValue(), "", "getter maps nil back to empty string")
end)

test("options: Export prefills, highlights, and focuses edit box with single CLOSE button", function()
  local h, fakeNs, _, _, _, _, state = mountOptions({ profiles = { exportText = "FAGGRO1;tank=on" } })
  local exportBtn = findButtonCallback(h, fakeNs.L.OPT_EXPORT)
  ok(exportBtn, "export button present")

  local def = h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_EXPORT
  eq(def.text, fakeNs.L.POPUP_EXPORT, "export popup text")
  eq(def.button1, h.env.CLOSE, "export CLOSE button")
  eq(def.button2, nil, "export single button")

  exportBtn()
  local d = h.popups.FOREVERAGGRO_PROFILE_EXPORT
  ok(d, "export popup shown")
  eq(d.editBox:GetText(), "FAGGRO1;tank=on", "export text prefilled")
  eq(d.editBox._highlighted, true, "export text highlighted")
  eq(d.editBox:HasFocus(), true, "export edit box focused")
  eq(state.exportText, "FAGGRO1;tank=on", "sanity")
end)

test("options: Import passes pasted text and prints MSG_IMPORTED or MSG_PROFILE_ERROR", function()
  local h, fakeNs, _, _, _, _, state = mountOptions({ profiles = { importResultName = "Healer" } })
  local importBtn = findButtonCallback(h, fakeNs.L.OPT_IMPORT)
  ok(importBtn, "import button present")
  eq(h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_IMPORT.text, fakeNs.L.POPUP_IMPORT, "import popup text")

  h.chat = {}
  importBtn()
  h.popupAccept("FOREVERAGGRO_PROFILE_IMPORT", "FAGGRO1;name=Healer")
  eq(state.importCalls[1], "FAGGRO1;name=Healer", "import text passed")
  eq(h.chat[1], CHAT_PREFIX .. string.format(fakeNs.L.MSG_IMPORTED, "Healer"), "import success message")

  state.failImport = "ERR_BAD_STRING"
  h.chat = {}
  importBtn()
  local d = h.popups.FOREVERAGGRO_PROFILE_IMPORT
  d.editBox:SetText("bad-string")
  h.env.StaticPopupDialogs.FOREVERAGGRO_PROFILE_IMPORT.EditBoxOnEnterPressed(d.editBox)
  eq(state.importCalls[2], "bad-string", "import Enter pressed passes text")
  eq(h.chat[1], CHAT_PREFIX .. string.format(fakeNs.L.MSG_PROFILE_ERROR, fakeNs.L.ERR_BAD_STRING), "import error message")
end)
