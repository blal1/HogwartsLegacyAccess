-- Menus. Speech: the game's own menu reader text (ReadMenu / GatherMenuReaderStrings), sent to the screen reader.
-- Keys: walks the visible widget tree in reading order and fires the game's own hover and click events.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local M = { current = nil }
local COLLAPSED, HIDDEN = 1, 2
local TYPE_MODAL_TUTORIAL = 2
local INTERRUPT_NONE = 3
local MAX_WIDGETS = 6000
local cls

local function classes()
  if not cls then
    local function c(n) return StaticFindObject("/Script/UMG." .. n) end
    cls = { button = c("Button"), panel = c("PanelWidget"), user = c("UserWidget"),
            switcher = c("WidgetSwitcher"), scroll = c("ScrollBox"), text = c("TextBlock") }
  end
  return cls
end

local function gather(w, depth)
  local parts = {}
  for _, s in ipairs(Game.strings(Game.try(function() return w:GatherMenuReaderStrings(depth) end))) do
    parts[#parts + 1] = Speech.clean(s)
  end
  return Text.join(parts)
end

-- Visits visible widgets in reading order. visit(widget, owner, scrollBox)
local function walk(root, visit)
  local c, n = classes(), 0
  local function go(w, owner, scroll)
    if not Game.valid(w) or n > MAX_WIDGETS then return end
    n = n + 1
    local vis = w:GetVisibility()
    if vis == COLLAPSED or vis == HIDDEN then return end
    visit(w, owner, scroll)
    if w:IsA(c.user) then
      local tree = w.WidgetTree
      if Game.valid(tree) then go(tree.RootWidget, w, scroll) end
    elseif w:IsA(c.switcher) then
      go(w:GetActiveWidget(), owner, scroll)
    elseif w:IsA(c.panel) then
      if w:IsA(c.scroll) then scroll = w end
      for i = 0, w:GetChildrenCount() - 1 do go(w:GetChildAt(i), owner, scroll) end
    end
  end
  go(root, root, nil)
end

-- Open screens, the one on top first.
local function screens()
  local list = {}
  for _, s in ipairs(FindAllOf("Screen") or {}) do
    if Game.valid(s) and s:IsInViewport() then
      local vis = s:GetVisibility()
      if vis ~= COLLAPSED and vis ~= HIDDEN then
        list[#list + 1] = { widget = s, type = s.ScreenType, name = Game.className(s),
          order = (s.ScreenType >= TYPE_MODAL_TUTORIAL and s.ScreenType or 0) * 10000
                  + (s.bHasFocus and 5000 or 0) + s.FocusInputPriority }
      end
    end
  end
  table.sort(list, function(a, b) return a.order > b.order end)
  return list
end

local function buttonsOf(screen)
  local items = {}
  walk(screen.widget, function(w, owner, scroll)
    if w:IsA(classes().button) then
      items[#items + 1] = { button = w, owner = owner, scroll = scroll, id = Game.address(w) }
    end
  end)
  return items
end

local function find()
  for _, s in ipairs(screens()) do
    local items = buttonsOf(s)
    if #items > 0 or s.type >= TYPE_MODAL_TUTORIAL then return s, items end
  end
end

local function textOf(widget)
  local parts = {}
  walk(widget, function(w)
    if w:IsA(classes().text) then parts[#parts + 1] = Speech.clean(Game.widgetText(w)) end
  end)
  return Text.join(parts)
end

local function describe(item)
  local s = gather(item.owner, 0)
  return s ~= "" and s or textOf(item.owner)
end

-- Runs an action; if the game did not read anything by itself, the mod does.
local function withFallback(action, item)
  local before = Speech.count
  action()
  if Speech.count == before then
    local s = describe(item)
    Speech.output(s ~= "" and s or Loc.get("NO_LABEL"), true)
  end
end

local function indexOf(items)
  for i, it in ipairs(items) do if M.current and it.id == M.current.id then return i end end
end

function M.move(step)
  local screen, items = find()
  if not screen then return false end
  if #items == 0 then M.readScreen() return true end
  local i = indexOf(items)
  local target
  if step == "first" then target = 1
  elseif step == "last" then target = #items
  elseif not i then target = step > 0 and 1 or #items
  else target = math.max(1, math.min(#items, i + step)) end
  local item = items[target]
  if M.current and M.current.id ~= item.id and i then
    Game.try(function() items[i].button.OnUnhovered:Broadcast() end)
  end
  M.current = { id = item.id }
  if item.scroll then Game.try(function() item.scroll:ScrollWidgetIntoView(item.owner, false, 0, 0) end) end
  withFallback(function() item.button.OnHovered:Broadcast() end, item)
  if not item.button:GetIsEnabled() then Speech.output(Loc.get("DISABLED"), false, false) end
  Speech.output(Loc.get("POSITION", target, #items), false, false)
  return true
end

local function focused()
  local screen, items = find()
  if not screen then return nil end
  local i = indexOf(items)
  return screen, i and items[i]
end

function M.click()
  local screen, item = focused()
  if not screen then return false end
  -- Dialogue choices: the game itself confirms on Enter. Clicking too would choose twice.
  if screen.name:find("OptionPanel") then return true end
  if not item then Speech.output(Loc.get("NOTHING_SELECTED"), true, false) return true end
  if not item.button:GetIsEnabled() then Speech.output(Loc.get("DISABLED"), true, false) return true end
  local before = Speech.count
  item.button.OnClicked:Broadcast()
  -- The click may have closed the screen or changed the value: look again a moment later.
  ExecuteWithDelay(350, function() ExecuteInGameThread(function() Game.guard("click", function()
    if Speech.count ~= before then return end
    local _, again = focused()
    if again and again.id == item.id then Speech.output(describe(again), true) end
  end) end) end)
  return true
end

function M.adjust(direction)
  local screen, item = focused()
  if not screen then return false end
  if item and Game.className(item.owner):find("Slider") then
    local owner = item.owner
    if direction > 0 then owner:StepUp() else owner:StepDown() end
    Speech.output(describe(item), true, false)
  end
  return true
end

-- The whole screen: its own description, then the key legend.
function M.readScreen()
  local screen = screens()[1]
  if not screen then return false end
  local s = gather(screen.widget, 2)
  if s == "" then s = textOf(screen.widget) end
  Speech.output(s, true)
  local legend = {}
  walk(screen.widget, function(w)
    if Game.className(w) == "UI_BP_LegendItem_C" then
      local l = gather(w, 0)
      if l ~= "" then legend[#legend + 1] = l end
    end
  end)
  if #legend > 0 then Speech.output(Loc.get("LEGEND", table.concat(legend, "; ")), false) end
  return true
end

function M.isOpen() return #screens() > 0 end

function M.init()
  Game.hook("/Script/Phoenix.PhoenixUserWidget:ReadMenu", function(ctx, depth, interrupt)
    local s = gather(ctx:get(), depth:get())
    if s ~= "" then Speech.output(s, interrupt:get() ~= INTERRUPT_NONE) end
  end)
end

return M
