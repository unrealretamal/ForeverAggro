-- Minimal WoW API simulation for ForeverAggro tests (Lua 5.1, like the game).
-- Each test gets a fresh harness: a private global environment, a fake world state (W)
-- and the real ForeverAggro.lua loaded into it with setfenv.
--
-- Secret values are modelled as opaque proxies: comparing, doing arithmetic, concatenating
-- or indexing them raises, like Midnight's secret values do. Plain Lua cannot make a boolean
-- test (`if secret then`) fail, so that one rule is not enforced here.

local H = {}

local SECRET_MT = {}
local function secretError() error("attempt to perform an operation on a secret value", 2) end
for _, mm in ipairs({ "__lt", "__le", "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm", "__concat", "__len", "__call" }) do
  SECRET_MT[mm] = secretError
end
SECRET_MT.__index = function() error("attempt to index a secret value", 2) end
SECRET_MT.__newindex = SECRET_MT.__index
SECRET_MT.__tostring = function() return "<secret>" end

function H.secret() return setmetatable({}, SECRET_MT) end
function H.issecret(v) return type(v) == "table" and getmetatable(v) == SECRET_MT end

local function anySecret(...)
  for i = 1, select("#", ...) do
    if H.issecret((select(i, ...))) then return true end
  end
  return false
end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------
local M = {}
local OBJ_MT = { __index = M }

local function newObject(h, otype, name, parent)
  local o = setmetatable({
    _harness = h, _type = otype, _shown = true, _points = {}, _children = {},
    _scripts = {}, _events = {}, _parent = parent, _level = parent and parent._level or 1,
    _mouse = false, _alpha = 1,
  }, OBJ_MT)
  if parent then table.insert(parent._children, o) end
  if name then h.env[name] = o; o._name = name end
  table.insert(h.frames, o)
  return o
end
H.newObject = newObject
H.M = M -- specs may add widget methods they need: H.M.Foo = H.M.Foo or function() end

function M:Show() self._shown = true end
function M:Hide() self._shown = false end
function M:IsShown() return self._shown end
function M:SetShown(v) self._shown = v and true or false end
function M:IsVisible()
  local f = self
  while f do
    if not f._shown then return false end
    f = f._parent
  end
  return true
