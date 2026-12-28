-- Fights: who is there, who attacks, from where and whether it can be blocked, shields, bosses, when magic is ready.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local World = require("world")
local M = { potions = nil, target = nil }
local HUD = "/Game/UI/HUD/UI_BP_PhoenixHUDWidget.UI_BP_PhoenixHUDWidget_C:"
local PARRY = "/Game/UI/HUD/CombatParry/UI_BP_CombatParry_ButtonCallout.UI_BP_CombatParry_ButtonCallout_C:"
local INDICATOR = "/Game/Pawn/Player/BP_AttackIndicatorVFX.BP_AttackIndicatorVFX_C:"
local BOSS = "/Game/UI/HUD/BossMeter/UI_BP_HUD_BossMeter.UI_BP_HUD_BossMeter_C:"
local ENEMY = "/Game/Pawn/NPC/Enemy/BP_Enemy_Character.BP_Enemy_Character_C:"
local COMBO = "/Game/UI/HUD/ComboHelperHud/UI_BP_ComboHelperHud.UI_BP_ComboHelperHud_C:"
local DUEL = "/Game/UI/HUD/DuelTechniques/"
local ORB = "/Game/Pawn/NPC/Enemy/Character/TombProtector/BP_TombProtectorBoss_Orb.BP_TombProtectorBoss_Orb_C:"
local DRAGON = "/Game/Pawn/NPC/Enemy/Character/RanrakDragon/BP_ConjuredDragon.BP_ConjuredDragon_C:"
local SOURCE = "/Game/Gameplay/Blueprints/Sanctum_Dungeon/BP_BossFightControlPoint.BP_BossFightControlPoint_C:"
local PULSE = "/Game/Gameplay/Munitions/BP_SubSonic_ConjuredDragon_Pulse.BP_SubSonic_ConjuredDragon_Pulse_C:"
local SWEEP = "/Game/Gameplay/Munitions/BP_SubSonic_ConjuredDragon_FireBreathSweep.BP_SubSonic_ConjuredDragon_FireBreathSweep_C:"
local WAND = "/Game/Gameplay/ToolSet/Items/Wand/BP_WandTool.BP_WandTool_C:"
local RANGE = 50          -- metres
local ATTACK_GAP = 0.8    -- seconds between two warnings for the same enemy
local CUE_GAP = 0.4       -- seconds: the same attack is reported by up to three parts of the game
local BLOCK, DODGE = 2, 3 -- EAttackThreatState
local inCombat, count, bars, loadout = false, 0, nil, nil
local attacks, near, attacker = {}, {}, nil
World.want("BP_ConjuredDragon_C")

local call = Game.call
local function val(p) return p and p:get() end
local function word(key) return Game.gameText(key) or "" end

-- Fights for the player, or is not in reach: thrown plants, enemies under a spell, the dragon chained to its wagon.
function M.friend(e)
  return call(Game.default("CharacterStateInfo"), "AreAllies", Game.player(), e) == true or Game.valid(Game.field(e, "OurPlatform"))
end

