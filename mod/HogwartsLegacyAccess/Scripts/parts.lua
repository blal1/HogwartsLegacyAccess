-- Things of the world that belong to a mechanism: name, spell, and what a look at them tells (moved, open, 2 of 3...).
-- class: Blueprint class. name: Mod.txt, text: key of the game. done: field that is true when the part is finished.
-- count: fields "so many of so many". on: field, value, word. Solutions are never read out. Checked by scripts/check_names.py.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local World = require("world")
local M = {}
local NEAR, FAR = 15, 60  -- metres in which a change is spoken: parts, doors that count switches

local LIST = {
  -- Merlin trials
  { class = "BP_Merlin_Gazebo_C", name = "N_GAZEBO" },
  { class = "BP_Sphinx_Puzzle_A_Crystal_C", name = "N_CRYSTAL", done = "bCompleted" },
  { class = "BP_Sphinx_Puzzle_A_GlowBugs_C", name = "N_GLOWBUGS", done = "bComplete", on = { { "bIsActive", true, "S_FOLLOWS" } } },
  { class = "BP_Sphinx_Puzzle_B_Part_C", name = "N_BRAZIER", spell = "Incendio", done = "bDone", on = { { "bIsLit", true, "S_LIT" }, { "bIsLit", false, "S_UNLIT" } } },
  { class = "BP_Sphinx_Puzzle_C_Part_C", name = "N_PLATFORM", done = "bActivated" },
  { class = "BP_Sphinx_Puzzle_D_Part_C", name = "N_BALL", done = "bFinished" },
  { class = "BP_Sphinx_Puzzle_D_Bowl_C", name = "N_BOWL" },
  { class = "BP_Sphinx_Puzzle_E_Rock_C", name = "N_ROCK", done = "bSolved" },
  { class = "BP_Sphinx_Puzzle_E_Base_C", name = "N_ROCKBASE", done = "bSolved" },
  { class = "BP_Sphinx_Puzzle_H_Part_C", name = "N_TARGET" },
  { class = "BP_Sphinx_Puzzle_I_Part_C", name = "N_TARGET" },
  { class = "BP_Sphinx_Puzzle_K_Block_C", name = "N_CUBE" },
  { class = "BP_Sphinx_Puzzle_L_Part_C", name = "N_BROKEN", done = "bActive" },
  { class = "BP_MerlinBlocks_C", name = "N_CUBE" },
  -- Moths, castle
  { class = "BP_Moth_C", name = "N_MOTH", spell = "Lumos" },
  { class = "BP_MothTarget_C", name = "N_MOTHSOCKET", done = "Occupied" },
  { class = "BP_MothPictureFrame_C", name = "N_PAINTING", done = "Complete" },
  { class = "BP_MothSpinner2_C", name = "N_SPINNER", done = "bSpinnerSuccess", on = { { "Frozen", true, "S_HELD" } } },
  { class = "BP_MothDoor2_C", name = "N_MOTHDOOR", done = "IsOpen", door = true },
  { class = "BP_AstroDoorPillar_C", name = "N_PILLAR", spell = "Accio" },
  { class = "BP_FlyingKeySplineFollower_C", name = "N_FLYKEY" },
  { class = "BP_HW_FlyingKey_Cabinet_C", name = "N_KEYCABINET", done = "PuzzleComplete" },
  { class = "BP_Disillusionment_Chest_C", name = "N_EYECHEST" },
  { class = "BP_Disillusionment_Door_C", name = "N_EYEDOOR", done = "Activated" },
  { class = "BP_Arithmancy_Door_C", name = "N_SYMBOLDOOR", done = "PuzzleSolved" },
  { class = "BP_ArithmancyDice_C", name = "N_DIE" },
  { class = "BP_Parseltongue_Puzzle_C", name = "N_SNAKEDOOR", done = "PuzzleSolved" },
  { class = "BP_ViaductBridge_Torch_C", name = "N_FIREBOWL", on = { { "IsLit", true, "S_LIT" }, { "IsLit", false, "S_UNLIT" } } },
  { class = "BP_Viaduct_ManholeCover_C", name = "N_MANHOLE", on = { { "CanOpen", true, "S_CANOPEN" } } },
  { class = "BP_HW_ClockTower_Doors_C", name = "N_PENDULUM", on = { { "bFrozen", true, "S_HELD" }, { "bArresto", true, "S_HELD" } } },
  { class = "BP_HW_Collectible_FlyingBook_C", name = "N_FLYBOOK", spell = "Accio", gone = "Collected" },
  { class = "BP_GryffindorEntrance_C", text = "FT_HW_GryffindorCommonRoom", name = "N_HOUSEDOOR" },
  { class = "BP_HufflepuffEntrance_C", text = "FT_HW_HufflepuffCommonRoom", name = "N_HOUSEDOOR" },
  { class = "BP_RavenclawEntrance_C", text = "FT_HW_RavenclawCommonRoom", name = "N_HOUSEDOOR" },
  { class = "BP_SlytherinEntrance_C", text = "FT_HW_SlytherinCommonRoom", name = "N_HOUSEDOOR" },
  { class = "BP_HouseChest_C", text = "HouseChest" },
  { class = "BP_RoomOfAdmittance_Door_C", text = "Door" },
  { class = "BP_HST01_Portcullis_AccioRing_C", name = "N_RING", spell = "Accio" },
  { class = "BP_HST01_Portcullis_Spinner_C", name = "N_WHEEL", spell = "Depulso" },
  { class = "BP_Portcullis_Base_C", name = "N_PORTCULLIS", on = { { "isOpen", true, "S_OPEN" }, { "isOpen", false, "S_SHUT" } } },
  -- Dungeons and vaults
  { class = "BP_AccioSwitch_C", name = "N_PULLBLOCK", spell = "Accio", done = "Activated", on = { { "CorrectSwitch", true, "S_SYMBOL" }, { "Timed", true, "S_TIMED" }, { "SwitchDisabled", true, "S_NOPOWER" } } },
  { class = "BP_AccioPuzzleRing_C", name = "N_RING", spell = "Accio" },
  { class = "BP_FloatingPlatformAnchor_C", name = "N_RING", spell = "Accio" },
  { class = "BP_FloatingPlatform_C", name = "N_FLOAT", on = { { "PlayerOn", true, "S_ABOARD" }, { "Pulling", true, "S_MOVING" } } },
  { class = "BP_MagicSwitch_C", name = "N_SWITCH", spell = "BasicCast" },
  { class = "BP_Rune_C", name = "N_RUNE", spell = "BasicCast", done = "Locked", on = { { "Cleared", true, "S_ON" } } },
  { class = "BP_MagicTrigger_C", name = "N_PLATE", done = "Opening" },
  { class = "BP_PuzzleCube_Glacius_C", name = "N_CUBE", spell = "Glacius" },
  { class = "BP_PuzzleCube_Incendio_C", name = "N_CUBE", spell = "Incendio" },
  { class = "BP_PuzzleCube_Levioso_C", name = "N_CUBE", spell = "Levioso" },
  { class = "BP_DepulsoDoor_C", name = "N_HEAVYDOOR", spell = "Depulso", done = "DoorOpen" },
  { class = "BP_BreakableDoor_C", name = "N_WEAKDOOR", spell = "Confringo" },
  { class = "BP_CavDun10_HiddenWall_A_C", name = "N_WALL", on = { { "ButtonPushed", true, "S_ON" } } },
  { class = "BP_WindSpinner_C", name = "N_WHEEL", spell = "Depulso", on = { { "Frozen", true, "S_HELD" } } },
  { class = "BP_HangingObject_C", name = "N_HANGING", spell = "Confringo", gone = "IsBroken" },
  { class = "BP_BoneContainer_C", name = "N_BONEHEAP", spell = "Accio", done = "Opened" },
  { class = "BP_BoneCluster_C", name = "N_BONE", spell = "Accio", gone = "BonesLocked" },
  { class = "BP_BoneClusterTarget_C", name = "N_BONEPLACE", done = "Assembled" },
  { class = "BP_StackKey_C", name = "N_CUBE", spell = "Wingardium" },
  { class = "BP_StackLock_C", name = "N_CUBEBASE", done = "On" },
  { class = "BP_ChessPiece_C", name = "N_CHESSPIECE" },
  { class = "BP_ChessSlot_C", name = "N_CHESSSQUARE", done = "Open" },
  { class = "BP_S_PuzzleStone_C", name = "N_FLYSTONE", spell = "BasicCast" },
  { class = "BP_BarrelPuzzle_C", name = "N_PUSHBLOCK", spell = "Accio", done = "InBox" },
  { class = "BP_StatueHiddenDoor_C", name = "N_TURNWALL", on = { { "Rotating", true, "S_MOVING" } } },
  { class = "BP_PlatformRock_C", name = "N_LIFTROCK", spell = "Wingardium" },
  { class = "BP_Reparo_Leviosa_Platform_C", name = "N_RUIN", spell = "Reparo" },
  { class = "BP_ReparoCottage_C", name = "N_RUIN", spell = "Reparo" },
  { class = "BP_AncientGate_C", name = "N_ARCH", on = { { "isOn", true, "S_OPEN" }, { "isOn", false, "S_SHUT" } } },
  { class = "BP_AncientGateRotator_C", name = "N_TURNTABLE", spell = "Depulso" },
  { class = "BP_HauntedSwitch_C", name = "N_LAMPHOOK", done = "Active" },
  { class = "BP_HauntedLantern2_C", name = "N_LANTERN", spell = "Accio" },
  { class = "BP_SequenceTreasure_C", name = "N_LEAVES" },
  { class = "BP_TreasureArch_C", name = "N_ARCH", count = { "CurrentCircleCount", "TargetCircleCount" } },
  { class = "BP_Brazier_Incendio_Dragon_C", name = "N_DRAGON", spell = "Incendio", known = true },
  { class = "BP_Guardian_Leviosa_Statue_C", name = "N_GUARDIAN", spell = "Levioso", known = true },
  { class = "BP_FieldGuidePage_Reward_C", text = "FieldGuidePage", spell = "Accio" },
  { class = "BP_DevilsSnareAmbient_Base_C", name = "N_SNARE", spell = "Lumos" },
  { class = "BP_HW_BurnableVines_C", name = "N_VINES", spell = "Incendio" },
  { class = "BP_HangingSpiderSack_C", name = "N_EGGS", spell = "Confringo" },
  { class = "BP_SpiderEggs_C", name = "N_EGGS", spell = "Incendio" },
  { class = "BP_TV_FlipendoTile_C", name = "N_TILE", spell = "Flipendo", done = "bActive" },
  { class = "BP_WO_SeekDiveSpot_C", name = "N_DIVESPOT", gone = "LootCollected" },
  { class = "BP_EVJ_LeviosoKey2_C", name = "N_LEVERKEY", spell = "Levioso" },
  -- Doors that open when enough switches are on
  { class = "BP_CairnRuneDoor_C", name = "N_SEALED", done = "IsOpen", count = { "Counter", "#ofSwitches" }, door = true },
  { class = "BP_MagicDoor_C", name = "N_SEALED", count = { "Counter", "#ofSwitches" }, door = true },
  { class = "BP_SanctumDoor_C", name = "N_SEALED", done = "IsOpen", count = { "Counter", "#ofSwitches" }, door = true },
  { class = "BP_MagicJailDoor_C", name = "N_SEALED", count = { "Count", "#OfSwitches" }, door = true },
  { class = "BP_HER_BarrelEntrance_C", name = "N_SEALED", done = "Open?", count = { "Counter", "#ofSwitches" }, door = true },
  { class = "BP_HauntedShop_LanternDoor_C", name = "N_SEALED", done = "IsOpen", door = true },
  { class = "BP_DropChest_C", name = "N_HANGCHEST", count = { "Counter", "#ofSwitches" }, door = true },
  -- Goblin mines
  { class = "BP_GM_Boiler_C", name = "N_BOILER", spell = "Incendio" },
  { class = "BP_GM_PullPlatform_C", name = "N_PLATFORM", spell = "Accio", on = { { "bIsOnPullPlatform", true, "S_ABOARD" }, { "bIsMoving", true, "S_MOVING" } } },
  { class = "BP_GM_Elevator_C", name = "N_LIFT", on = { { "bIsBoilerActivated", false, "S_NOPOWER" }, { "bOnTheMove", true, "S_MOVING" }, { "bIsDoorOpen", true, "S_OPEN" } } },
  { class = "BP_GoblinLift_C", name = "N_LIFT", on = { { "bLiftHasPower", false, "S_NOPOWER" }, { "inMotion", true, "S_MOVING" }, { "isTop", true, "S_TOP" }, { "isTop", false, "S_BOTTOM" } } },
  { class = "BP_GM_GoblinCrank_C", name = "N_CRANK", on = { { "bHasPower", false, "S_NOPOWER" }, { "Turning", true, "S_MOVING" } } },
  { class = "BP_GM_ElevatorLever_C", name = "N_LEVER", on = { { "bIsActivated", true, "S_ON" } } },
  { class = "BP_GM_PressureReleaseHandle_C", name = "N_VALVE", on = { { "ValveOpen", true, "S_OPEN" } } },
  { class = "BP_GM_DoubleMechanicalDrawBridge_C", name = "N_DRAWBRIDGE", door = true, on = { { "bIsBridgeDown", true, "S_BRIDGEDOWN" }, { "bIsBridgeDown", false, "S_BRIDGEUP" } } },
  { class = "BP_GM_SingleMechanicalDrawBridge_C", name = "N_DRAWBRIDGE", door = true, on = { { "bIsBridgeDown", true, "S_BRIDGEDOWN" }, { "bIsBridgeDown", false, "S_BRIDGEUP" } } },
}

