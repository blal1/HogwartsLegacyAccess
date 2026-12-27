-- Flying on a broom or a creature: mode, height, boost, obstacles ahead, forbidden zones, and the rings of a race.
-- The mod only informs: it never steers. Class and field names: docs/game-api.md, section Flight.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local World = require("world")
local M = { on = false }
World.want("BP_BroomRingCourse_C")
local HUD = "/Game/UI/HUD/UI_BP_PhoenixHUDWidget.UI_BP_PhoenixHUDWidget_C:"
local RACE = "/Game/UI/HUD/BroomFlight/UI_BP_BroomRaceHUD.UI_BP_BroomRaceHUD_C:"
local BANDS = { 5, 15, 40, 80 }      -- metres above the ground at which the height is spoken
local TRACE_DOWN = 400               -- metres
local WARN_SECONDS = 2               -- an obstacle is signalled this long before the impact
local LINED_UP, LINED_UP_HEIGHT = 8, 6  -- degrees
local SIDE = 20                      -- degrees between the obstacle rays

local state = {}

local function call(o, name, ...)
  local args = { ... }
  return Game.try(function() return o[name](o, table.unpack(args)) end)
end

local function world(name)
  local o = StaticFindObject(name)
  return Game.valid(o) and o or nil
end

-- Broom or creature that carries the player: actor, movement component (creatures only).
local function mount()
  local m = Game.mount()
  if not m then return nil end
  if Game.isA(m, "/Script/Phoenix.FlyingBroom") then return m, nil end
  local class = world("/Script/Phoenix.Creature_MountComponent")
  local c = class and call(m, "GetComponentByClass", class)
  if Game.valid(c) then return m, c end
end

-- Metres to the first solid thing between two points, or nil.
function M.trace(actor, from, to)
  local k = world("/Script/Engine.Default__KismetSystemLibrary")
  if not k then return nil end
  local none, out = { R = 0, G = 0, B = 0, A = 0 }, {}
  local hit = Game.try(function() return k:LineTraceSingle(actor, from, to, 0, false, {}, 0, out, true, none, none, 0.0) end)
  if hit ~= true then return nil end
  local d = Game.try(function() return (out.OutHit or out).Distance end)
  return type(d) == "number" and d / 100 or nil
end

local trace = M.trace
local function height(actor, creature, pos)
  if creature then
    local out = {}
    if Game.try(function() return creature:GetFlyingDistanceAboveGround(out) end) == true and type(out.OutDistanceAboveGround) == "number" then
      return out.OutDistanceAboveGround / 100
    end
  end
  -- Starts under the rider, so the ray does not meet the broom or the feet.
  local d = trace(actor, { X = pos.X, Y = pos.Y, Z = pos.Z - 120 }, { X = pos.X, Y = pos.Y, Z = pos.Z - 120 - TRACE_DOWN * 100 })
  return d and d + 1.2
end

local function boost(broom)
  local now, max = call(broom, "GetBoostMeterAmount"), call(broom, "GetMaxBoostMeter")
  if type(now) == "number" and type(max) == "number" and max > 0 then return math.floor(now / max * 100 + 0.5) end
end

-- Race -------------------------------------------------------------------------------------------------------------

local function race()
  local m = world("/Script/Phoenix.Default__RaceManager")
  m = m and call(m, "Get")
  local r = Game.valid(m) and call(m, "GetActiveRace")
  return Game.valid(r) and r or nil
end

-- Next ring: position, number, total.
function M.ring()
  if not M.on then return nil end
  local r = race() or World.of("BP_BroomRingCourse_C")[1]  -- the flying lesson may not count as a race
  if not r then
    -- Rings of another kind, one lit at a time.
    local posts = World.of("BP_RingPosts_C")
    for i, p in ipairs(posts) do
      if Game.field(p, "RingPostState") == 5 then return Game.position(p), i, #posts end
    end
    return nil
  end
  local gates = Game.objects(Game.field(r, "SpawnedGates"))
  for i, g in ipairs(gates) do
    if call(g, "IsGateActive") == true then
      local at = Game.position(g)
      if at then return at, i, #gates end
    end
  end
end

-- Degrees above (positive) or below the horizon.
function M.elevation(from, to)
  return math.deg(math.atan(to.Z - from.Z, math.sqrt((to.X - from.X) ^ 2 + (to.Y - from.Y) ^ 2)))
end

