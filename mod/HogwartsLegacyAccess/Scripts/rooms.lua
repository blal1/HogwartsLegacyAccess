-- Dungeons, treasure vaults and trials: what kind of room it is, hidden paths, walls of light, archways, the disc game, the haunted shop.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local World = require("world")
local M = {}
for _, n in ipairs({ "BP_PathPuzzle_C", "BP_GhostSteps_C", "BP_AncientGate_C", "BP_OL_Vault_C", "BP_DungeonInteract_C", "BP_CrokinoleMangager_C",
  "BP_FastidioFight_C", "BP_FastidioRockSmash_C", "BP_GM_Elevator_C", "BP_SequenceTreasure_C", "BP_FireBreathSection_C", "BP_ChessTileWhite_C",
  "BP_ConjuredDragon_FireBreathStraightSection_C", "BP_GM_BoilerPipe_C", "BP_GM_ConveyorBelt_C" }) do World.want(n) end

local function val(p) return p and p:get() end
local function near(class, pos, range)
  local best, bestD, bestAt = nil, range, nil
  for _, a in ipairs(World.of(class)) do
    local at = Game.position(a)
    local d = at and Text.distance(pos, at)
    if d and d < bestD then best, bestD, bestAt = a, d, at end
  end
  return best, bestAt
end

-- The path that Revelio shows ---------------------------------------------------------------------------------------

