-- What a thing of the world is called and in which state it is. Used by the list (scan.lua) and by the prompt (interact.lua).
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local Parts = require("parts")
local M = {}
local COGNITION = "/Script/Cognition.CognitionStimuliSourceComponent"

-- kind -> game text key, used when the thing has no name of its own
local WORDS = { chest = "Chest", door = "Door", enemy = "Enemy", plant = "Plant", person = "Category_Character" }
local KINDS = { { "chest", "chest" }, { "chest", "container" }, { "door", "door" }, { "plant", "plant" }, { "plant", "forag" },
                { "plant", "herb" }, { "item", "pickup" }, { "item", "page" }, { "item", "item" }, { "item", "collect" } }

function M.kindOf(actor)
  if Game.isA(actor, "/Script/Phoenix.Enemy_Character") then return "enemy" end
  if Game.isA(actor, "/Script/Phoenix.Creature_Character") then return "beast" end
  if Game.isA(actor, "/Script/Phoenix.NPC_Character") then return "person" end
  if Game.isA(actor, "/Script/Phoenix.InventoryObject") then return "item" end
  local class = Game.className(actor):lower()
  for _, k in ipairs(KINDS) do if class:find(k[2], 1, true) then return k[1] end end
  return "place"
end

-- ECalloutActions, in order from 1: these names are also keys of the game's texts. Equip, Invoke, ForcePlant have no text; PlaceToken is a plural pattern.
local ACTIONS = { "Action_Interact", "Action_Loot", "Menu_Pickup", "Action_Steal", "Action_Open", "Action_Close", "Action_Locked",
  "Action_Enter", "Action_Join", "Action_Use", "Action_Search", "Action_Sleep", "Action_Place", "Action_To", "Action_ReadMail",
  "Action_Sit", "Action_PickPlant", "Action_Use", "Action_Empty", "Action_Pet", "ActionID_Water", "ActionID_HarvestByproduct",
  "Action_LightTorch", "Action_WhisperPassword", "Action_Exit", "Action_TicklePear", "Action_Collect", "Action_Rotate",
  "Action_Unlock", "Action_Reveal", "Action_Roll", "Action_Travel", "Action_Wait", "action_begin", "Action_StealthTakedown",
  "Action_Identify", "Action_Inspect", "Action_Use", "Action_Investigate", "Action_Start", "Action_Use", "Action_Place",
  "Action_Talk", "Action_View", "Action_Read", "Action_Dive", "Action_ViewPensieve" }
M.ACTIONS = ACTIONS