local byClass = {}
for _, p in ipairs(LIST) do World.want(p.class) byClass[p.class] = p end
for _, n in ipairs({ "BP_FloatingTorch_Puzzle_C", "Torch", "BP_COM_28_BrazierPuzzle_C", "BP_TV_FlipendoPuzzle_C" }) do World.want(n) end

function M.spell(id) return Game.gameText("Spell_" .. id) or Game.gameText(id) or id end
function M.knows(id)
  return Game.call(Game.default("SpellManagerBPInterface"), "IsUnlocked", FName("Spell_" .. id)) ~= false
end

local PLATE = { [0] = "Glacius", "Incendio", nil, "Levioso" }  -- E_SpellType; 2 is water, which no spell of the player makes
-- The drawings on the arithmancy doors, by PuzzleNumber: corner, corner, centre of both triangles. "3": the beast that stands for 3.
local BOARDS = {
  { "3", 2, 9, 0, 1, 4 }, { 0, 3, 5, "1", 4, 12 }, { "2", 2, 10, 3, 1, 7 }, { "5", 6, 17, "7", 0, 8 },
  { "8", 1, 13, 13, "3", 21 }, { 7, "9", 24, 11, "0", 14 }, { "6", "5", 15, 13, "0", 18 }, { 12, "8", 22, "7", "1", 9 },
  { "2", 15, 23, "3", "9", 19 }, { "2", 4, 6, 5, 1, 11 }, { 5, "8", 13, 3, "2", 14 }, { "2", 11, 21, "5", "9", 17 },
}
-- The plate on the wall beside each bowl of the viaduct.
local BOWLS = { BP_ViaductBridge_Torch2 = "SYM_CIRCLES", BP_ViaductBridge_Torch3 = "SYM_RAYS", BP_ViaductBridge_Torch4 = "SYM_TRICIRCLE",
  BP_ViaductBridge_Torch_2 = "SYM_SQUARE" }