local OFF_PATH, AHEAD = 2, 3  -- metres beside the path that need a warning, steps ahead that sound
local shown = {}              -- paths the player has revealed: { actor, points }
local function reveal(ctx)
  local a = ctx:get()
  local id = Game.address(a)
  if shown[id] or Game.field(a, "active") ~= true then return end
  local points = {}
  for _, t in ipairs(Game.values(Game.field(a, "Locations"))) do points[#points + 1] = Game.vec(Game.try(function() return t.Translation end)) end
  if #points < 2 then return end
  shown[id] = { actor = a, points = points }
  Speech.output(Loc.get("PATH_SHOWN"), false)
end

local pathAt = -10
local function path(pos, yaw)
  for id, p in pairs(shown) do
    if not Game.valid(p.actor) or Game.field(p.actor, "active") ~= true then
      shown[id] = nil
    else
      local n, best = 1, math.huge
      for i, at in ipairs(p.points) do
        local d = Text.distance(pos, at)
        if d < best then n, best = i, d end
      end
      local now = os.clock()
      if best < 15 and n < #p.points and now - pathAt > 0.45 then
        pathAt = now
        local goal = p.points[math.min(#p.points, n + (best > OFF_PATH and 0 or AHEAD))]
        Speech.sound(best > OFF_PATH and "alert" or "guide", Text.relativeAngle(pos, goal, yaw), 0.9)
      end
    end
  end
end

-- What kind of room -------------------------------------------------------------------------------------------------

local KINDS = { { "Stack", "V_STACK" }, { "SwitchGrid", "V_GRID" }, { "Trigger", "V_PLATES" }, { "Torch", "V_TORCH" }, { "Bone", "V_BONE" },
  { "Chess", "V_CHESS" }, { "Arch", "V_ARCH" }, { "Sequence", "V_SEQUENCE" }, { "Vortex", "V_VORTEX" }, { "TrickWall", "V_WALL" },
  { "HiddenDoor", "V_WALL" }, { "RockShift", "V_SHIFT" }, { "Floor", "V_FLOOR" }, { "UnderwaterB", "V_STEPS" } }
-- F9 in or before a vault or dungeon; "" elsewhere.
function M.help()
  local pos = Game.where()
  if not pos then return "" end
  local vault = near("BP_OL_Vault_C", pos, 60)
  local value = vault and Game.field(vault, "Vault List")
  if type(value) == "number" then
    local lib = StaticFindObject("/Script/Engine.Default__KismetNodeHelperLibrary")
    local enum = StaticFindObject("/Game/Gameplay/Vaults/Blueprints/E_AVA_OL_VaultList.E_AVA_OL_VaultList")
    local name = Game.valid(enum) and Game.str(Game.call(lib, "GetEnumeratorUserFriendlyName", enum, value)) or ""
    for _, k in ipairs(KINDS) do
      if name:find(k[1], 1, true) then return Text.join({ Game.gameText("Map_TreasureVault") or "", Loc.get(k[2]) }) end
    end
  end
  local entrance = near("BP_DungeonInteract_C", pos, 25)
  local id = entrance and Game.str(Game.field(entrance, "DungeonName")) or ""
  if id == "" or id == "None" then return "" end
  return Text.join({ Speech.clean(Game.gameText(id) or ""), Speech.clean(Game.gameText(id .. "_desc") or "") })
end

-- Regular checks ------------------------------------------------------------------------------------------------------

local gate, scores, lift
-- An archway shows the same room in another version.
local function archway(pos)
  local g = near("BP_AncientGate_C", pos, 12)
  local id, red = Game.address(g), Game.field(g, "IsRed")
  if gate and gate.id == id and gate.red ~= red then Speech.sound("place") Speech.notify(Loc.get("OTHER_ROOM")) end
  gate = g and { id = id, red = red } or nil
end

local function discs(pos)
  local m = near("BP_CrokinoleMangager_C", pos, 25)
  if not m then scores = nil return end
  local a, b, still = Game.field(m, "Player1Score"), Game.field(m, "Player2Score"), Game.field(m, "BallsDoneMoving")
  if still ~= true or type(a) ~= "number" or type(b) ~= "number" then return end
  if scores and (scores[1] ~= a or scores[2] ~= b) then Speech.notify(Loc.get("SCORE", a, b)) end
  scores = { a, b }
end

-- The ghost of the shop: a growl where it is, a warning under things that fall.
local falling = {}
local function shop(pos, yaw)
  local fight = near("BP_FastidioFight_C", pos, 200)
  if not fight or Game.field(fight, "Dead") == true then falling = {} return end
  local at = Game.position(Game.field(fight, "Ghost"))
  if at and Game.call(Game.player(), "InCombatMode") == true then Speech.sound("enemy", Text.relativeAngle(pos, at, yaw), 0.6) end
  local now = {}
  for _, r in ipairs(World.of("BP_FastidioRockSmash_C")) do
    local place, id = Game.position(r), Game.address(r)
    if Game.field(r, "Moving") == true and place then
      now[id] = true
      if not falling[id] and Text.distance(pos, place) < 12 then
        Speech.sound("alert", Text.relativeAngle(pos, place, yaw))
        Speech.output(Loc.get("BLAST"), true, false)
      end
    end
  end
  falling = now
end

-- The lift of the mines kills whoever stands under it.
local function under(pos)
  local e, at = near("BP_GM_Elevator_C", pos, 30)
  local danger = e ~= nil and Game.field(e, "bOnTheMove") == true and Game.field(e, "PlayerInBox") ~= true and at.Z - pos.Z > 200
    and math.sqrt((at.X - pos.X) ^ 2 + (at.Y - pos.Y) ^ 2) < 400
  if danger and not lift then Speech.sound("alert") Speech.output(Loc.get("UNDER_LIFT"), true) end
  lift = danger
end

-- Floor that burns: heard from where it is, twice a second.
local function fire(pos, yaw)
  local best, bestD
  for _, a in ipairs(World.of("BP_FireBreathSection_C")) do
    local at = Game.field(a, "DamageAllowed") == true and Game.field(a, "FadingOut") ~= true and Game.position(a)
    local d = at and Text.distance(pos, at)
    if d and d < 6 and d < (bestD or 6) then best, bestD = at, d end
  end
  for _, a in ipairs(World.of("BP_ConjuredDragon_FireBreathStraightSection_C")) do  -- spikes that grow out of the floor
    local at = Game.position(a)
    local d = at and Text.distance(pos, at)
    if d and d < 6 and d < (bestD or 6) then best, bestD = at, d end
  end
  if best then Speech.sound("alert", Text.relativeAngle(pos, best, yaw), 0.7, 0.8) end
end

-- Steam and gas of the boilers, only while the jet hurts.
local steamSaid
local function steam(pos, yaw)
  local best, bestD, toxic
  for _, a in ipairs(World.of("BP_GM_BoilerPipe_C")) do
    local at = Game.field(a, "bShouldGiveDamage") == true and Game.vec(Game.call(Game.field(a, "Box"), "K2_GetComponentLocation"))
    local d = at and Text.distance(pos, at)
    if d and d < 6 and d < (bestD or 6) then best, bestD, toxic = at, d, Game.field(a, "bIsToxicPipe") == true end
  end
  if best then
    Speech.sound("alert", Text.relativeAngle(pos, best, yaw), 0.6, 1.3)
    if not steamSaid then Speech.output(Loc.get(toxic and "GASJET" or "STEAM"), true, false) end
  elseif steamSaid then
    Speech.sound("right", 0, 0.5)
  end
  steamSaid = best ~= nil
end

-- A belt under the feet carries the player back.
local onBelt = false
local function belt()
  local me, now = Game.address(Game.player()), false
  for _, a in ipairs(World.of("BP_GM_ConveyorBelt_C")) do
    if Game.field(a, "bIsConveyorActive") == true and Game.call(Game.field(a, "Box"), "IsOverlappingActor", Game.player()) == true and me then now = true end
  end
  if now and not onBelt then Speech.sound("alert") Speech.output(Loc.get("BELT"), true) end
  onBelt = now
end

-- The chess room of the shop: a tile cracks while somebody stands on it. The cracking rises with the risk, as the tile shakes under the player.
local SIDE = 110  -- centimetres from the middle of a tile to its edge
local tiles, tilesSaid, crackAt = {}, false, 0
local function chess(pos, yaw)
  local now, near_, under_ = {}, false, nil
  for _, t in ipairs(World.of("BP_ChessTileWhite_C")) do
    local at, id = Game.position(t), Game.address(t)
    if at and Text.distance(pos, at) < 25 then
      near_ = true
      local broken = Game.field(t, "Broken") == true
      now[id] = broken
      if broken and tiles[id] == false then Speech.sound("broken", Text.relativeAngle(pos, at, yaw)) end
      if not broken and math.abs(at.X - pos.X) < SIDE and math.abs(at.Y - pos.Y) < SIDE and pos.Z > at.Z - 50 and pos.Z - at.Z < 250 then under_ = t end
    end
  end
  tiles = now
  if near_ and not tilesSaid and under_ then
    tilesSaid = true
    Speech.output(Loc.get("TILES"), true)
  elseif not near_ then
    tilesSaid = false
  end
  local risk = under_ and Game.field(under_, "Risk")
  local clock = os.clock()
  if type(risk) == "number" and risk > 0.05 and risk <= 1 and clock - crackAt > 0.5 - 0.25 * risk then
    crackAt = clock
    Speech.sound("crack", 0, 0.4 + 0.5 * risk, 0.8 + 0.6 * risk)
  end
end

local count = 0
-- Four times a second.
function M.poll()
  local pos, yaw = Game.where()
  if not pos then shown, gate, scores, falling, tiles, tilesSaid = {}, nil, nil, {}, {}, false return end
  path(pos, yaw)
  chess(pos, yaw)
  count = count + 1
  if count % 2 == 0 then archway(pos) under(pos) fire(pos, yaw) steam(pos, yaw) belt() end
  if count % 4 == 0 and Config.puzzle_help then discs(pos) shop(pos, yaw) end
end

function M.init()
  for _, p in ipairs({ "/Game/Gameplay/Vaults/Blueprints/BP_PathPuzzle.BP_PathPuzzle_C:", "/Game/Gameplay/Blueprints/HauntedShop/BP_GhostSteps.BP_GhostSteps_C:" }) do
    for _, f in ipairs({ "OnBeginRevealFade", "OnHiddenObjectRevealed" }) do Game.hook(p .. f, reveal) end
  end
  local WALL = "/Game/VFX/Blueprints/BP_VFX_PensieveLightWall.BP_VFX_PensieveLightWall_C:"
  Game.hook(WALL .. "StartWall", function() Speech.sound("door") Speech.notify(Loc.get("WAY_SHUT")) end)
  Game.hook(WALL .. "EndWall", function() Speech.sound("right") Speech.notify(Loc.get("WAY_OPEN")) end)
  local SIGN = "/Game/VFX/Blueprints/VFX_BP_PuzzleDoor_Symbol.VFX_BP_PuzzleDoor_Symbol_C:"
  Game.hook(SIGN .. "Pass", function() Speech.sound("right") end)
  Game.hook(SIGN .. "Fail", function() Speech.sound("wrong") end)

  local boxAt = -10
  local function boxBack()
    if os.clock() - boxAt < 4 then return end
    boxAt = os.clock()
    Speech.sound("wrong", 0, 0.7)
    Speech.notify(Loc.get("BOX_BACK"))
  end
  local BOXES = "/Game/Environment/HST_01/Blueprints/BP_HST01_AccioPlatformPuzzleManager.BP_HST01_AccioPlatformPuzzleManager_C:"
  Game.hook(BOXES .. "ResetPuzzleBox", boxBack)
  Game.hook(BOXES .. "ReenableBox", boxBack)  -- the box left its place: the usual case
  -- Places where the game takes away running: said once, so that it does not seem a fault.
  local slowAt = -60
  Game.hook("/Game/Gameplay/Blueprints/Triggers/BP_NoSprintVolume.BP_NoSprintVolume_C:SetContextOnActor", function(_, actor, on)
    if val(on) ~= true or Game.address(val(actor)) ~= Game.address(Game.player()) or os.clock() - slowAt < 60 then return end
    slowAt = os.clock()
    Speech.notify(Loc.get("NO_SPRINT"))
  end)
  -- Summoner's Court: whose turn it is.
  Game.hook("/Game/UI/HUD/Challenges/UI_BP_AccioActivity.UI_BP_AccioActivity_C:OnDisplayGameMessage", function(_, key)
    Speech.notify(Speech.clean(Game.translate(val(key))))
  end)

  local GUIDEPAGE = "/Game/Gameplay/FieldGuide/Blueprints/BP_FieldGuideHotSpot.BP_FieldGuideHotSpot_C:"
  local hinted = {}
  Game.hook(GUIDEPAGE .. "EnteredHotSpotRadius", function(ctx)
    local a = ctx:get()
    local id = Game.address(a)
    if hinted[id] or Game.field(a, "bPageCollected") == true or Game.field(a, "FieldGuidePageRevealed") == true then return end
    hinted[id] = true
    Speech.sound("item", 0, 0.7)
    Speech.notify(Text.join({ Loc.get("PAGE_NEAR"), Game.gameText("Spell_Revelio") or "" }))
  end)
  local SPOT = "/Game/Gameplay/AncientMagic/Blueprints/BP_AncientMagicHotSpot.BP_AncientMagicHotSpot_C:"
  Game.hook(SPOT .. "PickupAbsorbed", function(ctx)
    local a = ctx:get()
    local n, all = Game.field(a, "PickupsAbsorbed"), Game.field(a, "PickupNum")
    Speech.sound("right")
    if type(n) == "number" and type(all) == "number" and all > 0 then Speech.notify(Loc.get("POSITION", n, all)) end
  end)
  Game.hook(SPOT .. "RevealTimerExpired", function() Speech.sound("wrong", 0, 0.7) end)
  Game.hook("/Game/VFX/Mechanics/Broom/Balloons/BP_BalloonGroup.BP_BalloonGroup_C:BalloonPopped", function(ctx)
    Game.later(100, "balloons", function(a)
      local n = 0
      for _, on in ipairs(Game.values(Game.field(a, "BalloonPoppedArray"))) do if on == true then n = n + 1 end end
      Speech.sound("right")
      if n > 0 then Speech.output(Loc.get("POSITION", n, 5), true, false) end
    end, ctx:get())
  end)
end

return M