-- Things whose class the game never names, or names with a developer's note.
local NAMES = {
  BP_HW_Piano_Interact_C = "T_PIANO", BP_HW_Sink_Interact_C = "T_SINK", BP_HW_Phonograph_Interact_C = "T_GRAMOPHONE",
  BP_OL_StoneSkipping_Interaction_C = "T_STONES", BP_Shrub_Interact_Master_C = "T_SHRUB", BP_Honeydukes_CottonCandyMachine_Interact_C = "T_COTTON",
  BP_Zonkos_Can_Mystery_Interact_C = "T_CAN", BP_Zonkos_Can_interact_Parent_C = "T_CAN", BP_Zonkos_JackInTheBox_Interact_C = "T_JACK",
  BP_Zonkos_Marionette_Candy_Interact_C = "T_PUPPET", BP_Zonkos_TNT_Cabinet_C = "T_FIREWORKS",
  BP_AVM_02_Poacher_Clue_Cages_C = "T_CAGES", BP_AVM_02_Poacher_Clue_Skins_C = "T_SKINS", BP_AVM_02_Poacher_Clue_Tents_C = "T_TENTS",
  BP_EVC_CurseObject2_C = "T_CURSED", BP_EVC_CurseObject3_C = "T_CURSED", BP_EVC_HouseInvestigatable_C = "T_HOUSEDOOR",
  BP_HER_ArchieSatchel_C = "T_SATCHEL", BP_NTR_DeadPoacher_C = "T_DEADPOACHER",
  -- Found by reading every level (docs/research/levels.md). "=Key": a text of the game.
  BP_CoinPouch_C = "T_POUCH", BP_Horklump_C = "=HorklumpJuice", BP_LeechForagable_C = "=LeechJuice", BP_LacewingFly_C = "=LacewingFlies",
  BP_FastTravel_PillarPlaque_C = "=FastTravel", BP_AncientMagicHotSpot_C = "=AncientMagicSingular", BP_Pensieve_C = "=Pensieve",
  BP_DeadNPC_Loot_C = "=Corpse", BP_HOG_DeadBody_C = "=Corpse", BP_TV_DeadBody_C = "=Corpse", BP_M_DeadSpider_C = "T_DEADSPIDER",
  BP_Hog_LibraryDrawer_C = "=LibraryDrawer", BP_Mannequin_Actor_C = "=Mannequin_Bust_M", BP_TrainingDummy_Metal_C = "=TrainingDummy",
  BP_HW_GorgonPainting_C = "=LORE_EntranceHall_MedusaPainting", BP_NTR_MoonstonePickup_C = "=Moonstone",
  BP_BreakableWall_C = "T_BREAKWALL", BP_LG_BreakableStoneWall_C = "T_BREAKWALL", BP_LargeBreakableWallBase_C = "T_BREAKWALL",
  BP_Vault_Door_Bombarda_C = "T_BREAKWALL", BP_Destructible_IceWall_Animated_C = "T_ICEWALL", BP_EggSackA_C = "T_EGGSAC",
  BP_Grindstone_interact_C = "T_GRINDSTONE", BP_Spitton_Interact_C = "T_SPITTOON", BP_Anvil_Interact_C = "T_ANVIL",
  BP_HM_AxeStump_Interact_C = "T_WOODBLOCK", BP_HW_Skeleton_Interact_C = "T_SKELETON", BP_HW_WindowKnock_Interact_C = "T_WINDOW",
  BP_DragonPatformLever_C = "T_LEVER", BP_DragonEgg_Cage_C = "T_CAGE", BP_BeastCages_C = "T_CAGE", BP_HER_01_ArchiCage_C = "T_CAGE",
  BP_BeastInTrap_C = "T_TRAPPED", BP_DragonWagon_Temp_C = "T_DRAGONWAGON", BP_CairnCrawlDoorA_C = "T_BACK", BP_Hamlet_TrapDoor_C = "T_TRAPDOOR",
  BP_LibrarySecretDoor_C = "T_OWLDOOR", VFX_BP_HW_CT_FountainStatue_C = "T_STATUE", BP_FGM_FirstStatue_C = "T_JACKDAW", BP_OneEyedWitch_C = "T_WITCH",
  BP_HeadMaster_Staircase_C = "=LORE_Grandstaircase_Gargoyle", BP_HW_ToadChoir_C = "T_TOADS", BP_OLI_HandBell_C = "T_BELL",
  BP_FGM_01_StatuePerch_C = "T_PEDESTAL", BP_DM_ToastPedestal_C = "T_PEDESTAL", BP_NTR_EggDeliver_C = "T_SPOT", BP_NTR_MoonstoneDeliver_C = "T_SPOT",
  BP_OwleryCover_C = "T_HANDLECOVER", BP_COM_04_FlyingBook_C = "T_FLYBOOK", BP_BookOpening_C = "=Book", BP_DM_IsidoraPortal_C = "T_PORTAL",
  BP_HER_Clues_C = "T_CLUE", BP_AVM_02_Poacher_Clue_C = "T_CLUE", BP_SR_Interact_C = "T_EXAMINE", BP_FGB_Interact_C = "T_EXAMINE",
  BP_FGD_InteractScreen_C = "T_SCREEN", BP_FIG01_InteractableVOTrigger_C = "T_CUBE", BP_FIG01_ShutterGate_C = "=Gate",
  BP_FIG01_ReparoObstacleTemp_C = "T_TROLLARMOR", BP_PercivalDungeon_BridgeRepair_C = "T_BROKENBRIDGE", BP_COM03_LeviosaScaffold_01_C = "T_SCAFFOLD",
  BP_HauntedBox_C = "T_JACK", BP_HauntedLadder_C = "N_LADDER", BP_WE_IceGarden_Plaque_C = "T_PLAQUE", BP_WE_ReadAllAboutIt_C = "T_NEWS",
  BP_EVC_CurseObject1_C = "T_CURSED", BP_EVC_MagicalWell_C = "T_OLDWELL", BP_EVC_MarredPortrait_C = "T_MARRED", BP_EVC_Overlook_Station_C = "T_EXAMINE",
  BP_EVC_TriptychStation_C = "T_TRIPTYCH", BP_FGM_BirdBath_C = "T_BIRDBATH", BP_OEW_ElevatorLever_C = "T_LEVER", BP_RolandOaksDoor_C = "T_CELLDOOR",
  BP_WE_EnchantedScarecrow_C = "T_SCARECROW", BP_WE_Mirage_Actor_Snowman_C = "T_SNOWMAN", BP_Interact_SetStat_C = "T_PASSAGE",
  BP_Telescope_C = "=Quest_ZZS_Telescope", BP_Hamlets_RichPaperGeneral_C = "=QUEST_WE_DEADNPC_NOTE_BIRDS01",
  BP_TV_01_TalkingWell_C = "T_WELL", BP_Zonkos_BalloonLauncher_C = "T_BALLOONS", BP_GM_PlayerCart_C = "T_CART",
  BP_GM_PlayerCartPlatform_C = "T_CARTSTOP", BP_CrokinoleBall_C = "T_BALL", BP_OwlStation_C = "=Owl", BP_PearDoor_C = "T_PEAR",
  BP_GobMine_SteamDoor_C = "=Door", BP_GobMine_DoubleDoor_C = "=Door", BP_MagicGate_C = "=Gate", BP_Swing_Open_Gate_GobTempCamp_C = "=Gate",
  BP_Goblin_BrokenDoor_C = "=Door", BP_AVM_02_EggroomDoor_C = "=Door", BP_EVL_ComplimentDoor_C = "=Door",
  -- Models of the furniture of the Room of Requirement that stand in for something else.
  BP_Dungeon_Pen_Writing_C = "=Sanc_Desk",
}
-- Only when the thing itself carries no name.
local LATER = { { "^BP_WorldTeleport_C$", "T_PASSAGE" }, { "^BP_INT_Interact_C$", "T_PASSAGE" }, { "Key_C$", "T_KEY" },
  { "Note%d*_C$", "=QUEST_WE_DEADNPC_NOTE_BIRDS01" }, { "Journal%d*_C$", "=Quest_FGM_SLY_Journal" },
  { "HealingPotion", "=WoundCleaning" }, { "^BP_HW_FreeStandingClock", "T_CLOCK" }, { "^BP_HW_Desk_", "=Sanc_Desk" },
  { "^BP_HW_Bookcase_", "=Sanc_Bookcase_01_Dwiz" }, { "^BP_HW_Cabinet_", "T_FURNITURE" }, { "^BP_HW_OrnamentStand_", "T_FURNITURE" }, { "^BP_HW_WallPiece_", "T_FURNITURE" } }
