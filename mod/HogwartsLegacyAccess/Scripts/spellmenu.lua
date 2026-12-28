-- Spell menu (key T): the game wants spells dragged onto the keys 1 to 4 with the mouse.
-- Here: Enter takes a spell, the arrows choose set and key, Enter puts it there. Same function of the game as the mouse.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local M = { holding = nil }
local SETS, KEYS = 4, 4

local function groups()
  return Game.field(Game.first("UI_BP_ActionSelection_MKB_C"), "commonActionsPC")
end

local function name(id)
  id = Game.str(id)
  if id == "" or id == "None" then return Game.gameText("Empty") or "-" end
  id = id:gsub("^Spell_", "")
  return Game.gameText("Spell_" .. id) or Game.gameText(id) or id
end

-- What lies on the four keys of a set (0 to 3).
local function content(set)
  local out = {}
  Game.call(Game.default("SpellManagerBPInterface"), "GetSpellsByGroup", set, out)
  return Game.values(out.SpellNames or out)
end

function M.isOpen(screen) return screen ~= nil and screen.name:find("ActionSelection", 1, true) ~= nil end

-- Everything on the keys now, for F9.
function M.summary()
  local parts = {}
  for set = 1, SETS do
    local names = {}
    for i, id in ipairs(content(set - 1)) do names[i] = name(id) end
    if #names > 0 then parts[#parts + 1] = Loc.get("SPELLS", set, table.concat(names, ", ")) end
  end
  return Text.join(parts)
end

-- Enter on a spell or tool. True when it was one.
function M.take(owner)
  if Game.className(owner) ~= "UI_BP_SpellIconButton_C" then return false end
  local id = Game.str(Game.field(owner, "IconName"))
  if id == "" or Game.field(owner, "IsDraggable") == false or Game.field(owner, "spellIsUnlocked") == false then
    Speech.output(Loc.get("DISABLED"), true, false)
    return true
  end
  M.holding = id
  Speech.output(Loc.get("SPELL_PLACE", name(id)), true, false)
  return true
end

local function put(set, key)
  local id = M.holding
  M.holding = nil
  Game.call(Game.field(groups(), "loadout" .. set), "HandleSpellDrop", id, key - 1)
  Game.later(300, "spell slot", function()
    local now = Game.str(content(set - 1)[key])
    if now == id then Speech.sound("right") Speech.output(Loc.get("SPELL_AT", set, key, name(now)), true)
    else Speech.output(Loc.get("DISABLED"), true) end
  end)
end

-- While a spell is held: its possible places instead of the buttons. nil: nothing is held.
function M.entries(screen)
  if not M.holding then return nil end
  if not M.isOpen(screen) or not Game.valid(groups()) then M.holding = nil return nil end
  local out = {}
  for set = 1, SETS do
    local group = Game.field(groups(), "loadout" .. set)
    local shut = Game.call(Game.field(group, "locked1"), "GetVisibility")
    if Game.valid(group) and (shut == nil or shut == 1 or shut == 2) then
      local now = content(set - 1)
      for key = 1, KEYS do
        out[#out + 1] = { id = "slot " .. set .. key, label = Loc.get("SPELL_AT", set, key, name(now[key])), run = function() put(set, key) end }
      end
    end
  end
  out[#out + 1] = { id = "slot cancel", label = Game.gameText("Menu_Cancel") or "Esc", run = function()
    M.holding = nil
    Speech.output(Game.gameText("Menu_Cancel") or "Esc", true, false)
  end }
  return out
end

return M
