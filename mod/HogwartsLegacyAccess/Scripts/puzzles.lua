-- Puzzles and minigames. The game shows closeness with sparks, light and rumble; the mod plays it as sound.
-- The mod never solves anything. Class and field names: docs/game-api.md, section Puzzles.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local M = { active = nil }
local MERLIN_RANGE = 35  -- metres

-- Parts a player has to find: class, name, and the field that tells the part is done.
local PARTS = {
  { "BP_Merlin_Gazebo_C", "N_GAZEBO", "bSolved" },
  { "BP_Sphinx_Puzzle_A_Crystal_C", "N_CRYSTAL", "bCompleted" }, { "BP_Sphinx_Puzzle_A_GlowBugs_C", "N_GLOWBUGS", "bComplete" },
  { "BP_Sphinx_Puzzle_B_Part_C", "N_BRAZIER", "bIsLit" }, { "BP_Sphinx_Puzzle_C_Part_C", "N_PLATFORM", "bActivated" },
  { "BP_Sphinx_Puzzle_D_Part_C", "N_BALL", "bFinished" }, { "BP_Sphinx_Puzzle_D_Bowl_C", "N_BOWL" },
  { "BP_Sphinx_Puzzle_E_Rock_C", "N_ROCK", "bSolved" }, { "BP_Sphinx_Puzzle_E_Base_C", "N_ROCKBASE", "bSolved" },
  { "BP_Sphinx_Puzzle_H_Part_C", "N_TARGET" }, { "BP_Sphinx_Puzzle_I_Part_C", "N_TARGET" },
  { "BP_Sphinx_Puzzle_K_Block_C", "N_CUBE" }, { "BP_Sphinx_Puzzle_L_Part_C", "N_BROKEN" },
  { "BP_Moth_C", "N_MOTH" }, { "BP_MothTarget_C", "N_MOTHSOCKET", "Occupied" }, { "BP_MothPictureFrame_C", "N_PAINTING", "Complete" },
  { "BP_MothSpinner2_C", "N_SPINNER" }, { "BP_AstroDoorPillar_C", "N_PILLAR" },
  { "BP_FlyingKeySplineFollower_C", "N_FLYKEY" }, { "BP_HW_FlyingKey_Cabinet_C", "N_KEYCABINET", "PuzzleComplete" },
  { "BP_Disillusionment_Chest_C", "N_EYECHEST", "Open" }, { "BP_MerlinBlocks_C", "N_CUBE" },
  { "BP_PuzzleCube_Glacius_C", "N_CUBE" }, { "BP_PuzzleCube_Incendio_C", "N_CUBE" }, { "BP_PuzzleCube_Levioso_C", "N_CUBE" },
  { "BP_Arithmancy_Door_C", "N_SYMBOLDOOR" }, { "BP_Parseltongue_Puzzle_C", "N_SNAKEDOOR" },
}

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

