-- Walking against something: a stone sound from the side of the obstacle.
local Text, Speech, Game, Flight = require("text"), require("speech"), require("game"), require("flight")
local M = {}
local SLOW = 40  -- cm/s
local blocked = 0

function M.tick()
  local pos, yaw = Game.where()
  if not pos or Flight.on then return end
  local p = Game.player()
  local push = Game.vec(Game.try(function() return p:GetLastMovementInputVector() end))
  local speed = Game.vec(Game.try(function() return p:GetVelocity() end))
  if not push or not speed or math.abs(push.X) + math.abs(push.Y) < 0.2 or math.sqrt(speed.X ^ 2 + speed.Y ^ 2) > SLOW then
    blocked = 0
    return
  end
  blocked = blocked + 1
  if blocked < 2 then return end  -- the first moments of a walk are slow too
  Speech.sound("wall", Text.relativeAngle(pos, { X = pos.X + push.X * 100, Y = pos.Y + push.Y * 100 }, yaw), 0.9)
end

return M
