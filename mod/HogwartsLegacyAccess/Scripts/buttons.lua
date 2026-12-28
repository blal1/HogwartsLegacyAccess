-- What a menu button needs (click, long press, confirmation) and what it shows without words (state, kind).
-- Class and field names: docs/research/menus.md and options_shops_mods.md.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local M = {}
local HOLD_MS = 1300   -- the game asks for 1 second
local CONFIRM = 6      -- seconds in which the second Enter counts

local function text(key) return Game.gameText(key) or "" end
local function flag(o, name) return Game.field(o, name) == true end
local function shown(o, name)
  local w = Game.field(o, name)
  return Game.valid(w) and Game.try(function() return w:IsVisible() end) == true
end
local function number(o, name)
  local v = Game.field(o, name)
  return type(v) == "number" and v or nil
end

-- How the button wants to be pressed: "click", "hold", or "off" (nothing would happen).
-- ask: the action cannot be undone, so a second Enter is needed; text says what it does.
function M.kind(item)
  local o, path = item.owner, item.path or ""
  local class = Game.className(o)
  if class == "UI_BP_InventoryIconButton_C" and path:find("UI_BP_Vendor_C", 1, true) then return "hold" end
  if class == "UI_BP_Loom_TraitButton_C" then return "hold" end
  if class == "UI_BP_Loom_C" then return "hold" end   -- its only own button: the upgrade
  if class == "UI_BP_GearButton_C" and path:find("UI_BP_Loom_C", 1, true) and Game.field(o, "LoomCanInteract") == false then return "off" end
  if class == "UI_BP_FG_TalentButton_C" then
    local s = number(o, "TalentState")
    if s == 1 then return "hold" end
    if s == 2 then return "hold", true, text("Menu_Talents_Reset") end
    return "off"
  end
  if class == "UI_BP_SavedGameButton_C" and path:find("UI_BP_SaveMenu_C", 1, true) then
    if Game.try(function() return o.SaveInfo.bIsUsed end) == true then return "hold", true, text("LEGEND_SAVEGAME_OVERWRITE") end
  end
  return "click"
end

local function later(ms, f)
  ExecuteInGameThreadWithDelay(ms, function() Game.guard("press", f) end)
end

-- The same events, in the same order, as a real mouse click. A click may close the page: check before each step.
local function fire(b, event)
  if Game.valid(b) then Game.try(function() b[event]:Broadcast() end) end
end

-- A tab does not always react to the click event of its button (character creator, seen in the game on 2026-12-27):
-- then its bar is told, with the function the game itself uses for a click on a tab.
local TAB = "UI_BP_FG_CategoryBarButton_C"
function M.openTab(o)
  if not Game.valid(o) or flag(o, "currentlyActive") then return end
  local row = Game.call(o, "GetParent")
  if not Game.valid(row) then return end
  local id = Game.address(row)
  for _, bar in ipairs(Game.all("CategoryNavBarWidget")) do
    for _, f in ipairs({ "CategoryListH", "CategoryList" }) do
      local list = Game.field(bar, f)
      if Game.valid(list) and Game.address(list) == id then
        local i = Game.call(row, "GetChildIndex", o)
        if type(i) == "number" and i >= 0 then Game.call(bar, "OnClick", i) end
        return
      end
    end
  end
end

local asked, askedAt = nil, -100
-- Returns the milliseconds until the action has happened, or nil when nothing was pressed.
function M.press(item)
  local kind, ask, what = M.kind(item)
  if kind == "off" then Speech.output(Loc.get("DISABLED"), true, false) return nil end
  if ask then
    local now = os.time()
    if asked ~= item.id or now - askedAt > CONFIRM then
      asked, askedAt = item.id, now
      Speech.output(Text.join({ what, Loc.get("CONFIRM") }), true, false)
      return nil
    end
  end
  asked = nil
  local b = item.button
  fire(b, "OnPressed")
  if kind == "hold" then
    later(HOLD_MS, function() fire(b, "OnReleased") end)
    return HOLD_MS + 300
  end
  fire(b, "OnReleased")
  fire(b, "OnClicked")
  if Game.className(item.owner) == TAB then
    later(100, function() M.openTab(item.owner) end)
    return 800
  end
  return 350
end

