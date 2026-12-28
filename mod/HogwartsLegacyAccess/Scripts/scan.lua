-- What is around: Page Up / Page Down go through the things near the player, nearest first.
-- Sources: the game's own "can be targeted" component (people, enemies, chests, plants...), doors and ladders, puzzle parts, map beacons.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local Guide, Flight, Stealth = require("guide"), require("flight"), require("stealth")
local World, Parts, Things, Events = require("world"), require("parts"), require("things"), require("events")
local Portraits = require("portraits")
local M = { items = {}, index = 0 }
local KEEP_LIST = 6      -- seconds: pressing again within this time goes on in the same list
local lastPress = -100
local understood = false  -- the game has answered "yes" to noticed() at least once
local unnamed = {}  -- classes without a name, once each in the log
for _, n in ipairs({ "Door", "Ladder", "FieldGuideHotSpot", "BP_BroomBalloon_C", "BP_FlyingBroom_Platform_C",
                     "BP_AncientMagic_Pickup_C", "BP_CooldownPickup_All_C" }) do World.want(n) end

-- Farther from the air.
function M.range() return Flight.on and Config.flight_scan_range or Config.scan_range end

-- A thing that is used up stays in the world, but the game no longer lets the player notice it.
local SENSES = { "Interact", "AutoTarget", "Aim", "TargetOfInterest" }
local senses = {}  -- found once: this is asked for every thing near the player
local function noticed(component)
  local answer
  for _, s in ipairs(SENSES) do
    if not Game.valid(senses[s]) then senses[s] = StaticFindObject("/Script/Phoenix.AISense_CogGroup_" .. s) end
    local class = senses[s]
    local v = Game.valid(class) and Game.call(component, "IsRegisteredForSense", class)
    if v == true then return true end
    if v == false then answer = false end
  end
  return answer
end

-- "ladder up", "ladder down"
local function ladder(a, pos)
  local low, high = Game.call(a, "GetLadderBottomZ"), Game.call(a, "GetLadderTopZ")
  if type(low) ~= "number" or type(high) ~= "number" or high <= low then return Loc.get("N_LADDER"), nil end
  local up = pos.Z < (low + high) / 2
  local at = Game.position(a)
  return Text.join({ Loc.get("N_LADDER"), Loc.get(up and "LADDER_UP" or "LADDER_DOWN", math.floor((high - low) / 100 + 0.5)) }), at and { X = at.X, Y = at.Y, Z = up and low or high }
end