-- "1 o'clock, 120 metres, 10 metres above"
function M.describe(pos, yaw, to)
  local dz = (to.Z - pos.Z) / 100
  return Text.join({
    Loc.get("DIRECTION", Text.clock(Text.relativeAngle(pos, to, yaw)), math.floor(Text.distance(pos, to) + 0.5)),
    math.abs(dz) > 2 and Loc.get(dz > 0 and "ABOVE" or "BELOW", math.floor(math.abs(dz) + 0.5)) or "" })
end

-- Direction by ear: side = direction, pitch = higher or lower than the player. True when lined up.
function M.beacon(sound, pos, yaw, to, level)
  local a, e = Text.relativeAngle(pos, to, yaw), level and 0 or M.elevation(pos, to)
  Speech.sound(sound, a, 1 - 0.5 * math.min(1, Text.distance(pos, to) / 300), 2 ^ (math.max(-40, math.min(40, e)) / 40))
  return math.abs(a) <= LINED_UP and math.abs(e) <= LINED_UP_HEIGHT
end

function M.sayRing(interrupt)
  local pos, yaw = Game.where()
  local at, i, n = M.ring()
  if not pos or not at then return false end
  Speech.output(Text.join({ Loc.get("RING", i, n), M.describe(pos, yaw, at) }), interrupt, false)
  return true
end

-- Regular checks ---------------------------------------------------------------------------------------------------

local function band(h)
  local n = 0
  for i, limit in ipairs(BANDS) do if h >= limit then n = i end end
  return n
end

-- Twice a second.
function M.poll()
  local actor, creature = mount()
  local flying = actor and (not creature or call(creature, "IsFlying") == true) or false
  if flying ~= M.on then
    M.on, state = flying, {}
    if Config.flight_info then
      if flying then
        Speech.notify(Loc.get("FLIGHT_ON"))
      elseif not actor then
        Speech.notify(Loc.get("FLIGHT_OFF"))
      end
    end
  end
  if not flying or not Config.flight_info then return end
  local pos = Game.where()
  if not pos then return end

  if not creature then
    local hover = call(actor, "IsInHoverMode")
    if type(hover) == "boolean" and hover ~= state.hover then
      if state.hover ~= nil then
        Speech.output(Game.gameText(hover and "TUT_display_BroomFlight_title1" or "TUT_display_BroomFlight_title4") or "", false, false)
      end
      state.hover = hover
    end
    local b = boost(actor)
    if b then
      if b <= 30 then state.empty = true end
      if b >= 100 and state.empty then state.empty = false Speech.sound("boost", 0, 0.7) end
    end
  end

  -- A new height is spoken once it has lasted for two checks.
  local h = height(actor, creature, pos)
  local n = h and band(h)
  if n and n ~= state.band then
    if n == state.nextBand then
      state.band = n
      if state.told then Speech.output(Loc.get("HEIGHT", math.floor(h + 0.5)), false, false) end
      state.told = true
    end
    state.nextBand = n
  else
    state.nextBand = nil
  end
end

-- Stone sound when something solid is ahead, from the side that is blocked: turn or climb away from it.
local function obstacle(actor, pos, yaw, now)
  local last, lastAt = state.pos, state.at
  state.pos, state.at = pos, now
  if not last or now <= lastAt then return end
  local dt = (now - lastAt) * 100
  local v = { X = (pos.X - last.X) / dt, Y = (pos.Y - last.Y) / dt, Z = (pos.Z - last.Z) / dt }
  local speed = math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2)
  state.speed = speed
  if not Config.flight_obstacles or speed < 3 or speed > 200 then return end  -- above: the player was moved by the game
  local reach = math.max(10, speed * WARN_SECONDS)
  local function ray(turn)
    local c, s = math.cos(math.rad(turn)), math.sin(math.rad(turn))
    local d = { X = (v.X * c - v.Y * s) / speed, Y = (v.X * s + v.Y * c) / speed, Z = v.Z / speed }
    local function at(m) return { X = pos.X + d.X * m * 100, Y = pos.Y + d.Y * m * 100, Z = pos.Z + d.Z * m * 100 } end
    return trace(actor, at(2.5), at(reach))
  end
  local ahead = ray(0)
  if not ahead then return end
  local left, right = ray(-SIDE), ray(SIDE)
  local side = 0
  if left and not right then side = -60 elseif right and not left then side = 60 end
  local heading = Text.relativeAngle({ X = 0, Y = 0 }, v, yaw)
  Speech.sound("wall", heading + side, 1 - 0.6 * ahead / reach, 1.4 - 0.4 * ahead / reach)
end