-- Magical beast of a button or an actor: kind, sex, needs.
function M.beast(state, short)
  if not Game.valid(state) then return "" end
  local function ask(name, arg) return Game.try(function() return state[name](state, arg) end) end
  local parts = { Speech.clean(Game.str(ask("GetTranslatedCreatureDisplayName"))) }
  local male = ask("GetIsMale")
  if type(male) == "boolean" then parts[#parts + 1] = text(male and "Male" or "Female") end
  if ask("IsAlbino") == true then parts[#parts + 1] = text("Creature_Albino") end
  if not short and ask("IsCreatureCaptured") == true then
    if ask("IsNeedMet", 0) == false then parts[#parts + 1] = Loc.get("HUNGRY") end
    if ask("IsNeedMet", 1) == false then parts[#parts + 1] = Loc.get("UNBRUSHED") end
    if ask("GetIsByproductReady") == true then parts[#parts + 1] = text("Action_Harvest") end
  end
  return Text.join(parts)
end

-- Fields that say "this one is chosen", "nothing in here", "new". Classes use different names for the same thing.
local CHOSEN = { "IsSelected", "IsButtonSelected", "currentlyActive", "isSelectedItem", "isCheckmarkChecked", "IsFocusMission", "isFocusShowing" }
local ACTIVE = { UI_BP_GenderTextButton_C = "IsActive", UI_BP_PhxComboBoxItem_C = "IsActive", UI_BP_BreedPairTextButton_C = "isActive",
                 UI_BP_WandCore_C = "Selected" }
local EMPTY = { "IsEmpty", "isEmptyButton", "isEmptySlot" }

local function talent(o, parts)
  local s = number(o, "TalentState")
  if s == 2 then parts[#parts + 1] = Loc.get("DONE")
  elseif s == 0 or s == 3 then parts[#parts + 1] = Loc.get("DISABLED") end
  local n, max = number(o, "currentUpgrade"), number(o, "maxUpgrade")
  if n and max and max > 1 then parts[#parts + 1] = n .. "/" .. max end
end

-- A card in the mods browser. All of this is pictures on the screen.
local function modCard(o, parts)
  for f, key in pairs({ downloadsStats = "TotalInstalls", likesStats = "Rating", diskSpaceStates = "FileSize" }) do
    local n = shown(o, "cardStats") and M.statText and M.statText(Game.field(o, f)) or ""
    if n ~= "" then parts[#parts + 1] = text("MOD_Browser_TxtProjectDetails" .. key) .. " " .. n end
  end
  local add = function(key) parts[#parts + 1] = text(key) end
  if flag(o, "isInstalling") then add("MOD_Browser_BtnLabelInstalling")
  elseif flag(o, "isInstalled") then add("MOD_Browser_ModCardTxtInstalled") end
  local s = Game.try(function() return o.InstallProgressMod.installStatus end)
  if s == 3 or s == 6 then add("MOD_Browser_FilterNeedsUpdate") end
  if flag(o, "isActiveMod") then add("MOD_Browser_ModFELabelActiveMods") end
  if flag(o, "isFavorited") then add("MOD_Browser_HeaderFavMods") end
  if flag(o, "isErrorNotification") then add("MOD_Browser_ModalTextError") end
end

local function modStage(o, parts)
  local staged = flag(o, "IsStaged")
  parts[#parts + 1] = text(staged and "MOD_Browser_ModFELabelActiveMods" or "MOD_Browser_SavesHeaderInactiveMods")
  local n = number(o, "StageOrder")
  if staged and n then parts[#parts + 1] = tostring(n + 1) end
  if number(o, "IssueStatus") == 2 then parts[#parts + 1] = text("MOD_Browser_ModalTextError") end
end

-- The small picture beside an answer: what it leads to. Kept by the address of the button.
local icons = {}
local ANSWERS = { Icon_ConversationType_Info = "ANSWER_INFO", Icon_ConversationType_InfoHub = "ANSWER_INFO", Icon_ConversationType_StraighPath = "ANSWER_ON",
  Icon_ConversationType_Special = "ANSWER_SPECIAL", Icon_InteractType_Mission = "ANSWER_QUEST", Icon_InteractType_Vendor = "ANSWER_SHOP",
  Icon_InteractType_Exit = "ANSWER_END", Icon_InteractType_Gift = "ANSWER_GIFT", Icon_InteractType_Companion = "ANSWER_COMPANION",
  Icon_InteractType_Relationship = "ANSWER_COMPANION" }
function M.init()
  for _, h in ipairs({ "/Game/UI/Interact/UI_BP_InteractButton.UI_BP_InteractButton_C:SetTypeIcon",
    "/Game/UI/Common/Buttons/UI_BP_StationInteractButton.UI_BP_StationInteractButton_C:SetTypeIcon" }) do
    Game.hook(h, function(ctx, kind) icons[Game.address(ctx:get()) or 0] = Game.str(kind and kind:get()) end)
  end
  Game.hook("/ModSupport/UI/Widgets/UI_BP_FavBtn.UI_BP_FavBtn_C:ToggleButton", function(ctx)
    Speech.output(Loc.get(flag(ctx:get(), "IsFavorited") and "FAV_ON" or "FAV_OFF"), false, false)
  end)
end

-- Colours and amounts chosen with a slider that shows only the colour: "3 of 24".
local COLOURS = { skinSliderButton = { "UI_BP_CharCreator_Face_C", "ColorArray" }, hairColorSlider = { "UI_BP_CharCreator_Hair_C", "ColorArray" },
  browColorSlider = { "UI_BP_CharCreator_Eyebrows_C", "BrowColorArray" }, eyeColorSlider = { "UI_BP_CharCreator_Eyebrows_C", "EyeColorArray" },
  ComplexionSlider = { "UI_BP_CharCreator_Complexion_C", "ComplexionArray" }, FrecklesSlider = { "UI_BP_CharCreator_Complexion_C", "FrecklesArray" } }
function M.slider(o)
  if Game.className(o) ~= "UI_BP_SettingsSliderButton_Snapping_C" then return "" end
  local id, v = Game.address(o), number(o, "LastValue")
  for name, c in pairs(COLOURS) do
    for _, page in ipairs(v and Game.all(c[1]) or {}) do
      if Game.address(Game.field(page, name)) == id then
        local n = Game.try(function() return Game.field(page, c[2]):GetArrayNum() end)
        return type(n) == "number" and n > 0 and Loc.get("POSITION", v // 1 + 1, n) or ""
      end
    end
  end
  -- Others, such as the pitch of the voice: how far along.
  local bar = Game.field(o, "optionSlider")
  local at, low, high = Game.call(bar, "GetValue"), number(bar, "MinValue"), number(bar, "MaxValue")
  if type(at) == "number" and low and high and high > low then return string.format("%d %%", (at - low) / (high - low) * 100 // 1) end
  return ""
end

local function up(widget, class)
  local w = widget
  for _ = 1, 12 do
    w = Game.try(function() return w:GetOuter() end)
    if not Game.valid(w) then return nil end
    if Game.className(w) == class then return w end
  end
end

local QUESTS = { IsHomework = "QUEST_HOMEWORK", IsRelationship = "QUEST_COMPANION", IsSpine = "QUEST_MAIN" }
-- What some buttons show only by a picture or a colour.
local EXTRA = {
  UI_BP_GearButton_C = function(o, parts, path)
    if not path:find("UI_BP_Loom_C", 1, true) then return end
    if flag(o, "isUnidentified") then parts[#parts + 1] = text("Menu_Loom_UnidentifiedGear") end
    if Game.field(o, "LoomCanInteract") == false then parts[#parts + 1] = text("Menu_Loom_NoUpgradeAvailable") return end
    if flag(o, "canUpgrade") then parts[#parts + 1] = text("Menu_Loom_UpgradeAvailable") end
    if flag(o, "canApplyTrait") then parts[#parts + 1] = text("Menu_Loom_TraitsAvailable") end
  end,
  UI_BP_Loom_TraitButton_C = function(o, parts)
    local tier = up(o, "UI_BP_Loom_TraitListTier_C")
    if tier then parts[#parts + 1] = Speech.clean(Game.widgetText(Game.field(tier, "tierTitle"))) end
  end,
  UI_BP_InteractButton_C = function(o, parts)
    local k = ANSWERS[icons[Game.address(o) or 0]]
    if k then parts[#parts + 1] = Loc.get(k) end
  end,
  UI_BP_MapsButton_C = function(o, parts) if shown(o, "MissionsAvailable") then parts[#parts + 1] = Loc.get("QUESTS_HERE") end end,
  UI_BP_FG_QuestTask_C = function(o, parts) if shown(o, "taskCompleteIcon") then parts[#parts + 1] = Loc.get("DONE") end end,
  UI_BP_QuestObjective_C = function(o, parts) if flag(o, "TaskIsComplete") then parts[#parts + 1] = Loc.get("DONE") end end,
  UI_BP_FG_QuestButton_C = function(o, parts)
    for _, f in ipairs({ "IsHomework", "IsRelationship", "IsSpine" }) do
      if Game.try(function() return o.MissionData[f] end) == true then parts[#parts + 1] = Loc.get(QUESTS[f]) break end
    end
    if Game.str(Game.field(o, "MissionIconName")) == "NewQuestLock" then parts[#parts + 1] = text("Action_Locked") end
  end,
  UI_BP_FavBtn_C = function(o, parts) parts[#parts + 1] = Loc.get(flag(o, "IsFavorited") and "FAV_ON" or "FAV_OFF") end,
  UI_BP_ModCharacterSelectButton_C = function(o, parts)
    if (number(o, "Warning Count") or 0) + (number(o, "Error Count") or 0) > 0 then parts[#parts + 1] = text("MOD_Browser_ModalTextError") end
  end,
  UI_BP_HerbologyFertilizerButton_C = function(o, parts)
    local page = Game.first("UI_BP_HerbologyApplyItems_C")
    local name, why = Game.str(Game.field(o, "FertilizerName")), nil
    Game.try(function() page.ErrorStringMap:ForEach(function(k, v) if Game.str(k:get()) == name then why = Game.str(v:get()) end end) end)
    if why and why ~= "" and why ~= "None" then parts[#parts + 1] = Speech.clean(Game.translate(why)) end
  end,
}
for _, c in ipairs({ "UI_BP_InputAction_C", "UI_BP_InputAxis_C" }) do
  EXTRA[c] = function(o, parts)
    local main = Game.field(o, "IsPrimary")
    if type(main) == "boolean" then parts[#parts + 1] = Loc.get(main and "KEY_MAIN" or "KEY_SECOND") end
    if Speech.clean(Game.widgetText(Game.field(o, "KBTextBlock"))) == "" then parts[#parts + 1] = Loc.get("KEY_NONE") end
  end
end
EXTRA.UI_BP_StationInteractButton_C = EXTRA.UI_BP_InteractButton_C

-- What the picture shows by colour or a small mark.
function M.state(item)
  local o, parts = item.owner, {}
  if not o then return "" end
  local class = Game.className(o)
  local chosen = ACTIVE[class] ~= nil and flag(o, ACTIVE[class])
  for _, f in ipairs(CHOSEN) do chosen = chosen or flag(o, f) end
  if chosen then parts[1] = Loc.get("SELECTED") end
  if flag(o, "IsLocked") then parts[#parts + 1] = text("Action_Locked") end
  for _, f in ipairs(EMPTY) do if flag(o, f) then parts[#parts + 1] = text("Empty") break end end
  if shown(o, "newIndicator") or shown(o, "new") or flag(o, "newItem") then parts[#parts + 1] = Loc.get("NEW") end
  if class == "UI_BP_FG_TalentButton_C" then talent(o, parts)
  elseif class == "UI_BP_ContentCard_C" then modCard(o, parts)
  elseif class == "UI_BP_Loom_TraitButton_C" and Game.field(o, "isUnlocked") == false then parts[#parts + 1] = text("Action_Locked")
  elseif class == "UI_BP_MenuFinalized_C" and Game.field(o, "IsActive") == false then parts[#parts + 1] = Loc.get("DISABLED")
  elseif class == "UI_BP_InteractButton_C" and Game.field(o, "isOptionAvailable") == false then parts[#parts + 1] = Loc.get("DISABLED")
  elseif class == "UI_BP_InteractButton_C" and (Game.try(function() return o.OptionColor.R end) or 1) < 0.5 then parts[#parts + 1] = Loc.get("ASKED")
  elseif class == "UI_BP_CollectionItemButton_C" and Game.str(Game.field(o, "ItemState")) == "Obtained" then parts[#parts + 1] = Loc.get("COLLECTED") end
  if EXTRA[class] then EXTRA[class](o, parts, item.path or "") end
  local at = M.slider(o)
  if at ~= "" then parts[#parts + 1] = at end
  local stage = item.stage
  if stage then modStage(stage, parts) end
  if Game.try(function() return item.button:GetIsEnabled() end) == false then parts[#parts + 1] = Loc.get("DISABLED") end
  if M.kind(item) == "hold" then parts[#parts + 1] = Loc.get("HOLD_ENTER") end
  return Text.join(parts)
end

-- Collection entries the player has not found yet show "Unknown": the mod must not tell more.
function M.secret(item)
  return Game.className(item.owner) == "UI_BP_CollectionItemButton_C" and Game.str(Game.field(item.owner, "ItemState")) == "Unknown"
end

-- Buttons without any text whose meaning comes from an object they hold.
function M.name(item)
  local o = item.owner
  if M.secret(item) then return text("Unknown") ~= "" and text("Unknown") or text("UNKNOWN") end
  local class = Game.className(o)
  if class == "UI_BP_CreatureToBreedButton_C" or class == "UI_BP_CreatureButton_C" then return M.beast(Game.field(o, "CreatureState")) end
  if class == "UI_BP_Loom_C" then return text("Menu_Loom_Upgrades") end
  if class == TAB then
    -- "Category_SaveLoad": the texts of the game write some of these keys in small letters.
    local id = Game.str(Game.field(o, "CategoryID"))
    local s = Game.gameText(id) or Game.gameText((id:gsub("_(.*)$", string.lower)))
    return s or Speech.clean(Game.widgetText(Game.field(o, "categoryTitle")))
  end
end

return M
