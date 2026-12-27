-- Hogwarts Legacy Access: entry point.
local Config, Loc, Speech, Game = require("config"), require("loc"), require("speech"), require("game")
local Menus, Hud, Guide, Keys = require("menus"), require("hud"), require("guide"), require("keys")
local Puzzles, Scan, Walk = require("puzzles"), require("scan"), require("walk")
local Combat, Flight, Stealth = require("combat"), require("flight"), require("stealth")

local VERSION = "0.3.0"
local source = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/")
local ROOT = source:match("^(.*)/[Ss]cripts/[^/]*$") or "."

local actions = {
  up = function() Menus.move(-1) end,
  down = function() Menus.move(1) end,
  left = function() Menus.adjust(-1) end,
  right = function() Menus.adjust(1) end,
  click = function() Menus.click() end,
  status = function() Hud.readStatus(Flight.status(), Stealth.status()) end,
  objective = Guide.readObjective,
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
      Speech.output(Loc.get("HELP_MENU"), false, false)
    elseif not Flight.help() then
      local puzzle = Puzzles.help()
      Speech.output(Loc.get("HELP_GAME"), not puzzle, false)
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

for _, k in ipairs(Keys) do
  RegisterKeyBind(Key[k.key], k.alt and { ModifierKey.ALT } or {}, function()
    if not Speech.focused() then return end
    ExecuteInGameThread(function() Game.guard("key " .. k.action, actions[k.action]) end)
  end)
end

local started, ticks = false, 0
LoopInGameThreadWithDelay(500, function()
  Game.guard("tick", function()
    ticks = ticks + 1
    if ticks % 4 == 1 then
      Game.refreshHooks()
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
      Hud.pollHealth()
      Menus.poll()
      Combat.poll()
      Flight.poll()
      Puzzles.poll()
    end
  end)
end)

LoopInGameThreadWithDelay(math.max(200, Config.guide_interval_ms), function()
  if Guide.on then Game.guard("guide", function() Guide.tick(Menus.isOpen()) end) end
end)

LoopInGameThreadWithDelay(60, function()
  if Puzzles.active then Game.guard("puzzle", Puzzles.tick) end
end)

LoopInGameThreadWithDelay(150, function() Game.guard("combat", Combat.tick) end)

LoopInGameThreadWithDelay(250, function()
  if Flight.on then Game.guard("flight", function() Flight.tick(Menus.isOpen()) end) end
end)

LoopInGameThreadWithDelay(500, function()
  if started then Game.guard("stealth", function() Stealth.tick(Menus.isOpen()) end) end
end)

LoopInGameThreadWithDelay(350, function()
  if started and Config.wall_sound then Game.guard("walk", Walk.tick) end
end)

HLA = { actions = actions, Speech = Speech, Game = Game, Menus = Menus, Hud = Hud, Guide = Guide }