-- What single fields do not tell.
local MORE = {
  BP_MagicTrigger_C = function(a) local s = PLATE[Game.field(a, "Spell")] return s and M.spell(s) or "" end,
  BP_StackLock_C = function(a)
    return Game.field(a, "Full") == true and Game.field(a, "On") ~= true and Loc.get("S_WRONGTURN") or ""
  end,
  BP_MothDoor2_C = function(a)
    local n = Game.field(a, "Counter")
    return type(n) == "number" and n >= 0 and n < 3 and Loc.get("PROGRESS", n, 3) or ""
  end,
  BP_MothSpinner2_C = function(a)
    if Game.field(a, "NonMoth") == true or Game.field(a, "bSpinnerSuccess") == true then return "" end
    local t = Game.field(a, "MothTargetActor")
    if not Game.valid(t) then return "" end
    return Game.field(t, "Occupied") == true and M.spell("Depulso") or Loc.get("S_NEEDSMOTH")
  end,
  BP_ArithmancyDice_C = function(a)
    local v = Game.field(Game.field(a, "AnimBP"), "DiceValue")
    if type(v) ~= "number" or v < 0 or v > 5 then return "" end
    local odd = Game.field(a, "Even") == false
    if v == 0 then return Loc.get(odd and "QMARK_2" or "QMARK_1") end
    return Loc.get("BEAST_" .. (odd and v * 2 - 1 or v * 2 - 2) // 1)
  end,
  -- The drawing appears on the door when it is touched for the first time.
  BP_Arithmancy_Door_C = function(a)
    if Game.field(a, "firstTime") ~= false then return "" end
    local b, out = BOARDS[Game.field(a, "PuzzleNumber")], {}
    if not b then return "" end
    for i, n in ipairs(b) do out[i] = type(n) == "string" and Loc.get("BEAST_" .. n) or n end
    return Loc.get("DIE_BOARD", table.unpack(out))
  end,
  BP_ViaductBridge_Torch_C = function(a)
    local v, symbol = Game.field(Game.field(a, "ABP"), "CurrentNumber"), BOWLS[Game.str(Game.call(a, "GetFName"))]
    if type(v) ~= "number" then return "" end
    return symbol and Loc.get("BOWL_AT", Loc.get(symbol), v // 1) or tostring(v // 1)
  end,
  BP_Viaduct_ManholeCover_C = function()
    return Loc.get("COVER_AT", Loc.get("SYM_RAYS"), Loc.get("SYM_CIRCLES"), Loc.get("SYM_TRICIRCLE"), Loc.get("SYM_SQUARE"))
  end,
  BP_HouseChest_C = function(a)
    local n = Game.field(Game.field(a, "AnimBP"), "NumTokens")
    return type(n) == "number" and Loc.get("POSITION", n, 16) or ""
  end,
  BP_RoomOfAdmittance_Door_C = function()
    local n = Game.call(Game.default("InventoryManagerInterface"), "GetCount", "Player0", FName("KeyOfAdmittance"), 0, 0, FName("ActorBackpack"), FName("None"))
    return n == 0 and Text.join({ Game.gameText("Action_Locked") or "", Game.gameText("KEYOFADMITTANCE") or "" }) or ""
  end,
  -- The eye that watches: awake when it sees the player, then it locks.
  BP_Disillusionment_Chest_C = function(a)
    local eye = Game.field(a, "AnimBP2")
    if Game.field(eye, "Open") == true then return Loc.get("S_OPEN") end
    return Game.field(eye, "Locked") == true and Loc.get("S_EYELOCKED") or Game.field(eye, "Awake") == true and Loc.get("S_EYEAWAKE") or Loc.get("S_CANOPEN")
  end,
  BP_Disillusionment_Door_C = function(a)
    local eye = Game.field(a, "AnimBP")
    return (Game.field(eye, "Locked") == true or Game.field(eye, "Awake") == true) and Text.join({ Loc.get("S_EYEAWAKE"), M.spell("Disillusionment") }) or ""
  end,
  BP_Moth_C = function(a)
    local s = Game.field(a, "CurrentState")  -- E_MothState
    return s == 1 and Loc.get("S_FOLLOWS") or s == 4 and Loc.get("S_LOST") or ""
  end,
  BP_Sphinx_Puzzle_K_Block_C = function(a)
    return Game.field(a, "bStarted") == true and Game.field(a, "bActive") == false and Loc.get("DONE") or ""
  end,
  BP_Merlin_Gazebo_C = function(a) return Game.field(a, "bCollected") == true and Loc.get("DONE") or "" end,
}

local function hidden(a) return Game.field(a, "bHidden") == true end

-- Finished things that are of no use any more.
local function gone(p, a)
  if p.gone and Game.field(a, p.gone) == true then return true end
  if not p.known then return false end
  local s = Game.call(a, "GetState")  -- 32: over; the spell must be known, as in the game
  return s == 32 or not M.knows(p.spell)
end

function M.state(p, a)
  if p.done and Game.field(a, p.done) == true then return Loc.get("DONE"), true end
  local out = {}
  for _, s in ipairs(p.on or {}) do
    if Game.field(a, s[1]) == s[2] then out[#out + 1] = Loc.get(s[3]) end
  end
  if p.count then
    local n, all = Game.field(a, p.count[1]), Game.field(a, p.count[2])
    if type(n) == "number" and type(all) == "number" and all > 0 and n >= 0 then
      if n >= all then return Loc.get("DONE"), true end
      out[#out + 1] = Loc.get("PROGRESS", n, all)
    end
  end
  if MORE[p.class] then out[#out + 1] = MORE[p.class](a) end
  return Text.join(out), false
end

function M.name(p) return p.text and Game.gameText(p.text) or p.name and Loc.get(p.name) or "" end
function M.partOf(actor) return byClass[Game.className(actor)] end

-- Name, state, spell. The spell is left out when the part is finished.
function M.describe(p, a, place)
  local state, done = M.state(p, a)
  return Text.join({ M.name(p), place and Loc.get("AT_" .. place) or "", state, not done and p.spell and Config.puzzle_help and M.spell(p.spell) or "" })
end

-- Trial archways: things of the other version of the room are there for the game, but nobody can see or touch them.
function M.behind()
  local out = {}
  for _, g in ipairs(World.of("BP_AncientGate_C")) do
    local red = Game.field(g, "IsRed")
    if type(red) == "boolean" then
      for _, a in ipairs(Game.objects(Game.field(g, red and "BlueTarget" or "RedTarget"))) do out[Game.address(a) or 0] = true end
    end
  end
  return out
end

local TORCH = { class = "BP_Torch_C", name = "N_BRAZIER", on = { { "bIsLit", true, "S_LIT" }, { "bIsLit", false, "S_UNLIT" } } }
local RING = { 2, 3, 5, 8, 7, 6, 4, 1 }  -- index in BrazierArray -> place word AT_n
local function slots(array)
  local out = {}
  if array ~= nil then Game.try(function() array:ForEach(function(i, e) local a = e:get() if Game.valid(a) then out[i] = a end end) end) end
  return out
end
-- Place of a tile among the eight of its treasure puzzle.
local function tilePlaces()
  local out = {}
  for _, puzzle in ipairs(World.of("BP_TV_FlipendoPuzzle_C")) do
    for i = 1, 8 do
      local id = Game.address(Game.field(Game.field(puzzle, "Tile" .. i), "ChildActor"))
      if id then out[id] = i end
    end
  end
  return out
end

-- { part, actor, place } of everything that is still there.
function M.all()
  local out, tiles = {}, tilePlaces()
  for _, p in ipairs(LIST) do
    for _, a in ipairs(World.of(p.class)) do
      if not hidden(a) and not gone(p, a) then out[#out + 1] = { part = p, actor = a, place = tiles[Game.address(a)] } end
    end
  end
  for _, puzzle in ipairs(World.of("BP_FloatingTorch_Puzzle_C")) do
    for _, a in ipairs(Game.objects(Game.field(puzzle, "TorchBP"))) do out[#out + 1] = { part = TORCH, actor = a } end
  end
  -- Eight braziers in a ring, as on Henrietta's map: the far side from the way in is the top.
  for _, puzzle in ipairs(World.of("BP_COM_28_BrazierPuzzle_C")) do
    for i, a in pairs(slots(Game.field(puzzle, "BrazierArray"))) do out[#out + 1] = { part = TORCH, actor = a, place = RING[i] } end
  end
  return out
end

-- Twice a second: says what changes near the player, for example "sealed door, 2 of 3 done".
local before = {}
function M.poll()
  if not Config.puzzle_help then return end
  local pos, yaw = Game.where()
  if not pos then before = {} return end
  local now = {}
  for _, t in ipairs(M.all()) do
    local at = Game.position(t.actor)
    if at and Text.distance(pos, at) <= (t.part.door and FAR or NEAR) then
      local id = Game.address(t.actor)
      local text, done = M.state(t.part, t.actor)
      now[id] = text
      if before[id] and before[id] ~= text and text ~= "" then
        if done then Speech.sound("right", Text.relativeAngle(pos, at, yaw)) end
        Speech.notify(Text.join({ M.name(t.part), t.place and Loc.get("AT_" .. t.place) or "", text }))
      end
    end
  end
  before = now
end

M.list = LIST
return M
