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
  eq(#boxes, 13, "checkboxes")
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
  eq(#buttons, 12, "reset + 4 listen + test + 6 profile buttons")
  buttons[4].data.callback() -- the third Listen button: lost
  eq(h.sounds[#h.sounds][1], 12889, "alarm played")

  h.slash("mover")
  h.meter:ClearAllPoints()
  h.meter:SetPoint("TOP", h.env.UIParent, "TOP", 0, 0)
  h.meter._scripts.OnDragStop(h.meter)
  buttons[1].data.callback()
  eq(h.db().meterPoint, nil, "reset")

  buttons[6].data.callback()
  h.tick()
  eq(#h.meterRows(), 4, "test mode rows")
end)

test("integration: labels follow the language and the sound list includes SharedMedia", function()
  local h = panel()
  local headers = {}
  for _, i in ipairs(h.settingsOfKind("header")) do headers[#headers + 1] = i.data.name end
  eq(table.concat(headers, "|"), "General|Placas de nombre|Medidor del objetivo|Avisos y sonidos|Perfiles", "Spanish headers")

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
  eq(h.db().sounds.aggro, "lsm:Boop", "accepted")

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

---------------------------------------------------------------------------
-- v1.2: the real panel against the real profiles
---------------------------------------------------------------------------
local function button(h, text)
  for _, b in ipairs(h.settingsOfKind("button")) do
    if b.data.buttonText == text then return b end
  end
  fail("no button " .. text)
end

local function dropdownValues(h, variable)
  for _, d in ipairs(h.settingsOfKind("dropdown")) do
    if d.data.setting.variable == variable then
      local out = {}
      for _, item in ipairs(d.data.options()) do out[#out + 1] = item.value end
      return out
    end
  end
  fail("no dropdown " .. variable)
end

test("integration v1.2: the active-profile dropdown lists and switches real profiles", function()
  local h = H.new().boot({ dbVersion = 3, chars = {}, profiles = { Default = {}, Big = { meterScale = 2 } } })
  eq(table.concat(dropdownValues(h, "FOREVERAGGRO_PROFILE"), ","), "Default,Big", "listed")
  local s = h.setting("FOREVERAGGRO_PROFILE")
  eq(s:GetValue(), "Default", "current")
  s:SetValue("Big")
  eq(h.ns.Profiles.Current(), "Big", "switched")
  eq(h.meter:GetScale(), 2, "applied")
  eq(h.setting("FOREVERAGGRO_METER_SCALE"):GetValue(), 2, "other controls read the new profile")
end)

test("integration v1.2: New, Copy, Reset and Delete drive the real profiles through popups", function()
  local h = H.new().boot()
  h.ns.Set("plates", false)
  button(h, "Perfil nuevo").data.callback()
  h.popupAccept("FOREVERAGGRO_PROFILE_NEW", "Banda")
  eq(h.ns.Profiles.Current(), "Banda", "created")
  eq(h.ns.Get("plates"), true, "defaults")

  h.ns.Profiles.Use("Default")
  button(h, "Copiar el perfil activo").data.callback()
  h.popupAccept("FOREVERAGGRO_PROFILE_COPY", "Copia")
  eq(h.ns.Get("plates"), false, "copied")

  button(h, "Restablecer el perfil activo").data.callback()
  h.popupCancel("FOREVERAGGRO_PROFILE_RESET")
  eq(h.ns.Get("plates"), false, "cancel keeps")
  button(h, "Restablecer el perfil activo").data.callback()
  h.popupAccept("FOREVERAGGRO_PROFILE_RESET")
  eq(h.ns.Get("plates"), true, "reset")

  button(h, "Borrar el perfil activo").data.callback()
  h.popupAccept("FOREVERAGGRO_PROFILE_DELETE")
  eq(h.ns.Profiles.Current(), "Default", "deleted, back to Default")
  eq(table.concat(h.ns.Profiles.List(), ","), "Default,Banda", "Copia gone")
end)

test("integration v1.2: profile errors are printed in the player's language", function()
  local h = H.new().boot()
  h.chat = {}
  button(h, "Perfil nuevo").data.callback()
  h.popupAccept("FOREVERAGGRO_PROFILE_NEW", "default")
  contains(h.chat, "El perfil no ha cambiado: ya existe un perfil con ese nombre", "exists")
  h.chat = {}
  button(h, "Borrar el perfil activo").data.callback()
  h.popupAccept("FOREVERAGGRO_PROFILE_DELETE")
  contains(h.chat, "el perfil Default no se puede borrar", "Default protected")
end)

test("integration v1.2: export and import popups round-trip through the real backend", function()
  local h = H.new().boot()
  h.ns.Profiles.Create("Tanque", false)
  h.ns.Set("lead", false)
  h.ns.Set("meterShow", "combat")
  button(h, "Exportar perfil").data.callback()
  local exported = h.popups.FOREVERAGGRO_PROFILE_EXPORT.editBox:GetText()
  eq(exported, h.ns.Profiles.Export(), "prefilled with the real export")
  ok(h.popups.FOREVERAGGRO_PROFILE_EXPORT.editBox._highlighted, "highlighted")

  h.chat = {}
  button(h, "Importar perfil").data.callback()
  h.popupAccept("FOREVERAGGRO_PROFILE_IMPORT", exported)
  contains(h.chat, "Perfil importado como \"Tanque 2\".", "imported")
  eq(h.ns.Profiles.Current(), "Tanque 2", "switched")
  eq(h.ns.Get("lead"), false, "lead")
  eq(h.ns.Get("meterShow"), "combat", "meterShow")

  h.chat = {}
  button(h, "Importar perfil").data.callback()
  h.popupAccept("FOREVERAGGRO_PROFILE_IMPORT", "hola")
  contains(h.chat, "esto no es un perfil de ForeverAggro", "bad text")
end)

test("integration v1.2: role profile dropdowns map (don't switch) to nil and drive automatic switching", function()
  local h = H.new()
  h.W.units.player.class = "WARRIOR"
  h.W.form = 17
  h.boot({ dbVersion = 3, chars = {}, profiles = { Default = {}, Tank = { plates = false } } })
  local values = dropdownValues(h, "FOREVERAGGRO_PROFILE_TANK")
  eq(values[1], "", "(don't switch) first")
  h.setting("FOREVERAGGRO_PROFILE_TANK"):SetValue("Tank")
  eq(h.ns.Profiles.GetRoleProfile("tank"), "Tank", "stored")
  h.W.form = 18
  h.fire("UPDATE_SHAPESHIFT_FORM")
  h.tick()
  eq(h.ns.Profiles.Current(), "Tank", "switched on stance")
  h.setting("FOREVERAGGRO_PROFILE_TANK"):SetValue("")
  eq(h.ns.Profiles.GetRoleProfile("tank"), nil, "cleared")
  eq(h.setting("FOREVERAGGRO_PROFILE_TANK"):GetValue(), "", "reads back as empty")
end)

test("integration v1.2: the wizard, diag and options coexist on the same slash command", function()
  local h = H.new().boot()
  ok(h.env.ForeverAggroWizard and h.env.ForeverAggroWizard:IsShown(), "wizard opened on first run")
  h.ns.CloseWizard()
  h.chat = {}
  h.slash("diag")
  contains(h.chat, "Diagnóstico", "diag")
  h.slash("opciones")
  ok(h.settings.opened, "options")
  h.slash("asistente")
  ok(h.env.ForeverAggroWizard:IsShown(), "wizard reopened")
end)