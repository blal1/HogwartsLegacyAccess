-- Fights: who is there, who attacks and from where, when ancient magic is ready, which spells are on the keys.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local M = { potions = nil }
local RANGE = 50          -- metres
local ATTACK_GAP = 0.8    -- seconds between two warnings for the same enemy
local inCombat, count, finisher, loadout = false, 0, false, nil
local attacks = {}

local function call(o, name, ...)
  local args = { ... }
  return Game.try(function() return o[name](o, table.unpack(args)) end)
end

-- Living enemies near the player, nearest first.
function M.enemies(pos)
  local list = {}
  for _, e in ipairs(Game.all("Enemy_Character")) do
    local at = Game.position(e)
    local d = at and Text.distance(pos, at)
    if d and d <= RANGE and call(e, "IsDead") ~= true and call(e, "IsCompanion") ~= true then
      list[#list + 1] = { actor = e, at = at, distance = d }
    end
  end
  table.sort(list, function(a, b) return a.distance < b.distance end)
  return list
end

function M.healthOf(actor)
  local info = call(actor, "GetObjectStateInfo")
  local r = Game.valid(info) and call(info, "GetHealthPercentage")
  if type(r) ~= "number" then return nil end
  return math.floor((r <= 1 and r * 100 or r) + 0.5)
end

local function spellName(id)
  return Game.gameText("Spell_" .. id) or Game.gameText(id) or id
end

-- "Spells 1: Accio, Levioso, ..." in the order of the keys 1 to 4.
function M.spells()
  local m = StaticFindObject("/Script/Phoenix.Default__SpellManagerBPInterface")
  if not Game.valid(m) then return "" end
  local set = call(m, "GetCurrentSpellLoadoutIndex")
  local out = {}
  Game.try(function() m:GetCurrentSpellLoadout(out) end)
  local ids = out.SpellNames or out
  local names = {}
  for _, v in ipairs(ids) do
    local id = Game.str(v)
    names[#names + 1] = (id == "" or id == "None") and (Game.gameText("Empty") or "-") or spellName(id)
  end
  if type(set) ~= "number" or #names == 0 then return "", set end
  return Loc.get("SPELLS", set + 1, table.concat(names, ", ")), set
end

-- For F5: potions, ancient magic, spells.
function M.status()
  local p, parts = Game.player(), {}
  if M.potions then parts[1] = (Game.gameText("Wiggenweld") or "") .. ", " .. M.potions end
  local focus = p and call(p, "GetFocusPercent")
  if type(focus) == "number" then
    parts[#parts + 1] = (Game.gameText("Category_AncientMagic") or "") .. ", " .. math.floor((focus <= 1 and focus * 100 or focus) + 0.5) .. " %"
  end
  parts[#parts + 1] = (M.spells())
  return Text.join(parts)
end

-- Twice a second.
function M.poll()
  local pos = Game.where()
  if not pos then inCombat, loadout = false, nil return end
  local p = Game.player()

  local text, set = M.spells()
  if loadout and set and set ~= loadout then Speech.output(text, true, false) end
  loadout = set or loadout

  local ready = call(p, "IsFinisherAvailable") == true
  if ready and not finisher and Config.combat_info then
    Speech.sound("right")
    Speech.notify(Loc.get("READY", Game.gameText("Category_AncientMagic") or ""))
  end
  finisher = ready

  local fighting = call(p, "InCombatMode") == true
  if not fighting then
    if inCombat and Config.combat_info then Speech.notify(Loc.get("COMBAT_END")) end
    inCombat, count, attacks = false, 0, {}
    return
  end
  local n = #M.enemies(pos)
  if Config.combat_info and n > 0 and (not inCombat or n ~= count) then
    Speech.notify(Loc.get(inCombat and "ENEMIES_LEFT" or "COMBAT_START", n))
  end
  inCombat, count = true, n
end

-- Every 150 ms in a fight: a growl from the enemy that starts an attack.
function M.tick()
  if not inCombat or not Config.attack_sounds then return end
  local pos, yaw = Game.where()
  if not pos then return end
  local now = os.clock()
  for _, ai in ipairs(Game.all("EnemyAIComponent")) do
    local id = Game.address(ai)
    local s = attacks[id] or { at = -10 }
    attacks[id] = s
    local attacking = call(ai, "IsAttacking") == true
    if attacking and not s.on and now - s.at > ATTACK_GAP then
      local at = Game.position(call(ai, "GetOwner"))
      local d = at and Text.distance(pos, at)
      if d and d <= RANGE then
        s.at = now
        Speech.sound("enemy", Text.relativeAngle(pos, at, yaw), 1 - 0.6 * d / RANGE)
      end
    end
    s.on = attacking
  end
end

function M.init()
  Game.hook("/Game/UI/HUD/QuickAction/UI_BP_QuickHealthActions.UI_BP_QuickHealthActions_C:DisplayItemCount",
    function(_, n) M.potions = n and n:get() end)
end

return M
