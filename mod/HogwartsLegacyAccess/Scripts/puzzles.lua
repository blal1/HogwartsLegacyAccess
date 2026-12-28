-- Puzzles and minigames. The game shows closeness with sparks, light and rumble; the mod plays it as sound.
-- The mod never solves anything. Class and field names: docs/game-api.md, section Puzzles.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local World, SHAPES = require("world"), require("shapes")
local M = { active = nil }
local MERLIN_RANGE = 35  -- metres

-- Merlin trials: explanation, the spell it needs, and where the game counts the parts (on the manager, or on the trial).
local TRIALS = {
  BP_Sphinx_Puzzle_A_Lumos_C = { "P_A", "Lumos", "SolvedCrystals", "NumCrystals" },
  BP_Sphinx_Puzzle_B_Brazier_C = { "P_B", "Incendio" },
  BP_Sphinx_Puzzle_C_Platform_C = { "P_C", nil, "ActivatedPlatforms", "TotalPlatforms" },
  BP_Sphinx_Puzzle_D_Ball_C = { "P_D", "WingardiumLeviosa" },
  BP_Sphinx_Puzzle_E_RockStack_C = { "P_E", "WingardiumLeviosa" },
  BP_Sphinx_Puzzle_H_StupefyTarget_C = { "P_H", "Stupefy", "DestroyedStones", "NumStones" },
  BP_Sphinx_Puzzle_I_ConfringoTarget_C = { "P_H", "Confringo", "DestroyedStones", "NumStones" },
  BP_Sphinx_Puzzle_K_BlockMatch_C = { "P_K", "Flipendo", "SolvedBlocks", "NumBlocks" },
  BP_Sphinx_Puzzle_L_ReparoTrail_C = { "P_L", "Reparo", "CompletedTargets", "NumTargets" },
}

local function nearestTrial()
  local pos = Game.where()
  local best, bestD = nil, MERLIN_RANGE
  if not pos then return nil end
  for _, p in ipairs(Game.all("SphinxPuzzle")) do
    local at = Game.position(p)
    local d = at and Text.distance(pos, at) or math.huge
    if d < bestD and TRIALS[Game.className(p)] then best, bestD = p, d end
  end
  return best
end

-- EInteractiveState of the trial: open, running, solved. Anything else: the stone still waits for mallowsweet.
local SOLVED, STARTED = 34, { [4] = true, [33] = true }

local function manager(trial, field)
  local m = Game.field(trial, field)
  return Game.field(m, "ChildActor") or m
end

-- Braziers and rocks have no counter: count the parts.
local COUNT = {
  BP_Sphinx_Puzzle_B_Brazier_C = function(trial)
    local all = Game.objects(Game.field(manager(trial, "ManagerActor"), "Columns"))
    local lit = 0
    for _, c in ipairs(all) do if Game.field(c, "bIsLit") == true then lit = lit + 1 end end
    return lit, #all
  end,
  BP_Sphinx_Puzzle_E_RockStack_C = function(trial) return Game.field(trial, "NumSolved"), #Game.objects(Game.field(trial, "RockBases")) end,
}
local function progress(trial)
  local class = Game.className(trial)
  local t, done, all = TRIALS[class], nil, nil
  if COUNT[class] then done, all = COUNT[class](trial)
  elseif t[3] then
    local m = manager(trial, "Manager")
    done, all = Game.field(m, t[3]), Game.field(m, t[4])
  end
  if type(done) == "number" and type(all) == "number" and all > 0 then return done, all end
end

