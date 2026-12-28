-- Hogwarts Legacy Access: starts all parts of the mod. Loaded by main.lua, in the game's thread.
-- Rule: no Lua outside the game's thread. UE4SS runs RegisterKeyBind, ExecuteWithDelay and the other "async" functions in
-- a thread of its own; two threads in one Lua state destroy its memory (crashes inside UE4SS.dll, 2026-12-27).
local Config, Loc, Speech, Game = require("config"), require("loc"), require("speech"), require("game")
local Menus, Hud, Guide, Keys = require("menus"), require("hud"), require("guide"), require("keys")
local Puzzles, Scan, Walk = require("puzzles"), require("scan"), require("walk")
local Combat, Flight, Stealth = require("combat"), require("flight"), require("stealth")
local World, Parts, Interact, Scenes = require("world"), require("parts"), require("interact"), require("scenes")
local Portraits, Court, Tutorial = require("portraits"), require("court"), require("tutorial")
local Places, Care, Rooms, Events = require("places"), require("care"), require("rooms"), require("events")

local VERSION = "0.6.10"
local source = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/")
local ROOT = source:match("^(.*)/[Ss]cripts/[^/]*$") or "."

local actions = {
  up = function() if not Puzzles.drawing() then Menus.move(-1) end end,
  down = function() if not Puzzles.drawing() then Menus.move(1) end end,
  left = function() if not Puzzles.drawing() then Menus.adjust(-1) end end,
  right = function() if not Puzzles.drawing() then Menus.adjust(1) end end,
  click = function() if not Puzzles.drawing() then Menus.click() end end,
  status = function() Hud.readStatus(Flight.status(), Stealth.status(), Walk.state()) end,
  objective = Guide.readObjective,
  whereAmI = Places.whereAmI,
  description = Guide.readDescription,
  guide = Guide.toggle,
  face = Guide.face,
  repeatLast = function() if not Menus.typing then Speech.browse(0) end end,
  previousNear = function() if Menus.isOpen() then Speech.browse(-1) else Scan.move(-1) end end,
  nextNear = function() if Menus.isOpen() then Speech.browse(1) else Scan.move(1) end end,
  historyBack = function() Speech.browse(-1) end,
  historyForward = function() Speech.browse(1) end,
  help = function()
    if Menus.isOpen() then
      Menus.readScreen()
      Speech.output(Menus.help(), false, false)
    elseif not Flight.help() then
      local puzzle, room = Puzzles.help(), Rooms.help()
      if room ~= "" then Speech.output(room, not puzzle) puzzle = true end
      Speech.output(Loc.get("HELP_GAME"), not puzzle, false)
      if Config.mouse_keys and not Loc.pad then Speech.output(Loc.get("HELP_MOUSE"), false, false) end
    end
  end,
}

Speech.init()
Loc.load(ROOT, "en")
Loc.gameText = Game.gameText
Menus.init()
Hud.init()
Puzzles.init()
Combat.init()
Flight.init()
Interact.init()
Scenes.init()
Care.init()
Rooms.init()
Tutorial.init()
Events.init()
Events.describe = Guide.describe
Events.rerouted = function() Guide.route, Guide.routeAt = nil, nil end

-- The bridge watches the keyboard; the presses are fetched here.
local bound = {}
for _, k in ipairs(Keys) do
  if k.pad then bound[2000 + k.pad] = k.action
  else
    bound[Key[k.key] + (k.alt and 1000 or 0)] = k.action
    Speech.watch(Key[k.key])
  end
end
-- Controller without View, only while a menu is open. What the mod cannot use goes back to the game.
local function plain(f, bit) return function() if not f() then Speech.padTap(bit) end end end
local function side(step, bit) return function()
  local used, own = Menus.adjust(step)
  if not used or not own then Speech.padTap(bit) end
end end
local padActions = { [0] = plain(function() return Menus.move(-1) end, 1), plain(function() return Menus.move(1) end, 2), side(-1, 4), side(1, 8),
  [12] = plain(Menus.padClick, 4096) }

