-- Shared assertions, colours and fixtures for every tests/spec_*.lua file.
-- Specs run with these names (plus H and test) as globals, see run.lua.
local H, test = ...

local function fail(msg, level) error(msg, (level or 1) + 2) end
local function eq(actual, expected, msg)
  if actual ~= expected then
    fail(string.format("%s: expected %s, got %s", msg or "eq", tostring(expected), tostring(actual)))
  end
end
local function ok(v, msg) if not v then fail(msg or "expected truthy") end end
local function no(v, msg) if v then fail((msg or "expected falsy") .. " (got " .. tostring(v) .. ")") end end
local function color(actual, expected, msg)
  ok(actual, (msg or "color") .. ": no color set")
  for i = 1, 3 do
    if math.abs(actual[i] - expected[i]) > 1e-6 then
      fail(string.format("%s: expected {%s,%s,%s}, got {%s,%s,%s}", msg or "color",
        expected[1], expected[2], expected[3], actual[1], actual[2], actual[3]))
    end
  end
end
local function contains(list, needle, msg)
  for _, s in ipairs(list) do
    if type(s) == "string" and s:find(needle, 1, true) then return end
  end
  fail((msg or "contains") .. ": '" .. needle .. "' not found in:\n  " .. table.concat(list, "\n  "))
end

local RED = { 1.00, 0.10, 0.10 }
local YELLOW = { 1.00, 1.00, 0.47 }
local GREEN = { 0.20, 0.90, 0.30 }
local TANK_YELLOW = { 1.00, 1.00, 0.30 }
local PURPLE = { 0.80, 0.35, 0.95 }
local PET = { 0.45, 0.70, 0.45 }
local GRAY = { 0.6, 0.6, 0.6 }

local function glow(w) return w.glow.edges[1]._vertex end

-- a booted addon, in a party with a tank, with one hostile nameplate
local function grouped(saved)
  local h = H.new().boot(saved)
  h.party({ { name = "Tanky", class = "WARRIOR" } })
  local plate = h.addPlate("nameplate1")
  return h, plate, h.widgetOf(plate)
end

local function role(h)
  h.chat = {}
  h.slash("")
  for _, line in ipairs(h.chat) do
    if line:find("rol:", 1, true) then
      return line:find("tanque", 1, true) and "tank" or "dps"
    end
  end
  fail("no role line in /aggro output")
end

local function partyFight(saved)
  local h = H.new().boot(saved)
  h.party({
    { name = "Tanky", class = "WARRIOR" },
    { name = "Sombra", class = "ROGUE" },
    { name = "Curita", class = "PRIEST" },
  })
  h.target("Jabalí")
  h.setThreat("player", "target", 0, 80)
  h.setThreat("party1", "target", 3, 100, true)
  h.setThreat("party2", "target", 1, 95)
  h.refresh()
  return h
end

return {
  H = H, test = test, fail = fail, eq = eq, ok = ok, no = no, color = color, contains = contains,
  RED = RED, YELLOW = YELLOW, GREEN = GREEN, TANK_YELLOW = TANK_YELLOW, PURPLE = PURPLE, PET = PET, GRAY = GRAY,
  glow = glow, grouped = grouped, role = role, partyFight = partyFight,
}
