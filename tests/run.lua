-- ForeverAggro test runner. Run with Lua 5.1 (the game's version) from the repo root:
--   lua5.1 tests/run.lua            all tests/spec_*.lua files
--   lua5.1 tests/run.lua spec_core  only the named spec files
-- FOREVERAGGRO_ROOT points at another copy of the addon (used for mutation checks).
-- WoW only loads the files listed in ForeverAggro.toc, so this folder never reaches the game.

local dir = (arg and arg[0] or ""):match("^(.*[/\\])") or "./"
local H = dofile(dir .. "harness.lua")
H.ROOT = os.getenv("FOREVERAGGRO_ROOT") or (dir .. "../")

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn, file = H.currentSpec } end

local shared = assert(loadfile(dir .. "lib.lua"))
local helpers = shared(H, test)

local function listSpecs()
  local names = {}
  local windows = package.config:sub(1, 1) == "\\"
  local cmd = windows and ('dir /b "' .. dir:gsub("/", "\\") .. '" 2>nul') or ('ls "' .. dir .. '" 2>/dev/null')
  local p = io.popen(cmd)
  local out = p and p:read("*a") or ""
  if p then p:close() end
  for name in out:gmatch("(spec_[%w_]+)%.lua") do names[#names + 1] = name end
  table.sort(names)
  return names
end

local specs = {}
for i = 1, #(arg or {}) do specs[#specs + 1] = (arg[i]:gsub("%.lua$", ""):gsub("^.*[/\\]", "")) end
if #specs == 0 then specs = listSpecs() end
assert(#specs > 0, "no tests/spec_*.lua files found")

for _, name in ipairs(specs) do
  local chunk = assert(loadfile(dir .. name .. ".lua"))
  local env = setmetatable({}, { __index = function(_, k)
    local v = helpers[k]
    if v ~= nil then return v end
    return _G[k]
  end })
  setfenv(chunk, env)
  H.currentSpec = name
  chunk()
end

local passed, failed = 0, {}
for _, t in ipairs(tests) do
  local okRun, err = pcall(t.fn)
  if okRun then
    passed = passed + 1
  else
    failed[#failed + 1] = { t.file .. " > " .. t.name, err }
  end
end

for _, f in ipairs(failed) do
  print("FAIL  " .. f[1] .. "\n      " .. tostring(f[2]))
end
print(string.format("\n%d passed, %d failed, %d total (%s)", passed, #failed, #tests, table.concat(specs, ", ")))
os.exit(#failed == 0 and 0 or 1)
