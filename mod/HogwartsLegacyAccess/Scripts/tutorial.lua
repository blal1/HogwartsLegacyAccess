-- Tutorials inside the field guide. While one runs, the game holds the page: tabs and the key to leave do nothing, and only the box
-- on the screen tells why. The box is read when it opens; here it is told again when the player tries to get away.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local M = {}
local BACK, LEAVE, TAB_LEFT, TAB_RIGHT, FIRST_PAGE, LAST_PAGE = 1, 6, 57, 58, 13, 21  -- EUMGInputAction
local WAIT = 600  -- ms: by then a page that may change has begun to do so

-- The box of the tutorial on the screen, or nil.
local function box()
  local ui = Game.first("UIManager")
  local w = Game.field(ui and Game.field(ui, "TutorialSystem"), "CurrentTutorialScreen")
  return Game.valid(w) and Game.try(function() return w:IsInViewport() end) == true and w or nil
end

function M.text()
  local w = box()
  if not w then return "" end
  local parts = {}
  for _, s in ipairs(Game.strings(Game.try(function() return w:GatherMenuReaderStrings(2) end))) do parts[#parts + 1] = Speech.clean(s) end
  return Text.join(parts)
end

local function step()
  local w = box()
  return w and Game.str(Game.field(w, "TutorialName")) .. "/" .. tostring(Game.field(w, "TutorialStep")) or ""
end

-- Whether the game holds the player in the guide, asked with its own functions.
local function held(guide)
  if Game.field(guide, "LockedToPage") == true then return true end
  local system = Game.field(Game.first("UIManager"), "TutorialSystem")
  for _, t in ipairs({ "Gear", "HogsmeadeMap", "FastTravelHW", "FastTravelHW2", "FastTravelHW3", "FastTravel", "Overland" }) do
    if Game.call(system, "IsTutorialActiveOrAboutToBe", FName(t)) == true then return true end
  end
  return false
end

local waiting = false
function M.tried(guide, action)
  local tab = action == TAB_LEFT or action == TAB_RIGHT or action >= FIRST_PAGE and action <= LAST_PAGE
  if waiting or not (tab or action == BACK or action == LEAVE) then return end
  waiting = true
  local page, before = Game.field(guide, "CurrentTabIndex"), step()
  Game.later(WAIT, "tutorial", function()
    waiting = false
    if not Game.valid(guide) or Game.try(function() return guide:IsInViewport() end) ~= true then return end
    if Game.field(guide, "CurrentTabIndex") ~= page or step() ~= before or not held(guide) then return end
    Speech.output(Text.join({ Loc.get("PAGE_LOCKED"), M.text() }), true)
  end)
end

function M.init()
  Game.hook("/Game/UI/Menus/FieldGuide/UI_BP_FieldGuide.UI_BP_FieldGuide_C:BlueprintOnUMGInputAction", function(ctx, action, event)
    action, event = action and action:get(), event and event:get()
    if type(action) == "number" and event == 0 then M.tried(ctx:get(), action) end
  end)
end

return M
