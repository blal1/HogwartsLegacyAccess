-- Finding the way: spoken direction of the destination, and tones that follow the game's own route.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local Hud, Flight, Interact = require("hud"), require("flight"), require("interact")
local World, Things = require("world"), require("things")
World.want("NPC_Character")
World.want("BP_AncientMagicHotSpot_C")
local M = { on = false, chosen = nil }  -- chosen: { name, position() } picked with Page Up / Page Down
local STEP_AHEAD, ARRIVED, ARRIVED_FLYING = 4, 3, 15  -- metres
local REROUTE = 4          -- seconds between two searches for a way to the chosen thing
local FLOOR, LOOK = 2, 12  -- metres: height that counts as another floor, how far ahead on the route

local STEP_SEEN, STEEP = 6, 0.9  -- metres: how early a ledge is announced, height that must be climbed
local FAR = 12                   -- metres: the person to follow is getting away; some quests fail at 14 or 15

local vec = Game.vec
local function where() return Game.where() end

-- Steps whose goal is a glowing trace of magic on the ground: the game gives them no marker, or leaves an old one far away.
local TRACES = { "INT_01_CP3_Intro_Task11", "INT_01_CP3_Intro_AMHotSpot_TaskObj03b", "INT_02_Intro2_QuestActive_TaskObj10" }
local TRACE_SEEN = 60  -- metres
local function trace()
  local quest, asked = Hud.quest(), false
  if quest == "" then return nil end
  for _, k in ipairs(TRACES) do
    local s = Game.gameText(k)
    asked = asked or s ~= nil and quest:find(Speech.clean(s), 1, true) ~= nil
  end
  local pos = asked and where()
  if not pos then return nil end
  local best, bestD = nil, TRACE_SEEN
  for _, a in ipairs(World.of("BP_AncientMagicHotSpot_C")) do
    local at = Game.position(a)
    local d = at and Text.distance(at, pos)
    if d and d < bestD then best, bestD = at, d end
  end
  return best
end

-- place, manager of the game's route (nil when the place is a trace of magic)
local function destination()
  local spot = trace()
  if spot then return spot, nil end
  local nav = Game.first("PathNavigationManager")
  if not nav or not Game.try(function() return nav:HasDestinationLocation(true) end) then return nil end
  local d = vec(Game.try(function() return nav:GetPathDestinationLocation() end))
  if d and (d.X ~= 0 or d.Y ~= 0) then
    -- The first quest is played in small places: a marker kilometres away was left there by an earlier step.
    local first, pos = Game.gameText("INTRO_ThePathtoHogwarts_QuestTitle"), where()
    if first and pos and Hud.quest():find(Speech.clean(first), 1, true) and Text.distance(pos, d) > 1000 then return nil end
    return d, nav
  end
end

-- Many steps have no marker: the quest is there all the same.
local function noDestination() return Loc.get(Hud.quest() ~= "" and "NO_MARKER" or "NO_DESTINATION") end

