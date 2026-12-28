-- On foot: obstacles, drops, what can be climbed, ladders, water, and being moved by the game.
local Text, Loc, Speech, Game, Flight = require("text"), require("loc"), require("speech"), require("game"), require("flight")
local Config, World = require("config"), require("world")
local M = {}
local SLOW = 40                    -- cm/s
local FEET = 88                    -- cm from the middle of the body to the ground
local DROP, INJURY, DEATH = 2, 6, 16  -- metres; the last two are the game's own limits
local JUMP_UP = 170                -- cm: the game climbs this with the jump key
local blocked, dropAt, last, climbSaid, backAt = 0, -10, nil, -100, -100
for _, n in ipairs({ "BP_SlideStairs_C", "BP_SlideActors_C", "BP_StatueHiddenDoor_C", "BP_TrickWall_C", "BP_ResetTrigger_C" }) do World.want(n) end

local function any(class, field, pos, range)
  for _, a in ipairs(World.of(class)) do
    local at = Game.position(a)
    if (not field or Game.field(a, field) == true) and at and Text.distance(pos, at) <= range then return true end
  end
  return false
end

local function point(p, d, metres, up) return { X = p.X + d.X * metres * 100, Y = p.Y + d.Y * metres * 100, Z = p.Z + up } end

-- Metres down from the feet, one or two steps ahead; nil when the ground goes on.
local function drop(p, pos, dir)
  local worst
  -- The ground under the feet must be found first: otherwise the player is in the air, or the measuring does not work.
  if not Flight.trace(p, pos, { X = pos.X, Y = pos.Y, Z = pos.Z - 300 }) then return nil end
  for _, ahead in ipairs({ 1, 2 }) do
    local from = point(pos, dir, ahead, 0)
    -- A wall in between: the ground behind it does not matter.
    if Flight.trace(p, pos, from) then return worst end
    local d = Flight.trace(p, from, { X = from.X, Y = from.Y, Z = from.Z - 4000 })
    local deep = (d or 40) - FEET / 100
    if deep > DROP then worst = math.max(worst or 0, deep) end
  end
  return worst
end

-- Something in the way that ends low enough to be climbed.
local function climbable(p, pos, dir)
  local top = JUMP_UP - FEET
  return Flight.trace(p, point(pos, dir, 0.3, -20), point(pos, dir, 1.1, -20)) ~= nil
     and Flight.trace(p, point(pos, dir, 0.3, top), point(pos, dir, 1.3, top)) == nil
end

-- Changes of movement, from the state the game keeps for its animations.
local STATES = { { "Swim%.Swimming", "SWIMMING" }, { "Slide%.ButtSlide", "SLIDING" }, { "RideMineCart", "CART" }, { "ClimbLedge", "CLIMBING" } }
local state, ladder = nil, false
local function movement(p)
  local tag = Game.str(Game.try(function() return Game.field(p, "BehaviorComp_Primary").LeafNodeTag.TagName end))
  local now
  for _, s in ipairs(STATES) do if tag:find(s[1]) then now = s[2] end end
  if now ~= state then
    if now then Speech.notify(Loc.get(now)) elseif state == "SWIMMING" then Speech.notify(Loc.get("FLIGHT_OFF")) end
    state = now
  end
  local on = Game.valid(Game.field(p, "LadderActor"))
  if on ~= ladder then ladder = on Speech.notify(Loc.get(on and "LADDER_ON" or "LADDER_OFF")) end
  return tag
end
function M.state() return ladder and Loc.get("LADDER_ON") or state and Loc.get(state) or "" end

-- The game moved the player in one go: through a turning wall, back from a pit, through a door between rooms.
local function moved(p, pos)
  local falling = Game.call(Game.field(p, "CharacterMovement"), "IsFalling") == true
  local before = last
  last = { pos = pos, falling = falling }
  -- Still on the way down: that is the fall itself (also under the world while a scene loads), not the way back.
  if before and falling and pos.Z < before.pos.Z then return end
  if not before or Text.distance(before.pos, pos) < 6 then return end
  if any("BP_StatueHiddenDoor_C", nil, before.pos, 8) or any("BP_TrickWall_C", nil, before.pos, 8) then
    Speech.notify(Loc.get("THROUGH_WALL"))
  elseif before.falling or any("BP_ResetTrigger_C", nil, before.pos, 10) then
    if os.clock() - backAt > 5 then backAt = os.clock() Speech.notify(Loc.get("FELL_BACK")) end
  else
    Speech.notify(Loc.get("MOVED"))
  end
end

-- Three times a second.
function M.tick()
  local pos, yaw = Game.where()
  if not pos or Flight.on then last, blocked = nil, 0 return end
  local p = Game.player()
  moved(p, pos)
  local tag = movement(p)
  if ladder or state or (tag ~= "" and not tag:find("BasicMobility", 1, true)) then blocked = 0 return end
  local push = Game.vec(Game.try(function() return p:GetLastMovementInputVector() end))
  local speed = Game.vec(Game.try(function() return p:GetVelocity() end))
  local force = push and math.sqrt(push.X ^ 2 + push.Y ^ 2) or 0
  if not speed or force < 0.2 then blocked = 0 return end
  local dir = { X = push.X / force, Y = push.Y / force }
  local angle = Text.relativeAngle(pos, { X = pos.X + dir.X * 100, Y = pos.Y + dir.Y * 100 }, yaw)
  local now = os.clock()

  -- Steps that appear under the feet are no hole.
  local steps = any("BP_SlideStairs_C", "On", pos, 40) or any("BP_SlideActors_C", "On", pos, 40)
  local deep = Config.edge_warning and not last.falling and not steps and drop(p, pos, dir)
  if deep then
    Speech.sound("edge", angle, 1, deep >= DEATH and 0.7 or deep >= INJURY and 0.85 or 1)
    if now - dropAt > 4 then Speech.output(deep > 38 and Loc.get("DROP_DEEP") or Loc.get("DROP", math.floor(deep + 0.5)), deep >= INJURY, false) end
    dropAt = now
    blocked = 0
    return
  end

  if not Config.wall_sound or math.sqrt(speed.X ^ 2 + speed.Y ^ 2) > SLOW then blocked = 0 return end
  blocked = blocked + 1
  if blocked < 2 then return end  -- the first moments of a walk are slow too
  if climbable(p, pos, dir) then
    Speech.sound("climb", angle, 0.9)
    if now - climbSaid > 60 then
      climbSaid = now
      Speech.output(Text.join({ Game.gameText("Climb") or "", Game.keyOf("Jump", "Space") }), false, false)
    end
  else
    Speech.sound("wall", angle, 0.9)
  end
end

return M
