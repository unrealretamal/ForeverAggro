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

  local fakeNs = {
    VERSION = "1.1.0",
    LOCALES = LOCALES,
    locales = {},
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

  return h, fakeNs, calls, soundOptions, loginFrame, db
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
