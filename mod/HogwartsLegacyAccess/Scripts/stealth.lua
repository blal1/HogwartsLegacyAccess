-- Sneaking: who is near, which way they look, and how much they have noticed. Source: the eye the game draws above a head.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local Guide, Combat = require("guide"), require("combat")
local M = { hidden = false }
local RANGE = 35                    -- metres
local AWARE, ALERT, ATTACK = 2, 3, 4  -- ENPC_TargetAwareState; 0 none, 1 unaware
local WORDS = { [AWARE] = "WATCH_AWARE", [ALERT] = "WATCH_ALERT", [ATTACK] = "WATCH_SPOTTED" }
local known, turn, calls, worst, sneaking = {}, 0, 0, 0, false

local function call(o, name, ...)
  local args = { ... }
  return Game.try(function() return o[name](o, table.unpack(args)) end)
end

-- "front", "side" or "back": what the player sees of that person.
function M.facing(actor, at, pos)
  local r = call(actor, "K2_GetActorRotation")
  local yaw = r and Game.try(function() return r.Yaw end)
  if type(yaw) ~= "number" then return nil end
  local a = math.abs(Text.relativeAngle(at, pos, yaw))
  return a <= 60 and "front" or a >= 120 and "back" or "side"
end

local FACING = { front = "FACING_YOU", side = "FACING_SIDE", back = "FACING_AWAY" }
function M.facingText(actor, at, pos)
  local f = M.facing(actor, at, pos)
  return f and Loc.get(FACING[f]) or ""
end

-- People who can notice the player, nearest first.
function M.watchers(pos)
  local list, me = {}, Game.address(Game.player())
  for _, c in ipairs(Game.recent("CallOutComponent", 1.8)) do
    local a = call(c, "GetOwner")
    local at = Game.position(a)
    local d = at and Game.address(a) ~= me and Text.distance(pos, at)
    if d and d <= RANGE then
      local enemy = Game.isA(a, "/Script/Phoenix.Enemy_Character")
      -- Pupils in the corridors notice the player too; the game shows no eye above them.
      if (enemy or (Game.isA(a, "/Script/Phoenix.NPC_Character") and call(a, "GetShowPerceptionIndicator") == true))
         and call(a, "IsDead") ~= true and call(a, "IsCompanion") ~= true and not (enemy and Combat.friend(a)) then
        local info = Game.field(c, "CurrentAwareStateInfo")
        local s = Game.try(function() return info.AwareState end)
        local p = Game.try(function() return info.AlertPercent end)
        p = type(p) == "number" and p or 0
        list[#list + 1] = { actor = a, id = Game.address(a), at = at, distance = d, state = type(s) == "number" and s or 0,
          percent = math.max(0, math.min(1, p > 1 and p / 100 or p)) }
      end
    end
  end
  table.sort(list, function(a, b) return a.distance < b.distance end)
  return list
end

local function spell() return Game.gameText("Spell_Disillusionment") or "" end

-- Twice a second. While nobody is suspicious and the player does not sneak, only every fourth call looks around.
function M.tick(menuOpen)
  local p = Game.player()
  if not p then known, worst, M.hidden, sneaking = {}, 0, false, false return end
  local info = call(p, "GetObjectStateInfo")
  local invisible = Game.valid(info) and call(info, "IsDisillusioned") == true
  if invisible ~= M.hidden then
    M.hidden = invisible
    if Config.stealth_info then Speech.notify(Loc.get(invisible and "SPELL_ON" or "SPELL_OFF", spell())) end
  end
  -- InStealthMode: the game then also marks people who have noticed nothing yet (UI_BP_TargetBlip:AwareStateChange).
  sneaking = invisible or Game.field(p, "InStealthMode") == true
  calls = calls + 1
  if menuOpen or not Config.stealth_info or (not sneaking and worst < AWARE and calls % 4 ~= 0) then return end
  if call(p, "InCombatMode") == true then known, worst = {}, 0 return end
  local pos, yaw = Game.where()
  if not pos then return end

  local list, now, news, top = M.watchers(pos), {}, nil, 0
  for _, w in ipairs(list) do
    now[w.id] = w.state
    top = math.max(top, w.state)
    if w.state >= AWARE and w.state > (known[w.id] or 0) and (not news or w.state > news.state) then news = w end
  end
  if news then
    Speech.sound("alert", Text.relativeAngle(pos, news.at, yaw), 1, news.state == ATTACK and 1.5 or news.state == ALERT and 1.2 or 1)
    Speech.output(Text.join({ Loc.get(WORDS[news.state] or WORDS[ATTACK]), Guide.describe(pos, yaw, news.at) }), news.state >= ALERT)
  elseif worst >= AWARE and top < AWARE then
    Speech.notify(Loc.get("WATCH_CALM"))
  end
  known, worst = now, top

  -- One watcher per call, in turn: high when they look at the player, low when their back is turned, louder with suspicion.
  if not Config.stealth_sounds or #list == 0 or not (sneaking or top >= AWARE) then return end
  turn = turn % math.min(3, #list) + 1
  local w = list[turn]
  local f = M.facing(w.actor, w.at, pos)
  Speech.sound("sentry", Text.relativeAngle(pos, w.at, yaw), (1 - 0.6 * w.distance / RANGE) * (0.7 + 0.3 * w.percent),
    (f == "front" and 1.35 or f == "back" and 0.75 or 1) * (1 + 0.2 * w.percent))
end

-- For F5, while sneaking: how many can notice the player, and the nearest one.
function M.status()
  if not sneaking then return "" end
  local pos, yaw = Game.where()
  if not pos then return "" end
  local parts, list = { M.hidden and Loc.get("SPELL_ON", spell()) or "" }, M.watchers(pos)
  parts[2] = Loc.get("WATCHERS", #list)
  local w = list[1]
  if w then
    parts[3] = Guide.describe(pos, yaw, w.at)
    parts[4] = M.facingText(w.actor, w.at, pos)
  end
  return Text.join(parts)
end

return M
