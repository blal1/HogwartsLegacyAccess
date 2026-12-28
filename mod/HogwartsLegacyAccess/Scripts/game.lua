-- Guarded access to the game: safe calls, strings, translation, frequently used objects, hooks.
local Speech = require("speech")
local M = { hooks = {}, errors = {} }

-- Everything the game or UE4SS calls into goes through guard: a mod bug must never break the game.
-- A call that takes long is felt as a stutter: noted in the log, at most once a minute for each place.
local SLOW, slowAt = 0.03, {}
function M.guard(where, f, ...)
  local from = os.clock()
  local r = table.pack(pcall(f, ...))
  local now = os.clock()
  if now - from > SLOW and now - (slowAt[where] or -60) >= 60 then
    slowAt[where] = now
    Speech.log(string.format("slow: %s %d ms", where, math.floor((now - from) * 1000 + 0.5)))
  end
  if r[1] then return table.unpack(r, 2, r.n) end
  if not M.errors[where] then
    M.errors[where] = true  -- log once, not every frame
    Speech.log("ERROR " .. where .. ": " .. tostring(r[2]))
  end
end

function M.try(f, ...)
  local ok, v = pcall(f, ...)
  if ok then return v end
end

function M.valid(o) return o ~= nil and M.try(function() return o:IsValid() end) == true end

-- StaticFindObject goes through all objects of the game, about 12 ms when there is nothing to find. What was found is kept;
-- what is missing is looked for again after some seconds.
local found, missing = {}, {}
function M.find(path)
  local o = found[path]
  if o ~= nil and M.valid(o) then return o end
  local now = os.clock()
  if missing[path] and now >= missing[path] and now - missing[path] < 3 then return nil end
  o = StaticFindObject(path)
  if M.valid(o) then found[path], missing[path] = o, nil return o end
  found[path], missing[path] = nil, now
  return o
end
function M.forget() found, missing = {}, {} end

function M.str(v)
  if v == nil then return "" end
  if type(v) == "string" then return v end
  if type(v) == "number" then return tostring(v) end
  local s = M.try(function() return v:ToString() end)
  if type(s) == "string" then return s end
  s = M.try(function()
    local g = v:get()
    return type(g) == "string" and g or g:ToString()
  end)
  return type(s) == "string" and s or ""
end

