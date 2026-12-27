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

return M