local function points(array)
  local out = {}
  for _, v in ipairs(Game.values(array)) do out[#out + 1] = vec(v) or vec(Game.try(function() return v:get() end)) end
  return #out > 1 and out or nil
end

-- The route of the quest. The trail drawn by the spell can be an old one: only when there is nothing else.
local function pathOf(nav)
  return points(Game.call(nav, "GetPath")) or (Game.call(nav, "HasGuidePath") == true and points(Game.call(nav, "GetGuidePath")) or nil)
end

-- objective items of the list stand for the quest itself.
function M.choose(item)
  if item and item.objective then item = nil end
  M.chosen, M.route, M.routeAt, M.reached = item, nil, nil, nil
end

-- The person the quest points at ("Follow Professor Fig"): actor and name, or nil. The marker of the quest knows both.
function M.person(dest, nav)
  local b = nav and Game.call(Game.manager("BeaconManager"), "GetBeaconByHandleBP", Game.field(nav, "MissionBeaconHandle"))
  local actor = b and Game.try(function() return b.DynamicBeaconObject:Get() end)
  if not (Game.valid(actor) and Game.isA(actor, "/Script/Phoenix.NPC_Character")) then
    actor = nil
    local best = 3
    for _, a in ipairs(World.of("NPC_Character")) do
      local at = Game.position(a)
      local d = at and Text.distance(at, dest)
      if d and d < best then best, actor = d, a end
    end
  end
  if not actor then return nil end
  local name = b and (Game.gameText(Game.str(Game.field(b, "BeaconName"))) or Game.gameText(Game.str(Game.field(b, "BeaconLocName")))) or ""
  if name == "" then name = Things.ownName(Things.component(actor), actor) end
  if name == "" then name = Hud.quest() end
  return actor, Speech.clean(name)
end

-- Where that person walked, one point per metre: it leads around cliffs, over ledges and through gaps.
local trail = {}
M.leader = nil  -- { id, name, walked }
local function track(dest, nav)
  local actor, name = nil, nil
  if dest and nav then actor, name = M.person(dest, nav) end
  if not actor then M.leader, trail = nil, {} return end
  local id, at = Game.address(actor), Game.position(actor)
  if not at then return end
  if not M.leader or M.leader.id ~= id then M.leader, trail = { id = id, walked = 0 }, {} end
  if M.leader.name ~= name then Speech.log("quest points at " .. Game.className(actor) .. ": " .. name) end
  M.leader.name = name
  M.last = { actor = actor, name = name, at = os.clock() }
  local d = #trail > 0 and Text.distance(trail[#trail], at) or 0
  if d > 12 then trail, d = {}, 0 end  -- put somewhere else by the game
  if #trail == 0 or d >= 1 then
    trail[#trail + 1] = at
    M.leader.walked = M.leader.walked + d
    M.leader.since = os.clock()
    if #trail > 600 then table.remove(trail, 1) end
  end
end

-- The rest of the trail from where the player is; nil when the player is not near it.
local function trailFrom(pos)
  local best, bestD = nil, 6
  for i = #trail, 1, -1 do
    local d = Text.distance(trail[i], pos)
    if d < bestD - 0.5 then best, bestD = i, d end
  end
  if not best or best == #trail then return nil end
  return table.move(trail, best, #trail, 1, {})
end

-- The way over the ground that people of the game would take, ledges to climb included.
local function overGround(from, to)
  local lib, me = Game.default("NavigationSystemV1", "NavigationSystem"), Game.player()
  local function feet(p) return { X = p.X, Y = p.Y, Z = p.Z - 80 } end
  local way = points(Game.field(Game.call(lib, "FindPathToLocationSynchronously", me, feet(from), feet(to), me, nil), "PathPoints"))
  if not way then return nil end
  for _, p in ipairs(way) do p.Z = p.Z + 80 end
  -- It may end early: good as long as it brings the player nearer.
  local rest = Text.distance(way[#way], to)
  return (rest < 5 or rest + 4 < Text.distance(from, to)) and way or nil
end

local function source(s) if s ~= M.source then M.source = s Speech.log("route: " .. s) end end

-- The game's own way to the chosen thing; asked again every few seconds. nil: straight line.
local function routeTo(pos, to)
  local now = os.clock()
  if M.routeAt and now - M.routeAt < REROUTE then return M.route end
  M.routeAt, M.route = now, nil
  if Text.distance(pos, to) < STEP_AHEAD then return nil end
  local nav, out, missing = Game.first("PathNavigationManager"), {}, {}
  if nav and Game.try(function() return nav:FindPath(pos, to, out, missing) end) == true then M.route = points(out.OutPath or out) end
  local own = M.route
  M.route = own or overGround(pos, to)
  source(own and "map" or M.route and "ground" or "none")
  return M.route
end

-- Says once when the way soon leads to another floor.
local floorSaid, ledgeSaid
local function floors(path, pos)
  local n, seen = nil, 0
  for i, p in ipairs(path) do if not n or Text.distance(p, pos) < Text.distance(path[n], pos) then n = i end end
  -- A ledge: up with the jump key, or down.
  local before = Text.distance(pos, path[n])
  for i = n + 1, #path do
    if before > STEP_SEEN then break end
    local a, b = path[i - 1], path[i]
    local dz, flat = (b.Z - a.Z) / 100, math.sqrt((b.X - a.X) ^ 2 + (b.Y - a.Y) ^ 2) / 100
    if math.abs(dz) > STEEP and math.abs(dz) > flat then
      if not ledgeSaid or Text.distance(ledgeSaid, a) > 3 then
        ledgeSaid = a
        local metres = math.floor(before + 0.5)
        Speech.output(dz > 0 and Loc.get("ROUTE_CLIMB", metres, Game.keyOf("Jump", "Space")) or Loc.get("ROUTE_LEDGE", metres, math.floor(-dz + 0.5)), false, false)
      end
      return
    end
    before = before + Text.distance(a, b)
  end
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
  if M.back then
    M.back = M.backTo and Game.position(M.backTo) or M.back
    local way = M.backTo and routeTo(pos, M.back)
    return way and Text.nextPoint(way, pos, STEP_AHEAD) or M.back, M.back, way ~= nil and way ~= false
  end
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
  -- Behind a person: where that person walked; else the route of the quest; else a way over the ground.
  local path = M.leader and trailFrom(pos)
  if path then source("trail")
  else
    path = pathOf(nav)
    if path and M.leader and Text.distance(path[#path], dest) > 8 then path = nil end  -- made for an earlier place
    if path then source("quest") else path = routeTo(pos, dest) end
  end
  M.path = path
  return path and Text.nextPoint(path, pos, STEP_AHEAD) or dest, dest, path ~= nil
end

-- "3 o'clock, 12 metres, 4 metres above"
function M.describe(pos, yaw, to)
  return Flight.describe(pos, yaw, to)
end

-- The quest as an entry of the list: always the first one, however far.
function M.objective(pos)
  local dest = destination()
  if not dest then return nil end
  return { objective = true, kind = M.leader and "person" or "place", actor = nil, distance = Text.distance(pos, dest),
    name = Loc.get("GOAL", M.leader and M.leader.name or Hud.quest()), position = function() return (destination()) end }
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
    parts[#parts + 1] = noDestination()
  end
  Speech.output(Text.join(parts), true, false)
end

-- The longer text of the current step.
function M.readDescription()
  Hud.readBanner()
  Speech.output(Hud.description ~= "" and Hud.description or Hud.quest() ~= "" and Hud.quest() or Loc.get("NO_DESTINATION"), true, false)
end

-- Turns the camera towards the next point of the route. Walking stays with the player.
local faced, facedAt = nil, -10
function M.face()
  local pos, _, pc = where()
  if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
  local target = nextTarget(pos)
  if not target then Speech.output(noDestination(), true, false) return end
  -- Pressed again: past the bends of the route, straight at the chosen thing, also upwards: spells need it in view.
  local thing = M.chosen and M.chosen.position()
  local straight = thing and (thing == target or Text.distance(thing, target) < 1 or (faced == M.chosen and os.clock() - facedAt < 5))
  if straight then target = thing end
  faced, facedAt = M.chosen, os.clock()
  local yaw = math.deg(math.atan(target.Y - pos.Y, target.X - pos.X))
  local ring = Flight.ring()
  local dz = straight and not Flight.on and M.chosen.kind ~= "person" and Text.distance(pos, thing) < 30 and (thing.Z - pos.Z) / 100 or 0
  local up = ring and Flight.elevation(pos, ring) or (dz > 1.5 or dz < -2) and Flight.elevation(pos, thing) or 0
  local view = { Pitch = up, Yaw = yaw, Roll = 0 }
  pc:SetControlRotation(view)
  -- The camera on foot has an arm of its own; this is how the game's own scenes turn it.
  Game.call(Game.default("CameraStackStatics", "CameraStack"), "ForceSetPlayerCameraArmRotation", Game.player(), 0, view)
  Game.later(300, "camera", function()
    local at, now = where()
    local off = at and math.abs((now - yaw + 180) % 360 - 180)
    Speech.log("camera turned, off by " .. tostring(off and math.floor(off)))
    if off and off > 30 and Text.distance(at, pos) < 1 then Speech.output(M.describe(at, now, target), false, false) end
  end)
  local metres = math.floor(Text.distance(pos, M.chosen and M.chosen.position() or target) + 0.5)
  if ring then Flight.sayRing(true) return end
  local high = math.abs(dz) > 2 and Loc.get(dz > 0 and "ABOVE" or "BELOW", math.floor(math.abs(dz) + 0.5)) or ""
  Speech.output(M.chosen and Text.join({ Loc.get("FACING_TO", M.chosen.name, metres), high }) or M.leader and Loc.get("FACING_TO", M.leader.name, metres) or Loc.get("FACING", metres), true, false)
end

function M.toggle()
  if not M.on then
    if M.reached then M.choose(nil) end  -- been there: back to the quest
    M.declined = nil
    local pos = where()
    if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
    local target, _, routed = nextTarget(pos)
    if not target then Speech.output(noDestination(), true, false) return end
    M.on = true
    floorSaid = nil
    Speech.output(M.chosen and Text.join({ Loc.get("GUIDE_TO", M.chosen.name), not routed and not Flight.on and Text.distance(pos, target) > STEP_AHEAD and Loc.get("NO_ROUTE") or "" })
      or M.leader and Text.join({ Loc.get("GUIDE_TO", M.leader.name), Loc.get("AWAY", math.floor(Text.distance(pos, destination() or target) + 0.5)), not routed and Loc.get("NO_ROUTE") or "" })
      or Loc.get(routed and "GUIDE_ON" or "GUIDE_ON_STRAIGHT"), true, false)
  else
    M.on = false
    M.declined = M.leader and M.leader.id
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

-- Outside the area of the quest the game counts down and then fails it: the way back is where the player came from.
local steps = {}
local function remember(pos)
  if not pos or M.back then return end
  local last = steps[#steps]
  local d = last and Text.distance(last, pos) or 0
  if d > 30 then steps = {} end
  if d > 2 or #steps == 0 then steps[#steps + 1] = pos end
  if #steps > 6 then table.remove(steps, 1) end
end
-- The game's warning has come up: direction to the person to follow or back into the area.
function M.wayBack()
  local pos, yaw = where()
  if not pos then return "" end
  if M.leader then
    local dest = destination()
    return dest and Text.join({ M.leader.name, M.describe(pos, yaw, dest) }) or ""
  end
  -- The step has changed but the person is still the one to stay with: "do not go too far from Professor Fig".
  local l = M.last
  local at = l and os.clock() - l.at < 180 and Game.position(l.actor)
  local d = at and Text.distance(pos, at)
  if d and d > ARRIVED and d < 60 then
    if not M.back then M.wasOn = M.on end
    M.back, M.backTo, M.on, M.routeAt = at, l.actor, true, nil
    return Text.join({ l.name, M.describe(pos, yaw, at) })
  end
  if not steps[1] then return "" end
  M.back, M.wasOn, M.on = steps[1], M.on, true
  return M.describe(pos, yaw, M.back)
end
function M.returned()
  if M.back then M.back, M.backTo, M.routeAt, M.on, steps = nil, nil, nil, M.wasOn == true, {} end
end
Hud.wayBack, Hud.returned = M.wayBack, M.returned

-- Twice a second: some goals are an area to search, not a point.
function M.poll()
  local pos = where()
  if not pos and M.back then M.returned() end
  remember(pos)
  local nav = pos and Game.first("PathNavigationManager")
  local inside = nav and Game.call(nav, "IsLocationInAreaBeaconArea", pos) == true or false
  if inside ~= (M.inArea == true) then
    if inside then Speech.notify(Game.gameText("PNM_Hint_SearchArea") or Loc.get("SEARCH_HERE"))
    elseif pos then Speech.notify(Loc.get("AREA_LEFT")) end
  end
  M.inArea = inside
  M.follow(pos, nav)
end

-- "Follow Professor Fig": the guide starts by itself as soon as the person walks, and warns when they get away.
local farSaid = -100
function M.follow(pos, nav)
  local dest, owner = nil, nil
  if nav then dest, owner = destination() end
  track(dest, owner)
  local l = M.leader
  if not l or Flight.on or M.chosen or M.declined == l.id or l.walked < 3 then return end
  if not M.on and Config.follow_auto ~= false then
    M.on, floorSaid = true, nil
    Speech.output(Loc.get("FOLLOW_START", l.name), false)
  end
  local d, now = Text.distance(pos, dest), os.clock()
  if d > FAR and d > (l.last or 0) + 0.5 and now - farSaid > 12 then
    farSaid = now
    Speech.output(Loc.get("FOLLOW_FAR", l.name, math.floor(d + 0.5)), false)
  end
  l.last = d
  -- Standing: either they wait for the player to come close, or the player blocks the way, or the game waits for something.
  local still = l.since and now - l.since or 0
  local kind = d > ARRIVED and still > 12 and "FOLLOW_WAITS" or d <= ARRIVED and still > 40 and "FOLLOW_STILL"
  if kind and l[kind] ~= l.since then
    l[kind] = l.since
    local p = trail[#trail]
    Speech.log(string.format("stands still at %.0f %.0f %.0f, player %.0f %.0f %.0f", p.X, p.Y, p.Z, pos.X, pos.Y, pos.Z))
    Speech.notify(Loc.get(kind, l.name, math.floor(d + 0.5)))
  end
end

function M.tick(menuOpen)
  if not M.on or menuOpen then return end
  local pos, yaw = where()
  if not pos then return end
  local target, dest = nextTarget(pos)
  local leader = not M.chosen and M.leader
  if not target then M.on = false Speech.notify(noDestination()) return end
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
  if not M.chosen and not M.back and M.inArea then
    M.on = false
    Speech.sound("arrived")
    Speech.notify(Text.join({ Loc.get("SEARCH_HERE"), Game.gameText("Spell_Revelio") or "" }))
    return
  end
  -- A person who walks on: the guide stays, and is quiet while the player is near.
  if not M.back and (follows(dest) or leader and leader.walked >= 3) then
    -- One who stands often waits until the player is close, 5 metres in the first quest: lead right up to them.
    local still = leader and leader.since and os.clock() - leader.since > 5
    if Text.distance(pos, dest) > ARRIVED + (still and 0 or 2) then
      if M.path then floors(M.path, pos) end
      local a = Text.relativeAngle(pos, target, yaw)
      Speech.sound("guide", a, 1, math.abs(a) < 12 and 1.5 or math.abs(a) <= 90 and 1 or 0.75)
    elseif not told then
      told = true
      Speech.output(Loc.get("GUIDE_FOLLOW"), false, false)
    end
    return
  end
  if M.back then
    local a = Text.relativeAngle(pos, target, yaw)
    Speech.sound("guide", a, 1, math.abs(a) < 12 and 1.5 or math.abs(a) <= 90 and 1 or 0.75)
    return
  end
  if Text.distance(pos, dest) < ARRIVED then
    M.on, M.reached = false, M.chosen ~= nil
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
