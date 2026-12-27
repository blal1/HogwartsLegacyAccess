-- Finding the way: spoken direction of the destination, and tones that follow the game's own route.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local Hud, Flight = require("hud"), require("flight")
local M = { on = false, chosen = nil }  -- chosen: { name, position() } picked with Page Up / Page Down
local STEP_AHEAD, ARRIVED, ARRIVED_FLYING = 4, 3, 15  -- metres

local vec, where = Game.vec, Game.where

local function destination()
  local nav = Game.first("PathNavigationManager")
  if not nav or not Game.try(function() return nav:HasDestinationLocation(true) end) then return nil end
  local d = vec(Game.try(function() return nav:GetPathDestinationLocation() end))
  if d and (d.X ~= 0 or d.Y ~= 0) then return d, nav end
end

local function pathOf(nav)
  for _, f in ipairs({ "GetGuidePath", "GetPath" }) do
    local out = {}
    local a = Game.try(function() return nav[f](nav) end)
    if type(a) == "table" then
      for _, v in ipairs(a) do out[#out + 1] = vec(v) or vec(Game.try(function() return v:get() end)) end
    end
    if #out > 1 then return out end
  end
end

-- Next point to walk to; follows the route, or points straight at the destination when there is none.
local function nextTarget(pos)
  local ring = Flight.ring()
  if ring then return ring, ring, true end
  if M.chosen then
    local p = M.chosen.position()
    if p then return p, p, true end
    M.chosen = nil  -- picked up, destroyed or unloaded
  end
  local dest, nav = destination()
  if not dest then return nil end
  if Flight.on then return dest, dest, false end  -- the route is made for walking
  local path = pathOf(nav)
  return path and Text.nextPoint(path, pos, STEP_AHEAD) or dest, dest, path ~= nil
end

-- "3 o'clock, 12 metres, 4 metres above"
function M.describe(pos, yaw, to)
  return Flight.describe(pos, yaw, to)
end

function M.readObjective()
  local pos, yaw = where()
  if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
  M.chosen = nil
  if Flight.sayRing(true) then return end
  local parts = { Hud.mission, Hud.objective }
  local dest = destination()
  if dest then
    parts[#parts + 1] = M.describe(pos, yaw, dest)
  else
    parts[#parts + 1] = Loc.get("NO_DESTINATION")
  end
  Speech.output(Text.join(parts), true, false)
end

-- Turns the camera towards the next point of the route. Walking stays with the player.
function M.face()
  local pos, _, pc = where()
  if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
  local target = nextTarget(pos)
  if not target then Speech.output(Loc.get("NO_DESTINATION"), true, false) return end
  local yaw = math.deg(math.atan(target.Y - pos.Y, target.X - pos.X))
  local ring = Flight.ring()
  pc:SetControlRotation({ Pitch = ring and Flight.elevation(pos, ring) or 0, Yaw = yaw, Roll = 0 })
  local metres = math.floor(Text.distance(pos, target) + 0.5)
  if ring then Flight.sayRing(true) return end
  Speech.output(M.chosen and Loc.get("FACING_TO", M.chosen.name, metres) or Loc.get("FACING", metres), true, false)
end

function M.toggle()
  if not M.on then
    local pos = where()
    if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
    local target, _, routed = nextTarget(pos)
    if not target then Speech.output(Loc.get("NO_DESTINATION"), true, false) return end
    M.on = true
    Speech.output(M.chosen and Loc.get("GUIDE_TO", M.chosen.name) or Loc.get(routed and "GUIDE_ON" or "GUIDE_ON_STRAIGHT"), true, false)
  else
    M.on = false
    Speech.output(Loc.get("GUIDE_OFF"), true, false)
  end
end

function M.tick(menuOpen)
  if not M.on or menuOpen then return end
  local pos, yaw = where()
  if not pos then return end
  local target, dest = nextTarget(pos)
  if not target then M.on = false Speech.notify(Loc.get("NO_DESTINATION")) return end
  if Flight.on then
    if Flight.ring() then return end  -- the ring has its own sound
    -- From the air only the place under the player matters; the thing itself can be far below.
    local flat = Text.distance({ X = pos.X, Y = pos.Y, Z = 0 }, { X = dest.X, Y = dest.Y, Z = 0 })
    if flat < ARRIVED_FLYING then
      M.on = false
      Speech.sound("arrived")
      Speech.notify(Text.join({ Loc.get("ARRIVED"), Flight.describe(pos, yaw, dest) }))
      return
    end
    Flight.beacon("guide", pos, yaw, target, M.chosen == nil)
    return
  end
  if Text.distance(pos, dest) < ARRIVED then M.on = false Speech.sound("arrived") Speech.notify(Loc.get("ARRIVED")) return end
  local a = Text.relativeAngle(pos, target, yaw)
  local aside = math.abs(a)
  -- Higher when the camera points the right way, lower behind; it also comes from that direction.
  Speech.sound("guide", a, 0.7, aside < 12 and 1.5 or aside <= 90 and 1 or 0.75)
end

return M