local KINDNAMES = { { "^BP_HW_Toilet_", "T_TOILET" }, { "^BP_HW_Pastries_", "T_PASTRIES" }, { "^BP_HW_Candy_Bowl_", "T_SWEETBOWL" },
  { "^BP_Magical_%w*_?Interact", "T_SWEETBOWL" }, { "^BP_HW_PrefectBathtub_Taps", "T_SINK" }, { "^BP_HW_Cup_interact_", "T_CUP" }, { "^BP_HW_Fireplace_Interact", "T_FIREPLACE" },
  { "^BP_HW_Globe_", "=Globe" }, { "^BP_HW_Armi_Sphere_", "=Sanc_ArmilarySphere_02" }, { "^BP_HW_Apple_Bowl", "T_FRUIT" }, { "^BP_HW_Nuts_Bowl", "T_NUTS" },
  { "^BP_HW_DisplayCase_%u_Interact", "T_SHOWCASE" }, { "^BP_HW_Interact_HonkDaff", "T_DAFFODIL" }, { "^BP_HM_%w*[Cc]akes?A?B?_Interact", "T_PASTRIES" },
  { "^BP_Corpse_Container_Woodlouse", "T_DEADSPIDER" }, { "^BP_Corpse_Container_", "=Corpse" } }
-- Things that only stand there and break: BP_Int_BCProps_Pot_001_W_C...
local DECOR = { { "pot", "T_POT" }, { "jug", "T_JUG" }, { "crate", "T_CRATE" }, { "basket", "T_BASKET" }, { "bucket", "T_BUCKET" }, { "bottle", "T_BOTTLE" }, { "vase", "T_VASE" } }
function M.decor(actor)
  local rest = Game.className(actor):match("^BP_Int_(.*)")
  if not rest or rest:find("Cairn", 1, true) or rest:find("Fastidio", 1, true) then return nil end
  for _, d in ipairs(DECOR) do if rest:lower():find(d[1], 1, true) then return d[2] end end
  return "T_DECOR"
