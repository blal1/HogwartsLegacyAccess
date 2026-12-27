-- Fast travel from the map without the mouse cursor: the Floo Flames the player has already unlocked, as a list.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local Flight = require("flight")
local M = {}
local FROM_MAP, NORMAL_ONLY = 1, 0

local function manager()
  local d = StaticFindObject("/Script/Phoenix.Default__FastTravelManager")
  local m = Game.valid(d) and Game.try(function() return d:Get() end)
  return Game.valid(m) and m or nil
end

local function go(m, id, name)
  if Game.try(function() return m:IsFastTravelAvailable() end) ~= true
     or Game.try(function() return m:IsFastTravelAvailableForLocation(id) end) == false then
    Speech.output(Game.gameText("FASTTRAVELNOTAVAILABLEATTHISTIME") or Loc.get("DISABLED"), true, false)
    return
  end
  Speech.output(name, true)
  Game.try(function() m:StartFastTravelToNamedLocation({ Name = FName(id) }, FROM_MAP, NORMAL_ONLY) end)
end

function M.entries()
  local m, out = manager(), {}
  if not m then return out end
  local floos = {}
  Game.try(function() m:GetAvailableFloos(floos) end)
  local pos, yaw = Game.where()
  for _, f in ipairs(Game.values(floos.AvailableFloos or floos)) do
    local id = Game.str(Game.try(function() return f.LocationID end))
    local at = Game.vec(Game.try(function() return f.BeaconLocation end))
    at = at and (at.X ~= 0 or at.Y ~= 0) and at or nil
    local name = id ~= "" and Game.gameText(id)
    if name and Game.try(function() return m:IsFastTravelUnlockedForLocation(id) end) == true then
      out[#out + 1] = { id = "floo " .. id, label = Text.join({ name, pos and at and Flight.describe(pos, yaw, at) or "" }), run = function() go(m, id, name) end }
    end
  end
  table.sort(out, function(a, b) return a.label < b.label end)
  return out
end

-- The game's map, or nil. MapSubSystem is a subsystem of the game instance: it always exists while the game runs.
local function maps() return Game.first("MapSubSystem") end
function M.mapOpen()
  local m = maps()
  return m ~= nil and Game.try(function() return m:IsMapActive() end) == true
end

function M.mapWidget()
  local m = maps()
  local map = m and Game.try(function() return m:GetActiveMap() end)
  local w = Game.valid(map) and Game.try(function() return map:GetMapWidget() end)
  return Game.valid(w) and w or nil
end

return M