end
function M:GetParent() return self._parent end
function M:GetChildren()
  local out = {}
  for _, c in ipairs(self._children) do
    if c._type == "Frame" or c._type == "StatusBar" then out[#out + 1] = c end
  end
  return unpack(out)
end
function M:IsForbidden() return self._forbidden or false end

function M:SetPoint(point, rel, relPoint, x, y)
  if type(rel) == "number" then rel, relPoint, x, y = self._parent, point, rel, relPoint end
  if type(rel) == "table" and rel._refuseAnchor then
    error("Anchoring disallowed as dependent object would inherit forbidden aspects", 2)
  end
  table.insert(self._points, { point, rel or self._parent, relPoint or point, x or 0, y or 0 })
end
function M:ClearAllPoints() self._points = {} end
function M:GetPoint(i)
  local p = self._points[i or 1]
  if p then return p[1], p[2], p[3], p[4], p[5] end
end
function M:SetAllPoints(rel) self._allPoints = rel or self._parent end
function M:SetSize(w, h) self._w, self._h = w, h end
function M:SetWidth(w) self._w = w end
function M:SetHeight(h) self._h = h end
function M:GetWidth() return self._w or 0 end
function M:GetHeight() return self._h or 0 end
function M:SetFrameLevel(l) self._level = l end
function M:GetFrameLevel() return self._level end
function M:SetFrameStrata(s) self._strata = s end
function M:SetAlpha(a) self._alpha = a end
function M:SetScale(s) self._scale = s end
function M:GetScale() return self._scale or 1 end
function M:GetAlpha() return self._alpha end
function M:SetClampedToScreen() end
function M:SetMovable(v) self._movable = v end
function M:EnableMouse(v) self._mouse = v and true or false end
function M:IsMouseEnabled() return self._mouse end
function M:RegisterForDrag() end
function M:StartMoving() self._moving = true end
function M:StopMovingOrSizing() self._moving = false end
function M:SetBackdrop(b) self._backdrop = b end
function M:SetBackdropColor() end
function M:SetBackdropBorderColor() end

function M:SetScript(name, fn) self._scripts[name] = fn end
function M:GetScript(name) return self._scripts[name] end
function M:RegisterEvent(e)
  if self._harness.W.unknownEvents[e] then error("Attempt to register unknown event \"" .. e .. "\"", 2) end
  self._events[e] = true
end
function M:RegisterUnitEvent(e, ...) self._events[e] = { ... } end
function M:UnregisterEvent(e) self._events[e] = nil end

function M:CreateTexture() return newObject(self._harness, "Texture", nil, self) end
function M:CreateFontString() return newObject(self._harness, "FontString", nil, self) end
function M:CreateAnimationGroup()
  local g = newObject(self._harness, "AnimationGroup", nil, self)
  g._playing = false
  return g
end

-- Texture
function M:SetColorTexture(r, g, b, a) self._color = { r, g, b, a } end
function M:SetVertexColor(r, g, b, a) self._vertex = { r, g, b, a or 1 } end

-- FontString
function M:SetFont(font, size, flags)
  if self._harness.W.missingFonts and self._harness.W.missingFonts[font] then self._font = nil; return false end
  self._font = { font, size, flags }
  return true
end
function M:GetFont() return unpack(self._font or {}) end
function M:SetJustifyH() end
function M:SetText(t)
  if t ~= nil and not H.issecret(t) and type(t) ~= "string" and type(t) ~= "number" then
    error("Usage: FontString:SetText(text)", 2)
  end
  self._text = t
end
function M:GetText() return self._text end
function M:SetFormattedText(fmt, ...)
  if anySecret(...) then
    self._text = H.secret()
  else
    self._text = string.format(fmt, ...)
  end
end
function M:SetTextColor(r, g, b) self._textColor = { r, g, b } end

function M:SetTexture(t) self._texture = t; return true end
function M:GetTexture() return self._texture end
function M:SetTexCoord(...) self._texCoord = { ... } end
function M:SetDesaturated(v) self._desaturated = v end

-- Button / CheckButton
function M:Click(...) local fn = self._scripts.OnClick; if fn and self._enabled ~= false then fn(self, ...) end end
function M:Enable() self._enabled = true end
function M:Disable() self._enabled = false end
function M:SetEnabled(v) self._enabled = v and true or false end
function M:IsEnabled() return self._enabled ~= false end
function M:SetChecked(v) self._checked = v and true or false end
function M:GetChecked() return self._checked == true end
function M:SetNormalFontObject() end
function M:SetHighlightFontObject() end
function M:GetFontString() self._fs = self._fs or newObject(self._harness, "FontString", nil, self); return self._fs end

-- EditBox
function M:SetAutoFocus(v) self._autoFocus = v end
function M:SetFocus() self._focus = true end
function M:ClearFocus() self._focus = false end
function M:HasFocus() return self._focus == true end
function M:HighlightText() self._highlighted = true end
function M:SetMultiLine(v) self._multiLine = v end
function M:SetMaxLetters(n) self._maxLetters = n end
function M:SetCursorPosition(n) self._cursor = n end

-- generic frame helpers some UI code uses
function M:SetToplevel() end
function M:Raise() end
function M:SetDontSavePosition() end
function M:SetResizable() end
function M:SetFrameLevelToTop() end
function M:SetHitRectInsets() end
function M:SetIgnoreParentAlpha(v) self._ignoreParentAlpha = v end
function M:GetName() return self._name end

-- StatusBar
function M:SetStatusBarTexture(t) self._barTexture = t end
function M:SetMinMaxValues(a, b) self._min, self._max = a, b end
function M:SetValue(v)
  if not H.issecret(v) and type(v) ~= "number" then error("Usage: StatusBar:SetValue(value)", 2) end
  self._value = v
end
function M:GetValue() return self._value end
function M:SetStatusBarColor(r, g, b) self._barColor = { r, g, b } end

-- AnimationGroup / Animation
function M:CreateAnimation() return newObject(self._harness, "Animation", nil, self) end
function M:SetLooping(l) self._looping = l end
function M:SetFromAlpha() end
function M:SetToAlpha() end
function M:SetDuration() end
function M:SetOrder() end
function M:Play() self._playing = true; self._plays = (self._plays or 0) + 1 end
function M:Stop() self._playing = false end
function M:IsPlaying() return self._playing end

---------------------------------------------------------------------------
-- Harness
---------------------------------------------------------------------------
local CLASS_COLORS = {
  WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 },
  ROGUE = { r = 1.00, g = 0.96, b = 0.41 }, PRIEST = { r = 1, g = 1, b = 1 },
  PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, DRUID = { r = 1.00, g = 0.49, b = 0.04 },
  HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
}
H.CLASS_COLORS = CLASS_COLORS
H.THREAT_COLORS = {
  [0] = { 0.69, 0.69, 0.69 }, [1] = { 1, 1, 0.47 }, [2] = { 1, 0.6, 0 }, [3] = { 1, 0, 0 },
}