-- Living enemies near the player, nearest first.
function M.enemies(pos)
  local list = {}
  for _, e in ipairs(Game.recent("Enemy_Character", 0.9)) do
    local at = Game.position(e)
    local d = at and Text.distance(pos, at)
    if d and d <= RANGE and Game.field(e, "bHidden") ~= true and call(e, "IsDead") ~= true and call(e, "IsCompanion") ~= true and not M.friend(e) then
      list[#list + 1] = { actor = e, id = Game.address(e), at = at, distance = d }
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

-- The information object of a character, or nil: simple things have another kind without these functions.
local function character(actor)
  local info = call(actor, "GetObjectStateInfo")
  return Game.valid(info) and Game.isA(info, "/Script/Phoenix.CharacterStateInfo") and info or nil
end

local function widgetName(actor)
  local id = Game.address(actor)
  for _, k in ipairs({ { "UI_BP_EnemyCallout_C", "NPC_Character" }, { "UI_BP_CreatureCallout_C", "ParentActor" } }) do
    for _, w in ipairs(Game.all(k[1])) do
      if Game.address(Game.field(w, k[2])) == id then return Speech.clean(Game.widgetText(Game.field(w, "TargetName_Label"))) end
    end
  end
  return ""
end

-- The game's own name of an enemy or beast.
function M.nameOf(actor)
  local info = call(actor, "GetObjectStateInfo")
  local id = Game.valid(info) and Game.str(call(info, "GetDbId")) or ""
  local s = id ~= "" and id ~= "None" and Game.gameText(id) or widgetName(actor)
  if s ~= "" then return Speech.clean(s) end
  local state = call(Game.manager("CreatureManager"), "BP_GetCreatureStateByActor", actor)
  s = Game.valid(state) and Speech.clean(Game.str(call(state, "GetTranslatedCreatureDisplayName"))) or ""
  return s ~= "" and s or word("Enemy")
end

-- EEnemy_ProtegoLevel: colour of the shield and the kind of spell that breaks it.
local YELLOW, PURPLE, RED = { "Yellow", "SpellType_CrowdControl" }, { "Purple", "SpellType_Forceful" }, { "Red", "SpellType_HeavyDamage" }
local SHIELDS = { YELLOW, PURPLE, RED, RED, [7] = YELLOW, [12] = { "White", "Spell_Oppugno" }, [13] = { "Blue", "Category_AncientMagic" } }
function M.shield(actor)
  local info = character(actor)
  if not info or call(info, "IsProtegoActive") ~= true then return "" end
  local ai = Game.component(actor, "/Script/Phoenix.EnemyAIComponent")
  local s = SHIELDS[Game.field(ai, "ProtegoDefenseLevel")]
  return Text.join({ Loc.get("SHIELD"), s and word(s[1]) or "", s and word(s[2]) or "" })
end

-- Spells -----------------------------------------------------------------------------------------------------------

local function spellName(id) id = id:gsub("^Spell_", "") return Game.gameText("Spell_" .. id) or Game.gameText(id) or id end

local function slots()
  local ring = Game.first("UI_BP_ActionHUD_PC_C")
  local out = {}
  for i = 1, 4 do out[i] = Game.field(ring, "actionItem_" .. i) end
  return out
end

-- "Spells 1: Accio, Levioso, ..." in the order of the keys 1 to 4. ready: also says which ones are not ready.
function M.spells(ready)
  local m = Game.find("/Script/Phoenix.Default__SpellManagerBPInterface")
  if not Game.valid(m) then return "" end
  local set = call(m, "GetCurrentSpellLoadoutIndex")
  local out = {}
  Game.try(function() m:GetCurrentSpellLoadout(out) end)
  local names, items = {}, ready and slots() or {}
  for i, v in ipairs(out.SpellNames or out) do
    local id = Game.str(v)
    local s = (id == "" or id == "None") and (Game.gameText("Empty") or "-") or spellName(id)
    if Game.field(items[i], "isSpellFull") == false then s = s .. " (" .. word("Menu_Cooldown") .. ")" end
    names[#names + 1] = s
  end
  if type(set) ~= "number" or #names == 0 then return "", set end
  return Loc.get("SPELLS", set + 1, table.concat(names, ", ")), set
end

-- Full bars of ancient magic, all bars.
local function magic(p)
  local focus, bonus = call(p, "GetFocusPercent"), call(p, "GetBonusAncientMagicBars")
  if type(focus) ~= "number" then return nil end
  local all = (type(bonus) == "number" and bonus or 0) + 2
  return math.floor(all * (focus > 1 and focus / 100 or focus) + 0.001), all
end

-- For F5: target, potions, plants, ancient magic, spells.
local tasks = {}
function M.status()
  local p, parts = Game.player(), {}
  if Game.valid(M.target) then
    local hp = M.healthOf(M.target)
    parts[1] = Text.join({ Loc.get("TARGET", M.nameOf(M.target)), hp and Loc.get("HEALTH_LOW", hp) or "", M.shield(M.target) })
  end
  if M.potions then parts[#parts + 1] = word("Wiggenweld") .. ", " .. M.potions end
  local n, all = magic(p)
  if n then parts[#parts + 1] = word("Category_AncientMagic") .. ", " .. Loc.get("POSITION", n, all) end
  for _, plant in ipairs({ "ChompingCabbage", "VenomousTentacula" }) do
    local have, max = call(p, "Get" .. plant .. "Count"), call(p, "Get" .. plant .. "Max")
    if type(have) == "number" and type(max) == "number" and have > 0 then
      parts[#parts + 1] = word(plant) .. ", " .. Loc.get("POSITION", have, max)
    end
  end
  parts[#parts + 1] = (M.spells(true))
  for _, t in pairs(tasks) do parts[#parts + 1] = t end
  return Text.join(parts)
end

-- Sounds -----------------------------------------------------------------------------------------------------------

local cues = {}
-- An attack that can be blocked ("parry") or must be dodged ("dodge"), from the enemy who makes it.
local function cue(kind, actor)
  if not Config.parry_tones then return end
  local now = os.clock()
  if now - (cues[kind] or -10) < CUE_GAP then return end
  cues[kind] = now
  actor = Game.valid(actor) and actor or Game.valid(attacker) and attacker or nil
  local pos, yaw = Game.where()
  local at = Game.position(actor)
  Speech.sound(kind, pos and at and Text.relativeAngle(pos, at, yaw) or 0)
end

local function soundAt(name, actor, volume, pitch)
  local pos, yaw = Game.where()
  local at = Game.position(actor)
  if not pos or not at then return end
  Speech.sound(name, Text.relativeAngle(pos, at, yaw), (volume or 1) * (1 - 0.6 * math.min(1, Text.distance(pos, at) / RANGE)), pitch)
end

local function whereIs(actor)
  local pos, yaw = Game.where()
  local at = Game.position(actor)
  return pos and at and Loc.get("DIRECTION", Text.clock(Text.relativeAngle(pos, at, yaw)), math.floor(Text.distance(pos, at) + 0.5)) or ""
end

-- Regular checks ---------------------------------------------------------------------------------------------------

-- Sources of corruption in the last fight; they last only a few seconds, so the search is quick and only made there.
local COLOURS = { [0] = YELLOW, PURPLE, RED }
local sources = {}
local function corruption()
  if #World.of("BP_ConjuredDragon_C") == 0 then return end
  local now = {}
  for _, s in ipairs(Game.all("BP_BossFightControlPoint_C")) do
    if Game.field(s, "Enable Hits") == true then
      local id = Game.address(s)
      now[id] = true
      soundAt("puzzle", s)
      if not sources[id] then
        local c = COLOURS[Game.try(function() return s.MySpawnParameters["ShieldType_12_E497A6394B399871CBF79EBEE9D2593A"] end)]
        Speech.output(Text.join({ Loc.get("SOURCE"), c and word(c[1]) or "", c and word(c[2]) or "", whereIs(s) }), false)
      end
    end
  end
  sources = now
end

-- Marks on the ground that are about to explode.
local marks = {}
local function blasts(pos)
  local now = {}
  for _, a in ipairs(Game.all("MunitionType_AOE_MultiFX")) do
    local id, at = Game.address(a), Game.position(a)
    now[id] = true
    if not marks[id] and at and Game.className(a) ~= "BP_AOE_MandrakeScream_C" and Text.distance(pos, at) < 15 then
      soundAt("alert", a)
      Speech.output(Text.join({ Loc.get("BLAST"), whereIs(a) }), true, false)
    end
  end
  marks = now
end

local state = {}
-- What changes on the target: shield, vulnerable or not to be hurt, phase of a boss.
local function watchTarget()
  local t = M.target
  if not Game.valid(t) or call(t, "IsDead") == true then M.target, state = nil, {} return end
  local info = character(t)
  if not info then return end
  local shield = M.shield(t)
  if state.shield and shield ~= state.shield then
    if shield == "" then Speech.sound("right") end
    Speech.output(shield == "" and Loc.get("SHIELD_GONE") or shield, false)
  end
  local weak, safe, phase = call(info, "IsVulnerable") == true, call(info, "IsInvincible") == true, call(info, "GetBossState")
  if weak and state.weak == false then Speech.sound("boost") Speech.output(Loc.get("VULNERABLE"), false) end
  if safe and state.safe == false then Speech.output(Loc.get("INVINCIBLE"), false) end
  -- A Dugbog on its back, or held by its tongue: the picture shows the moment to strike.
  local held
  if Game.className(t):find("Dugbog") then
    local function tagged(tag) return call(t, "HasTaskTag", { TagName = FName(tag) }) == true end
    held = tagged("NPC.Reaction.HangingByTongue") and "TONGUE" or tagged("NPC.Reaction.StuckOnBack") and "ONBACK" or nil
    if held and held ~= state.held then Speech.sound("boost") Speech.output(Loc.get(held), true, false) end
  end
  if type(phase) == "number" and phase > 1 and phase < 4 and state.phase and phase ~= state.phase then Speech.notify(Loc.get("PHASE", phase)) end
  state = { shield = shield, weak = weak, safe = safe, phase = phase, held = held }
end

-- Twice a second.
local round = 0
function M.poll()
  local pos = Game.where()
  if not pos then inCombat, loadout, bars, M.target = false, nil, nil, nil return end
  local p = Game.player()

  local text, set = M.spells()
  if loadout and set and set ~= loadout then Speech.output(text, true, false) end
  loadout = set or loadout

  local full, all = magic(p)
  if full and bars and full > bars and Config.combat_info then
    Speech.sound("right")
    Speech.notify(Text.join({ Loc.get("READY", word("Category_AncientMagic")), all > 1 and Loc.get("POSITION", full, all) or "" }))
  end
  bars = full

  local fighting = call(p, "InCombatMode") == true
  if not fighting then
    if inCombat and Config.combat_info then Speech.notify(Loc.get("COMBAT_END")) end
    inCombat, count, attacks, near, attacker, marks, sources = false, 0, {}, {}, nil, {}, {}
    return
  end
  round = round + 1
  near = M.enemies(pos)
  local n = #near
  if Config.combat_info and n > 0 and (not inCombat or n ~= count) then
    Speech.notify(Loc.get(inCombat and "ENEMIES_LEFT" or "COMBAT_START", n))
  end
  inCombat, count = true, n
  watchTarget()
  if round % 2 == 0 then corruption() else blasts(pos) end
end

-- Who the enemy fights: attacks on a companion are no danger.
local function atPlayer(actor)
  local t = call(Game.component(actor, "/Script/Phoenix.NPC_Component"), "GetTarget")
  return not Game.valid(t) or Game.address(t) == Game.address(Game.player())
end

-- The ring of the last dragon runs along the ground: the sound for "dodge" comes just before it arrives.
local rings = {}
local RING_LEAD = 0.45  -- seconds
local function pulse(pos, now)
  for id, r in pairs(rings) do
    local radius, centre = Game.field(r.actor, "PulseCurrentRadius"), Game.vec(Game.field(r.actor, "CenterPosition"))
    if type(radius) ~= "number" or not centre or Game.field(r.actor, "HasHitPlayer") == true or now - r.start > 10 then rings[id] = nil
    else
      local d = math.sqrt((pos.X - centre.X) ^ 2 + (pos.Y - centre.Y) ^ 2)
      local speed = r.radius and now > r.at and (radius - r.radius) / (now - r.at) or 0
      if not r.said and speed > 0 and radius < d and (d - radius) / speed < RING_LEAD then
        r.said = true
        if Config.parry_tones then Speech.sound("dodge", 0) end
      end
      r.radius, r.at = radius, now
    end
  end
end

-- Every 150 ms in a fight: a growl from the enemy that starts an attack, then the sound for "block" or "dodge".
local ready = {}
function M.tick()
  if not inCombat then return end
  local pos, yaw = Game.where()
  if not pos then return end
  local now = os.clock()
  pulse(pos, now)
  for _, e in ipairs(near) do
    if Game.valid(e.actor) then
      local s = attacks[e.id]
      if not s then
        s = { at = -10, ai = Game.component(e.actor, "/Script/Phoenix.EnemyAIComponent"), eye = Game.component(e.actor, "/Script/Phoenix.CallOutComponent") }
        attacks[e.id] = s
      end
      local attacking = call(s.ai, "IsAttacking") == true
      if attacking and not s.on and now - s.at > ATTACK_GAP and atPlayer(e.actor) then
        local at = Game.position(e.actor)
        local d = at and Text.distance(pos, at)
        if d and d <= RANGE then
          s.at, attacker = now, e.actor
          if Config.attack_sounds then Speech.sound("enemy", Text.relativeAngle(pos, at, yaw), 1 - 0.6 * d / RANGE) end
        end
      end
      s.on = attacking
      local info = Game.field(s.eye, "CurrentAttackStateInfo")
      local threat = info and Game.try(function() return info.AttackThreatState end)
      if threat ~= s.threat and (threat == BLOCK or threat == DODGE) and atPlayer(e.actor) then
        attacker = e.actor
        cue(threat == DODGE and "dodge" or "parry", e.actor)
      end
      s.threat = threat
    end
  end
  if not Config.cooldown_sound then return end
  for i, slot in ipairs(slots()) do
    local full = Game.field(slot, "isSpellFull")
    if full == true and ready[i] == false then Speech.sound("tick", 0, 0.6, 0.8 + i * 0.2) end
    ready[i] = full
  end
end

-- Events -----------------------------------------------------------------------------------------------------------

local function setTarget(actor)
  local id = Game.valid(actor) and Game.address(actor) or nil
  if id == (Game.valid(M.target) and Game.address(M.target) or nil) then return end
  M.target, state = id and actor or nil, {}
  if not id or not Config.read_targets then return end
  local hp, info = M.healthOf(actor), call(actor, "GetObjectStateInfo")
  local level = Game.valid(info) and call(info, "GetLevel")
  Speech.output(Text.join({ Loc.get("TARGET", M.nameOf(actor)), type(level) == "number" and level > 0 and Loc.get("LEVEL", math.floor(level)) or "",
    hp and Loc.get("HEALTH_LOW", hp) or "", M.shield(actor) }), true, false)
end

function M.init()
  Game.hook("/Game/UI/HUD/QuickAction/UI_BP_QuickHealthActions.UI_BP_QuickHealthActions_C:DisplayItemCount",
    function(_, n) M.potions = n and n:get() end)
  Game.hook(HUD .. "SetCurrentTargetActor", function(_, target) setTarget(val(target)) end)

  Game.hook(PARRY .. "BlueprintSetParryType", function(_, kind) cue(val(kind) == 1 and "dodge" or "parry") end)
  Game.hook(PARRY .. "BlueprintSetPerfectTimingState", function(_, on)
    if Config.parry_tones and val(on) == true then Speech.sound("tick", 0, 0.9, 1.8) end
  end)
  Game.hook(PARRY .. "OnOutroStarted", function(_, kind) if Config.parry_tones and val(kind) == 1 then Speech.sound("right", 0, 0.7) end end)
  Game.hook(INDICATOR .. "ReceiveIndicatorStart", function(ctx, _, dodge)
    cue(val(dodge) == true and "dodge" or "parry", Game.field(ctx:get(), "AttackingEnemy"))
  end)

  local boss, mark
  Game.hook(BOSS .. "UpdateBossTarget", function(_, target)
    local t = val(target)
    if not Game.valid(t) then boss = nil return end
    if Game.address(t) == boss then return end
    boss, mark = Game.address(t), 4
    Speech.notify(M.nameOf(t))
  end)
  Game.hook(BOSS .. "BossHealthChanged", function(_, target)
    local t = val(target)
    local hp = Game.valid(t) and M.healthOf(t)
    local quarter = hp and math.ceil(hp / 25)
    if quarter and mark and quarter < mark then Speech.notify(Loc.get("HEALTH_LOW", hp)) end
    mark = quarter or mark
  end)

  -- A spell that does nothing: a dull sound at the enemy.
  local dullAt = -10
  local function useless(byPlayer)
    return function(ctx, who)
      local actor, now = ctx:get(), os.clock()
      if now - dullAt < 1 or not Config.combat_info then return end
      local mine = byPlayer == "flag" and val(who) == true
        or byPlayer == "actor" and Game.valid(val(who)) and Game.address(val(who)) == Game.address(Game.player())
        or byPlayer == nil and Game.valid(M.target) and Game.address(actor) == Game.address(M.target)
      if not mine then return end
      dullAt = now
      soundAt("wall", actor, 0.8, 1.6)
    end
  end
  Game.hook(ENEMY .. "OnSpellIneffective", useless("actor"))
  Game.hook(ENEMY .. "OnSpellTooWeak", useless("actor"))
  Game.hook(ENEMY .. "OnLeviosoFailed", useless("flag"))
  for _, f in ipairs({ "OnAccioFailed", "OnDepulsoFailed", "OnFlipendoFailed", "OnWingardiumFailed", "OnFailedToFreeze" }) do
    Game.hook(ENEMY .. f, useless(nil))
  end

  -- Guardian of the Pensieve: the colour of the orb tells which spells hurt it.
  Game.hook(ORB .. "OrbActivated", function(ctx)
    Game.later(300, "orb", function(orb)
      local c = ({ [0] = RED, PURPLE, YELLOW })[Game.field(orb, "OrbColor")]
      if c then soundAt("puzzle", orb) Speech.output(Text.join({ Loc.get("ORB"), word(c[1]), word(c[2]) }), true) end
    end, ctx:get())
  end)
  Game.hook(ORB .. "OrbThrown", function(ctx) cue("dodge", ctx:get()) end)
  Game.hook(DRAGON .. "MakeDragonVulnerable", function() Speech.sound("boost") Speech.output(Loc.get("VULNERABLE"), true) end)
  Game.hook(DRAGON .. "MakeDragonInvulnerable", function() Speech.output(Loc.get("INVINCIBLE"), true) end)
  Game.hook(PULSE .. "StartPulseWaveScale", function(ctx)
    local a = ctx:get()
    rings[Game.address(a) or 0] = { actor = a, start = os.clock() }
    Speech.output(Loc.get("PULSE"), true, false)
  end)
  -- Dragon fire. What is said is where the flame points now.
  local function flame(at)
    local pos, yaw = Game.where()
    if not pos or not at then return end
    local angle = Text.relativeAngle(pos, at, yaw)
    if Config.parry_tones then Speech.sound("dodge", angle) end
    Speech.output(Text.join({ Loc.get("DRAGONFIRE"), Loc.get("DIRECTION", Text.clock(angle), math.floor(Text.distance(pos, at) + 0.5)) }), true, false)
  end
  Game.hook(SWEEP .. "CalculateInitialTargetPosition", function(ctx)
    Game.later(50, "sweep", function(a) if Game.valid(a) then flame(Game.vec(Game.field(a, "TargetPosition"))) end end, ctx:get())
  end)
  for _, f in ipairs({ "/Game/Pawn/NPC/Enemy/Character/Dragon/BP_Dragons_Base.BP_Dragons_Base_C:DragonFireStart",
    "/Game/Pawn/NPC/Enemy/Character/Dragon/BP_Dragons_Tortured.BP_Dragons_Tortured_C:DragonFireStart" }) do
    Game.hook(f, function(ctx) flame(Game.position(ctx:get())) end)
  end
  for _, f in ipairs({ "/Game/Pawn/NPC/Enemy/Character/Dragon/BP_Dragons_Base.BP_Dragons_Base_C:DragonFireStop",
    "/Game/Pawn/NPC/Enemy/Character/Dragon/BP_Dragons_Tortured.BP_Dragons_Tortured_C:DragonFireStop" }) do
    Game.hook(f, function() Speech.output(Loc.get("DRAGONFIRE_END"), false, false) end)
  end
  local MAMA = "/Game/Pawn/NPC/Enemy/Character/Dragon/BP_Dragons_Mama.BP_Dragons_Mama_C:"
  Game.hook(MAMA .. "MamaSpitFire01", function(ctx) flame(Game.position(ctx:get())) end)
  Game.hook(MAMA .. "DragonFireBall", function(ctx) flame(Game.position(ctx:get())) end)
  -- The tip of the wand glows: a talent changes the next spell of the row now.
  for _, f in ipairs({ "FinisherTimerElapsed", "HeavyFinisherTimerExpired" }) do
    Game.hook(WAND .. f, function() if Config.combat_info then Speech.sound("tick", 0, 0.8, 1.5) end end)
  end
  Game.hook(SOURCE .. "Warning Flicker", function(ctx) soundAt("alert", ctx:get(), 1, 1.4) end)
  Game.hook(SOURCE .. "Explode", function(ctx, mine) soundAt(val(mine) == true and "right" or "dodge", ctx:get()) end)

  Game.hook("/Game/Pawn/Player/BP_StealthTakedownInteractActor.BP_StealthTakedownInteractActor_C:Perceived_Interact", function(ctx)
    local a = ctx:get()
    if Game.field(a, "StealthAttackDisabled") == true then return end
    local enemy = Game.field(a, "AutoTargetEnemy")
    soundAt("right", Game.valid(enemy) and enemy or a)
    Speech.output(Text.join({ word("Action_StealthTakedown"), Game.keyOf("Interact", "F") }), true, false)
  end)

  -- Training: the next spell of the row.
  local function nextSpell(w)
    local names = Game.strings(Game.field(w, "Spell Names"))
    local i = Game.field(w, "currentSpellIndex")
    local id = type(i) == "number" and names[i + 1]
    if id then Speech.output(spellName((id:gsub("^Spell_", ""))), true, false) end
  end
  Game.hook(COMBO .. "OnRequiredSpellsChanged", function(ctx)
    Game.later(200, "combo", function(w)
      local names = {}
      for i, id in ipairs(Game.strings(Game.field(w, "Spell Names"))) do names[i] = spellName((id:gsub("^Spell_", ""))) end
      Speech.notify(table.concat(names, ", "))
    end, ctx:get())
  end)
  Game.hook(COMBO .. "UpdateSpellCarousel", function(ctx) nextSpell(ctx:get()) end)
  Game.hook(COMBO .. "OnComboReset", function(ctx) Speech.sound("wrong", 0, 0.7) nextSpell(ctx:get()) end)
  Game.hook(COMBO .. "OnComboCompleted", function() Speech.sound("arrived") end)

  Game.hook(DUEL .. "UI_BP_DuelTechnique_Item.UI_BP_DuelTechnique_Item_C:SetTechniqueData", function(_, _, _, desc, id, max)
    local s = Speech.clean(Text.format(Game.withKeys(Game.translate(val(desc))), val(max) or 1))
    id = Game.str(val(id))
    if s ~= "" and tasks[id] ~= s then tasks[id] = s Speech.notify(s) end
  end)
  Game.hook(DUEL .. "UI_BP_DuelTechniques.UI_BP_DuelTechniques_C:OnDuelTechniqueProgressCompletedByID", function(_, id)
    id = Game.str(val(id))
    if tasks[id] then Speech.sound("right") Speech.notify(Text.join({ tasks[id], Loc.get("DONE") })) tasks[id] = nil end
  end)
  Game.hook(DUEL .. "UI_BP_DuelTechniques.UI_BP_DuelTechniques_C:OnDuelTechniquesDone", function() tasks = {} end)

  local throwAt = -10
  local function throwable()
    if not inCombat or os.clock() - throwAt < 6 then return end
    throwAt = os.clock()
    local pos, yaw = Game.where()
    local at = Game.position(Game.first("BP_OppugnoIndicator_C"))  -- the mark sits on the object
    local near = pos and at and Text.distance(pos, at) < 60
    Speech.sound("item", near and Text.relativeAngle(pos, at, yaw) or 0, 0.7)
  end
  Game.hook("/Game/UI/HUD/Reticles/UI_BP_Oppugno_Indicator.UI_BP_Oppugno_Indicator_C:Construct", throwable)
  Game.hook("/Game/UI/HUD/Reticles/UI_BP_Oppugno_Indicator_OffScreen.UI_BP_Oppugno_Indicator_OffScreen_C:Construct", throwable)
  -- Hits in a row: a number on the screen, said at every tenth.
  local tens = 0
  Game.hook("/Game/UI/HUD/ComboHUD/UI_BP_ComboHUD.UI_BP_ComboHUD_C:UpdateComboCount", function(_, _, n)
    n = val(n)
    if type(n) ~= "number" then return end
    if n // 10 > tens and Config.combat_info then Speech.output(tostring(n // 10 * 10), false, false) end
    tens = n // 10
  end)

  -- A potion wears off. The game also sends "active" again when another item is chosen, so each item keeps its own memory.
  local active = {}
  Game.hook("/Game/UI/HUD/QuickAction/UI_BP_QuickItemHUD.UI_BP_QuickItemHUD_C:SetTimerActive", function(ctx, on)
    local id = Game.str(Game.field(ctx:get(), "SelectedItemName"))
    on = val(on) == true
    if active[id] and not on and id ~= "" and id ~= "None" then Speech.notify(Loc.get("SPELL_OFF", Speech.clean(Game.translate(id)))) end
    active[id] = on
  end)
end

return M
