-- Fast travel from the map without the mouse cursor: the Floo Flames the player has already unlocked, as a list.
local Loc, Speech, Game = require("loc"), require("speech"), require("game")
local M = {}
local FROM_MAP, NORMAL_ONLY = 1, 0

local function manager()
  local d = StaticFindObject("/Script/Phoenix.Default__FastTravelManager")
  local m = Game.valid(d) and Game.try(function() return d:Get() end)
  return Game.valid(m) and m or nil
end

local function go(m, id, name)
  if Game.try(function() return m:IsFastTravelAvailable() end) ~= true then
    Speech.output(Loc.get("DISABLED"), true, false)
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
  for _, f in ipairs(floos.AvailableFloos or floos) do
    local id = Game.str(Game.try(function() return f.LocationID end) or Game.try(function() return f:get().LocationID end))
    local name = id ~= "" and Game.gameText(id)
    if name and Game.try(function() return m:IsFastTravelUnlockedForLocation(id) end) == true then
      out[#out + 1] = { id = "floo " .. id, label = name, run = function() go(m, id, name) end }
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