end
local function named(key)
  if key:sub(1, 1) ~= "=" then return Loc.get(key) end
  return Speech.clean(Game.translate(key:sub(2)))  -- "Globe" is "Globe" in some languages: gameText would say "unknown"
end
local function nameOfClass(actor)
  local class = Game.className(actor)
  if NAMES[class] then return named(NAMES[class]) end
  for _, k in ipairs(KINDNAMES) do if class:find(k[1]) then return named(k[2]) end end
  return ""
end
M.nameOfClass = nameOfClass

-- What can be picked up or conjured knows its entry in the game's data: "Dittany", "Quest_GT02_Map"...
-- GenericBreakable, IncendioBrazier: how it burns or breaks, not what it is; these have no text.
local function nameOfItem(actor)
  local id = Game.str(Game.call(Game.call(Game.default("ObjectStateManager"), "GetObjectStateInfo", actor), "GetDbId"))
  if id == "" or id == "None" then return "" end
  return Speech.clean(Game.gameText(id) or Game.gameText(id .. "_Plant") or Game.gameText((id:gsub("_Foragable$", ""))) or "")
end

function M.component(actor) return Game.component(actor, COGNITION) end

local JUNK = { ["NOT_SET"] = true, ["INTERAC STATION"] = true, ["[Description]"] = true }
-- The name the game gives this thing, or "". Some fields hold notes of the developers.
function M.ownName(component, actor)
  local own = nameOfClass(actor)
  if own ~= "" then return own end
  local raw = Game.str(Game.field(component, "TargetText"))
  if not JUNK[raw] and not raw:lower():match("^action_") then
    local s = Speech.clean(Game.translate(raw))
    if s ~= "" then return s end
  end
  local s = Speech.clean(Game.translate(Game.field(actor, "ObjectName")))
  if s ~= "" and not JUNK[s] then return s end
  s = nameOfItem(actor)
  if s ~= "" then return s end
  local class = Game.className(actor)
  for _, k in ipairs(LATER) do if class:find(k[1]) then return named(k[2]) end end
  return ""
end

function M.action(component)
  local key = ACTIONS[Game.field(component, "CalloutAction") or 0]
  return key and (Game.gameText(key) or key == "Action_Rotate" and Loc.get("ROTATE")) or ""
end

-- Can not be used now: the game draws the key grey.
function M.greyed(component) return Game.field(component, "bGrayOutButton") == true end
function M.mustHold(component)
  local t = Game.field(component, "ChargeTime")
  return type(t) == "number" and t > 0
end

