-- What is around: Page Up / Page Down go through the things near the player, nearest first.
-- Source: the game's own "can be targeted" component (people, enemies, chests, doors, plants...), puzzle parts, map beacons.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local Guide, Puzzles, Flight, Stealth = require("guide"), require("puzzles"), require("flight"), require("stealth")
local M = { items = {}, index = 0 }
local KEEP_LIST = 6      -- seconds: pressing again within this time goes on in the same list
local lastPress = -100

-- kind -> game text key, used when the thing has no name of its own
local WORDS = { chest = "Chest", door = "Door", enemy = "Enemy", plant = "Plant", person = "Category_Character" }
local KINDS = { { "chest", "chest" }, { "chest", "container" }, { "door", "door" }, { "plant", "plant" }, { "plant", "forag" },
                { "plant", "herb" }, { "item", "pickup" }, { "item", "page" }, { "item", "item" }, { "item", "collect" } }

local function kindOf(actor, class)
  if Game.isA(actor, "/Script/Phoenix.Enemy_Character") then return "enemy" end
  if Game.isA(actor, "/Script/Phoenix.NPC_Character") then return "person" end
  class = class:lower()
  for _, k in ipairs(KINDS) do if class:find(k[2], 1, true) then return k[1] end end
  return "place"
end

-- ECalloutActions, in order from 1: these names are also keys of the game's texts.
local ACTIONS = { "Action_Interact", "Action_Loot", "Menu_Pickup", "Action_Steal", "Action_Open", "Action_Close", "Action_Locked",
  "Action_Enter", "Action_Join", "Action_Use", "Action_Search", "Action_Sleep", "Action_Place", "Action_To", "Action_ReadMail",
  "Action_Sit", "Action_PickPlant", "Action_ForcePlant", "Action_Empty", "Action_Pet", "ActionID_Water", "ActionID_HarvestByproduct",
  "Action_LightTorch", "Action_WhisperPassword", "Action_Exit", "Action_TicklePear", "Action_Collect", "Action_Rotate",
  "Action_Unlock", "Action_Reveal", "Action_Roll", "Action_Travel", "Action_Wait" }

local function nameOf(component, kind)
  local text = Speech.clean(Game.translate(Game.field(component, "TargetText")))
  if text == "" and WORDS[kind] then text = Game.gameText(WORDS[kind]) or "" end
  local action = kind ~= "enemy" and kind ~= "person" and ACTIONS[Game.field(component, "CalloutAction") or 0]
  return Text.join({ text, action and Game.gameText(action) or "" })
end

-- Farther from the air.
function M.range() return Flight.on and Config.flight_scan_range or Config.scan_range end

local function build(pos)
  local items, seen = {}, {}
  local range, me = M.range(), Game.address(Game.player())
  local function add(actor, kind, name, at)
    local id = actor and Game.address(actor) or name
    if seen[id] or name == "" then return end
    local where = at or Game.position(actor)
    if not where then return end
    local d = Text.distance(pos, where)
    if d > range then return end
    seen[id] = true
    items[#items + 1] = { kind = kind, name = name, distance = d, actor = actor,
      position = function() return at or Game.position(actor) end }
  end
  for _, part in ipairs(Puzzles.parts()) do add(part.actor, "puzzle", part.name) end
  for _, c in ipairs(Game.all("CognitionStimuliSourceComponent")) do
    local actor = Game.try(function() return c:GetOwner() end)
    if Game.valid(actor) and Game.address(actor) ~= me and Game.field(actor, "bHidden") ~= true then
      local kind = kindOf(actor, Game.className(actor))
      if kind ~= "enemy" or Game.try(function() return actor:IsDead() end) ~= true then
        add(actor, kind, nameOf(c, kind))
      end
    end
  end
  local beacons = StaticFindObject("/Script/Phoenix.Default__BeaconManager")
  beacons = Game.valid(beacons) and Game.try(function() return beacons:Get() end)
  for _, b in ipairs(Game.objects(Game.field(beacons, "CurrentProximityHudBeacons"))) do
    local s = Speech.clean(Game.translate(Game.field(b, "BeaconLocName")))
    add(nil, "place", s, Game.vec(Game.field(b, "BeaconWorldPosition")))
  end
  table.sort(items, function(a, b) return a.distance < b.distance end)
  return items
end

function M.move(step)
  local pos, yaw = Game.where()
  if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
  local now = os.time()
  if now - lastPress > KEEP_LIST or #M.items == 0 then
    M.items, M.index = build(pos), 0
    if step < 0 then step = 1 end
  end
  lastPress = now
  if #M.items == 0 then Speech.output(Loc.get("NOTHING_NEAR", M.range()), true, false) return end
  M.index = math.max(1, math.min(#M.items, M.index + step))
  local item = M.items[M.index]
  local at = item.position()
  if not at then
    table.remove(M.items, M.index)
    M.index = M.index - (step > 0 and 1 or 0)
    return M.move(step)
  end
  Guide.chosen = item
  Speech.sound(item.kind, Text.relativeAngle(pos, at, yaw), 1 - 0.6 * math.min(1, Text.distance(pos, at) / M.range()))
  Speech.output(Text.join({ item.name, Guide.describe(pos, yaw, at),
    item.kind == "enemy" and Stealth.facingText(item.actor, at, pos) or "", Loc.get("POSITION", M.index, #M.items) }), true, false)
end

return M
