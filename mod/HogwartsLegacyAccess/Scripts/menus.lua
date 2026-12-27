-- Menus. Speech: the game's own menu reader text (ReadMenu / GatherMenuReaderStrings), sent to the screen reader.
-- Keys: walks the visible widget tree in reading order and fires the game's own hover and click events.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local Config, Travel = require("config"), require("travel")
local Looks = require("looks")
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
            switcher = c("WidgetSwitcher"), scroll = c("ScrollBox"), text = c("TextBlock"), rich = c("RichTextBlock") }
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

-- Windows the game puts over everything without declaring them as screens, such as the rewards at the first start.
-- Looking through all widgets takes about 20 ms, so only when a key is pressed (`all`).
local NOT_WINDOWS = { "HUD", "Subtitle", "Fade", "AspectRatio", "Cursor", "Audio" }
local function windows(list)
  for _, w in ipairs(Game.all("PhoenixUserWidget")) do
    local name = Game.className(w)
    local skip = Game.try(function() return w:IsInViewport() end) ~= true
    for _, s in ipairs(NOT_WINDOWS) do skip = skip or name:find(s, 1, true) ~= nil end
    if not skip and w:GetVisibility() ~= COLLAPSED and w:GetVisibility() ~= HIDDEN then
      list[#list + 1] = { widget = w, type = TYPE_MODAL_TUTORIAL, name = name, order = 100000 + #list }
    end
  end
end

-- Open screens, the one on top first.
local function screens(all)
  local list = {}
  if all then windows(list) end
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

local TAB = "UI_BP_FG_CategoryBarButton_C"
local function buttonsOf(screen)
  local items, tabs = {}, 0
  local titles = Game.strings(Game.field(screen.widget, "CustomizationPagesTitleKey"))  -- character creator
  walk(screen.widget, function(w, owner, scroll)
    -- The arrows beside a row of tabs only do what the tabs do.
    if w:IsA(classes().button) and not Game.str(Game.try(function() return w:GetFName() end)):find("^NavBar") then
      local item = { button = w, owner = owner, scroll = scroll, id = Game.address(w) }
      if Game.className(owner) == TAB then
        tabs = tabs + 1
        item.title = titles[tabs]
      end
      items[#items + 1] = item
    end
  end)
  if screen.name:find("MapScreen") or screen.name:find("FG_Map") then
    for _, e in ipairs(Travel.entries()) do items[#items + 1] = e end
  end
  return items
end

local function find()
  for _, s in ipairs(screens(true)) do
    local items = buttonsOf(s)
    if #items > 0 or (s.type >= TYPE_MODAL_TUTORIAL and s.order < 100000) then return s, items end
  end
end

local function textsOf(widget)
  local parts = {}
  walk(widget, function(w)
    if w:IsA(classes().text) or w:IsA(classes().rich) then
      local s = Speech.clean(Game.widgetText(w))
      if s ~= "" then parts[#parts + 1] = s end
    end
  end)
  return parts
end

local function textOf(widget) return Text.join(textsOf(widget)) end

-- Buttons that only show a picture (clothes, wands, beasts, recipes, letters): the game id they carry is a key of its texts.
local ID_FIELDS = { "ItemName", "ItemId", "ItemID", "AppearanceName", "TypeID", "MailKey", "categoryId", "FertilizerName", "TraitID", "SpellType" }
local function nameFromId(owner)
  for _, f in ipairs(ID_FIELDS) do
    local id = Game.str(Game.field(owner, f))
    local s = id ~= "" and id ~= "None" and Game.gameText(id)
    if s then return Speech.clean(s) end
  end
  return Looks.describe(Looks.iconOf(owner))
end

-- Text box behind a button (names).
local function inputOf(item)
  local box = item and item.owner and Game.field(item.owner, "InputText")
  return Game.valid(box) and Game.try(function() box:GetText() return true end) and box or nil
end
-- Its content; a password is never spoken.
local function inputText(item)
  if Game.field(item.owner, "IsPassword") == true then return "" end
  return Speech.clean(Game.widgetText(Game.field(item.owner, "InputText")))
end
local function typing(item)
  local box = inputOf(item)
  return box and Game.try(function() return box:HasKeyboardFocus() end) == true and box or nil
end

-- What the picture shows by colour or a small mark.
local function stateOf(item)
  local o, parts = item.owner, {}
  if not o then return "" end
  if Game.field(o, "IsSelected") == true or Game.field(o, "IsButtonSelected") == true
    or Game.field(o, "currentlyActive") == true 
    or (Game.className(o) == "UI_BP_GenderTextButton_C" and Game.field(o, "IsActive") == true) then parts[#parts + 1] = Loc.get("SELECTED") end
  if Game.field(o, "IsLocked") == true then parts[#parts + 1] = Game.gameText("Action_Locked") or "" end
  if Game.field(o, "IsEmpty") == true then parts[#parts + 1] = Game.gameText("Empty") or "" end
  local new = Game.field(o, "newIndicator")
  if Game.valid(new) and Game.try(function() return new:IsVisible() end) == true then parts[#parts + 1] = Loc.get("NEW") end
  if not item.button:GetIsEnabled() then parts[#parts + 1] = Loc.get("DISABLED") end
  return Text.join(parts)
end

-- After an action, says the texts of the screen that changed: tooltips, prices, statistics, amounts.
-- Only when the game's own reader stayed silent.
local function sayChanges(screen, before, still)
  local old, count = {}, Speech.count
  for _, t in ipairs(before) do old[t] = true end
  ExecuteWithDelay(300, function() ExecuteInGameThread(function() Game.guard("changes", function()
    if Speech.count ~= count or not Game.valid(screen.widget) or not still() then return end
    local new = {}
    for _, t in ipairs(textsOf(screen.widget)) do
      if not old[t] then old[t] = true new[#new + 1] = t end
    end
    Speech.output(Text.join(new), false)
  end) end) end)
end

local function describe(item)
  if item.title then return Speech.clean(Game.translate(item.title)) end
  local box = inputOf(item)
  if box then return Text.join({ gather(item.owner, 0), inputText(item) }) end
  local s = gather(item.owner, 0)
  if s == "" then s = textOf(item.owner) end
  return s ~= "" and s or nameFromId(item.owner)
end

-- Runs an action; if the game did not read anything by itself, the mod does.
local function withFallback(action, item)
  local before = Speech.count
  action()
  if Speech.count == before then
    local s = describe(item)
    Speech.output(s ~= "" and s or Loc.get("NO_LABEL"), true)
    return true
  end
end

-- The item chosen with the keys, or the one under the mouse.
local function indexOf(items)
  for i, it in ipairs(items) do if M.current and it.id == M.current.id then return i end end
  for i, it in ipairs(items) do
    if it.button and Game.try(function() return it.button:IsHovered() end) then M.current = { id = it.id } return i end
  end
end

function M.move(step)
  M.typing = nil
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
  if item.label then
    Speech.output(item.label, true)
    Speech.output(Loc.get("POSITION", target, #items), false, false)
    return true
  end
  if item.scroll then Game.try(function() item.scroll:ScrollWidgetIntoView(item.owner, false, 0, 0) end) end
  local before = textsOf(screen.widget)
  local silent = withFallback(function() item.button.OnHovered:Broadcast() end, item)
  Speech.output(stateOf(item), false, false)
  Speech.output(Loc.get("POSITION", target, #items), false, false)
  if silent then sayChanges(screen, before, function() return M.current and M.current.id == item.id end) end
  return true
end

local function readLegend(screen)
  local legend = {}
  walk(screen.widget, function(w)
    if Game.className(w) == "UI_BP_LegendItem_C" then
      local l = gather(w, 0)
      if l ~= "" then legend[#legend + 1] = l end
    end
  end)
  if #legend > 0 then Speech.output(Loc.get("LEGEND", table.concat(legend, "; ")), false, false) end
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
  if not item then
    -- A window with a single button needs no choice.
    local items = buttonsOf(screen)
    if #items == 1 then item = items[1]
    elseif #items == 0 then readLegend(screen) return true
    else Speech.output(Loc.get("NOTHING_SELECTED"), true, false) return true end
  end
  if item.run then item.run() return true end
  local box = inputOf(item)
  if box then
    -- First Enter: write. Second Enter: the game takes the text, the mod reads it back.
    if M.typing then M.typing = nil Speech.output(describe(item), true) return true end
    item.button.OnClicked:Broadcast()
    if not typing(item) then Game.try(function() box:SetKeyboardFocus() end) end
    M.typing = { item = item, text = inputText(item) }
    Speech.output(Loc.get("TYPING"), true, false)
    return true
  end
  if not item.button:GetIsEnabled() then Speech.output(Loc.get("DISABLED"), true, false) return true end
  local before = Speech.count
  item.button.OnClicked:Broadcast()
  -- The click may have closed the screen or changed the value: look again a moment later.
  ExecuteWithDelay(350, function() ExecuteInGameThread(function() Game.guard("click", function()
    if Speech.count ~= before then return end
    local _, again = focused()
    if again and again.id == item.id then Speech.output(Text.join({ describe(again), stateOf(again) }), true) end
  end) end) end)
  return true
end

function M.adjust(direction)
  local screen, item = focused()
  if not screen then return false end
  if item and item.owner and Game.className(item.owner):find("Slider") then
    local owner = item.owner
    if direction > 0 then owner:StepUp() else owner:StepDown() end
    Speech.output(describe(item), true, false)
  else
    -- Amounts and pages: the game itself reacts to the arrow, the mod says what changed.
    sayChanges(screen, textsOf(screen.widget), function() return true end)
  end
  return true
end

-- A new screen on top: its keys are read after the game's own title. Also warns when two voices would speak.
local lastScreen, warned, quiet
-- Reads back what is being written.
local function pollTyping()
  local t = M.typing
  if not t then return end
  if not Game.valid(t.item.button) or not inputOf(t.item) then M.typing = nil return end
  local s = inputText(t.item)
  if s ~= t.text then t.text = s Speech.output(s, true, false) end
end

local function readable(all)
  for _, s in ipairs(screens(all)) do
    if not s.name:find("Background") and not s.name:find("ScreenFade") then return s end
  end
end

function M.poll()
  pollTyping()
  local screen = readable()
  local count = quiet or 0
  quiet = Speech.count
  local id = screen and Game.address(screen.widget)
  if screen and not warned then
    local settings = Game.first("PhoenixGameSettings")
    if settings and Game.try(function() return settings:GetMenuReaderEnabled() end) == true then
      warned = true
      Speech.output(Loc.get("READER_ON"), false)
    end
  end
  if id == lastScreen then return end
  lastScreen, M.current, M.typing = id, nil, nil
  if screen then
    ExecuteWithDelay(700, function() ExecuteInGameThread(function() Game.guard("legend", function()
      if lastScreen ~= id or not Game.valid(screen.widget) then return end
      -- Screens without a text for the game's reader: letters, results, choices.
      if Speech.count == count then Speech.output(textOf(screen.widget), false) end
      if screen.name:find("MapScreen") then Speech.output(Loc.get("TRAVEL_HELP"), false) end
      if Config.read_legend then readLegend(screen) end
    end) end) end)
  end
end

-- The whole screen: its own description, then the key legend.
function M.readScreen()
  local screen = readable(true)
  if not screen then return false end
  local s = gather(screen.widget, 2)
  if s == "" then s = textOf(screen.widget) end
  Speech.output(s, true)
  readLegend(screen)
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
