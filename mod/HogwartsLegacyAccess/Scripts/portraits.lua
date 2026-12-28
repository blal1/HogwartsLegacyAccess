-- The moving portraits on the walls: who is pictured and what they do. The game has no text for them, only the name of the film cell.
-- Written from the films themselves (Movies/Atlas), PORTRAIT_<name> in Mod.txt. The first sentence is also the name in the list of things around.
local Loc, Speech, Game, Text, Config, World = require("loc"), require("speech"), require("game"), require("text"), require("config"), require("world")
local M = {}
local NEAR, HIGH = 400, 400  -- cm: where a portrait is read by itself, sideways and in height
local ANGLE = 30             -- degrees to each side of where the camera looks
local STILL = 40             -- cm in half a second: the player has stopped
local AGAIN = 300            -- seconds until the same portrait is read again
local LIST = 15              -- metres, for Page Up and Page Down
local said, last = {}, nil
World.want("AmbientPaintingActor")

-- The game writes the same name in capitals or not, as it was first used.
local function keyOf(actor)
  local name = Game.str(Game.try(function() return actor.PaintingHandle.RowName end))
  return "PORTRAIT_" .. name:upper()
end

function M.text(actor)
  local key = keyOf(actor)
  return Loc.has(key) and Loc.get("PORTRAIT_SAY", Loc.get(key)) or Loc.get("PORTRAIT")
end

-- First sentence only.
function M.short(actor)
  local s = M.text(actor)
  local _, stop = s:find("。", 1, true)
  if not stop then stop = s:find(". ", 1, true) end
  s = stop and s:sub(1, stop) or s
  return (s:gsub("%.$", ""):gsub("。$", ""))
end

-- The picture looks along the Y axis of the frame; from behind (the next room) it can not be seen.
local function inFront(actor, at, pos)
  local out = Game.vec(Game.call(actor, "GetActorRightVector"))
  return not out or (pos.X - at.X) * out.X + (pos.Y - at.Y) * out.Y > 0
end

-- Portraits that can be seen from here: { actor, key, at }.
function M.around(pos, metres)
  local out = {}
  for _, a in ipairs(World.of("AmbientPaintingActor")) do
    local at = Game.position(a)
    if at and Text.distance(pos, at) <= metres and Game.field(a, "bHidden") ~= true and inFront(a, at, pos) then
      out[#out + 1] = { actor = a, key = keyOf(a), at = at }
    end
  end
  return out
end
function M.list(pos) return M.around(pos, LIST) end

-- Twice a second, outside menus: whoever stops in front of a portrait hears it.
function M.poll()
  if not Config.read_portraits then return end
  local pos, yaw = Game.where()
  local before = last
  last = pos
  if not pos or not before or Text.distance(pos, before) * 100 > STILL then return end
  if Game.call(Game.player(), "InCombatMode") == true then return end
  local best, bestAngle
  for _, p in ipairs(M.around(pos, (NEAR + HIGH) / 100)) do
    local flat = math.sqrt((p.at.X - pos.X) ^ 2 + (p.at.Y - pos.Y) ^ 2)
    local angle = math.abs(Text.relativeAngle(pos, p.at, yaw))
    if flat <= NEAR and math.abs(p.at.Z - pos.Z) <= HIGH and angle <= (bestAngle or ANGLE) then best, bestAngle = p, angle end
  end
  if not best then return end
  local id, now = best.key .. math.floor(best.at.X) .. "," .. math.floor(best.at.Y), os.time()
  if said[id] and now - said[id] < AGAIN then return end
  said[id] = now
  Speech.output(M.text(best.actor), false)
end

return M
