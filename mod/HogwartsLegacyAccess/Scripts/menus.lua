-- Menus. Speech: the game's own menu reader text (ReadMenu / GatherMenuReaderStrings), sent to the screen reader.
-- Keys: walks the visible widget tree in reading order and fires the game's own hover and click events.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local Config, Travel = require("config"), require("travel")
local Looks, Buttons, Wheel = require("looks"), require("buttons"), require("wheel")
local Screens, Spells, Places = require("screens"), require("spellmenu"), require("places")
local Tutorial = require("tutorial")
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

-- Visits visible widgets in reading order. visit(widget, owner, scrollBox, path): path = classes of the widgets around it
local function walk(root, visit)
  local c, n = classes(), 0
  local function go(w, owner, scroll, path)
    if not Game.valid(w) or n > MAX_WIDGETS then return end
    n = n + 1
    local vis = w:GetVisibility()
    if vis == COLLAPSED or vis == HIDDEN then return end
    visit(w, owner, scroll, path)
    if w:IsA(c.user) then
      local tree = w.WidgetTree
      if Game.valid(tree) then go(tree.RootWidget, w, scroll, path .. "/" .. Game.className(w)) end
    elseif w:IsA(c.switcher) then
      go(w:GetActiveWidget(), owner, scroll, path)
    elseif w:IsA(c.panel) then
      if w:IsA(c.scroll) then scroll = w end
      for i = 0, w:GetChildrenCount() - 1 do go(w:GetChildAt(i), owner, scroll, path) end
    end
  end
  go(root, root, nil, "")
end

-- Windows the game puts over everything without declaring them as screens, such as the rewards at the first start.
-- Looking through all widgets takes about 20 ms, so only when a key is pressed (`all`).
local NOT_WINDOWS = { "HUD", "Subtitle", "Fade", "AspectRatio", "Cursor", "Audio", "NotificationManager", "GadgetWheel" }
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
  -- Asked about ten times a second by all the checks together; a key press always gets a fresh answer.
  for _, s in ipairs(all and Game.all("Screen") or Game.recent("Screen", 0.4)) do
    if Game.valid(s) and s:IsInViewport() then
      local vis = s:GetVisibility()
      if vis ~= COLLAPSED and vis ~= HIDDEN then
        list[#list + 1] = { widget = s, type = s.ScreenType, name = Game.className(s),
          order = (s.ScreenType >= TYPE_MODAL_TUTORIAL and s.ScreenType or 0) * 10000
                  + (s.bHasFocus and 5000 or 0) + s.FocusInputPriority }
      end
    end
  end
  -- The map is neither: without a screen around it, it stands for itself.
  if #list == 0 and Travel.mapOpen() then
    local map = Travel.mapWidget()
    if map then list[1] = { widget = map, type = 0, name = Game.className(map), order = 0 } end
  end
  table.sort(list, function(a, b) return a.order > b.order end)
  return list
end