local function build(pos)
  World.now()
  local items, seen = {}, {}
  local range, me, behind = M.range(), Game.address(Game.player()), Parts.behind()
  -- what: a text, or a function that returns it; only asked for things that are near enough.
  local function add(actor, kind, what, at, minor)
    local id = actor and Game.address(actor)
    if id and (seen[id] or behind[id] or id == me) then return end
    local where = at or Game.position(actor)
    local d = where and Text.distance(pos, where)
    if not d or d > range then return end
    if type(what) == "function" then
      local text, known = what()
      what, minor = text, minor or known == false
    end
    id = id or what
    if seen[id] or not what or what == "" then return end
    seen[id] = true
    local item = { kind = kind, name = what, distance = d, actor = actor, minor = minor,
      position = function() return at or Game.position(actor) end }
    items[#items + 1] = item
    return item
  end

  -- Whoever walks with the player can not be "noticed" like other people.
  local cm = Game.manager("CompanionManager")
  local friend = Game.call(cm, "GetPrimaryCompanionPawn")
  if Game.valid(friend) then
    add(friend, "person", Game.gameText(Game.str(Game.call(cm, "GetPrimaryCompanionNameBP"))) or Things.ownName(Things.component(friend), friend))
  end
  for _, t in ipairs(Parts.all()) do add(t.actor, "puzzle", function() return Parts.describe(t.part, t.actor, t.place) end) end
  for _, t in ipairs(Events.all()) do
    local item = add(t.actor, "place", Events.name(t.event), t.position())
    if item then item.position = t.position end  -- some of them fly on
  end
  for _, a in ipairs(World.of("Ladder")) do
    if Game.field(a, "bPlayerClimbingEnabled") ~= false then
      local text, at = ladder(a, pos)
      add(a, "ladder", text, at)
    end
  end
  local doors = {}
  for _, a in ipairs(World.of("Door")) do
    if not doors[Game.address(a)] then
      local other = Game.field(a, "ChildDoor")  -- the second wing of the same door
      if Game.valid(other) then doors[Game.address(other)] = true end
      add(a, "door", function()
        local open = Game.field(a, "Open") == true
        local out = Game.field(a, "FrontIsExterior") == true or Game.field(a, "BackIsExterior") == true
        local own = Things.nameOfClass(a)
        return Text.join({ own ~= "" and own or Game.gameText("Door") or "", open and Loc.get("S_OPEN") or Things.lock(a), out and Loc.get("LEADS_OUT") or "" })
      end)
    end
  end
  for id in pairs(doors) do seen[id] = true end
  for _, a in ipairs(World.of("FieldGuideHotSpot")) do
    seen[Game.address(a)] = true
    if Game.field(a, "bPageCollected") ~= true and Game.field(a, "bInsideOuterRadius") == true then
      seen[Game.address(a)] = nil
      add(a, "item", Text.join({ Game.gameText("FieldGuidePage") or "",
        Game.field(a, "FieldGuidePageRevealed") ~= true and Parts.spell("Revelio") or "" }))
    end
  end
  for _, a in ipairs(World.of("BP_BroomBalloon_C")) do
    if Game.field(a, "IsHidden") ~= true then add(a, "item", Game.gameText("Balloons") or "") end
  end
  for _, a in ipairs(World.of("BP_FlyingBroom_Platform_C")) do
    if Game.field(a, "PlatformActive") == true then add(a, "place", Game.gameText("BroomPlatform") or "") end
  end
  for _, a in ipairs(World.of("BP_AncientMagic_Pickup_C")) do
    if Game.field(a, "bBroken") ~= true and Game.field(a, "bHidden") ~= true then add(a, "item", Game.gameText("FGC_Ancient_Magic") or "") end
  end
  for _, a in ipairs(World.of("BP_CooldownPickup_All_C")) do
    if Game.field(a, "bHidden") ~= true and Game.call(a, "CanPickup") ~= false then add(a, "item", Game.gameText("Category_AncientMagic") or "") end
  end

  local found = {}
  for _, c in ipairs(Game.all("CognitionStimuliSourceComponent")) do
    local actor = Game.call(c, "GetOwner")
    if Game.valid(actor) and Game.field(actor, "bHidden") ~= true then
      local at = Game.position(actor)
      if at and Text.distance(pos, at) <= range then
        local n = noticed(c)
        understood = understood or n == true
        found[#found + 1] = { c = c, actor = actor, noticed = n }
      end
    end
  end
  for _, f in ipairs(found) do
    -- As long as the game has never said "yes", the question may not be understood: then keep all.
    -- Afterwards "no" counts, also where nothing else is near: seats and work places of people are never for the player.
    if f.noticed ~= false or not understood then
      local kind = Things.kindOf(f.actor)
      local dead = kind == "enemy" and Game.call(f.actor, "IsDead") == true
      if not dead and not Things.used(f.actor, kind) then
        add(f.actor, kind, function()
          local text, known = Things.describe(f.c, f.actor, kind)
          local class = not known and Game.className(f.actor)
          if class and not unnamed[class] then unnamed[class] = true Speech.log("no name: " .. class) end
          return text, known
        end)
      end
    end
  end

  for _, b in ipairs(Game.objects(Game.field(Game.manager("BeaconManager"), "CurrentProximityHudBeacons"))) do
    add(nil, "place", Speech.clean(Game.translate(Game.field(b, "BeaconLocName"))), Game.vec(Game.field(b, "BeaconWorldPosition")))
  end
  for _, p in ipairs(Portraits.list(pos)) do
    local item = add(p.actor, "place", function() return Portraits.short(p.actor) end, p.at)
    if item then item.last, item.sort = true, p.key end
  end
  -- Things without any name come late, portraits last.
  local function rank(i) return i.last and 2 or i.minor and 1 or 0 end
  table.sort(items, function(a, b)
    if rank(a) ~= rank(b) then return rank(a) < rank(b) end
    return a.distance < b.distance
  end)
  -- Pots, crates, copies of a portrait: only the nearest of each sort.
  local out, had = { Guide.objective(pos) }, {}
  for _, i in ipairs(items) do
    local decor = i.sort or i.actor and Things.decor(i.actor)
    if not decor or not had[decor] then out[#out + 1] = i end
    if decor then had[decor] = true end
  end
  return out
end

function M.move(step)
  local pos, yaw = Game.where()
  if not pos then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
  local now = os.time()
  if now - lastPress > KEEP_LIST or #M.items == 0 then
    M.items, M.index = build(pos), 0
    if step < 0 then step = 1 end
  end
  lastPress = now
  if #M.items == 0 then Speech.output(Loc.get("NOTHING_NEAR", M.range()), true, false) return end
  M.index = math.max(1, math.min(#M.items, M.index + step))
  local item = M.items[M.index]
  local at = item.position()
  if not at then
    table.remove(M.items, M.index)
    M.index = M.index - (step > 0 and 1 or 0)
    return M.move(step)
  end
  Guide.choose(item)
  Speech.sound(item.kind, Text.relativeAngle(pos, at, yaw), 1 - 0.6 * math.min(1, Text.distance(pos, at) / M.range()))
  Speech.output(Text.join({ item.name, Guide.describe(pos, yaw, at),
    item.kind == "enemy" and Stealth.facingText(item.actor, at, pos) or "", Loc.get("POSITION", M.index, #M.items) }), true, false)
end

M.build = build
return M
