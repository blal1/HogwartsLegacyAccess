-- Hogwarts Legacy Access: entry point.
local Config, Loc, Speech, Game = require("config"), require("loc"), require("speech"), require("game")
local Menus, Hud, Guide, Keys = require("menus"), require("hud"), require("guide"), require("keys")

local VERSION = "0.1.0"
local source = debug.getinfo(1, "S").source:gsub("^@", ""):gsub("\\", "/")
local ROOT = source:match("^(.*)/[Ss]cripts/[^/]*$") or "."

local actions = {
  up = function() Menus.move(-1) end,
  down = function() Menus.move(1) end,
  left = function() Menus.adjust(-1) end,
  right = function() Menus.adjust(1) end,
  click = function() Menus.click() end,
  status = Hud.readStatus,
  objective = Guide.readObjective,
  guide = Guide.toggle,
  face = Guide.face,
  repeatLast = function() Speech.browse(0) end,
  historyBack = function() Speech.browse(-1) end,
  historyForward = function() Speech.browse(1) end,
  help = function()
    if Menus.isOpen() then
      Menus.readScreen()
      Speech.output(Loc.get("HELP_MENU"), false, false)
    else
      Speech.output(Loc.get("HELP_GAME"), true, false)
    end
  end,
}

Speech.init()
Loc.load(ROOT, "en")
Menus.init()
Hud.init()

for _, k in ipairs(Keys) do
  RegisterKeyBind(Key[k.key], function()
    if not Speech.focused() then return end
    ExecuteInGameThread(function() Game.guard("key " .. k.key, actions[k.action]) end)
  end)
end

local started, ticks = false, 0
LoopInGameThreadWithDelay(500, function()
  Game.guard("tick", function()
    ticks = ticks + 1
    if ticks % 4 == 1 then
      Game.refreshHooks()
      local lang = Game.language()
      if lang ~= Loc.lang then Loc.load(ROOT, lang) end
    end
    if not started and Game.first("UIManager") then
      started = true
      Speech.log("started " .. VERSION .. ", language " .. Loc.lang .. ", speech " .. Speech.status())
      local broken = Game.brokenHooks()
      Speech.output(Loc.get("LOADED", VERSION), false, false)
      if broken > 0 then Speech.output(Loc.get("BROKEN", broken), false, false) end
    end
    if started then Hud.pollHealth() end
  end)
end)

LoopInGameThreadWithDelay(math.max(200, Config.guide_interval_ms), function()
  if Guide.on then Game.guard("guide", function() Guide.tick(Menus.isOpen()) end) end
end)

HLA = { actions = actions, Speech = Speech, Game = Game, Menus = Menus, Hud = Hud, Guide = Guide }