-- Which hand the help is for: the last device used, as the game sees it. The keys of the mod count too, the game does not see them.
local device, padFound = nil, false
local function pollPad()
  if not Config.gamepad then return end
  local state, calls = Speech.pad()
  if state == 2 and calls > 0 and not padFound then
    padFound = true
    Speech.log("controller in place")
    Speech.output(Loc.get("PAD_FOUND"), false, false)
  end
  local now = Game.call(Game.first("UIManager"), "GetLastUsedInputDevice")
  if now ~= device then device = now Loc.pad = now == 2 end  -- EInputDeviceUsed.Gamepad
end
-- What the keys may do in place of the mouse: in menus Enter already chooses, while writing nothing.
local function pollMouse()
  Loc.mouseKeys = Config.mouse_keys ~= false and not Loc.pad
  local mode = 0
  if Config.mouse_keys ~= false then
    if Puzzles.drawing() then mode = 7
    elseif Menus.typing or Menus.keyWindow() then mode = 0
    elseif Menus.isOpen() then mode = 2
    else mode = Care.holding() and 11 or 3 end
  end
  Speech.mouse(mode)
end
local function keys()
  for _ = 1, 8 do
    local code = Speech.key()
    if not code then return end
    local action = bound[code]
    Loc.pad = code >= 2000
    if code >= 3000 then
      if padActions[code - 3000] then Game.guard("pad " .. code, padActions[code - 3000]) end
    elseif action then Game.guard("key " .. action, actions[action]) end
  end
end
LoopInGameThreadWithDelay(15, function()
  Game.guard("keys", keys)
  if Config.mouse_keys ~= false and Puzzles.drawing() then Game.guard("steer", Puzzles.steer) end
end)

local started, ticks = false, 0
local polls = { { "health", Hud.pollHealth }, { "no fly", Hud.pollNoFly }, { "menus", Menus.poll }, { "fight", Combat.poll }, { "mount", Flight.poll }, { "puzzles", Puzzles.poll },
  { "parts", Parts.poll }, { "area", Guide.poll }, { "settings", Hud.checkSettings }, { "pad", pollPad }, { "mouse", pollMouse } }
LoopInGameThreadWithDelay(500, function()
  Game.guard("tick", function()
    ticks = ticks + 1
    if started then Game.guard("film", Scenes.film) end
    if started and ticks % 2 == 0 then Game.guard("events", Events.poll) end
    Game.guard("hooks", Game.refreshHooks, ticks % 4 == 1)
    if ticks % 4 == 1 then
      local lang = Loc.file(Game.language())
      if lang ~= Loc.lang then Loc.load(ROOT, lang) end
    end
    if not started and Game.first("UIManager") then
      started = true
      Speech.log("started " .. VERSION .. ", language " .. Loc.lang .. ", speech " .. Speech.status())
      local broken = Game.brokenHooks()
      Speech.output(Loc.get("LOADED", VERSION), false, false)
      if broken > 0 then Speech.output(Loc.get("BROKEN", broken), false, false) end
    end
    if started then
      -- Each one guarded by itself: a fault in one must not silence the others.
      for _, p in ipairs(polls) do Game.guard(p[1], p[2]) end
    end
  end)
end)

LoopInGameThreadWithDelay(math.max(200, Config.guide_interval_ms), function()
  if Guide.on then Game.guard("guide", function() Guide.tick(Menus.isOpen()) end) end
end)

LoopInGameThreadWithDelay(60, function()
  if started then Game.guard("world", World.tick) end
  if Puzzles.active then Game.guard("puzzle", Puzzles.tick) end
  if started then Game.guard("court", Court.tick) end
end)

LoopInGameThreadWithDelay(150, function() Game.guard("combat", Combat.tick) end)

LoopInGameThreadWithDelay(250, function()
  if started and not Menus.isOpen() then Game.guard("interact", Interact.poll) end
  if started then Game.guard("care", Care.poll) Game.guard("rooms", Rooms.poll) end
  if Flight.on then Game.guard("flight", function() Flight.tick(Menus.isOpen()) end) end
end)

LoopInGameThreadWithDelay(500, function()
  if started then Game.guard("stealth", function() Stealth.tick(Menus.isOpen()) end) end
  if started and not Menus.isOpen() then Game.guard("portraits", Portraits.poll) end
end)

LoopInGameThreadWithDelay(350, function()
  if started then Game.guard("walk", Walk.tick) end
end)

HLA = { actions = actions, Speech = Speech, Game = Game, Menus = Menus, Hud = Hud, Guide = Guide }
