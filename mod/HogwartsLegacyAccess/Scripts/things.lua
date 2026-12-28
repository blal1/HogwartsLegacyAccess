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
}
local KINDNAMES = { { "^BP_HW_Toilet_", "T_TOILET" }, { "^BP_HW_Pastries_", "T_PASTRIES" }, { "^BP_HW_Candy_Bowl_", "T_SWEETBOWL" },
  { "^BP_Magical_%w*_?Interact", "T_SWEETBOWL" } }
-- Things that only stand there and break: BP_Int_BCProps_Pot_001_W_C...
local DECOR = { { "pot", "T_POT" }, { "jug", "T_JUG" }, { "crate", "T_CRATE" }, { "basket", "T_BASKET" }, { "bucket", "T_BUCKET" }, { "bottle", "T_BOTTLE" }, { "vase", "T_VASE" } }
function M.decor(actor)
  local rest = Game.className(actor):match("^BP_Int_(.*)")
  if not rest or rest:find("Cairn", 1, true) or rest:find("Fastidio", 1, true) then return nil end
  for _, d in ipairs(DECOR) do if rest:lower():find(d[1], 1, true) then return d[2] end end
  return "T_DECOR"
end
local function nameOfClass(actor)
  local class = Game.className(actor)
  if NAMES[class] then return Loc.get(NAMES[class]) end
  for _, k in ipairs(KINDNAMES) do if class:find(k[1]) then return Loc.get(k[2]) end end
  return ""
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
  return JUNK[s] and "" or s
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

local function named(id) id = Game.str(id) return id ~= "" and id ~= "None" and Speech.clean(Game.translate(id)) or "" end
local function minutes(seconds)
  if type(seconds) ~= "number" or seconds <= 0 then return "" end
  return Loc.get("TIME_LEFT", string.format("%d:%02d", seconds // 60, math.floor(seconds % 60)))
end

-- Cauldrons and pots of the Room of Requirement: what is in them, and how long it still takes.
function M.station(actor)
  if Game.isA(actor, "/Script/Phoenix.BrewingSite") then
    local s = Game.call(actor, "GetBrewingSiteState")
    local n = Game.call(s, "GetBrewingState")
    if n == 1 then return Text.join({ named(Game.call(s, "GetPotionID")), word("Menu_Brewing"), minutes(Game.call(s, "GetBrewingTimeRemaining")) }) end
    if n == 2 then return Text.join({ named(Game.call(s, "GetPotionID")), word("Complete") }) end
    return n == 0 and word("Menu_Empty") or ""
  elseif Game.isA(actor, "/Script/Phoenix.HerbPlot") then
    local s = Game.call(actor, "GetPlotState")
    local n, plant = Game.call(s, "GetGrowthState"), named(Game.call(s, "GetPlantID"))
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
