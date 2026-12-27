-- Where the player is, and what the map shows: Floo Flames, quests and places as lists. Up and down choose, left and right change the list.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local Guide, Travel, Walk, Events = require("guide"), require("travel"), require("walk"), require("events")
local M = { list = 1 }

local function map() return Game.first("MapSubSystem") end

local function away(at)
  local pos, yaw = Game.where()
  if not pos or not at then return "", math.huge end
  return Guide.describe(pos, yaw, at), Text.distance(pos, at)
end

local function choose(name, at)
  return function()
    Guide.choose({ kind = "place", name = name, position = function() return at end })
    Speech.output(Loc.get("GUIDE_READY", name), true, false)
  end
end

-- Quests the log shows, the nearest first.
function M.quests()
  local m, out = Game.manager("MissionManager"), {}
  if not m then return out end
  local index = {}
  local data = Game.try(function() return m:GetMissionLogDataBP(index) end)
  for _, q in ipairs(Game.values(data)) do
    local id = Game.str(Game.try(function() return q.MissionID end))
    local title = Speech.clean(Game.translate(Game.try(function() return q.MissionTitle end)))
    if title ~= "" and Game.try(function() return q.IsComplete end) ~= true then
      local at = {}
      local found = Game.try(function() return m:GetMissionBeaconWorldLocationBP(FName(id), at) end) == true
      at = found and Game.vec(at.WorldLocation or at) or nil
      local where, d = away(at)
      local tracked = Game.try(function() return m:IsFocusMissionBP(FName(id), FName("None")) end) == true
      out[#out + 1] = { id = "quest " .. id, distance = d, label = Text.join({ title, tracked and Loc.get("TRACKED") or "", where }),
        run = function()
          Game.try(function() m:SetMissionLogFocusMissionBP(FName(id)) end)
          Speech.output(Text.join({ title, Loc.get("TRACKED") }), true, false)
        end }
    end
  end
  table.sort(out, function(a, b) return a.distance < b.distance end)
  return out
end

-- Lists of the map subsystem, with the title of the kind. Kinds the map never draws are left out on purpose.
local KINDS = {
  { "OverlandSphinxPuzzleLocationList", "Map_SphinxPuzzle" }, { "OverlandTreasureVaultLocationList", "Map_TreasureVault" },
  { "OverlandAstronomyLocationList", "Map_Astronomy" }, { "OverlandAncientMagicLocationList", "Map_AncientMagicHotspots" },
  { "OverlandBroomPlatformLocationList", "BroomPlatform" }, { "OverlandDungeonsLocationList", "Dungeon" },
  { "OverlandHamletLocationList" }, { "VendorsLocationList" },
}
local NOT_SHOWN = { [1] = true, [2] = true, [11] = true, [14] = true }  -- fog, hidden, completed, closed shop

function M.places()
  local m, out = map(), {}
  for _, k in ipairs(m and KINDS or {}) do
    for _, b in ipairs(Game.objects(Game.field(m, k[1]))) do
      local at = Game.vec(Game.field(b, "BeaconWorldPosition"))
      if at and not NOT_SHOWN[Game.field(b, "BeaconState") or 0] then
        local own = Speech.clean(Game.translate(Game.field(b, "BeaconLocName")))
        local name = Text.join({ k[2] and Game.gameText(k[2]) or "", own })
        local where, d = away(at)
        if name ~= "" then out[#out + 1] = { id = "place " .. tostring(Game.address(b)), distance = d, label = Text.join({ name, where }), run = choose(name, at) } end
      end
    end
  end
  table.sort(out, function(a, b) return a.distance < b.distance end)
  return out
end

local LISTS = { { "LIST_FLOO", function() return Travel.entries() end }, { "LIST_QUESTS", M.quests }, { "LIST_PLACES", M.places } }
function M.entries() return LISTS[M.list][2]() end
function M.change(step)
  M.list = (M.list - 1 + step) % #LISTS + 1
  Speech.output(Text.join({ Loc.get(LISTS[M.list][1]), Loc.get("COUNT", #M.entries()) }), true, false)
end

-- Where am I: region or room, movement, time, day or night, season.
local SEASONS = { "PhotoModeSeasonFall", "PhotoModeSeasonWinter", "PhotoModeSeasonSpring", "PhotoModeSeasonSummer" }
function M.whereAmI()
  if not Game.where() then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
  local m = map()
  local info = Game.call(m, "GetCurrentPlayerRegionInfo")
  local region = Speech.clean(Game.translate(Game.try(function() return info.RegionName end)))
  local room = Speech.clean(Game.translate(Game.call(Game.first("MapHogwarts"), "GetMapLocationName")))
  local parts = { room, region, Walk.state() }
  local default = StaticFindObject("/Script/GameScheduler.Default__Scheduler")
  local s = Game.call(default, "Get")
  if Game.valid(s) then
    local h, min = Game.call(s, "GetSimulatedHourBP"), Game.call(s, "GetSimulatedMinuteBP")
    if type(h) == "number" then parts[#parts + 1] = Loc.get("TIME", string.format("%d:%02d", math.floor(h), type(min) == "number" and math.floor(min) or 0)) end
    local night = Game.call(s, "IsNight")
    if type(night) == "boolean" then parts[#parts + 1] = Loc.get(night and "NIGHT" or "DAY") end
    local season = SEASONS[Game.call(s, "GetCurrentSeason")]
    if season then parts[#parts + 1] = Game.gameText(season) or "" end
  end
  parts[#parts + 1] = Events.region(region)
  Speech.output(Text.join(parts), true, false)
end

return M
