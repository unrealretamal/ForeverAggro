-- v1.1: settings API and migration, languages, plate layout, 0 % in combat, gradient, sounds, meter size.

local function lastSound(h) return h.sounds[#h.sounds] end

local function point(f, i)
  local p = f._points[i or 1]
  return p and p[1], p and p[2], p and p[3], p and p[4], p and p[5]
end

-- a party, one hostile plate, in combat, with the given threat entry on that plate
local function fighting(saved, status, pct)
  local h, plate, w = grouped(saved)
  h.fire("PLAYER_REGEN_DISABLED")
  h.setThreat("player", "nameplate1", status, pct)
  h.refresh()
  return h, plate, w
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
test("v11 settings: a v1.0 save keeps its values and gains every new default", function()
  local h = H.new().boot({ plates = false, maxRows = 3, sound = false, tank = "on", meterPoint = { "TOP", "TOP", 1, 2 } })
  local db = h.env.ForeverAggroDB
  eq(db.plates, false, "plates kept")
  eq(db.maxRows, 3, "maxRows kept")
  eq(db.sound, false, "sound kept")
  eq(db.tank, "on", "tank kept")
  eq(db.meterPoint[1], "TOP", "meterPoint kept")
  eq(db.zeroInCombat, true, "zeroInCombat default")
  eq(db.plate.position, "BELOW", "plate.position default")
  eq(db.plate.height, 5, "plate.height default")
  eq(db.sounds.aggro, "raidwarning", "sounds.aggro default")
  eq(db.sounds.slip, "raidwarning", "sounds.slip default")
  eq(db.locale, "auto", "locale default")
  eq(db.dbVersion, 2, "dbVersion")
end)

test("v11 settings: invalid saved values are repaired to defaults", function()
  local h = H.new().boot({
    tank = "siempre", maxRows = 99, meterScale = 9, locale = "xxXX", soundChannel = "Loud",
    plate = { height = 50, text = "TOP" }, sounds = { aggro = "nope", warn = "uwu" },
  })
  local db = h.env.ForeverAggroDB
  eq(db.tank, "auto", "tank")
  eq(db.maxRows, 6, "maxRows")
  eq(db.meterScale, 1, "meterScale")
  eq(db.locale, "auto", "locale")
  eq(db.soundChannel, "Master", "soundChannel")
  eq(db.plate.height, 5, "plate.height")
  eq(db.plate.text, "LEFT", "plate.text")
  eq(db.plate.position, "BELOW", "missing nested key filled")
  eq(db.sounds.aggro, "raidwarning", "unknown sound")
  eq(db.sounds.warn, "uwu", "valid sound kept")
end)

test("v11 settings: ns.Set validates, clamps nothing silently and applies", function()
  local h = H.new().boot()
  local ns = h.ns
  eq(ns.Set("tank", "on"), "on", "valid enum")
  eq(ns.Set("tank", "always"), nil, "invalid enum")
  eq(ns.Get("tank"), "on", "unchanged after invalid")
  eq(ns.Set("maxRows", 4.9), 4, "integer floored")
  eq(ns.Set("maxRows", 0), nil, "below range")
  eq(ns.Set("plate.height", 13), nil, "above range")
  eq(ns.Set("plate.height", 8), 8, "nested number")
  eq(ns.Get("plate.height"), 8, "nested get")
  eq(ns.Set("plates", "yes"), nil, "bool needs a boolean")
  eq(ns.Set("unknown.path", 1), nil, "unknown path")
  eq(ns.Set("locale", "deDE"), "deDE", "known locale")
  eq(ns.Set("locale", "klingon"), nil, "unknown locale")
end)

test("v11 settings: ns.Get before ADDON_LOADED returns the defaults", function()
  local h = H.new().load()
  eq(h.ns.Get("plate.text"), "LEFT", "nested default")
  eq(h.ns.Get("meter"), true, "flat default")
  eq(h.ns.Set("meter", false), nil, "Set before load is refused")
end)

test("v11 settings: version comes from the toc, packager tokens become dev", function()
  local h = H.new().boot()
  eq(h.ns.VERSION, "1.1.0", "toc version")
  local d = H.new()
  d.W.version = "@project-version@"
  d.boot()
  eq(d.ns.VERSION, "dev", "unreplaced token")
end)

---------------------------------------------------------------------------
-- Languages
---------------------------------------------------------------------------
test("v11 locale: automatic follows the game client", function()
  local h = H.new({ locale = "enUS" }).boot()
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  h.addPlate("nameplate1")
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  eq(h.alertText(), "YOU HAVE AGGRO!", "English alert")
  eq(h.ns.ActiveLocale(), "enUS", "active")
end)

test("v11 locale: a chosen language overrides the client and applies at once", function()
  local h = H.new({ locale = "esES" }).boot()
  h.ns.Set("locale", "enUS")
  h.chat = {}
  h.slash("")
  contains(h.chat, "role:", "English status line")
  contains(h.chat, "Commands:", "English help")
  h.ns.Set("locale", "auto")
  h.chat = {}
  h.slash("")
  contains(h.chat, "rol:", "back to the client's Spanish")
end)

test("v11 locale: enGB and unknown clients use English", function()
  eq(H.new({ locale = "enGB" }).boot().ns.ActiveLocale(), "enUS", "enGB")
  eq(H.new({ locale = "xxXX" }).boot().ns.ActiveLocale(), "enUS", "unknown")
end)

test("v11 locale: missing keys fall back to Spanish for esMX, then English, then the key", function()
  local h = H.new({ locale = "esMX" }).boot()
  h.ns.locales.esMX = { METER_TITLE = "Amenaza" }
  eq(h.ns.L.METER_TITLE, "Amenaza", "own key")
  eq(h.ns.L.ALERT_AGGRO, "¡TIENES AGGRO!", "esES fallback")
  h.ns.Set("locale", "deDE")
  h.ns.locales.deDE = { ALERT_AGGRO = "AGGRO!" }
  eq(h.ns.L.ALERT_AGGRO, "AGGRO!", "own key")
  eq(h.ns.L.METER_DRAG, "ForeverAggro: drag me", "English fallback")
  eq(h.ns.L.NOT_A_KEY, "NOT_A_KEY", "key fallback")
end)

test("v11 locale: ns.L is read-only and every locale code is listed once", function()
  local h = H.new().boot()
  local okWrite = pcall(function() h.ns.L.ALERT_AGGRO = "x" end)
  no(okWrite, "write must fail")
  local seen = {}
  for _, l in ipairs(h.ns.LOCALES) do
    no(seen[l.code], "duplicate " .. l.code)
    seen[l.code] = true
    ok(h.ns.locales[l.code], "registered " .. l.code)
  end
  eq(#h.ns.LOCALES, 11, "client locales")
end)

---------------------------------------------------------------------------
-- Plate layout
---------------------------------------------------------------------------
test("v11 layout: default bar sits under the health bar, % on the left", function()
  local _, _, w = grouped()
  local p, rel, rp, x, y = point(w.bar, 1)
  eq(p, "TOPLEFT", "point"); eq(rel, w, "relative"); eq(rp, "BOTTOMLEFT", "relPoint")
  eq(x, 0, "x"); eq(y, -3, "y")
  eq(w.bar._h, 5, "height")
  p, rel, rp = point(w.text, 1)
  eq(p, "RIGHT", "text point"); eq(rp, "LEFT", "text relPoint")
  eq(w.text._font[2], 10, "text size")
end)

test("v11 layout: above the bar with offsets, thickness and size, applied to live widgets", function()
  local h, _, w = grouped()
  h.ns.Set("plate.position", "ABOVE")
  h.ns.Set("plate.x", 4)
  h.ns.Set("plate.y", -2)
  h.ns.Set("plate.height", 9)
  h.ns.Set("plate.textSize", 14)
  local p, rel, rp, x, y = point(w.bar, 1)
  eq(p, "BOTTOMLEFT", "point"); eq(rel, w, "relative"); eq(rp, "TOPLEFT", "relPoint")
  eq(x, 4, "x"); eq(y, 1, "y = 3 + offset")
  eq(#w.bar._points, 2, "old anchors cleared")
  eq(w.bar._h, 9, "height")
  eq(w.text._font[2], 14, "text size")
end)

test("v11 layout: % to the right, inside the bar, or hidden", function()
  local h, _, w = grouped()
  h.ns.Set("plate.text", "RIGHT")
  local p, rel, rp = point(w.text, 1)
  eq(p, "LEFT", "right: point"); eq(rp, "RIGHT", "right: relPoint"); eq(rel, w, "right: rel")
  ok(w.text:IsShown(), "shown")
  h.ns.Set("plate.text", "INSIDE")
  p, rel = point(w.text, 1)
  eq(p, "CENTER", "inside"); eq(rel, w.bar, "inside the bar")
  h.ns.Set("plate.text", "NONE")
  no(w.text:IsShown(), "hidden")
end)

test("v11 layout: a recycled plate picks up the current layout", function()
  local h, plate = grouped()
  h.removePlate("nameplate1")
  h.ns.Set("plate.height", 11)
  h.W.plates.nameplate2 = plate
  plate.namePlateUnitToken = "nameplate2"
  h.W.units.nameplate2 = { name = "Lobo", hostile = true }
  h.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
  eq(h.widgetOf(plate).bar._h, 11, "height")
end)

test("v11 layout: border off hides the glow and its pulse, the bar keeps its colour", function()
  local h, _, w = grouped({ border = false })
  h.setThreat("player", "nameplate1", 1, 96)
  h.refresh()
  ok(w:IsShown(), "widget shown")
  no(w.glow:IsShown(), "glow hidden")
  no(w.pulse:IsPlaying(), "no pulse")
  color(w.bar._barColor, YELLOW, "bar colour")
  h.slash("borde")
  ok(w.glow:IsShown(), "back on")
  ok(w.pulse:IsPlaying(), "pulse back")
end)

---------------------------------------------------------------------------
-- 0 % on enemies without threat
---------------------------------------------------------------------------
test("v11 zero: in combat an untouched enemy shows a grey 0% bar without border", function()
  local _, _, w = fighting(nil, nil, nil)
  ok(w:IsShown(), "shown")
  eq(w.bar:GetValue(), 0, "value")
  eq(w.text:GetText(), "0%", "text")
  color(w.bar._barColor, { 0.55, 0.55, 0.55 }, "grey bar")
  no(w.glow:IsShown(), "no border")
end)

test("v11 zero: hidden out of combat and again when combat ends", function()
  local h, _, w = grouped()
  h.refresh()
  no(w:IsShown(), "out of combat")
  h.fire("PLAYER_REGEN_DISABLED")
  h.tick()
  ok(w:IsShown(), "in combat")
  h.fire("PLAYER_REGEN_ENABLED")
  h.tick()
  no(w:IsShown(), "after combat")
end)

test("v11 zero: the option, friendly plates, dead mobs and solo play all hide it", function()
  local h, _, w = fighting({ zeroInCombat = false }, nil, nil)
  no(w:IsShown(), "option off")

  h, _, w = fighting(nil, nil, nil)
  h.W.units.nameplate1.hostile = false
  h.refresh()
  no(w:IsShown(), "friendly")

  h.W.units.nameplate1.hostile = true
  h.W.units.nameplate1.dead = true
  h.refresh()
  no(w:IsShown(), "dead")

  h = H.new().boot()
  w = h.widgetOf(h.addPlate("nameplate1"))
  h.fire("PLAYER_REGEN_DISABLED")
  h.tick()
  no(w:IsShown(), "solo without pet")
end)

test("v11 zero: a secret attackable answer still shows 0%", function()
  local h, _, w = grouped()
  h.W.units.nameplate1.hostile = H.secret()
  h.fire("PLAYER_REGEN_DISABLED")
  h.tick()
  ok(w:IsShown(), "shown")
  eq(w.text:GetText(), "0%", "text")
end)

test("v11 zero: when the mob starts hating you the bar switches to threat colours", function()
  local h, _, w = fighting(nil, nil, nil)
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  color(w.bar._barColor, RED, "red")
  ok(w.glow:IsShown(), "border")
  eq(h.alertText(), "¡TIENES AGGRO!", "first aggro still alerts")
end)

test("v11 zero: a tank's mob dying or resetting mid-fight raises no false alert", function()
  local h, _, w = fighting({ tank = "on" }, 3, 100)
  h.setThreat("player", "nameplate1", nil, nil)
  h.refresh()
  ok(w:IsShown(), "0% bar while still in combat")
  no(h.alert:IsShown(), "no AGGRO LOST")
  eq(#h.sounds, 0, "no sound")
end)

---------------------------------------------------------------------------
-- Gradient
---------------------------------------------------------------------------
test("v11 gradient: green at 0, yellow at 50, red at 100; the border keeps status colours", function()
  local h, _, w = grouped({ gradient = true })
  h.setThreat("player", "nameplate1", 0, 0)
  h.refresh()
  color(w.bar._barColor, { 0, 1, 0.1 }, "0%")
  h.setThreat("player", "nameplate1", 0, 50)
  h.refresh()
  color(w.bar._barColor, { 1, 1, 0.1 }, "50%")
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  color(w.bar._barColor, { 1, 0, 0.1 }, "100%")
  color(glow(w), RED, "border")
  h.setThreat("player", "nameplate1", 3, 130)
  h.refresh()
  color(w.bar._barColor, { 1, 0, 0.1 }, "over 100% is clamped")
end)

test("v11 gradient: secret percentages stay purple without arithmetic", function()
  local h, _, w = grouped({ gradient = true })
  h.setThreat("player", "nameplate1", H.secret(), H.secret())
  h.refresh()
  color(w.bar._barColor, PURPLE, "purple")
end)

---------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------
test("v11 sound: each alert plays its own sound; None mutes only that alert", function()
  local h = grouped({ sounds = { aggro = "readycheck", warn = "none" } })
  h.setThreat("player", "nameplate1", 1, 96)
  h.refresh()
  eq(h.alertText(), "¡Cuidado, casi pillas aggro!", "warn text shown")
  eq(#h.sounds, 0, "warn muted")
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  eq(#h.sounds, 1, "aggro sound")
  eq(lastSound(h)[1], 8960, "ready check id")
end)

test("v11 sound: tank alerts use the lost and slip sounds", function()
  local h = grouped({ tank = "on", sounds = { slip = "alarm", lost = "bosswhisper" } })
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  h.setThreat("player", "nameplate1", 2, 100)
  h.refresh()
  eq(lastSound(h)[1], 12889, "slip: alarm clock")
  h.advance(3)
  h.setThreat("player", "nameplate1", 0, 70)
  h.refresh()
  eq(lastSound(h)[1], 11274, "lost: boss whisper")
end)

test("v11 sound: the master switch silences every alert and restores their choices", function()
  local h = grouped({ sounds = { aggro = "readycheck" } })
  h.slash("sonido")
  eq(h.env.ForeverAggroDB.sound, false, "off")
  h.setThreat("player", "nameplate1", 3, 100)
  h.refresh()
  ok(h.alert:IsShown(), "text still shown")
  eq(#h.sounds, 0, "silent")
  eq(h.ns.PlayAlertSound("warn"), false, "warn silent too")
  h.ns.Set("sound", true)
  eq(h.env.ForeverAggroDB.sounds.aggro, "readycheck", "choice kept")
  h.ns.PlayAlertSound("aggro")
  eq(lastSound(h)[1], 8960, "choice restored")
end)

test("v11 sound: Listen plays even when sounds are off", function()
  local h = H.new().boot({ sound = false })
  ok(h.ns.PreviewSound("alarm"), "played")
  eq(lastSound(h)[1], 12889, "alarm id")
  no(h.ns.PreviewSound("none"), "none plays nothing")
end)

test("v11 sound: the channel setting is used", function()
  local h = H.new().boot({ soundChannel = "SFX" })
  h.ns.PreviewSound("raidwarning")
  eq(lastSound(h)[2], "SFX", "channel")
  h.ns.Set("soundChannel", "Dialog")
  h.ns.PreviewSound("uwu")
  eq(lastSound(h)[2], "Dialog", "file channel")
end)

test("v11 sound: the uwu file plays from Media, a missing file falls back to the raid warning", function()
  local h = H.new().boot()
  h.ns.PreviewSound("uwu")
  local s = lastSound(h)
  ok(s.file, "played as a file")
  ok(s[1]:find("ForeverAggro\\Media\\uwu.ogg", 1, true), "path " .. tostring(s[1]))
  h.W.missingFiles[s[1]] = true
  h.ns.PreviewSound("uwu")
  eq(lastSound(h)[1], 8959, "fallback to raid warning")
end)

test("v11 sound: unknown keys are rejected and a broken kit still makes a sound", function()
  local h = H.new().boot()
  eq(h.ns.Set("sounds.aggro", "boom"), nil, "rejected")
  h.env.SOUNDKIT.READY_CHECK = nil
  h.ns.PreviewSound("readycheck")
  eq(lastSound(h)[1], 8959, "fallback")
end)

test("v11 sound: LibSharedMedia sounds are listed, selectable and played", function()
  local h = H.new().boot()
  h.W.libs["LibSharedMedia-3.0"] = {
    List = function(_, kind) eq(kind, "sound", "kind"); return { "None", "Boop" } end,
    Fetch = function(_, kind, name) return "Interface\\AddOns\\Other\\" .. name .. ".ogg" end,
  }
  local opts, keys = h.ns.SoundOptions(), {}
  for _, o in ipairs(opts) do keys[o.key] = o.label end
  ok(keys["lsm:Boop"], "Boop listed")
  no(keys["lsm:None"], "LSM None skipped")
  eq(keys.none, "Ninguno", "localized built-in label")
  eq(keys.uwu, "uwu onii-chan", "uwu listed")
  eq(opts[1].key, "none", "None first")
  eq(h.ns.Set("sounds.aggro", "lsm:Boop"), "lsm:Boop", "selectable")
  h.ns.PlayAlertSound("aggro")
  eq(lastSound(h)[1], "Interface\\AddOns\\Other\\Boop.ogg", "played")
end)

test("v11 sound: SoundOptions works without LibStub", function()
  local h = H.new().boot()
  h.env.LibStub = nil
  eq(#h.ns.SoundOptions(), 6, "built-in sounds only")
end)

---------------------------------------------------------------------------
-- Meter and slash commands
---------------------------------------------------------------------------
test("v11 meter: scale and width load from the save and apply when changed", function()
  local h = H.new().boot({ meterScale = 1.5, meterWidth = 300 })
  eq(h.meter:GetScale(), 1.5, "scale on load")
  eq(h.meter._w, 300, "width on load")
  h.ns.Set("meterScale", 0.75)
  h.ns.Set("meterWidth", 180)
  eq(h.meter:GetScale(), 0.75, "scale")
  eq(h.meter._w, 180, "width")
  eq(h.ns.Set("meterWidth", 50), nil, "too narrow")
end)

test("v11 meter: locking through ns.Set toggles the mouse", function()
  local h = H.new().boot()
  h.ns.Set("locked", false)
  ok(h.meter:IsMouseEnabled(), "unlocked")
  h.ns.Set("locked", true)
  no(h.meter:IsMouseEnabled(), "locked")
end)

test("v11 slash: /aggro opciones opens the panel or explains it is missing", function()
  local h = H.new({ settingsApi = false }).boot()
  h.chat = {}
  h.slash("opciones")
  contains(h.chat, "no está disponible", "message")
  local opened = 0
  h.ns.OpenOptions = function() opened = opened + 1 end
  h.slash("options")
  h.slash("config")
  eq(opened, 2, "opened")
end)

test("v11 slash: new toggles for 0%, gradient and border", function()
  local h = H.new().boot()
  h.slash("cero")
  eq(h.env.ForeverAggroDB.zeroInCombat, false, "zero")
  h.slash("degradado")
  eq(h.env.ForeverAggroDB.gradient, true, "gradient")
  h.slash("border")
  eq(h.env.ForeverAggroDB.border, false, "border")
end)

test("v11 slash: the status lists the new options and the localized mode", function()
  local h = H.new().boot({ tank = "off" })
  h.chat = {}
  h.slash("")
  contains(h.chat, "Mostrar 0% en enemigos sin amenaza", "zero line")
  contains(h.chat, "(modo off)", "mode")
end)

test("v11 test mode: fake rows are localized", function()
  local h = H.new({ locale = "enUS" }).boot()
  h.slash("test")
  eq(h.meter.title:GetText(), "Aggro: Test Boar", "title")
  eq(h.meterRows()[1].name:GetText(), "|cffFFD700»|r Tank", "tank row")
end)

---------------------------------------------------------------------------
-- Fonts for other alphabets
---------------------------------------------------------------------------
test("v11 fonts: picking Korean on an English client switches every text to the Korean game font", function()
  local h = H.new({ locale = "enUS" }).boot()
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  local w = h.widgetOf(h.addPlate("nameplate1"))
  h.slash("test")
  local row = h.meterRows()[1]
  eq(h.alert.text._font[1], "Fonts\\FRIZQT__.TTF", "English font first")
  h.ns.Set("locale", "koKR")
  eq(h.alert.text._font[1], "Fonts\\2002.TTF", "alert")
  eq(h.alert.text._font[2], 30, "alert size kept")
  eq(h.meter.title._font[1], "Fonts\\2002.TTF", "meter title")
  eq(row.name._font[1], "Fonts\\2002.TTF", "meter row")
  eq(w.text._font[1], "Fonts\\2002.TTF", "plate %")
  h.ns.Set("plate.textSize", 15)
  eq(w.text._font[1], "Fonts\\2002.TTF", "font kept on resize")
  eq(w.text._font[2], 15, "new size")
  h.ns.Set("locale", "auto")
  eq(h.alert.text._font[1], "Fonts\\FRIZQT__.TTF", "back to English")
end)

test("v11 fonts: the client's own language keeps the standard font", function()
  local h = H.new({ locale = "zhCN" }).boot()
  eq(h.alert.text._font[1], "Fonts\\FRIZQT__.TTF", "standard font on a Chinese client")
  local r = H.new({ locale = "enUS" }).boot()
  r.ns.Set("locale", "ruRU")
  eq(r.alert.text._font[1], "Fonts\\FRIZQT___CYR.TTF", "Cyrillic font")
  r.ns.Set("locale", "deDE")
  eq(r.alert.text._font[1], "Fonts\\FRIZQT__.TTF", "Latin languages use the standard font")
end)

test("v11 fonts: a missing alphabet font falls back to the standard font", function()
  local h = H.new({ locale = "enUS" })
  h.W.missingFonts = { ["Fonts\\blei00d.TTF"] = true }
  h.boot()
  h.ns.Set("locale", "zhTW")
  eq(h.alert.text._font[1], "Fonts\\FRIZQT__.TTF", "fallback")
end)