function M.parts()
  local out = {}
  for _, p in ipairs(PARTS) do
    for _, a in ipairs(Game.all(p[1])) do
      local done = p[3] and Game.field(a, p[3]) == true
      out[#out + 1] = { actor = a, name = Loc.get(p[2]) .. (done and ", " .. Loc.get("DONE") or "") }
    end
  end
  return out
end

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

local function progress(trial)
  local t = TRIALS[Game.className(trial)]
  if not t[3] then return nil end
  local m = Game.field(trial, "Manager")
  m = Game.field(m, "ChildActor") or m
  local done, all = Game.field(m, t[3]), Game.field(m, t[4])
  if type(done) == "number" and type(all) == "number" and all > 0 then return done, all end
end

local function gazebo(trial)
  local g = Game.field(trial, "Gazebo") or Game.field(trial, "BP_Merlin_Gazebo")
  return Game.field(g, "ChildActor") or g
end

local function explain(trial, interrupt)
  local t = TRIALS[Game.className(trial)]
  local parts = { Game.gameText("SphinxSingular") or "", Loc.get(t[1], t[2] and Game.gameText(t[2]) or t[2]), Loc.get("P_START") }
  local done, all = progress(trial)
  if done then parts[#parts + 1] = Loc.get("PROGRESS", done, all) end
  Speech.output(Text.join(parts), interrupt)
end

-- Minigames ---------------------------------------------------------------------------------------------------------

local function warmer(name, angle, distance, worst, volume)
  Speech.sound(name, angle, volume or 0.8, 0.6 + 1.2 * Text.closeness(distance, worst))
end

-- Alohomora: two rings to turn. The outer one sounds on the left, the inner one on the right; higher means closer.
local LOCK_RINGS = { { angle = -70, now = "CurrentOuterDegrees", off = "DistanceToOuterWin", name = "P_LOCK_OUTER" },
                     { angle = 70, now = "CurrentInnerDegrees", off = "DistanceToInnerWin", name = "P_LOCK_INNER" } }
local function lock(state, l, now)
  if Game.field(l, "PuzzleComplete") == true or Game.field(l, "ExitingPuzzle") == true then return false end
  local limit = Game.field(l, "MaxErrorToWin") or 5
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
      s.good, s.turn = good, turn
    end
  end
  return true
end

-- Cabinet with a flying key: press Space when the key flies in front of the lock. It sounds where the key is.
local function cabinet(state, c, now)
  if Game.field(c, "InteractInitiated") ~= true or Game.field(c, "PuzzleComplete") == true then return false end
  local key = Game.field(c, "FlyingKey")
  local at = key and Game.vec(Game.try(function() return key:K2_GetComponentLocation() end))
  local base, right = Game.position(c), Game.vec(Game.try(function() return c:GetActorRightVector() end))
  if not (at and base and right) then return true end
  local side = (at.X - base.X) * right.X + (at.Y - base.Y) * right.Y
  local ready = math.abs(side) < (Game.field(c, "DistToWin") or 10)
  if ready and not state.ready then Speech.sound("right")
  elseif not ready and now - (state.at or 0) > 0.15 then
    state.at = now
    warmer("tick", side > 0 and 70 or -70, side, 60)
  end
  state.ready = ready
  return true
end

-- Telescope: three things to match. Centre: direction (mouse). Left: zoom. Right: rotation. Higher means closer.
local function telescopeLib() return StaticFindObject("/Script/Phoenix.Default__AstronomyMiniGameSolutions") end
local function telescopeValue(name, field)
  local out = {}
  Game.try(function() local lib = telescopeLib() lib["GetAstronomyMiniGame" .. name](lib, out) end)
  return out[field]
end
local STARS = { { "guide", 0, "ApproachRotationPitchYawLerp" }, { "tick", -70, "ApproachFOVLerp" }, { "tick", 70, "ApproachRotationRollLerp" } }
local function telescope(state, _, now)
  if telescopeValue("IsRunning", "bIsRunning") ~= true then return false end
  if telescopeValue("Solved", "bIsSolved") == true then return true end
  if now - (state.at or 0) < 0.3 then return true end
  state.at, state.i = now, (state.i or 0) % 3 + 1
  local s = STARS[state.i]
  local v = telescopeValue(s[3], s[3])
  if type(v) == "number" then Speech.sound(s[1], s[2], 0.8, 0.6 + 1.2 * math.max(0, math.min(1, v))) end
  return true
end

local MINIGAMES = {
  { class = "BP_AlohomoraLock_C", tick = lock, help = "P_LOCK" },
  { class = "BP_HW_FlyingKey_Cabinet_C", tick = cabinet, help = "P_CABINET" },
  { class = "BP_Telescope_C", tick = telescope, help = "P_TELESCOPE" },
}

local function findMinigame()
  for _, g in ipairs(MINIGAMES) do
    for _, o in ipairs(Game.all(g.class)) do
      local state = {}
      if g.tick(state, o, os.clock()) then return { game = g, object = o, state = state } end
    end
  end
end

-- Called every 60 ms.
function M.tick()
  local a = M.active
  if a and not (Game.valid(a.object) and a.game.tick(a.state, a.object, os.clock())) then M.active = nil end
end

-- Called twice a second: notices minigames and Merlin trials, and reports progress.
local trialId, trialDone, explained = nil, nil, {}
function M.poll()
  if not M.active and Game.player() then
    M.active = findMinigame()
    if M.active and Config.puzzle_help then Speech.output(Loc.get(M.active.game.help), false) end
  end
  if not Config.puzzle_help then return end
  local trial = nearestTrial()
  local id = trial and Game.address(trial)
  if id ~= trialId then trialId, trialDone = id, nil end
  if not trial or Game.field(gazebo(trial), "bCollected") == true then return end
  if not explained[id] then explained[id] = true explain(trial, false) end
  local done, all = progress(trial)
  if done and trialDone and done > trialDone then
    Speech.sound("right")
    Speech.notify(Loc.get("PROGRESS", done, all))
  end
  trialDone = done
end

-- F9 in play: explains the puzzle at hand. False when there is none.
function M.help()
  if M.active then Speech.output(Loc.get(M.active.game.help), true) return true end
  local trial = nearestTrial()
  if trial then explain(trial, true) return true end
  return false
end

-- Learning a spell: the game asks for keys at points of the drawn shape.
function M.init()
  local GAME = "/Game/UI/SpellUnlockMiniGame/UI_BP_SpellMiniGame.UI_BP_SpellMiniGame_C:"
  Game.hook(GAME .. "OnEnterInputWindow", function() Speech.sound("parry") end)
  Game.hook(GAME .. "OnInputSuccess", function() Speech.sound("right") end)
  Game.hook(GAME .. "OnMinigameSuccess", function() Speech.sound("arrived") end)
end

return M