function M.strings(array)
  local out = {}
  if type(array) == "table" then
    for _, v in ipairs(array) do out[#out + 1] = M.str(v) end
  elseif array ~= nil then
    M.try(function() array:ForEach(function(_, v) out[#out + 1] = M.str(v) end) end)
  end
  return out
end

local cache = {}
function M.first(class)
  if not M.valid(cache[class]) then cache[class] = FindFirstOf(class) end
  return M.valid(cache[class]) and cache[class] or nil
end

-- The game's own localized text for a key. Unknown keys come back as "[frFR:KEY]": then keep the original.
function M.translate(key)
  key = M.str(key)
  if key == "" or key == "None" then return "" end
  local ui = M.first("UIManager")
  local s = ui and M.str(M.try(function() return ui:PhoenixTranslate(key, "") end)) or ""
  if s == "" or s:match("^%[%a+:") then return key end
  return s
end

function M.gameText(key)
  local s = M.translate(key)
  return s ~= key and s ~= "" and s or nil
end

function M.field(o, name)
  if M.valid(o) then return M.try(function() return o[name] end) end
end

-- Texts with key names in braces, such as "{Protego}": the game fills in the key of the player.
function M.withKeys(s)
  s = M.str(s)
  if not s:find("{%a") then return s end
  local rich = M.first("PhoenixRichTextBlock")
  local r = rich and M.str(M.try(function() return rich:ReplaceInputActions(s) end)) or ""
  return r ~= "" and r or s
end

-- Name of the key of an action, or the default key when the game does not tell.
function M.keyOf(action, default)
  local s = Speech.clean(M.withKeys("{" .. action .. "}"))
  return (s == "" or s:find("{", 1, true)) and default or s
end

-- Lua numbers, booleans and texts of an array that a hook receives or a table that a function filled.
function M.values(array)
  local out = {}
  if type(array) == "table" then
    for i, v in ipairs(array) do out[i] = v end
  elseif array ~= nil then
    M.try(function() array:ForEach(function(i, v) out[i] = v:get() end) end)
  end
  return out
end

-- Runs f a little later, in the game's thread.
function M.later(ms, name, f, ...)
  local args = table.pack(...)
  ExecuteInGameThreadWithDelay(ms, function() M.guard(name, f, table.unpack(args, 1, args.n)) end)
end

-- Calls a method in protected mode; nil when the object is not valid.
function M.call(o, name, ...)
  if not M.valid(o) then return nil end
  local args = table.pack(...)
  return M.try(function() return o[name](o, table.unpack(args, 1, args.n)) end)
end

-- Class default object, which carries the static functions of the game's libraries.
function M.default(class, module)
  local o = M.find("/Script/" .. (module or "Phoenix") .. ".Default__" .. class)
  return M.valid(o) and o or nil
end

-- Manager objects of the game: Class::Get().
function M.manager(class)
  local m = M.call(M.default(class), "Get")
  return M.valid(m) and m or nil
end

function M.component(actor, path)
  local class = M.find(path)
  local c = M.valid(class) and M.call(actor, "GetComponentByClass", class)
  return M.valid(c) and c or nil
end

-- Objects of a TArray property, invalid ones skipped.
function M.objects(array)
  local out = {}
  M.try(function() array:ForEach(function(_, v) local o = v:get(); if M.valid(o) then out[#out + 1] = o end end) end)
  return out
end

function M.all(class)
  local out = {}
  for _, o in ipairs(M.try(FindAllOf, class) or {}) do if M.valid(o) then out[#out + 1] = o end end
  return out
end

-- The same for regular checks: FindAllOf looks through every object of the game (10 to 20 ms), so its answer is kept for some seconds.
-- Objects that went away since are left out; new ones come with the next search.
local kept = {}
function M.recent(class, seconds)
  local k, now = kept[class], os.clock()
  if not k or now - k.at >= seconds or now < k.at then
    k = { at = now, list = M.try(FindAllOf, class) or {} }
    kept[class] = k
  end
  local out = {}
  for _, o in ipairs(k.list) do if M.valid(o) then out[#out + 1] = o end end
  return out
end

function M.isA(o, path)
  local c = M.find(path)
  return M.valid(c) and M.try(function() return o:IsA(c) end) == true
end

function M.vec(v)
  if v == nil then return nil end
  local x, y, z = M.try(function() return v.X end), M.try(function() return v.Y end), M.try(function() return v.Z end)
  if type(x) == "number" and type(y) == "number" and type(z) == "number" then return { X = x, Y = y, Z = z } end
end

function M.position(actor) return M.valid(actor) and M.vec(M.try(function() return actor:K2_GetActorLocation() end)) or nil end

-- Player position, camera yaw and controller; nil in the front end.
function M.where()
  local pos, pc = M.position(M.player()), M.controller()
  local yaw = pc and M.try(function() return M.call(M.field(pc, "PlayerCameraManager"), "GetCameraRotation").Yaw end)
  if pos and type(yaw) == "number" then return pos, yaw, pc end
end

function M.language()
  local k = M.find("/Script/Engine.Default__KismetInternationalizationLibrary")
  return M.str(M.try(function() return k:GetCurrentLanguage() end))
end

function M.className(o) return M.str(M.call(M.call(o, "GetClass"), "GetFName")) end
function M.address(o) return M.valid(o) and M.try(function() return o:GetAddress() end) or nil end

function M.controller()
  local ui = M.first("UIManager")
  local pc = ui and M.try(function() return ui.GamePlayerController end)
  if M.valid(pc) then return pc end
  return M.first("Biped_PlayerController")
end

local BIPED = "/Script/Phoenix.Biped_Player"
-- The player character carried by this pawn, when the pawn is a mount.
local function riderOf(pawn)
  local rider
  if M.isA(pawn, "/Script/Phoenix.FlyingBroom") then
    rider = M.field(pawn, "MountedCharacter")
  elseif not M.isA(pawn, BIPED) then
    local class = M.find("/Script/Phoenix.Creature_MountComponent")
    local c = M.valid(class) and M.try(function() return pawn:GetComponentByClass(class) end)
    rider = M.valid(c) and M.field(c, "RiderCharacter")
  end
  return M.valid(rider) and M.isA(rider, BIPED) and rider or nil
end

-- The player character, or nil in the front end.
function M.player()
  local ui = M.first("UIManager")
  if not ui or M.try(function() return ui:IsInFrontendLevel() end) then return nil end
  local p = M.try(function() return ui:GetPlayerPawn() end)
  if not M.valid(p) then return nil end
  if M.isA(p, BIPED) then return p end
  local rider = riderOf(p)
  if rider then return rider end
  -- The game's own Blueprints use this one everywhere.
  local class = M.find("/Script/Phoenix.Default__Biped_Player")
  local biped = M.valid(class) and M.try(function() return class:GetTheBipedPlayer() end)
  return M.valid(biped) and biped or p
end

-- The broom or creature under the player, or nil. The game may control the mount or the rider; both are handled.
function M.mount()
  local ui = M.first("UIManager")
  if not ui or M.try(function() return ui:IsInFrontendLevel() end) then return nil end
  local pawn = M.try(function() return ui:GetPlayerPawn() end)
  if not M.valid(pawn) then return nil end
  if riderOf(pawn) then return pawn end
  if not M.isA(pawn, BIPED) or M.try(function() return pawn:GetIsOnAMountOrInTransition() end) ~= true then return nil end
  local id = M.address(pawn)
  for _, b in ipairs(M.all("FlyingBroom")) do
    if M.address(M.field(b, "MountedCharacter")) == id then return b end
  end
  for _, h in ipairs(M.all("Creature_MountComponent")) do
    if M.address(M.field(h, "RiderCharacter")) == id then
      local owner = M.try(function() return h:GetOwner() end)
      if M.valid(owner) then return owner end
    end
  end
end

function M.widgetText(w)
  return M.valid(w) and M.str(M.try(function() return w:GetText() end)) or ""
end

-- Declares a hook. Native functions (/Script/) run `f` before the original, Blueprint functions after it.
-- Blueprint classes are loaded and unloaded by the game, so refreshHooks (re)installs them when they appear.
function M.hook(path, f)
  M.hooks[#M.hooks + 1] = { path = path, f = f }
end

local function install(h)
  local fn = StaticFindObject(h.path)
  local addr = M.valid(fn) and M.address(fn) or nil
  if not addr or addr == h.addr then return end
  local ok, e = pcall(RegisterHook, h.path, function(...) M.guard(h.path, h.f, ...) end)
  h.addr = addr
  h.error = not ok and tostring(e) or nil
  if ok then Speech.log("hook " .. h.path) else Speech.log("ERROR hook " .. h.path .. ": " .. h.error) end
end

-- Looking for each function by itself takes 10 ms and froze the game (0.6.5). FindAllOf does not give classes (0.6.7: hooks
-- came one by one, minutes late). So the classes are read from what exists: widgets here, actors in world.lua.
local byClass, declared, seen, queue, round, turn, names = {}, 0, {}, {}, 0, 0, {}
local BUDGET = 0.05  -- seconds of work each half second
-- A class that is in use, with its parents: their functions are hooked soon.
function M.sawClass(class)
  for _ = 1, 25 do
    local id = M.address(class)
    if not id or seen[id] then return end
    seen[id] = true
    local name = M.str(M.try(function() return class:GetFName() end)):lower()
    if name == "userwidget" or name == "actor" or name == "" then return end
    for _, h in ipairs(byClass[name] or {}) do
      if h.class ~= id then h.class = id queue[#queue + 1] = h end
    end
    class = M.try(function() return class:GetSuperStruct() end)
  end
end

-- Twice a second; look: also search for new classes.
function M.refreshHooks(look)
  for i = declared + 1, #M.hooks do
    local h = M.hooks[i]
    local path = not h.path:match("^/Script/") and h.path:match("^(.*):")
    if not path then install(h)
    else
      local class = path:match("([%w_]+)$"):lower()
      if not byClass[class] then byClass[class] = {} names[#names + 1] = path end
      table.insert(byClass[class], h)
    end
  end
  declared = #M.hooks
  if look then
    round = round + 1
    -- Addresses are used again after a class was unloaded: now and then all names are read anew.
    if round % 15 == 0 then seen = {} end
    for _, w in ipairs(M.try(FindAllOf, "UserWidget") or {}) do
      M.sawClass(M.try(function() return w:GetClass() end))
    end
    -- What is neither widget nor actor: one class is looked for by its name.
    for _ = 1, #names do
      turn = turn % #names + 1
      if not byClass[names[turn]:match("([%w_]+)$"):lower()][1].class then M.sawClass(StaticFindObject(names[turn])) break end
    end
  end
  local from = os.clock()
  while queue[1] and os.clock() - from < BUDGET do install(table.remove(queue, 1)) end
end

-- A native function that is missing means a game update renamed it.
function M.brokenHooks()
  local n = 0
  for _, h in ipairs(M.hooks) do
    if h.error or (h.path:match("^/Script/") and not h.addr) then n = n + 1 end
  end
  return n
end

return M