function H.new(opts)
  opts = opts or {}
  local h = { frames = {}, chat = {}, sounds = {}, timers = {}, threatColorCalls = 0 }
  local W = {
    time = 1000,
    units = {
      player = { name = "Diego", class = "MAGE", isPlayer = true },
    },
    threat = {}, -- threat[unit][mob] = { status =, tanking =, scaled = }
    plates = {},
    inGroup = false, inRaid = false, numGroup = 0, numSub = 0,
    form = nil, role = "NONE", auras = {}, cvars = {},
    lockdown = false, threatError = false, unknownEvents = {},
    locale = opts.locale or "esES",
    missingFiles = {}, mutedKits = {}, libs = {}, realm = "Stitches", instance = nil, editMode = false, version = "1.1.0",
  }
  h.W = W
  local env = {}
  h.env = env
  env._G = env

  for _, k in ipairs({ "pairs", "ipairs", "pcall", "error", "select", "type", "tostring", "tonumber",
    "setmetatable", "getmetatable", "rawget", "rawset", "next", "unpack", "assert", "print" }) do
    env[k] = _G[k]
  end
  env.math, env.string, env.table = math, string, table
  env.GetLocale = function() return W.locale end
  if opts.secretsApi ~= false then env.issecretvalue = H.issecret end

  env.CreateFrame = function(otype, name, parent) return newObject(h, otype, name, parent) end
  env.UIParent = newObject(h, "Frame", "UIParent")
  env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
  env.BackdropTemplateMixin = {}
  env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(h.chat, msg) end }
  env.SlashCmdList = {}
  env.SOUNDKIT = { RAID_WARNING = 8959, READY_CHECK = 8960, ALARM_CLOCK_WARNING_3 = 12889, UI_RAID_BOSS_WHISPER_WARNING = 11274 }
  -- like the client: true when the sound will play, false when it cannot (W.mutedKits)
  env.PlaySound = function(id, channel)
    if W.mutedKits[id] then return false end
    table.insert(h.sounds, { id, channel })
    return true, #h.sounds
  end
  env.GetTime = function() return W.time end
  env.C_Timer = {
    After = function(sec, fn) table.insert(h.timers, { at = W.time + sec, fn = fn }) end,
  }
  env.InCombatLockdown = function() return W.lockdown end
  env.C_CVar = { SetCVar = function(k, v) W.cvars[k] = v end }
  env.SetCVar = env.C_CVar.SetCVar

  env.PlaySoundFile = function(file, channel)
    table.insert(h.sounds, { file, channel, file = true })
    if W.missingFiles[file] then return nil end
    return true, #h.sounds
  end
  env.LibStub = function(name, silent)
    local lib = W.libs[name]
    if not lib and not silent then error("Cannot find a library instance of " .. tostring(name)) end
    return lib
  end
  env.C_AddOns = { GetAddOnMetadata = function(_, field) if field == "Version" then return W.version end end }

  -- Settings API (vertical layout), as used by addons on the Forever client.
  h.settings = { categories = {}, byVariable = {}, initializers = {}, opened = nil }
  local function category(name)
    local c = { name = name, id = #h.settings.categories + 1, initializers = {} }
    function c:GetID() return self.id end
    function c:GetName() return self.name end
    function c:SetShouldSortAlphabetically(v) self.sorted = v end
    table.insert(h.settings.categories, c)
    return c
  end
  local function initializer(cat, kind, data)
    local init = { kind = kind, data = data }
    table.insert(cat.initializers, init)
    table.insert(h.settings.initializers, init)
    return init
  end
  if opts.settingsApi ~= false then
    env.Settings = {
      VarType = { Boolean = "boolean", Number = "number", String = "string" },
      RegisterVerticalLayoutCategory = function(name) return category(name) end,
      RegisterAddOnCategory = function(c) c.registered = true end,
      RegisterProxySetting = function(cat, variable, varType, name, default, getter, setter)
        assert(type(getter) == "function" and type(setter) == "function", "getter and setter required")
        local s = { category = cat, variable = variable, varType = varType, name = name, default = default }
        function s:GetValue() return getter() end
        function s:SetValue(v) setter(v) end
        function s:GetVariable() return self.variable end
        h.settings.byVariable[variable] = s
        return s
      end,
      CreateCheckbox = function(cat, setting, tooltip)
        return initializer(cat, "checkbox", { setting = setting, tooltip = tooltip })
      end,
      CreateSliderOptions = function(min, max, step)
        local o = { min = min, max = max, step = step }
        function o:SetLabelFormatter(_, fn) self.formatter = fn end
        return o
      end,
      CreateSlider = function(cat, setting, options, tooltip)
        return initializer(cat, "slider", { setting = setting, options = options, tooltip = tooltip })
      end,
      CreateControlTextContainer = function()
        local c = { data = {} }
        function c:Add(value, label) table.insert(self.data, { value = value, label = label }) end
        function c:GetData() return self.data end
        return c
      end,
      CreateDropdown = function(cat, setting, optionsFn, tooltip)
        return initializer(cat, "dropdown", { setting = setting, options = optionsFn, tooltip = tooltip })
      end,
      OpenToCategory = function(id) h.settings.opened = id end,
    }
    env.MinimalSliderWithSteppersMixin = { Label = { Right = "Right" } }
    env.SettingsPanel = {
      GetLayout = function(_, cat)
        return { AddInitializer = function(_, init) init._cat = cat; table.insert(cat.initializers, init); table.insert(h.settings.initializers, init) end }
      end,
    }
    env.CreateSettingsButtonInitializer = function(label, buttonText, callback, tooltip, searchTags)
      return { kind = "button", data = { label = label, buttonText = buttonText, callback = callback, tooltip = tooltip } }
    end
    env.CreateSettingsListSectionHeaderInitializer = function(name)
      return { kind = "header", data = { name = name } }
    end
  end

  -- Settings helpers for specs
  function h.setting(variable) return h.settings.byVariable[variable] end
  function h.settingsOfKind(kind)
    local out = {}
    for _, i in ipairs(h.settings.initializers) do if i.kind == kind then out[#out + 1] = i end end
    return out
  end

  local function unit(u) return W.units[u] end
  env.UnitExists = function(u) return unit(u) ~= nil end
  env.UnitName = function(u)
    local x = unit(u)
    if x then return x.name, x.realm end
  end
  env.UnitClass = function(u)
    local x = unit(u)
    if x then return x.class, x.class end
  end
  env.UnitIsPlayer = function(u)
    local x = unit(u)
    return x and x.isPlayer or false
  end
  env.UnitIsDead = function(u)
    local x = unit(u)
    return x and x.dead or false
  end
  env.UnitCanAttack = function(_, b)
    local x = unit(b)
    if x and H.issecret(x.hostile) then return x.hostile end
    return x and x.hostile or false
  end
  local function threatOf(u, mob)
    if W.threatError then error("UnitThreatSituation: simulated API failure") end
    return W.threat[u] and W.threat[u][mob]
  end
  env.UnitThreatSituation = function(u, mob)
    local t = threatOf(u, mob)
    if t then return t.status end
  end
  env.UnitDetailedThreatSituation = function(u, mob)
    local t = threatOf(u, mob)
    if t then return t.tanking, t.status, t.scaled, t.raw or t.scaled, 1000 end
  end
  -- when tanking: your threat as a % of the next player's (100 = level, 200 = double)
  env.UnitThreatPercentageOfLead = function(u, mob)
    local t = threatOf(u, mob)
    if t then return t.lead or 0 end
    return 0
  end
  env.GetThreatStatusColor = function(status)
    h.threatColorCalls = h.threatColorCalls + 1
    if H.issecret(status) then error("GetThreatStatusColor: secret value") end
    local c = H.THREAT_COLORS[status]
    return c[1], c[2], c[3]
  end
  env.RAID_CLASS_COLORS = setmetatable({}, {
    __index = function(_, k)
      if H.issecret(k) then error("attempt to index with a secret key") end
      return CLASS_COLORS[k]
    end,
  })

  -- player role from W.role; other units from W.units[u].role
  env.UnitGroupRolesAssigned = function(u)
    if u == nil or u == "player" then return W.role end
    local x = unit(u)
    return x and x.role or "NONE"
  end
  env.GetPartyAssignment = function(kind, u)
    local x = unit(u)
    return kind == "MAINTANK" and x and x.mainTank or false
  end
  -- two tokens are the same unit when they map to the same W.units table;
  -- W.secretUnitIsUnit makes every answer secret (as in instances)
  env.UnitIsUnit = function(a, b)
    if W.secretUnitIsUnit then return H.secret() end
    local x, y = unit(a), unit(b)
    return x ~= nil and x == y
  end
  env.GetBuildInfo = function() return "1.60.1", "71346", "Nov 1 2026", 16001 end
  env.IsInInstance = function() return W.instance ~= nil, W.instance or "none" end
  env.GetRealmName = function() return W.realm end
  env.UnitFullName = function(u)
    local x = unit(u)
    if x then return x.name, x.realm or (u == "player" and W.realm or nil) end
  end
  env.CLASS_ICON_TCOORDS = {
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, ROGUE = { 0.5, 0.75, 0, 0.25 },
    DRUID = { 0.75, 1, 0, 0.25 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, PRIEST = { 0.5, 0.75, 0.25, 0.5 },
    PALADIN = { 0, 0.25, 0.5, 0.75 },
  }

  -- Edit Mode: EventRegistry callbacks, as the Forever client fires them
  h.registry = {}
  env.EventRegistry = {
    RegisterCallback = function(_, event, fn, owner)
      h.registry[event] = h.registry[event] or {}
      table.insert(h.registry[event], { fn = fn, owner = owner })
    end,
    TriggerEvent = function(_, event, ...)
      for _, cb in ipairs(h.registry[event] or {}) do cb.fn(cb.owner, ...) end
    end,
  }
  env.EditModeManagerFrame = { IsEditModeActive = function() return W.editMode == true end }
  function h.editMode(on)
    W.editMode = on and true or false
    env.EventRegistry:TriggerEvent(on and "EditMode.Enter" or "EditMode.Exit")
  end

  -- StaticPopup: h.popups[name] = the dialog shown last; h.popupAccept / h.popupCancel drive it
  env.StaticPopupDialogs = {}
  h.popups = {}
  env.StaticPopup_Show = function(name, a1, a2, data)
    local def = env.StaticPopupDialogs[name]
    assert(def, "StaticPopup_Show: unknown dialog " .. tostring(name))
    local d = newObject(h, "Frame", nil, env.UIParent)
    d.which, d.data, d.text_arg1, d.text_arg2 = name, data, a1, a2
    if def.hasEditBox then
      d.editBox = newObject(h, "EditBox", nil, d)
      d.EditBox = d.editBox
    end
    function d:GetEditBox() return self.editBox end
    h.popups[name] = d
    if def.OnShow then def.OnShow(d, data) end
    return d
  end
  env.StaticPopup_Hide = function(name) if h.popups[name] then h.popups[name]._shown = false end end
  function h.popupAccept(name, text)
    local d = assert(h.popups[name], "popup not shown: " .. name)
    if text ~= nil and d.editBox then d.editBox:SetText(text) end
    local def = env.StaticPopupDialogs[name]
    if def.OnAccept then def.OnAccept(d, d.data) end
    d._shown = false
  end
  function h.popupCancel(name)
    local d = assert(h.popups[name], "popup not shown: " .. name)
    local def = env.StaticPopupDialogs[name]
    if def.OnCancel then def.OnCancel(d, d.data) end
    d._shown = false
  end
  env.OKAY, env.CANCEL, env.CLOSE, env.ACCEPT, env.YES, env.NO = "Okay", "Cancel", "Close", "Accept", "Yes", "No"
  env.GetShapeshiftFormID = function() return W.form end
  env.C_UnitAuras = { GetPlayerAuraBySpellName = function(name) return W.auras[name] end }
  env.C_Spell = { GetSpellName = function(id) if id == 25780 then return "Righteous Fury" end end }
  env.IsInGroup = function() return W.inGroup or W.inRaid end
  env.IsInRaid = function() return W.inRaid end
  env.GetNumGroupMembers = function() return W.numGroup end
  env.GetNumSubgroupMembers = function() return W.numSub end

  env.C_NamePlate = {
    GetNamePlateForUnit = function(u) return W.plates[u] end,
    GetNamePlates = function()
      local out = {}
      for _, p in pairs(W.plates) do out[#out + 1] = p end
      return out
    end,
  }

  ---------------------------------------------------------------------------
  function h.load(saved)
    env.ForeverAggroDB = saved
    h.ns = {}
    local toc = assert(io.open(H.ROOT .. "ForeverAggro.toc", "r"))
    local files = {}
    for line in toc:lines() do
      line = line:gsub("\r$", ""):gsub("^%s+", ""):gsub("%s+$", "")
      if line ~= "" and not line:find("^#") then files[#files + 1] = line end
    end
    toc:close()
    for _, file in ipairs(files) do
      local chunk = assert(loadfile(H.ROOT .. file:gsub("\\", "/")))
      setfenv(chunk, env)
      chunk("ForeverAggro", h.ns)
    end
    for _, f in ipairs(h.frames) do
      if f._events.ADDON_LOADED then h.driver = f end
    end
    assert(h.driver, "driver frame not found")
    h.meter = env.ForeverAggroMeter
    h.alert = env.ForeverAggroAlert
    return h
  end

  -- like WoW: every frame that registered the event gets it, the core's driver first
  function h.fire(event, ...)
    local fn = h.driver._scripts.OnEvent
    fn(h.driver, event, ...)
    for _, f in ipairs(h.frames) do
      if f ~= h.driver and f._events[event] and f._scripts.OnEvent then
        f._scripts.OnEvent(f, event, ...)
      end
    end
  end

  function h.advance(dt)
    W.time = W.time + dt
    local due = {}
    for i = #h.timers, 1, -1 do
      if h.timers[i].at <= W.time then
        table.insert(due, 1, table.remove(h.timers, i))
      end
    end
    for _, t in ipairs(due) do t.fn() end
  end

  -- one OnUpdate step; 0.11 s is enough to flush a pending (dirty) refresh
  function h.tick(dt)
    dt = dt or 0.11
    h.advance(dt)
    h.driver._scripts.OnUpdate(h.driver, dt)
  end

  function h.refresh()
    h.fire("UNIT_THREAT_LIST_UPDATE", "target")
    h.tick()
  end

  function h.boot(saved)
    h.load(saved)
    h.fire("ADDON_LOADED", "ForeverAggro")
    h.fire("PLAYER_LOGIN")
    h.fire("PLAYER_ENTERING_WORLD")
    h.tick()
    return h
  end

  -- the settings table in use: the active profile (v1.2), or the root when there are no profiles
  function h.db()
    local root = env.ForeverAggroDB
    if type(root) == "table" and type(root.profiles) == "table" and h.ns.Profiles then
      return root.profiles[h.ns.Profiles.Current()]
    end
    return root
  end
  function h.slash(msg)
    env.SlashCmdList.FOREVERAGGRO(msg or "")
    h.tick()
  end

  -- lead: UnitThreatPercentageOfLead value while tanking; raw: rawPercentage (defaults to scaled)
  function h.setThreat(u, mob, status, scaled, tanking, lead, raw)
    W.threat[u] = W.threat[u] or {}
    if status == nil and scaled == nil then
      W.threat[u][mob] = nil
    else
      W.threat[u][mob] = { status = status, scaled = scaled, tanking = tanking, lead = lead, raw = raw }
    end
  end

  function h.addPlate(u, o)
    o = o or {}
    local plate = newObject(h, "Frame")
    plate.namePlateUnitToken = u
    plate._forbidden = o.forbidden
    if not o.noUnitFrame then
      plate.UnitFrame = newObject(h, "Frame", nil, plate)
      plate.UnitFrame.healthBar = newObject(h, "StatusBar", nil, plate.UnitFrame)
      plate.UnitFrame.healthBar._refuseAnchor = o.refuseAnchor
    end
    W.plates[u] = plate
    W.units[u] = W.units[u] or { name = o.name or "Jabalí", class = "WARRIOR", hostile = true }
    h.fire("NAME_PLATE_UNIT_ADDED", u)
    return plate
  end

  function h.removePlate(u)
    h.fire("NAME_PLATE_UNIT_REMOVED", u)
    W.plates[u] = nil
  end

  function h.widgetOf(plate)
    for _, c in ipairs(plate._children) do
      if c ~= plate.UnitFrame and c._type == "Frame" then return c end
    end
  end

  function h.widgetCount(plate)
    local n = 0
    for _, c in ipairs(plate._children) do
      if c ~= plate.UnitFrame and c._type == "Frame" then n = n + 1 end
    end
    return n
  end

  function h.meterRows()
    local out = {}
    for _, c in ipairs(h.meter._children) do
      if c._type == "StatusBar" and c._shown then out[#out + 1] = c end
    end
    return out
  end

  function h.alertText()
    if h.alert:IsShown() then return h.alert.text._text end
  end

  function h.party(members)
    W.inGroup = true
    W.numSub = #members
    for i, m in ipairs(members) do
      W.units["party" .. i] = { name = m.name, class = m.class, isPlayer = true, realm = m.realm }
    end
  end

  function h.target(name, o)
    o = o or {}
    W.units.target = { name = name, class = "WARRIOR", hostile = o.hostile == nil and true or o.hostile }
  end

  return h
end

return H
