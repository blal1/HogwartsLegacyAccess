-- Finding the way: spoken direction of the destination, and tones that follow the game's own route.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local Hud = require("hud")
local M = { on = false }
local STEP_AHEAD, ARRIVED = 4, 3  -- metres

local function vec(v)
  if v == nil then return nil end
  local x, y, z = Game.try(function() return v.X end), Game.try(function() return v.Y end), Game.try(function() return v.Z end)
  if type(x) == "number" and type(y) == "number" and type(z) == "number" then return { X = x, Y = y, Z = z } end
end

local function where()
  local p = Game.player()
  local pc = Game.controller()
  local pos = p and vec(Game.try(function() return p:K2_GetActorLocation() end))
  local yaw = pc and Game.try(function() return pc.PlayerCameraManager:GetCameraRotation().Yaw end)
  if pos and type(yaw) == "number" then return pos, yaw, pc end
end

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
  local dest, nav = destination()
  if not dest then return nil end
  local path = pathOf(nav)
  return path and Text.nextPoint(path, pos, STEP_AHEAD) or dest, dest, path ~= nil
end

function M.readObjective()
  local pos, yaw = where()
  if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
  local parts = { Hud.mission, Hud.objective }
  local dest = destination()
  if dest then
    parts[#parts + 1] = Loc.get("DIRECTION", Text.clock(Text.relativeAngle(pos, dest, yaw)), math.floor(Text.distance(pos, dest) + 0.5))
    local dz = (dest.Z - pos.Z) / 100
    if math.abs(dz) > 3 then parts[#parts + 1] = Loc.get(dz > 0 and "ABOVE" or "BELOW", math.floor(math.abs(dz) + 0.5)) end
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
  pc:SetControlRotation({ Pitch = 0, Yaw = yaw, Roll = 0 })
  Speech.output(Loc.get("FACING", math.floor(Text.distance(pos, target) + 0.5)), true, false)
end

function M.toggle()
  if not M.on then
    local pos = where()
    if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
    local target, _, routed = nextTarget(pos)
    if not target then Speech.output(Loc.get("NO_DESTINATION"), true, false) return end
    M.on = true
    Speech.output(Loc.get(routed and "GUIDE_ON" or "GUIDE_ON_STRAIGHT"), true, false)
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
  if Text.distance(pos, dest) < ARRIVED then M.on = false Speech.notify(Loc.get("ARRIVED")) return end
  local a = Text.relativeAngle(pos, target, yaw)
  -- Ahead: high and centred. To the side: panned. Behind: low.
  local pan = math.sin(math.rad(a))
  local freq = math.abs(a) < 12 and 990 or math.abs(a) <= 90 and 660 or 330
  Speech.tone(freq, 70, pan, Config.guide_volume)
end

return M