-- Four times a second.
local turn = 0
function M.tick(menuOpen)
  if not M.on or menuOpen then return end
  local pos, yaw = Game.where()
  local actor = pos and mount()
  if not actor then return end
  obstacle(actor, pos, yaw, os.clock())
  if not Config.race_sound then return end
  local at = M.ring()
  if not at then return end
  turn = turn + 1
  -- Twice as fast when the ring is straight ahead.
  if turn % 2 == 0 or state.lined then state.lined = M.beacon("ring", pos, yaw, at) end
end

-- For F5.
function M.status()
  if not M.on then return "" end
  local actor, creature = mount()
  local pos = Game.where()
  if not actor or not pos then return "" end
  local parts = {}
  local h = height(actor, creature, pos)
  if h then parts[1] = Loc.get("HEIGHT", math.floor(h + 0.5)) end
  if state.speed then parts[#parts + 1] = Loc.get("SPEED", math.floor(state.speed * 3.6 + 0.5)) end
  local b = not creature and boost(actor)
  if b then parts[#parts + 1] = (Game.gameText("Legend_BroomBoostNB") or "") .. ", " .. b .. " %" end
  local r = race()
  local t = r and call(r, "GetTimeElapsed")
  if type(t) == "number" and t > 0 then
    parts[#parts + 1] = (Game.gameText("BroomRace_RaceTimeHeader") or "") .. ", " .. string.format("%d:%02d", t // 60, math.floor(t % 60))
  end
  return Text.join(parts)
end

-- F9 in the air: the game's own flying lessons, with the player's keys. False on the ground.
function M.help()
  if not M.on then return false end
  local parts = { Loc.get("HELP_FLIGHT") }
  for i = 1, 5 do
    local s = Speech.clean(Game.gameText("TUT_display_BroomFlight_desc" .. i) or "")
    if not s:find("{", 1, true) then parts[#parts + 1] = s end  -- a key name the game did not fill in
  end
  Speech.output(Text.join(parts), true, false)
  return true
end

function M.init()
  local warned, at = nil, -100
  Game.hook(HUD .. "ShowNoFlyHUD", function(_, key)
    local s, now = Speech.clean(Game.translate(key and key:get())), os.clock()
    if s == warned and now - at < 5 then return end
    warned, at = s, now
    Speech.output(s, true)
  end)
  local BROOM = "/Game/UI/HUD/BroomFlight/UI_BP_BroomHUD.UI_BP_BroomHUD_C:"
  Game.hook(BROOM .. "HighBoostGainStart", function() Speech.sound("tick", 0, 0.6, 1.6) end)  -- low over the ground the boost fills faster
  local blocked = {}
  local function forbid(key, on)
    return function()
      if blocked[key] ~= on and (on or blocked[key]) then Speech.notify(Loc.get(on and key .. "_NO" or key .. "_YES")) end
      blocked[key] = on
    end
  end
  Game.hook(BROOM .. "OnBroomBoostDisallowed", forbid("BOOST", true))
  Game.hook(BROOM .. "OnBroomBoostAllowed", forbid("BOOST", false))
  Game.hook(BROOM .. "OnBroomDismountDisallowed", forbid("DISMOUNT", true))
  Game.hook(BROOM .. "OnBroomDismountAllowed", forbid("DISMOUNT", false))
  Game.hook(RACE .. "OnRaceCountdownUpdate", function(_, _, n)
    n = n and n:get()
    if type(n) == "number" and n > 0 then Speech.output(tostring(n), true, false) end
  end)
  Game.hook(RACE .. "OnRaceCountdownComplete", function() Speech.sound("boost") M.sayRing(true) end)
  -- The next ring is switched on by the game around the same moment: look a little later.
  local function after(sound, text)
    return function()
      Speech.sound(sound)
      if text then Speech.output(Loc.get(text), true, false) end
      ExecuteWithDelay(200, function() ExecuteInGameThread(function() Game.guard("ring", M.sayRing, not text) end) end)
    end
  end
  Game.hook(RACE .. "OnHitGate", after("right"))
  Game.hook(RACE .. "OnMissedGatePenalty", after("dodge", "RING_MISSED"))
  Game.hook(RACE .. "OnRaceFinished", function(ctx)
    local w = ctx:get()
    ExecuteWithDelay(3000, function() ExecuteInGameThread(function() Game.guard("race result", function()
      if not Game.valid(w) then return end
      local parts = { Game.gameText("BroomRace_RaceTimeHeader") or "" }
      for _, f in ipairs({ "RawTimeText", "PenaltyTimeHeader", "PenaltyTimeText", "TotalTimeText" }) do
        parts[#parts + 1] = Speech.clean(Game.widgetText(Game.field(w, f)))
      end
      Speech.notify(Text.join(parts))
    end) end) end)
  end)
end

return M
