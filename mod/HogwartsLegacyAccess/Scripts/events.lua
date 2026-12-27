-- Things that happen in the world by themselves (ghosts, butterflies, the hedge maze...), and what the map counts in each region.
-- A sighted player sees them from afar; they are named once, with their direction, and stand in the list of Page Up / Page Down.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local World = require("world")
local M = {}
local SEEN, FORGET = 35, 80  -- metres: when an event is named, when it can be named again

-- class, name: Mod.txt, text: key of the game, when: field and value that must be true, at: field with the actors that move.
local LIST = {
  { class = "BP_WE_FollowButterfliesNative_C", text = "Butterflies", at = "Butterflies" },
  { class = "BP_Loose_Snitch_C", name = "W_SNITCH" },
  { class = "BP_WE_WNAT_Archway_C", text = "HEDGEMAZE" },
  { class = "BP_WE_MooncalfMoves_C", name = "W_DANCE", when = { "AreDancing", true } },
  { class = "BP_WE_GhostChase_main_C", name = "W_CHASE", at = "GhostActor refs" },
  { class = "BP_WE_Ghost_Duel_C", name = "W_DUEL" },
  { class = "BP_WE_DeathdayParty_C", name = "W_PARTY" },
  { class = "BP_WE_MagicKiteBattle_C", name = "W_KITES" },
  { class = "BP_WE_Fireworks_C", name = "W_FIREWORKS" },
  { class = "BP_FireflyShow_C", name = "W_FIREFLIES" },
  { class = "BP_WE_BeastInATrap_C", name = "W_TRAP" },
  { class = "BP_WE_OneManBand_Stage_C", name = "W_BAND" },
  { class = "BP_WE_CharitableContribution_C", name = "W_HELP", when = { "EventFinished", false } },
  { class = "BP_HogwartsExpress_Engine_C", name = "W_TRAIN", far = 150 },
  { class = "BP_WE_DRAGON_SHEEP_SplineMover_C", name = "W_DRAGON", far = 150 },
  { class = "BP_PlantParty_C", name = "W_PLANTS" },
  { class = "BP_WE_EnchantedScarecrow_C", text = "Lore_Overland_Scarecrow" },
  { class = "BP_Super_Smash_Peeves_C", name = "W_PEEVES" },
  { class = "BP_WE_Mirage_Actor_C", name = "W_SNOWMAN" },
  { class = "BP_WE_Mirage_Dragon_C", name = "W_SKELETONDRAGON" },
  { class = "BP_WE_RainOnMe_C", name = "W_RAIN" },
  { class = "BP_WE_ManicStreetPreacher_C", name = "W_PREACHER" },
  { class = "BP_SelfWritingChalk_C", name = "W_CHALK", when = { "PlayerInside", true }, far = 12 },
  { class = "BP_AnteChamber_MapBeacon_C", name = "W_MAPTABLE", when = { "StartBeaconFX", true } },
}
M.list = LIST
for _, e in ipairs(LIST) do World.want(e.class) end
World.want("BP_WE_WNAT_MazeLayout_C")

function M.name(e) return e.text and Speech.clean(Game.gameText(e.text) or "") or Loc.get(e.name) end

-- The place of the event itself, or of the first thing of it that moves and can be seen.
local function place(e, a)
  if e.at then
    for _, o in ipairs(Game.objects(Game.field(a, e.at))) do
      if Game.field(o, "bHidden") ~= true then return Game.position(o) end
    end
  end
  return Game.position(a)
end

-- { event, actor, position() } of everything that goes on now.
function M.all()
  local out = {}
  for _, e in ipairs(LIST) do
    for _, a in ipairs(World.of(e.class)) do
      if Game.field(a, "bHidden") ~= true and (not e.when or Game.field(a, e.when[1]) == e.when[2]) then
        out[#out + 1] = { event = e, actor = a, position = function() return place(e, a) end }
      end
    end
  end
  return out
end

local told, raised = {}, {}
local function maze(pos)
  local now = {}
  for _, m in ipairs(World.of("BP_WE_WNAT_MazeLayout_C")) do
    local id, up, at = Game.address(m), Game.field(m, "bMazeRaised"), Game.position(m)
    if type(up) == "boolean" and at then
      now[id] = up
      if raised[id] ~= nil and raised[id] ~= up and Text.distance(pos, at) < 60 then
        Speech.sound(up and "alert" or "right", 0, 0.7)
        Speech.notify(Loc.get(up and "MAZE_UP" or "MAZE_DOWN"))
        if M.rerouted then M.rerouted() end  -- the old way leads through hedges
      end
    end
  end
  raised = now
end

-- Once a second.
function M.poll()
  local pos, yaw = Game.where()
  if not pos then told, raised = {}, {} return end
  maze(pos)
  if not Config.world_events then return end
  local fighting = Game.call(Game.player(), "InCombatMode") == true
  local here = {}
  for _, t in ipairs(M.all()) do
    local id, at = Game.address(t.actor), t.position()
    local d = id and at and Text.distance(pos, at)
    if d and d < (t.event.far or SEEN) + FORGET then
      here[id] = told[id]
      if d < (t.event.far or SEEN) and not told[id] and not fighting then
        here[id] = true
        Speech.sound("place", Text.relativeAngle(pos, at, yaw), 0.7)
        Speech.notify(Text.join({ M.name(t.event), M.describe and M.describe(pos, yaw, at) or "" }))
      end
    end
  end
  told = here
end

-- What the map counts in a region ---------------------------------------------------------------------------------

local regions, last = {}, nil
-- The text the game has for its own reader: region, level of the enemies, "x of y" of each collection.
local function counted(w)
  local parts = {}
  for _, s in ipairs(Game.strings(Game.try(function() return w:GatherMenuReaderStrings(0) end))) do
    s = Speech.clean(s)
    if s ~= "" then parts[#parts + 1] = s end
  end
  local name = Speech.clean(Game.widgetText(Game.field(w, "HeaderText")))
  local text = Text.join(parts)
  if name == "" or text == "" then return end
  if parts[1] == name then table.remove(parts, 1) end
  if #parts > 0 then regions[name] = Text.join(parts) end
  -- The maps of the castle and the village read this box themselves; the map of the country does not.
  local map = Game.first("UI_BP_OverlandMapScreen_C")
  if text ~= last and map and Game.address(Game.field(map, "RegionInfoPopup")) == Game.address(w) then
    last = text
    Speech.output(text, false)
  end
end
-- For "where am I": what the map showed for this region, "" when it was not opened there.
function M.region(name) return regions[name] and Loc.get("REGION_SEEN", regions[name]) or "" end

function M.init()
  Game.hook("/Game/UI/Map/UI_BP_RegionInfo.UI_BP_RegionInfo_C:SetDataBP", function(ctx) Game.later(150, "region", counted, ctx:get()) end)
end

return M