local LEVELS = { [0] = "Alohomora", "Alohomora_L2", "Alohomora_L3" }
-- "locked, Alohomora II, unavailable" or "".
function M.lock(actor)
  local lock = Game.component(actor, "/Script/Phoenix.LockableComponent")
  local locked = Game.field(actor, "IsLocked") == true
  if lock then locked = Game.field(lock, "Locked") == true end
  if not locked then return "" end
  local pad = Game.component(actor, "/Script/Phoenix.PadlockComponent")
  local level = Game.field(pad, "LockDifficulty") or Game.isA(actor, "/Script/Phoenix.PadlockDoor") and Game.call(actor, "GetLockDifficulty")
  local parts = { Game.gameText("Action_Locked") or "" }
  if level == 3 then
    parts[2] = Loc.get(Game.call(lock, "HasKey") == true and "KEY_HAVE" or "KEY_NEEDED")
  else
    parts[2] = LEVELS[level] and Game.gameText(LEVELS[level]) or ""
    if lock and Game.call(lock, "CanPlayerUseAlohomoraOnLock") == false and Game.call(lock, "CanPlayerOpenLock") == false then
      parts[3] = Game.gameText("Menu_Locked") or ""
    end
  end
  local time = Game.str(Game.field(lock, "ScheduleUnlockedTime"))
  if time ~= "" then parts[#parts + 1] = Loc.get("OPENS_AT", time) end
  return Text.join(parts)
end

local function word(key) return Game.gameText(key) or "" end

-- Beasts of the player: male or female, hungry, needs brushing, something to collect.
function M.beast(actor)
  local s = Game.call(Game.manager("CreatureManager"), "BP_GetCreatureStateByActor", actor)
  if not Game.valid(s) then return "", "" end
  local male = Game.call(s, "GetIsMale")
  local parts = { type(male) == "boolean" and word(male and "Male" or "Female") or "",
                  Game.call(s, "IsAlbino") == true and word("Creature_Albino") or "" }
  if Game.call(s, "IsCreatureCaptured") == true then
    if Game.call(s, "IsNeedMet", 0) == false then parts[#parts + 1] = Loc.get("HUNGRY") end
    if Game.call(s, "IsNeedMet", 1) == false then parts[#parts + 1] = Loc.get("UNBRUSHED") end
    if Game.call(s, "GetIsByproductReady") == true then parts[#parts + 1] = word("Action_Harvest") end
  end
  return Text.join(parts), Speech.clean(Game.str(Game.call(s, "GetTranslatedCreatureDisplayName")))
end

local function idName(id) id = Game.str(id) return id ~= "" and id ~= "None" and Speech.clean(Game.translate(id)) or "" end
local function minutes(seconds)
  if type(seconds) ~= "number" or seconds <= 0 then return "" end
  return Loc.get("TIME_LEFT", string.format("%d:%02d", seconds // 60, math.floor(seconds % 60)))
end

-- Cauldrons and pots of the Room of Requirement: what is in them, and how long it still takes.
function M.station(actor)
  if Game.isA(actor, "/Script/Phoenix.BrewingSite") then
    local s = Game.call(actor, "GetBrewingSiteState")
    local n = Game.call(s, "GetBrewingState")
    if n == 1 then return Text.join({ idName(Game.call(s, "GetPotionID")), word("Menu_Brewing"), minutes(Game.call(s, "GetBrewingTimeRemaining")) }) end
    if n == 2 then return Text.join({ idName(Game.call(s, "GetPotionID")), word("Complete") }) end
    return n == 0 and word("Menu_Empty") or ""
  elseif Game.isA(actor, "/Script/Phoenix.HerbPlot") then
    local s = Game.call(actor, "GetPlotState")
    local n, plant = Game.call(s, "GetGrowthState"), idName(Game.call(s, "GetPlantID"))
    if n == 2 then return Text.join({ plant, word("Complete") }) end
    if plant == "" then return n == 0 and word("Menu_Empty") or "" end
    return Text.join({ plant, Loc.get("GROWING"), minutes(Game.call(s, "GetGrowthTimeRemaining")) })
  elseif Game.isA(actor, "/Script/Phoenix.SanctuaryItemGenerator") then
    -- Chopping station, hopping pot, composter: what floats above them.
    local w = Game.field(actor, "ProgressWidget")
    local what = Speech.clean(Game.widgetText(Game.field(w, "ItemName")))
    return Text.join({ what, Game.call(Game.field(w, "CompleteSwitcher"), "GetActiveWidgetIndex") == 1 and word("Complete") or "" })
  end
  return ""
end

-- Emptied or collected things often stay in the world.
function M.used(actor, kind)
  if kind == "chest" and Game.field(actor, "Open") == true then return true end
  return Game.field(actor, "BagEmpty") == true or Game.field(actor, "Collected") == true or Game.field(actor, "bIsPickedUp") == true
    or (kind == "plant" and Game.field(actor, "CurrentState") == 2 and Game.className(actor):find("Forag", 1, true) ~= nil)
end

-- Full text; the second value is false for things without a name. prompt: also what the key does with living beings.
function M.describe(component, actor, kind, prompt)
  local part = Parts.partOf(actor)
  if part then return Text.join({ Parts.describe(part, actor), M.greyed(component) and word("Menu_Locked") or "" }), true end
  local name, extra = M.ownName(component, actor), ""
  if kind == "beast" then
    local own
    extra, own = M.beast(actor)
    if own ~= "" then name = own end
  elseif kind == "place" or kind == "plant" then
    extra = M.station(actor)
  end
  local has = name ~= ""
  local decor = M.decor(actor)
  if not has and decor then return Text.join({ Loc.get(decor), M.action(component) }), false end
  if not has then name = WORDS[kind] and Game.gameText(WORDS[kind]) or Loc.get(kind == "beast" and "N_BEAST" or "N_THING") end
  local alive = kind == "enemy" or kind == "person" or kind == "beast"
  return Text.join({ name, extra, (prompt or not alive) and M.action(component) or "", not alive and M.lock(actor) or "",
    M.greyed(component) and word("Menu_Locked") or "" }), has or WORDS[kind] ~= nil
end

return M
