-- The whole mod against a game that answers nonsense: lua.exe Tests/chaos.lua [seed]. Any Lua error in the mod is a failure.
package.path = "mod/HogwartsLegacyAccess/Scripts/?.lua;" .. package.path
local seed = tonumber(arg[1]) or 1
math.randomseed(seed)
local logs, out = {}, print
local watched, pressed = {}, {}
print = function(s) logs[#logs + 1] = tostring(s) end
package.preload["hla_bridge"] = function() return { speak = function(t) assert(type(t) == "string") end,
  play = function(n, pan, vol, pitch) assert(type(n) == "string") for _, v in pairs({ pan, vol, pitch }) do assert(type(v) == "number" and v == v) end return true end,
  status = function() return "ok" end, watch = function(k) assert(type(k) == "number") watched[#watched + 1] = k end, key = function() return table.remove(pressed, 1) or 0 end, focused = function() return true end, pad = function() return 2, 5 end, padkeep = function(b) assert(type(b) == "number") end, padtap = function(b) assert(type(b) == "number") end, block = function() return true end } end
local thing
local function word() return ({ "", "None", "Accio", "{Protego}", "Door", "x_1" })[math.random(6)] end
local types = dofile("Tests/types.lua")
-- Class names the mod knows, so that its special cases are reached.
local pool = {}
for _, m in ipairs({ "parts", "puzzles", "screens", "buttons", "things", "rooms", "menus", "travel", "spellmenu", "events", "places", "scenes" }) do
  local f = io.open("mod/HogwartsLegacyAccess/Scripts/" .. m .. ".lua")
  for c in f:read("a"):gmatch('"?([%w_]+_C)[%s"]') do pool[#pool + 1] = c end
  f:close()
end
local function className() return pool[math.random(#pool)] end
-- A null object of UE4SS: it can be asked IsValid, everything else would crash the game.
local null = setmetatable({}, { __index = function(_, k)
  if k == "IsValid" then return function() return false end end
  if type(k) == "number" then return nil end
  error("null object used: " .. tostring(k), 2)
end })
-- field: numbers, truth values and texts of an object always exist; results of calls can be missing.
local function any(kind, field)
  if math.random(8) == 1 and kind ~= "number" then
    if not kind or kind == "object" then return null end
    if not field then return nil end
  end
  if kind == "number" then return math.random(4) == 1 and math.random() * 400 or math.random(0, 12) end
  if kind == "bool" then return math.random(2) == 1 end
  if kind == "text" then return math.random(2) == 1 and word() or { ToString = word } end
  local each = kind and kind:match("^array (.*)")
  if each then local l = {}
    for i = 1, math.random(0, 3) do l[i] = any(each) or thing() end
    l.ForEach = function(_, f) for i, v in ipairs(l) do f(i, { get = function() return v end }) end end
    return l
  end
  return thing()
end
local kinds = { "number", "bool", "text", "object" }
-- A name the dump does not know keeps one kind for the whole run.
local guessed = {}
local function kindOf(k)
  if types[k] then return types[k] end
  guessed[k] = guessed[k] or kinds[math.random(#kinds)]
  return guessed[k]
end
local BASE = {
  IsValid = function() return true end, ToString = word, GetFName = function() return { ToString = word } end,
  ForEach = function(_, f) for i = 1, math.random(0, 3) do f(i, { get = thing }) end end,
}
-- Every field can also be called: Lua code of the mod decides which one it is.
thing = function()
  local id, class = math.random(40), className()
  return setmetatable({}, {
    __index = function(_, k)
      if k == "GetClass" then return function() return setmetatable({ GetFName = function() return { ToString = function() return class end } end }, { __index = thing() }) end end
      if BASE[k] then return BASE[k] end
      if type(k) == "number" then return nil end
      if k == "GetChildrenCount" then return function() return math.random(3) == 1 and 2 or 0 end end  -- a tree that ends
      if k == "GetAddress" then return function() return id end end
      if k == "X" or k == "Y" or k == "Z" or k == "Yaw" or k == "Pitch" then return math.random(-900, 900) end
      if type(k) == "string" and (k:match("^Get[A-Z]") or k:match("^Set[A-Z]") or k:match("^Is[A-Z]") or k:match("^In[A-Z]") or k:match("^Can[A-Z]") or k:match("^K2_") or k:match("^PhoenixT") or k:match("^Replace") or k:match("^BP_") or k:match("^Has[A-Z]") or k == "Get" or k == "LineTraceSingle" or k == "GatherMenuReaderStrings") and types[k] ~= "object" or k == "Get" or k == "K2_GetActorLocation" or not types[k] and type(k) == "string" and k:match("^Get") then
        return function(_, ...)
          for _, a in ipairs({ ... }) do
            if type(a) == "table" and getmetatable(a) == nil and next(a) == nil and math.random(3) > 1 then for i = 1, math.random(0, 3) do a[i] = thing() end end
          end
          if k:match("Location$") or k:match("Rotation$") then return thing() end
          return any(types[k] or "object")
        end
      end
      if k == "Broadcast" or k:match("^Call") then return function() end end
      if k:match("^On[A-Z]") then return thing() end
      return any(kindOf(k), true)
    end })
end
local now = 0
os.clock = function() now = now + 0.01 return now end
local realTime = os.time; os.time = function(t) return t and realTime(t) or math.floor(now) end
StaticFindObject = function() return math.random(10) > 1 and thing() or nil end
FindFirstOf = function() return math.random(10) > 1 and thing() or nil end
FindAllOf = function() local t = {} for i = 1, math.random(0, 3) do t[i] = thing() end return t end
FName, FText = function(s) return s end, function(s) return s end
local delayed, loops = {}, {}
ExecuteInGameThreadWithDelay = function(_, f) delayed[#delayed + 1] = f end
ExecuteInGameThread = function(f) f() end
LoopInGameThreadWithDelay = function(_, f) loops[#loops + 1] = f end
RegisterHook = function() end
LoadAsset = function() return thing() end
Key = setmetatable({}, { __index = function(t, k) local n = 0 for _ in pairs(t) do n = n + 1 end t[k] = n + 1 return n + 1 end })
-- A misspelled name must not pass as nil.
-- Faults inside protected calls are noted too: they hide a feature that never works.
local hidden = {}
local function note(text)
  for level = 3, 9 do
    local i = debug.getinfo(level, "Sl")
    if i and i.source:find("Scripts/", 1, true) then hidden[text .. " at " .. i.short_src:match("[^/]*$") .. ":" .. i.currentline] = true return end
  end
end
setmetatable(_G, { __index = function(_, k) note("ERROR unknown global " .. tostring(k)) error("unknown global " .. tostring(k), 2) end })
local realPcall = pcall
pcall = function(f, ...)
  local r = table.pack(realPcall(f, ...))
  if not r[1] and tostring(r[2]):find("Scripts/", 1, true) then hidden["PROTECTED " .. tostring(r[2]):gsub("^.*Scripts/", "")] = true end
  return table.unpack(r, 1, r.n)
end
local lines = arg[3] and {} or nil
if lines then debug.sethook(function(_, l) local i = debug.getinfo(2, "S").source if i:find("Scripts/", 1, true) then lines[i:match("[^/]*$") .. ":" .. l] = true end end, "l") end
dofile("mod/HogwartsLegacyAccess/Scripts/main.lua")
local Game = require("game")
local World = require("world")
local sort = World.of
World.of = function(name) sort(name) local t = {} for i = 1, math.random(0, 2) do t[i] = thing() end return t end
local bad, argKind = {}, {}
local function check()
  for _, l in ipairs(logs) do if l:find("ERROR", 1, true) and not l:find("ERROR hook", 1, true) then bad[l:match("ERROR.*")] = true end end
  logs = {}
  for k in pairs(Game.errors) do Game.errors[k] = nil end
end
for round = 1, tonumber(arg[2]) or 300 do
  for i = 1, 8 do pressed[i] = watched[math.random(#watched)] + (math.random(4) == 1 and 1000 or 0) if math.random(3) == 1 then pressed[i] = math.random(2, 3) * 1000 + math.random(0, 15) end end
  for i, f in ipairs(loops) do Game.guard("loop " .. i, f) end
  for _, h in ipairs(Game.hooks) do
    if not argKind[h] then
      argKind[h] = {}
      local list = types[h.path] or {}
      for i = 1, 6 do argKind[h][i] = i > 1 and list[i - 1] or "object" end
    end
    local args = {}
    for i = 1, 6 do args[i] = { get = function() if i == 1 then return thing() end return any(argKind[h][i]) end } end
    Game.guard(h.path, h.f, table.unpack(args))
  end
  local d = delayed; delayed = {}
  for i = 1, math.min(#d, 40) do Game.guard("later", d[i]) end
  now = now + math.random() * 3
  check()
end
for e in pairs(hidden) do if e:find("^ERROR") then bad[e] = true elseif arg[3] then out(e) end end
if lines then debug.sethook() local f = io.open(arg[3], "w") for l in pairs(lines) do f:write(l, "\n") end f:close() end
local n = 0
for e in pairs(bad) do n = n + 1 out(e) end
out(string.format("seed %d: %d hooks, %d keys, %d loops, %d different errors", seed, #Game.hooks, #watched, #loops, n))
os.exit(n == 0 and 0 or 1)
