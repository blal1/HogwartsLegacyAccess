-- Tool wheel (potions, plants, mounts). The game picks what is under the mouse; here the arrows go round the eight places.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local M = {}
local PLACES = { "ItemTop", "ItemTR", "ItemRight", "ItemBR", "ItemBottom", "ItemBL", "ItemLeft", "ItemTL" }
local at = 0

local function wheel()
  for _, w in ipairs(Game.recent("UI_BP_GadgetWheel_C", 0.4)) do
    if Game.try(function() return w:IsInViewport() and w:IsVisible() end) == true then return w end
  end
end

function M.open() return wheel() ~= nil end

local function item(w, i)
  local it = Game.field(w, PLACES[i])
  return Game.valid(it) and it or nil
end

function M.move(step)
  local w = wheel()
  if not w then return end
  if step == "first" then at, step = 0, 1 elseif step == "last" then at, step = 1, -1 end
  for _ = 1, #PLACES do
    at = (at - 1 + step) % #PLACES + 1
    local it = item(w, at)
    if it then
      local before = Speech.count
      w.SelectedWheelItem = it
      Game.try(function() w["Set Active Item Text"](w) end)
      Game.try(function() w:CheckForItemChangeForMenuReader() end)  -- the game reads name, effect and recipe
      if Speech.count == before then
        local id = Game.str(Game.field(it, "ItemName"))
        Speech.output(Game.gameText(id) or Game.gameText("Empty") or "", true)
      end
      if Game.field(it, "IsLocked") == true then Speech.output(Game.gameText("Action_Locked") or "", false, false) end
      Speech.output(Loc.get("POSITION", at, #PLACES), false, false)
      return
    end
  end
end

function M.confirm()
  local w = wheel()
  local it = w and at > 0 and item(w, at)
  if not it then Speech.output(Loc.get("NOTHING_SELECTED"), true, false) return end
  if Game.field(it, "IsLocked") == true then Speech.output(Loc.get("DISABLED"), true, false) return end
  w.SelectedWheelItem = it
  Game.try(function() w["Confirm Item Selection"](w) end)
end

return M