local function explain(trial, interrupt)
  local t, state = TRIALS[Game.className(trial)], Game.field(trial, "State")
  local parts = { Game.gameText("SphinxSingular") or "", Loc.get(t[1], t[2] and Game.gameText(t[2]) or t[2]) }
  if state == SOLVED then parts[#parts + 1] = Loc.get("DONE")
  elseif not STARTED[state] then parts[#parts + 1] = Loc.get("P_START") end
  local done, all = progress(trial)
  if done and state ~= SOLVED then parts[#parts + 1] = Loc.get("PROGRESS", done, all) end
  Speech.output(Text.join(parts), interrupt)
end

-- Minigames ---------------------------------------------------------------------------------------------------------

local function warmer(name, angle, distance, worst, volume)
  Speech.sound(name, angle, volume or 0.8, 0.6 + 1.2 * Text.closeness(distance, worst))
end

-- Alohomora: two rings to turn. The outer one sounds on the left, the inner one on the right; higher means closer.
local LOCK_RINGS = { { angle = -70, now = "CurrentOuterDegrees", touched = "Outer KB Pressed", off = "DistanceToOuterWin", name = "P_LOCK_OUTER" },
                     { angle = 70, now = "CurrentInnerDegrees", touched = "Inner KB Pressed", off = "DistanceToInnerWin", name = "P_LOCK_INNER" } }
local function lock(state, l, now)
  if Game.field(l, "PuzzleComplete") == true or Game.field(l, "ExitingPuzzle") == true then return false end
  local limit = Game.field(l, "MaxErrorToWin") or 5
  local both = true
  for i, r in ipairs(LOCK_RINGS) do
    local s = state[i] or { at = 0 }
    state[i] = s
    local turn, off = Game.field(l, r.now), Game.field(l, r.off)
    if type(turn) == "number" and type(off) == "number" then
      off = math.abs(off)
      local good = off <= limit
      if good and not s.good then
        Speech.sound("right", r.angle)
        Speech.output(Loc.get(r.name), false, false)
      elseif not good and (math.abs(turn - (s.turn or turn)) > 0.5 and now - s.at > 0.12 or now - s.at > 1.2 + i * 0.3) then
        warmer("tick", r.angle, off, 180)
        s.at = now
      end
      if s.good and not good then Speech.sound("wrong", r.angle, 0.6) end  -- it slipped out again
      s.good, s.turn = good, turn
      both = both and good
      -- The game wants every ring moved once, even one that was right from the start.
      if good and Game.field(l, r.touched) == false and Game.field(l, "UsingKeyboard") == true and not s.told then
        s.told = true
        Speech.output(Loc.get("P_LOCK_TOUCH"), false, false)
      end
    end
  end
  -- Both right: two seconds of patience, with a calm pulse.
  if both and now - (state.wait or 0) > 0.5 then state.wait = now Speech.sound("guide", 0, 0.6) end
  return true
end

-- Cabinet with a flying key: press when the key flies in front of the lock. It sounds where the key is; higher means closer.
local function cabinet(state, c, now)
  if Game.field(c, "InteractInitiated") ~= true or Game.field(c, "PuzzleComplete") == true then return false end
  local key = Game.field(c, "FlyingKey")
  local at = Game.vec(Game.call(Game.field(key, "SkeletalMeshComponent"), "GetSocketLocation", FName("KeyCenter"))) or Game.position(key)
  local lock = Game.vec(Game.call(Game.field(c, "SK_TreasureCabinet_Wall"), "GetSocketLocation", FName("KeySocket")))
  local along = Game.vec(Game.call(c, "GetActorForwardVector"))
  if not (at and lock and along) then return true end
  local side = (at.X - lock.X) * along.X + (at.Y - lock.Y) * along.Y
  local off = math.sqrt(side ^ 2 + (at.Z - lock.Z) ^ 2)
  -- The key changes sides: it is about to cross.
  local left = Game.field(c, "OnLeftSide")
  if state.left ~= nil and left ~= state.left then Speech.sound("alert", 0, 0.8) end
  state.left = left
  local ready = off < (Game.field(c, "DistToWin") or 13)
  if ready and not state.ready then Speech.sound("right")
  elseif not ready and now - (state.at or 0) > 0.15 then
    state.at = now
    warmer("tick", side > 0 and 70 or -70, off, 150)
  end
  state.ready = ready
  return true
end

-- Telescope: zoom and rotation. The rotation sounds on the side to turn to, the zoom in the centre; higher means closer.
local function telescope(state, t, now)
  local cam = Game.field(t, "TelescopeGame")
  if not Game.valid(cam) then return false end
  local want = Game.field(cam, "SolutionEntry")
  local fov, turn = Game.field(cam, "FOV"), Game.try(function() return cam.ExtraRot.Yaw end)
  local wantFov, wantTurn = Game.try(function() return want.FOV end), Game.try(function() return want.Rotator.Yaw end)
  if type(fov) ~= "number" or type(turn) ~= "number" or type(wantFov) ~= "number" or type(wantTurn) ~= "number" then return true end
  if now - (state.at or 0) < 0.35 then return true end
  state.at, state.i = now, (state.i or 0) % 2 + 1
  if state.i == 1 then
    local off = fov - wantFov
    local good = math.abs(off) <= math.max(0.5, Game.try(function() return want.FOVTolerance end) or 0)
    local key = not good and (off > 0 and "Legend_TelescopeZoomIn" or "Legend_TelescopeZoomOut") or nil
    if good and not state.zoom then Speech.sound("right") Speech.output(Loc.get("P_TELESCOPE_ZOOM"), false, false)
    elseif key and key ~= state.key then Speech.output(Text.join({ Game.gameText(key) or "", off > 0 and "W" or "S" }), false, false) end
    if not good then warmer("tick", 0, off, 40) end
    state.zoom, state.key = good, key
  else
    local off = (wantTurn - turn + 180) % 360 - 180
    local good = math.abs(off) <= math.max(1, Game.try(function() return want.RotationTolerance end) or 0)
    if good and not state.turn then Speech.sound("right") Speech.output(Loc.get("P_TELESCOPE_TURN"), false, false) end
    if not good then warmer("guide", off > 0 and 70 or -70, off, 180) end
    state.turn = good
  end
  return true
end

-- Snake door: two dials in steps of 45 degrees and a time limit. Top dial on the left, bottom dial on the right.
local DIALS = { { "Top", -70, "P_SNAKE_TOP" }, { "Bottom", 70, "P_SNAKE_BOTTOM" } }
local function snake(state, d, now)
  if Game.field(d, "InteractInitiated") ~= true or Game.field(d, "PuzzleSolved") == true then return false end
  if Game.field(d, "PuzzleFailed") == true then
    if not state.failed then Speech.sound("wrong") Speech.output(Loc.get("P_AGAIN"), true) end
    state.failed, state.start = true, nil
    return true
  end
  state.failed = false
  for i, dial in ipairs(DIALS) do
    local now_, goal = Game.field(d, "Desired" .. dial[1] .. "Rotation"), Game.field(d, dial[1] .. "UnlockRotation")
    if type(now_) == "number" and type(goal) == "number" then
      local steps = math.floor(((now_ - goal) % 360) / 45 + 0.5) % 8
      steps = math.min(steps, 8 - steps)
      if steps ~= state[i] then
        if state[i] then state.start = state.start or now end
        state[i] = steps
        if steps == 0 then Speech.sound("right", dial[2]) Speech.output(Loc.get(dial[3]), false, false)
        else Speech.sound("tick", dial[2], 0.9, 0.7 + 0.3 * (4 - steps)) end
      end
    end
  end
  local scale, limit = Game.field(d, "TimeScale"), Game.field(d, "TimeToSolvePuzzle")
  state.start = state.start or now
  if type(scale) == "number" and type(limit) == "number" and scale < 1000 then
    local left = limit * scale - (now - state.start)
    if left < 5 and now - (state.hurry or 0) > 0.6 then state.hurry = now Speech.sound("alert", 0, 0.7) end
  end
  return true
end

-- Clock tower: the doors open while the pendulum is over their sign. A tick when it comes over the sign of the nearest door.
local function pendulum(state, c, now)
  local pos, yaw = Game.where()
  if not pos then return false end
  if now - (state.look or -10) > 1 then
    state.look, state.door = now, nil
    local best = 25
    for _, n in ipairs({ "A", "B", "C", "D" }) do
      local door = Game.field(c, "Door" .. n)
      local at = Game.position(door)
      local d = at and Text.distance(pos, at) or math.huge
      if d < best then best, state.door = d, { name = n, actor = door, at = at } end
    end
  end
  if not state.door then return false end
  local over = Game.field(c, "bDoor" .. state.door.name .. "_Overlap") == true
  if over and not state.over then Speech.sound("tick", Text.relativeAngle(pos, state.door.at, yaw), 0.9, 1.3) end
  state.over = over
  return true
end

-- Learning a spell. The spark follows the shape by itself; pointing the mouse the right way makes it fast.
-- Said: the shape before the start, each new direction just before it comes, and the key to press.
local WORDS = { u = "DIR_UP", d = "DIR_DOWN", l = "DIR_LEFT", r = "DIR_RIGHT" }
local function direction(code)
  local out = {}
  for c in code:gmatch(".") do out[#out + 1] = Loc.get(WORDS[c]) end
  return table.concat(out, " ")
end
-- Turns "u32 ur11" into a list of { code, start } with start from 0 to 1. Very short bits are only corners of a curve.
function M.shape(name)
  local out, at = {}, 0
  for code, share in (SHAPES[name] or ""):gmatch("(%a+)(%d+)") do
    share = tonumber(share)
    if share > 3 and (not out[#out] or out[#out].code ~= code) then out[#out + 1] = { code = code, start = at / 100, words = direction(code) } end
    at = at + share
  end
  return out
end
local drawing = { keys = {}, next = 1 }
local function drawingOf(w)
  local id = Game.address(w)
  if drawing.id ~= id then drawing = { id = id, keys = {}, next = 1 } end
  return drawing
end
local function spell(state, w, now)
  if Game.call(w, "GetIsMiniGameActive") ~= true then return true end  -- loaded, or waiting for the start key; success ends it
  local spark = Game.field(w, "PlayerSparkBP")
  local p = Game.call(spark, "GetTotalDistanceAsPercent")
  if type(p) ~= "number" then return true end
  if p > 1.5 then p = p / 100 end
  if p < (state.p or 0) - 0.1 then state.said, drawing.next = nil, 1 end  -- started again
  state.p = p
  local shape = drawing.shape or {}
  local current
  for i, s in ipairs(shape) do if p + 0.045 >= s.start then current = i end end
  if current and current ~= state.said then
    state.said = current
    Speech.output(shape[current].words, true, false)
  end
  -- A low tone while the spark is slow: the mouse points the wrong way.
  local speed = Game.field(spark, "NormalizedPerformanceSpeed")
  if type(speed) == "number" and speed < 0.75 and Game.field(spark, "IsRunning") == true and now - (state.slow or 0) > 0.5 then
    state.slow = now
    Speech.sound("wrong", 0, 0.5, 0.8)
  end
  local window = Game.call(w, "GetIsInInputWindow") == true
  if window and not state.window then
    Speech.sound("parry")
    Speech.output(drawing.keys[drawing.next] or "", true, false)
  elseif state.window and not window then drawing.next = drawing.next + 1 end
  state.window = window
  return true
end

local function drawingHelp()
  local words = {}
  for _, s in ipairs(drawing.shape or {}) do words[#words + 1] = s.words end
  return Text.join({ Loc.get("P_SPELL"), table.concat(words, ", ") })
end

local MINIGAMES = {
  { class = "BP_AlohomoraLock_C", tick = lock, help = "P_LOCK", fresh = true },
  { class = "BP_HW_FlyingKey_Cabinet_C", tick = cabinet, help = "P_CABINET" },
  { class = "BP_Telescope_C", tick = telescope, help = "P_TELESCOPE" },
  { class = "BP_Parseltongue_Puzzle_C", tick = snake, help = "P_SNAKE" },
  { class = "UI_BP_SpellMiniGame_C", tick = spell, text = drawingHelp, hooked = true },
  -- Not a screen of its own: any other game takes its place.
  { class = "BP_HW_ClockTower_Doors_C", tick = pendulum, help = "P_PENDULUM", background = true },
}
local function helpOf(g) return g.text and g.text() or Loc.get(g.help) end

local function findMinigame(current)
  for _, g in ipairs(MINIGAMES) do
    -- The lock appears when it is used, so it cannot wait for the regular list of the world.
    local list = (g.hooked or current and g.background) and {} or g.fresh and Game.all(g.class) or World.of(g.class)
    for _, o in ipairs(list) do
      local state = {}
      if g.tick(state, o, os.clock()) then return { game = g, object = o, state = state } end
    end
  end
end

-- Learning a spell: the mouse draws.
function M.drawing() return M.active ~= nil and M.active.game.hooked == true end

-- The game looks from the spark to the mouse pointer. An arrow puts the pointer ahead of the spark on that side; it stays
-- the direction until another arrow is pressed. Both positions are read again each time, so no screen size is needed.
local AHEAD, wayX, wayY = 250, 0, 0
local function point(w, name)
  local v = Game.field(w, name)
  local x, y = Game.try(function() return v.X end), Game.try(function() return v.Y end)
  if type(x) == "number" and type(y) == "number" then return x, y end
end
function M.steer()
  local w = M.active.object
  if Game.call(w, "GetIsMiniGameActive") ~= true then wayX, wayY = 0, 0 end
  local x, y = Speech.arrows()
  if x ~= 0 or y ~= 0 then wayX, wayY = x, y end
  if wayX == 0 and wayY == 0 then return end
  local long = math.sqrt(wayX * wayX + wayY * wayY)
  local spark = Game.field(w, "PlayerSparkBP")
  -- What the game itself does with the stick of a controller.
  Game.call(spark, "Update Cone", { X = wayX / long, Y = wayY / long })
  local sx, sy = point(w, "PlayerSparkScreenPosition")
  local mx, my = point(w, "MousePosition")
  if not sx or not mx then return end
  local dx, dy = sx + wayX / long * AHEAD - mx, sy + wayY / long * AHEAD - my
  if math.abs(dx) + math.abs(dy) < 20 then
    local side = os.clock() * 60 // 1 % 2 == 0 and 1 or -1
    dx, dy = side * 4, 0  -- the game looks only when the mouse moves
  end
  Speech.nudge(dx * 0.4, dy * 0.4)
end

-- Called every 60 ms.
function M.tick()
  local a = M.active
  if a and not (Game.valid(a.object) and a.game.tick(a.state, a.object, os.clock())) then M.active = nil end
end

-- Called twice a second: notices minigames and Merlin trials, and reports progress.
local trialId, trialDone, explained = nil, nil, {}
-- Star gate: the two symbols that are lit on the gate, and the one a pillar points to. The pictures by the number of the symbol.
local GATE = { [0] = 5, 2, 1, 0, 4, 3, 6 }
local gateSaid, points = nil, {}
local function starGate(pos)
  for _, g in ipairs(World.of("BP_ZZS_TundraGate_C")) do
    local at, a, b = Game.position(g), GATE[Game.field(g, "Solution1")], GATE[Game.field(g, "Solution2")]
    if at and a and b and Text.distance(pos, at) < 25 then
      local s = Loc.get("GATE_SHOWS", Loc.get("GATE_" .. a), Loc.get("GATE_" .. b))
      if s ~= gateSaid then gateSaid = s Speech.notify(s) end
      return true
    end
  end
  return false
end
-- Which of the seven places the pillar points to: the places stand in the same order as the symbols.
local function pillarSymbol(a)
  local to = Game.vec(Game.field(a, "ClosestValidPoint"))
  if not to or (to.X == 0 and to.Y == 0 and to.Z == 0) then return nil end
  local best, bestD
  for i, p in ipairs(Game.values(Game.field(a, "Solution Locations"))) do
    local v = Game.vec(p)
    local d = v and Text.distance(v, to)
    if d and d < (bestD or 0.5) then best, bestD = i - 1, d end
  end
  return best and GATE[best]
end

-- Moths and pillars need more than a list entry.
local mothSaid, pillars = {}, {}
local function hints(pos, yaw)
  for _, moth in ipairs(World.of("BP_Moth_C")) do
    local at = Game.field(moth, "CurrentState") == 1 and Game.position(moth)
    for _, t in ipairs(at and World.of("BP_MothTarget_C") or {}) do
      local place, id = Game.position(t), Game.address(t)
      if place and Game.field(t, "Occupied") ~= true and not mothSaid[id] and Text.distance(at, place) < 14 then
        mothSaid[id] = true
        Speech.notify(Loc.get("P_MOTH_NEAR"))
      end
    end
  end
  local near = starGate(pos)
  -- Star pillars: 150 means no valid place near, 0 means exactly right.
  for _, a in ipairs(World.of("BP_AstroDoorPillar_C")) do
    local at, off, id = Game.position(a), Game.field(a, "RotationScale"), Game.address(a)
    if at and type(off) == "number" and Text.distance(pos, at) < 20 then
      if pillars[id] and math.abs(pillars[id] - off) > 0.5 then warmer("tick", Text.relativeAngle(pos, at, yaw), off, 150) end
      pillars[id] = off
      local symbol = off < 1 and near and pillarSymbol(a) or nil
      if symbol and points[id] ~= symbol then Speech.output(Loc.get("PILLAR_AT", Loc.get("GATE_" .. symbol)), true, false) end
      points[id] = symbol
    end
  end
end

function M.poll()
  local pos, yaw = Game.where()
  local background = M.active and M.active.game.background
  if Game.player() and (not M.active or background) then
    local found = findMinigame(background)
    if found then
      M.active = found
      local id = found.game.class
      -- The pendulum is explained once, the others every time they start.
      if Config.puzzle_help and not (found.game.background and explained[id]) then Speech.output(helpOf(found.game), false) end
      explained[id] = true
    end
  end
  if not Config.puzzle_help or not pos then return end
  hints(pos, yaw)
  local trial = nearestTrial()
  local id = trial and Game.address(trial)
  if id ~= trialId then trialId, trialDone = id, nil end
  if not trial then return end
  local over = Game.field(trial, "State") == SOLVED
  if over then trialDone = nil explained[id] = true return end
  if not explained[id] then explained[id] = true explain(trial, false) end
  local done, all = progress(trial)
  if done and trialDone and done > trialDone then
    Speech.sound("right")
    Speech.notify(Loc.get("PROGRESS", done, all))
  elseif done and trialDone and done < trialDone then
    Speech.sound("wrong", 0, 0.7)
    Speech.notify(Loc.get("P_AGAIN"))
  end
  trialDone = done
end

-- The tune the bells must play, as drawn on the map of the quest.
function M.bells()
  local pos = Game.where()
  for _, b in ipairs(pos and World.of("BP_MusicPuzzle_C") or {}) do
    local at = Game.position(b)
    if at and Text.distance(pos, at) < 60 then
      local notes = Game.strings(Game.field(b, "SongNotes"))
      if #notes > 0 then return Loc.get("P_BELLS", table.concat(notes, ", ")) end
    end
  end
  return ""
end

-- F9 in play: explains the puzzle at hand. False when there is none.
function M.help()
  if M.active then Speech.output(helpOf(M.active.game), true) return true end
  local bells = M.bells()
  if bells ~= "" then Speech.output(bells, true) return true end
  local trial = nearestTrial()
  if trial then explain(trial, true) return true end
  return false
end

function M.init()
  for _, n in ipairs({ "BP_MusicPuzzle_C", "BP_Moth_C", "BP_MothTarget_C", "BP_AstroDoorPillar_C", "BP_ZZS_TundraGate_C" }) do World.want(n) end
  for _, g in ipairs(MINIGAMES) do if not (g.fresh or g.hooked) then World.want(g.class) end end
  -- Constellation: its name appears with the picture; the picture is described when it is found. 6, the swan, has no picture.
  Game.hook("/Game/UI/Actor/UI_BP_Astronomy_minigame.UI_BP_Astronomy_minigame_C:Solved", function(ctx)
    local w = ctx:get()
    local n = Game.field(w, "Constellation")
    local name = Speech.clean(Game.widgetText(Game.field(w, "ConstellationNameText")))
    Speech.notify(Text.join({ name, type(n) == "number" and n >= 0 and n <= 19 and n ~= 6 and Loc.get("STARS_" .. n // 1) or "" }))
  end)
  local GAME = "/Game/UI/SpellUnlockMiniGame/UI_BP_SpellMiniGame.UI_BP_SpellMiniGame_C:"
  local function val(p) return p and p:get() end
  Game.hook(GAME .. "AddInputButton", function(ctx, key)
    local keys = drawingOf(ctx:get()).keys
    keys[#keys + 1] = Speech.clean(Game.withKeys(Game.translate("InputAction_" .. Game.str(val(key)))))
  end)
  local function begin(w)
    local name = Game.str(Game.field(w, "SpellName")):gsub("^Spell_", "")
    drawingOf(w).shape = M.shape(name)
    M.active = { game = MINIGAMES[5], object = w, state = {} }
    -- Opened before the hooks were there (first time in a session): the keys are read from the buttons.
    local keys = drawing.keys
    for _, b in ipairs(#keys == 0 and Game.values(Game.field(w, "Buttons")) or {}) do
      local s = Speech.clean(Game.withKeys(Game.translate(Game.widgetText(Game.field(b, "ButtonKey")))))
      keys[#keys + 1] = s ~= "" and s or Game.keyOf("UMGSpellMinigameOption1", "Space")
    end
    Speech.log("drawing " .. name .. ", " .. #drawing.shape .. " parts, " .. #keys .. " keys")
    Speech.output(Text.join({ Game.gameText("Spell_" .. name) or name, drawingHelp() }), true)
  end
  Game.hook(GAME .. "OnMinigameFullyLoaded", function(ctx) begin(ctx:get()) end)
  local function late(w) if not M.drawing() then begin(w) end end
  Game.hook(GAME .. "OnPreDrawComplete", function(ctx)
    late(ctx:get())
    Speech.sound("interact")
    Speech.output(Text.join({ Game.gameText("SpellMinigame_Start") or "", Game.keyOf("UMGStartSpellMiniGame", "Space") }), false)
  end)
  Game.hook(GAME .. "OnInputSuccess", function() Speech.sound("right") end)
  Game.hook(GAME .. "OnInputFailure", function() Speech.sound("wrong") end)
  Game.hook(GAME .. "OnMinigameFailure", function(ctx) late(ctx:get()) drawing.next = 1 Speech.output(Loc.get("P_AGAIN"), true) end)
  Game.hook(GAME .. "OnMinigameSuccess", function() Speech.sound("arrived") M.active = nil end)
  Game.hook("/Game/Gameplay/Blueprints/Overland/BP_MusicPuzzle.BP_MusicPuzzle_C:BellHit", function(_, note)
    Speech.output(Game.str(val(note)), true, false)
  end)
end

return M
