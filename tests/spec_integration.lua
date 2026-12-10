-- The real options panel against the real core: every control must round-trip through ns.Set
-- and every value the panel offers must be one the core accepts.

local function panel(opts, saved)
  local h = H.new(opts).boot(saved)
  return h, h.settings.categories[1]
end

local function controls(h, kind)
  local out = {}
  for _, i in ipairs(h.settingsOfKind(kind)) do out[#out + 1] = i end
  return out
end

test("integration: the panel registers once on login and /aggro opciones opens it", function()
  local h, cat = panel()
  eq(#h.settings.categories, 1, "categories")
  eq(cat.name, "ForeverAggro", "name")
  ok(cat.registered, "addon category")
  h.fire("PLAYER_LOGIN")
  eq(#h.settings.categories, 1, "still one after a second login event")
  h.slash("opciones")
  eq(h.settings.opened, cat:GetID(), "opened by slash")
  h.settings.opened = nil
  h.env.ForeverAggro_OnAddonCompartmentClick()
  eq(h.settings.opened, cat:GetID(), "opened from the addon compartment")
end)

test("integration: every control reads the saved value", function()
  local h = panel(nil, { plate = { height = 8 }, meterScale = 1.25, tank = "on", sounds = { warn = "uwu" } })
  eq(h.setting("FOREVERAGGRO_PLATE_HEIGHT"):GetValue(), 8, "slider")
  eq(h.setting("FOREVERAGGRO_METER_SCALE"):GetValue(), 1.25, "scale")
  eq(h.setting("FOREVERAGGRO_TANK"):GetValue(), "on", "dropdown")
  eq(h.setting("FOREVERAGGRO_SOUNDS_WARN"):GetValue(), "uwu", "sound dropdown")
  eq(h.setting("FOREVERAGGRO_PLATES"):GetValue(), true, "checkbox")
end)

test("integration: every dropdown value the panel offers is accepted by the core", function()
  local h = panel()
  local dropdowns = controls(h, "dropdown")
  ok(#dropdowns >= 9, "dropdowns found: " .. #dropdowns)
  for _, d in ipairs(dropdowns) do
    local s = d.data.setting
    local items = d.data.options()
    ok(#items > 0, s.variable .. " has options")
    for _, item in ipairs(items) do
      s:SetValue(item.value)
      eq(s:GetValue(), item.value, s.variable .. " = " .. tostring(item.value))
    end
  end
end)

test("integration: every slider's min, max and a step are accepted by the core", function()
  local h = panel()
  local sliders = controls(h, "slider")
  eq(#sliders, 7, "sliders")
  for _, sl in ipairs(sliders) do
    local s, o = sl.data.setting, sl.data.options
    for _, v in ipairs({ o.min, o.max, o.min + o.step }) do
      s:SetValue(v)
      ok(math.abs(s:GetValue() - v) < 1e-9, s.variable .. " = " .. v .. " (got " .. tostring(s:GetValue()) .. ")")
    end
  end
end)

test("integration: every checkbox toggles the core setting", function()
  local h = panel()
  local boxes = controls(h, "checkbox")
  eq(#boxes, 10, "checkboxes")
  for _, b in ipairs(boxes) do
    local s = b.data.setting
    local before = s:GetValue()
    s:SetValue(not before)
    eq(s:GetValue(), not before, s.variable)
  end
end)

test("integration: panel changes take effect on live frames", function()
  local h = panel()
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.setting("FOREVERAGGRO_PLATE_HEIGHT"):SetValue(10)
  eq(w.bar._h, 10, "plate bar thickness")
  h.setting("FOREVERAGGRO_METER_SCALE"):SetValue(1.5)
  eq(h.meter:GetScale(), 1.5, "meter scale")
  h.setting("FOREVERAGGRO_LOCKED"):SetValue(false)
  ok(h.meter:IsMouseEnabled(), "meter draggable")
end)

test("integration: Listen buttons play the chosen sound even with sounds off; reset and test work", function()
  local h = panel(nil, { sound = false, sounds = { lost = "alarm" } })
  local buttons = controls(h, "button")
  eq(#buttons, 6, "reset + 4 listen + test")
  buttons[4].data.callback() -- the third Listen button: lost
  eq(h.sounds[#h.sounds][1], 12889, "alarm played")

  h.slash("mover")
  h.meter:ClearAllPoints()
  h.meter:SetPoint("TOP", h.env.UIParent, "TOP", 0, 0)
  h.meter._scripts.OnDragStop(h.meter)
  buttons[1].data.callback()
  eq(h.env.ForeverAggroDB.meterPoint, nil, "reset")

  buttons[6].data.callback()
  h.tick()
  eq(#h.meterRows(), 4, "test mode rows")
end)

test("integration: labels follow the language and the sound list includes SharedMedia", function()
  local h = panel()
  local headers = {}
  for _, i in ipairs(h.settingsOfKind("header")) do headers[#headers + 1] = i.data.name end
  eq(table.concat(headers, "|"), "General|Placas de nombre|Medidor del objetivo|Avisos y sonidos", "Spanish headers")

  h.W.libs["LibSharedMedia-3.0"] = {
    List = function() return { "Boop" } end,
    Fetch = function(_, _, name) return "Interface\\AddOns\\X\\" .. name .. ".ogg" end,
  }
  local s = h.setting("FOREVERAGGRO_SOUNDS_AGGRO")
  local found
  for _, d in ipairs(controls(h, "dropdown")) do
    if d.data.setting == s then
      for _, item in ipairs(d.data.options()) do if item.value == "lsm:Boop" then found = true end end
    end
  end
  ok(found, "lsm:Boop offered")
  s:SetValue("lsm:Boop")
  eq(h.env.ForeverAggroDB.sounds.aggro, "lsm:Boop", "accepted")

  local en = panel({ locale = "enUS" })
  eq(en.settingsOfKind("header")[2].data.name, "Nameplates", "English headers")
end)

test("integration: no Settings API means no panel and a chat hint, without errors", function()
  local h = H.new({ settingsApi = false }).boot()
  eq(h.ns.OpenOptions, nil, "no OpenOptions")
  h.chat = {}
  h.slash("opciones")
  contains(h.chat, "no está disponible", "hint")
end)
