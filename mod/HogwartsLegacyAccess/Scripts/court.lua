-- Summoner's Court, the disc game of the first Charms lesson: Accio pulls a ball along a table for as long as the key is held;
-- let go too late and it falls off the edge. The painted fields (10 to 50 points) and the place of the ball are heard while it rolls.
-- Nothing is said about the right moment: a released ball rolls on, and judging how far is the game.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local World = require("world")
local M = {}
for _, n in ipairs({ "BP_CrokinoleBall_C", "BP_CrokinoleMangager_C" }) do World.want(n) end

-- Centimetres from the start line to the fields and to the edge: BP_CrokinoleMangager, boxes "PointBox 10" to "PointBox 50".
local FIELDS = { { 50, 1506 }, { 30, 1147 }, { 20, 684 }, { 10, 133 } }
local EDGE, RADIUS = 1766, 50
-- The practice round has no manager. All rounds are played on the same table.
local TABLE = { at = { X = 341997, Y = -464232, Z = -86270 }, along = { X = 0.46, Y = -0.888 } }
local RANGE = 40  -- metres

local function court(pos)
  for _, m in ipairs(World.of("BP_CrokinoleMangager_C")) do
    local at, right = Game.position(m), Game.vec(Game.call(m, "GetActorRightVector"))
    if at and right and Text.distance(pos, at) < RANGE then return { at = at, along = right, manager = m } end
  end
  return Text.distance(pos, TABLE.at) < RANGE and TABLE or nil
end

local function progress(c, at)
  return math.abs((at.X - c.at.X) * c.along.X + (at.Y - c.at.Y) * c.along.Y)
end

-- The field the ball touches: the game's own boxes, so that it is what the game will count.
local function field(c, ball, way)
  for _, f in ipairs(FIELDS) do
    local box = c.manager and Game.field(c.manager, "PointBox " .. f[1])
    local on
    if Game.valid(box) then on = Game.call(box, "IsOverlappingActor", ball) end
    if on == nil then on = way >= f[2] - RADIUS and way < EDGE end
    if on == true then return f[1] end
  end
  return 0
end

local rolling = nil  -- { ball, theirs, start, field, at }
local starts = {}    -- where each ball lay when it was seen first
local function finish(c, r)
  local points = r.field
  if Game.field(r.ball, "Fell") == true then
    Speech.sound("wrong")
    Speech.notify(Loc.get(r.theirs and "BALL_THEIRS_FELL" or "BALL_FELL"))
    return
  end
  local at = Game.position(r.ball)
  if at then points = field(c, r.ball, progress(c, at)) end
  if Game.field(r.ball, "BonusPoints") == true then points = 100 end
  Speech.notify(Loc.get(r.theirs and "BALL_THEIRS" or "BALL_DONE", points))
end

-- Every 60 ms; without balls near it costs nothing.
function M.tick()
  local balls = World.of("BP_CrokinoleBall_C")
  if #balls == 0 then rolling, starts = nil, {} return end
  if not Config.puzzle_help then return end
  local pos, yaw = Game.where()
  local c = pos and court(pos)
  if not c then rolling, starts = nil, {} return end
  if rolling then
    local r = rolling
    if not Game.valid(r.ball) then rolling = nil return end
    local at, now = Game.position(r.ball), os.clock()
    if Game.field(r.ball, r.theirs and "ActiveOpponentBall" or "Active") ~= true or Game.field(r.ball, "Fell") == true then
      rolling = nil
      starts[Game.address(r.ball)] = false  -- played
      finish(c, r)
      return
    end
    if not at then return end
    local way = progress(c, at)
    local f = field(c, r.ball, way)
    if f ~= r.field then
      r.field = f
      if f > 0 then Speech.output(tostring(f), true, false) end
    end
    local part = math.max(0, math.min(1, way / EDGE))
    if now - r.at >= 0.22 - 0.12 * part then
      r.at = now
      local last = way > EDGE - 100
      Speech.sound(last and "alert" or "tick", Text.relativeAngle(pos, at, yaw), r.theirs and 0.4 or 0.8, last and 1 or 0.7 + 1.1 * part)
    end
    return
  end
  for _, b in ipairs(balls) do
    local id, at = Game.address(b), Game.position(b)
    if at and starts[id] == nil then starts[id] = at end
    local theirs = Game.field(b, "ActiveOpponentBall") == true
    if at and starts[id] and (theirs or Game.field(b, "Active") == true and Game.field(b, "isred") ~= true) then
      local s = starts[id]
      if (at.X - s.X) ^ 2 + (at.Y - s.Y) ^ 2 > 15 ^ 2 then rolling = { ball = b, theirs = theirs, field = 0, at = 0 } return end
    end
  end
end

return M
