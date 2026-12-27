-- Finding the way: spoken direction of the destination, and tones that follow the game's own route.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local Hud, Flight, Interact = require("hud"), require("flight"), require("interact")
local M = { on = false, chosen = nil }  -- chosen: { name, position() } picked with Page Up / Page Down
local STEP_AHEAD, ARRIVED, ARRIVED_FLYING = 4, 3, 15  -- metres
local REROUTE = 4          -- seconds between two searches for a way to the chosen thing
local FLOOR, LOOK = 2, 12  -- metres: height that counts as another floor, how far ahead on the route

local vec = Game.vec
local function where() return Game.where() end

local function destination()
  local nav = Game.first("PathNavigationManager")
  if not nav or not Game.try(function() return nav:HasDestinationLocation(true) end) then return nil end
  local d = vec(Game.try(function() return nav:GetPathDestinationLocation() end))
  if d and (d.X ~= 0 or d.Y ~= 0) then return d, nav end
end

local function points(array)
  local out = {}
  for _, v in ipairs(Game.values(array)) do out[#out + 1] = vec(v) or vec(Game.try(function() return v:get() end)) end
  return #out > 1 and out or nil
end

-- The route of the quest. The trail drawn by the spell can be an old one: only when there is nothing else.
local function pathOf(nav)
  return points(Game.call(nav, "GetPath")) or (Game.call(nav, "HasGuidePath") == true and points(Game.call(nav, "GetGuidePath")) or nil)
end

function M.choose(item) M.chosen, M.route, M.routeAt = item, nil, nil end

-- The game's own way to the chosen thing; asked again every few seconds. nil: straight line.
local function routeTo(pos, to)
  local now = os.clock()
  if M.routeAt and now - M.routeAt < REROUTE then return M.route end
  M.routeAt, M.route = now, nil
  if Text.distance(pos, to) < STEP_AHEAD then return nil end
  local nav, out, missing = Game.first("PathNavigationManager"), {}, {}
  if nav and Game.try(function() return nav:FindPath(pos, to, out, missing) end) == true then M.route = points(out.OutPath or out) end
  return M.route
end

-- Says once when the way soon leads to another floor.
local floorSaid
local function floors(path, pos)
  local n, seen = nil, 0
  for i, p in ipairs(path) do if not n or Text.distance(p, pos) < Text.distance(path[n], pos) then n = i end end
  for i = n + 1, #path do
    seen = seen + Text.distance(path[i - 1], path[i])
    if seen > LOOK then break end
    local dz = (path[i].Z - path[n].Z) / 100
    if math.abs(dz) > FLOOR then
      local word = dz > 0 and "ROUTE_UP" or "ROUTE_DOWN"
      if floorSaid ~= word then floorSaid = word Speech.output(Loc.get(word), false, false) end
      return
    end
  end
  floorSaid = nil
end

-- Next point to walk to; follows the route, or points straight at the destination when there is none.
local function nextTarget(pos)
  local ring = Flight.ring()
  if ring then return ring, ring, true end
  if M.chosen then
    local p = M.chosen.position()
    if p then
      if Flight.on then return p, p, false end
      local way = routeTo(pos, p)
      M.path = way
      return way and Text.nextPoint(way, pos, STEP_AHEAD) or p, p, way ~= nil
    end
    M.chosen = nil  -- picked up, destroyed or unloaded
  end
  local dest, nav = destination()
  if not dest then return nil end
  if Flight.on then return dest, dest, false end  -- the route is made for walking
  local path = pathOf(nav)
  M.path = path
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
  local parts = { Hud.quest() }
  local dest = destination()
  if dest then
    parts[#parts + 1] = M.describe(pos, yaw, dest)
  else
    parts[#parts + 1] = Loc.get("NO_DESTINATION")
  end
  Speech.output(Text.join(parts), true, false)
end

-- The longer text of the current step.
function M.readDescription()
  Hud.readBanner()
  Speech.output(Hud.description ~= "" and Hud.description or Hud.quest() ~= "" and Hud.quest() or Loc.get("NO_DESTINATION"), true, false)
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
  local metres = math.floor(Text.distance(pos, M.chosen and M.chosen.position() or target) + 0.5)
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
    floorSaid = nil
    Speech.output(M.chosen and Text.join({ Loc.get("GUIDE_TO", M.chosen.name), not routed and not Flight.on and Text.distance(pos, target) > STEP_AHEAD and Loc.get("NO_ROUTE") or "" })
      or Loc.get(routed and "GUIDE_ON" or "GUIDE_ON_STRAIGHT"), true, false)
  else
    M.on = false
    Speech.output(Loc.get("GUIDE_OFF"), true, false)
  end
end

-- True when the goal walks around by itself.
local goal, moves, told
local function follows(dest)
  if goal then
    local d = Text.distance(goal, dest)
    if d > 0.15 and d < 3 then moves = (moves or 0) + 1 elseif d >= 3 then moves, told = 0, nil end
  end
  goal = dest
  return (moves or 0) >= 4
end

-- Twice a second: some goals are an area to search, not a point.
function M.poll()
  local pos = where()
  local nav = pos and Game.first("PathNavigationManager")
  local inside = nav and Game.call(nav, "IsLocationInAreaBeaconArea", pos) == true or false
  if inside ~= (M.inArea == true) then
    if inside then Speech.notify(Game.gameText("PNM_Hint_SearchArea") or Loc.get("SEARCH_HERE"))
    elseif pos then Speech.notify(Loc.get("AREA_LEFT")) end
  end
  M.inArea = inside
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
  if not M.chosen and M.inArea then
    M.on = false
    Speech.sound("arrived")
    Speech.notify(Text.join({ Loc.get("SEARCH_HERE"), Game.gameText("Spell_Revelio") or "" }))
    return
  end
  -- A person who walks on: the guide stays, and is quiet while the player is near.
  if follows(dest) then
    if Text.distance(pos, dest) > ARRIVED + 2 then
      Speech.sound("guide", Text.relativeAngle(pos, target, yaw), 1)
    elseif not told then
      told = true
      Speech.output(Loc.get("GUIDE_FOLLOW"), false, false)
    end
    return
  end
  if Text.distance(pos, dest) < ARRIVED then
    M.on = false
    Speech.sound("arrived")
    Speech.notify(Text.join({ Loc.get("ARRIVED"), M.chosen and Interact.reason(M.chosen.actor, dest, pos, yaw) or "" }))
    return
  end
  if M.path then floors(M.path, pos) end
  local a = Text.relativeAngle(pos, target, yaw)
  local aside = math.abs(a)
  -- Higher when the camera points the right way, lower behind; it also comes from that direction.
  Speech.sound("guide", a, 0.7, aside < 12 and 1.5 or aside <= 90 and 1 or 0.75)
end

return M