local TAB = "UI_BP_FG_CategoryBarButton_C"
local function buttonsOf(screen)
  local slots = Spells.entries(screen)  -- a spell is being put on a key
  if slots then return slots end
  local items, tabs = {}, 0
  local titles = Game.strings(Game.field(screen.widget, "CustomizationPagesTitleKey"))  -- character creator
  local stage
  walk(screen.widget, function(w, owner, scroll, path)
    if path:find("UI_BP_ModStageButton_C", 1, true) == nil then stage = nil end
    if Game.className(w) == "UI_BP_ModStageButton_C" then stage = w end
    if not w:IsA(classes().button) then return end
    local name, class = Game.str(Game.try(function() return w:GetFName() end)), Game.className(owner)
    -- The arrows beside a row of tabs only do what the tabs do; the others are helpers without a meaning of their own.
    local skip = name:find("^NavBar") or class == "UI_BP_SettingsSliderButton_Snapping_C" and name:find("ArrowButton$") ~= nil or name == "HiddenButtonForHoverEvents" or name == "ClickableBackButton" and class == "UI_BP_FastTravelSave_Interaction_C" or class == "UI_BP_ContentCardEmpty_C"
      or (class == "UI_BP_InventoryIconButton_C" and Game.field(owner, "isEmptyButton") == true)
      or (name == "invisibleButton" and Game.field(owner, "UpgradesShowing") ~= true)
    if not skip then
      local item = { button = w, owner = owner, scroll = scroll, id = Game.address(w), path = path, stage = stage }
      if class == TAB then
        tabs = tabs + 1
        item.title = titles[tabs]
      end
      items[#items + 1] = item
    end
  end)
  if Travel.mapOpen() then
    for _, e in ipairs(Places.entries()) do items[#items + 1] = e end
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
Buttons.statText = function(w) return Game.valid(w) and textOf(w) or "" end

-- Buttons that only show a picture (clothes, wands, beasts, recipes, letters): the game id they carry is a key of its texts.
local ID_FIELDS = { "ItemName", "ItemId", "ItemID", "AppearanceName", "TypeID", "MailKey", "categoryId", "FertilizerName", "TraitID", "TalentID", "DataField", "SpellType" }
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

-- After an action, says the texts of the screen that changed: tooltips, prices, statistics, amounts.
-- Only when the game's own reader stayed silent.
local function sayChanges(screen, before, still)
  local old, count = {}, Speech.count
  for _, t in ipairs(before) do old[t] = true end
  ExecuteInGameThreadWithDelay(300, function() Game.guard("changes", function()
    if Speech.count ~= count or not Game.valid(screen.widget) or not still() then return end
    local new = {}
    for _, t in ipairs(textsOf(screen.widget)) do
      if not old[t] then old[t] = true new[#new + 1] = t end
    end
    Speech.output(Text.join(new), false)
  end) end)
end

local function describe(item)
  if item.label then return item.label end
  if Buttons.secret(item) then return Buttons.name(item) end
  if item.title then return Speech.clean(Game.translate(item.title)) end
  local box = inputOf(item)
  if box then return Text.join({ gather(item.owner, 0), inputText(item) }) end
  local s = gather(item.owner, 0)
  if s == "" then s = textOf(item.owner) end
  if s ~= "" then return s end
  s = Buttons.name(item)
  return s and s ~= "" and s or nameFromId(item.owner)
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

local function keepPad() end  -- set below

function M.move(step)
  M.typing = nil
  if Wheel.open() then Wheel.move(step) return true end
  if M.keyWindow() then return true end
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
    if items[i].button then Game.try(function() items[i].button.OnUnhovered:Broadcast() end) end
  end
  M.current = { id = item.id }
  keepPad(true)
  if item.label then
    Speech.output(item.label, true)
    Speech.output(Loc.get("POSITION", target, #items), false, false)
    return true
  end
  if item.scroll then Game.try(function() item.scroll:ScrollWidgetIntoView(item.owner, false, 0, 0) end) end
  M.moveCursor(item)
  local before = textsOf(screen.widget)
  local silent = withFallback(function() item.button.OnHovered:Broadcast() end, item)
  Speech.output(Buttons.state(item), false, false)
  Speech.output(Loc.get("POSITION", target, #items), false, false)
  if silent then sayChanges(screen, before, function() return M.current and M.current.id == item.id end) end
  return true
end

local function readLegend(screen)
  local legend = {}
  walk(screen.widget, function(w)
    if Game.className(w) == "UI_BP_LegendItem_C" then
      local l = gather(w, 0)
      -- The game's text leaves out that some keys must be held.
      if l ~= "" and Game.try(function() return w.mLegendItemData.PressAndHold end) == true then l = l .. " (" .. Loc.get("HOLD") .. ")" end
      if l ~= "" then legend[#legend + 1] = l end
    end
  end)
  if #legend > 0 then Speech.output(Loc.get("LEGEND", table.concat(legend, "; ")), false, false) end
end

-- Some actions of the game ask what is under the real mouse cursor. The game has a function that puts it on a widget.
-- It is loaded with the Room of Requirement screens; the main menu needs it too, for loading and deleting a character.
local CURSOR_LIB = "/Game/UI/Nurturing/FL_NurturingFunctionLibary"
local NEED_CURSOR = { UI_BP_CharacterSelectButton_C = true, UI_BP_SavedGameButton_C = true }
local askedForLib = false
function M.moveCursor(item)
  local function library() return StaticFindObject(CURSOR_LIB .. ".Default__FL_NurturingFunctionLibary_C") end
  local lib = library()
  if Config.move_cursor and not askedForLib and not Game.valid(lib) and NEED_CURSOR[Game.className(item.owner)] then
    askedForLib = true
    Game.try(function() LoadAsset(CURSOR_LIB) end)
    lib = library()
  end
  if Config.move_cursor and Game.valid(lib) and Game.valid(item.owner) then
    Game.try(function() lib:MoveCursorToCenterOfWidget(item.owner, item.owner) end)
  end
end

function M.help()
  local screen = find()
  return Text.join({ Spells.isOpen(screen) and Text.join({ Loc.get("HELP_SPELLS"), Spells.summary() }) or Travel.mapOpen() and Loc.get("HELP_MAP") or "",
    Loc.get("HELP_MENU") })
end

-- While the game waits for a new key, every key belongs to it.
function M.keyWindow()
  for _, w in ipairs(Game.recent("UI_BP_MKBInput_C", 0.4)) do
    if Game.try(function() return w:IsInViewport() end) == true then return true end
  end
  return false
end

local function focused()
  local screen, items = find()
  if not screen then return nil end
  local i = indexOf(items)
  return screen, i and items[i]
end

-- Controller in menus: the cross moves through the list of the mod, A presses what is chosen there. Without a choice A stays with the game.
local CROSS, A = 15, 4096
keepPad = function(arrows)
  if not Config.gamepad then return end
  local bits = arrows and CROSS or 0
  if M.typing then bits = A
  elseif arrows then
    if Wheel.open() then bits = CROSS + A
    else
      local screen, item = focused()
      if item and not screen.name:find("OptionPanel") then bits = CROSS + A end
    end
  end
  Speech.padKeep(bits)
end

-- A press of a kept button. False: the mod has no use for it, the game shall have it.
function M.padClick()
  if Wheel.open() or M.typing then return M.click() end
  local screen, item = focused()
  if not item or screen.name:find("OptionPanel") or M.keyWindow() then return false end
  return M.click()
end

function M.click()
  if Wheel.open() then Wheel.confirm() return true end
  if M.keyWindow() then return true end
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
  if Spells.take(item.owner) then return true end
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
  local quest = Game.field(item.owner, "IsFocusMission")
  local state, place, on = Buttons.state(item), 0, Game.address(screen.widget)
  for i, it in ipairs(buttonsOf(screen)) do if it.id == item.id then place = i end end
  local wait = Buttons.press(item)
  if not wait then return true end
  -- The click may have closed the screen or changed the value: look again a moment later.
  ExecuteInGameThreadWithDelay(wait, function() Game.guard("click", function()
    local now, again = focused()
    -- The page may have made its buttons anew: the one in the same place takes over.
    if now and not again and M.current and M.current.id == item.id and Game.address(now.widget) == on then
      again = buttonsOf(now)[place]
      if again and Game.className(again.owner) == Game.className(item.owner) then
        item = again
        M.current = { id = again.id }
      else again = nil end
    end
    -- Quest page: the key list is read again, but not whether the quest is followed now.
    if again and again.id == item.id and Game.field(again.owner, "IsFocusMission") ~= quest then
      Speech.output(Text.join({ describe(again), Buttons.state(again) }), false)
      return
    end
    if Speech.count ~= before then
      -- The game spoke, but not about what changed on the button ("selected").
      local new = again and again.id == item.id and Buttons.state(again) or ""
      if new ~= state then Speech.output(new, false, false) end
      return
    end
    if again and again.id == item.id then Speech.output(Text.join({ describe(again), Buttons.state(again) }), true) end
  end) end)
  return true
end

-- True when a menu is open; second value: false when the game has to react to the arrow itself.
function M.adjust(direction)
  if Wheel.open() then Wheel.move(direction) return true, true end
  if M.keyWindow() then return true end
  local screen, item = focused()
  if not screen then return false end
  local own = true
  -- Map: Floo Flames, quests, places.
  if Travel.mapOpen() and (not item or item.label) then M.current = nil Places.change(direction) return true, true end
  if item and item.owner and Game.className(item.owner):find("Slider") then
    local owner = item.owner
    -- A slider that has the focus also gets the arrow from the game: one press must stay one step.
    own = Game.field(owner, "bHasFocus") ~= true
    if own then
      Game.call(owner, direction > 0 and "StepUp" or "StepDown")
      Game.try(function() owner.SettingsSliderFinished:Broadcast(owner, owner.LastValue) end)
    end
    ExecuteInGameThreadWithDelay(120, function() Game.guard("slider", function()
      if Game.valid(owner) then Speech.output(Text.join({ describe(item), Buttons.slider(owner) }), true, false) end
    end) end)
  else
    -- Amounts and pages: the game itself reacts to the arrow, the mod says what changed.
    sayChanges(screen, textsOf(screen.widget), function() return true end)
    own = false
  end
  return true, own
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

-- Texts of windows without buttons, and of small messages the game's reader leaves out.
local function window(path, f)
  Game.hook(path, function(ctx, ...) f(ctx:get(), ...) end)
end
local function num(v) return tostring(v and v:get() or "") end

local function readable(all)
  for _, s in ipairs(screens(all)) do
    if not s.name:find("Background") and not s.name:find("ScreenFade") then return s end
  end
end

local mapWas = false
function M.poll()
  pollTyping()
  local screen = readable()
  Screens.countdown(screen)
  -- In a list the arrows belong to the mod; in a window without buttons (amounts) and while writing, to the game.
  local arrows = Wheel.open() or (screen ~= nil and not M.typing and not screen.name:find("HowMany") and not M.keyWindow())
  Speech.blockArrows(arrows)
  keepPad(arrows)
  local map = Travel.mapOpen()
  if map and not mapWas then Speech.output(Loc.get("TRAVEL_HELP"), false) end
  mapWas = map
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
    ExecuteInGameThreadWithDelay(700, function() Game.guard("legend", function()
      if lastScreen ~= id or not Game.valid(screen.widget) then return end
      -- Screens without a text for the game's reader: letters, results, choices.
      if Speech.count == count then Speech.output(textOf(screen.widget), false) end
      if Config.read_legend then readLegend(screen) end
    end) end)
  end
end

-- The whole screen: its own description, then the key legend.
function M.readScreen()
  local screen = readable(true)
  if not screen then return false end
  local s = gather(screen.widget, 2)
  if s == "" then s = textOf(screen.widget) end
  Speech.output(Text.join({ s, Screens.more(screen, gather), screen.type < 1 and Tutorial.text() or "" }), true)
  readLegend(screen)
  return true
end

function M.isOpen() return Wheel.open() or #screens() > 0 end

function M.init()
  Screens.init(textOf)
  Buttons.init()
  Game.hook("/Script/Phoenix.PhoenixUserWidget:ReadMenu", function(ctx, depth, interrupt)
    local s = gather(ctx:get(), depth:get())
    if s ~= "" then Speech.output(s, interrupt:get() ~= INTERRUPT_NONE) end
  end)
  local MANY = "/Game/UI/Menus/FieldGuide/Inventory/UI_BP_HowMany.UI_BP_HowMany_C:"
  window(MANY .. "InitAmounts", function(_, _, max)
    Speech.output(Text.join({ num(max), Loc.get("AMOUNT_HELP") }), false)
  end)
  window(MANY .. "SetCurrentAmount", function(w, n)
    Speech.output(Loc.get("POSITION", num(n), Game.field(w, "MaxAmount") or "?"), true, false)
  end)
  local STATS = "/Game/UI/Menus/FieldGuide/Gear/UI_BP_PlayerStats.UI_BP_PlayerStats_C:"
  for f, key in pairs({ CompareAttack = "Menu_Offense", CompareDefense = "Menu_Defense" }) do
    window(STATS .. f, function(_, worn, new)
      local d = math.floor((tonumber(num(new)) or 0) - (tonumber(num(worn)) or 0) + 0.5)
      if d ~= 0 then Speech.output((Game.gameText(key) or "") .. (d > 0 and " +" or " ") .. d, false, false) end
    end)
  end
  window("/ModSupport/UI/Widgets/Notifications/UI_BP_ToastNotification.UI_BP_ToastNotification_C:CreateAndPlayAnimation", function(w)
    ExecuteInGameThreadWithDelay(100, function() Game.guard("toast", function()
      if Game.valid(w) then
        Speech.notify(Text.join({ Speech.clean(Game.widgetText(Game.field(w, "T_Primary"))), Speech.clean(Game.widgetText(Game.field(w, "T_Secondary"))) }))
      end
    end) end)
  end)
  window("/Game/UI/Nurturing/Creatures/UI_BP_CreatureManagementScreen.UI_BP_CreatureManagementScreen_C:DisplayErrorMessage", function(_, key)
    Speech.output(Speech.clean(Game.translate(key and key:get())), true)
  end)
  for _, f in ipairs({ "SwitchToNextCreature", "SwitchToPreviousCreature" }) do
    window("/Game/UI/Nurturing/Creatures/UI_BP_CreatureFollowScreen.UI_BP_CreatureFollowScreen_C:" .. f, function(w)
      Speech.output(Text.join({ gather(w, 0), Buttons.beast(Game.field(w, "CreatureState")) }), true)
    end)
  end
end

return M
