-- Which actors of the wanted classes exist now. One search every few seconds, sorted in small steps, so the game never stutters.
local Game = require("game")
local M = { ready = false }
local EVERY = 6          -- seconds between two searches
local STEP, BUDGET = 100, 0.002  -- actors between two looks at the clock, seconds of work per call
local wanted, lists = {}, {}
local work, nextAt = nil, 0

-- name: class name without path. Classes derived from it are found too.
function M.want(name) wanted[name] = true end

-- Wanted names among the class and its parents.
local function namesOf(class)
  local out, c = {}, class
  for _ = 1, 25 do
    if not Game.valid(c) then break end
    local name = Game.str(Game.try(function() return c:GetFName() end))
    if wanted[name] then out[#out + 1] = name end
    if name == "Actor" or name == "" then break end
    c = Game.try(function() return c:GetSuperStruct() end)
  end
  return #out > 0 and out or false
end

local function sort(actor)
  if not actor:IsValid() then return end
  local class = actor:GetClass()
  local id = class:GetAddress()
  local names = work.classes[id]
  if names == nil then names = namesOf(class) work.classes[id] = names Game.sawClass(class) end
  if not names then return end
  for _, n in ipairs(names) do
    local l = work.lists[n] or {}
    work.lists[n] = l
    l[#l + 1] = actor
  end
end

local function start(now)
  -- The class table is made anew each time: the game unloads classes and uses their addresses again.
  work = { actors = Game.try(FindAllOf, "Actor") or {}, i = 0, lists = {}, classes = {} }
  local cost = os.clock() - now
  nextAt = now + math.max(EVERY, cost * 100)  -- never more than one percent of the time
end

local function continue(limit)
  local from = os.clock()
  while work.i < #work.actors do
    for i = work.i + 1, math.min(#work.actors, work.i + STEP) do pcall(sort, work.actors[i]) end
    work.i = work.i + STEP
    if limit and os.clock() - from > limit then return end
  end
  lists, work, M.ready = work.lists, nil, true
end

-- Called every 60 ms.
function M.tick()
  if work then continue(BUDGET) return end
  local now = os.clock()
  if now < nextAt then return end
  if not Game.player() then lists, M.ready, nextAt = {}, false, now + 2 return end
  start(now)
end

-- Everything at once, for a key press before the first search has ended.
function M.now()
  if M.ready then return end
  start(os.clock())
  continue(nil)
end

function M.of(name)
  local out = {}
  for _, a in ipairs(lists[name] or {}) do if Game.valid(a) then out[#out + 1] = a end end
  return out
end

function M.reset() lists, work, nextAt, M.ready = {}, nil, 0, false end

return M
