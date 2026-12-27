-- What single screens of the game show without words: picture papers, character slots, countdown, purchases, refusals.
-- Class and field names: docs/research/menus.md and options_shops_mods.md.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local M = {}

local function later(ms, f)
  ExecuteWithDelay(ms, function() ExecuteInGameThread(function() Game.guard("screens", f) end) end)
end
local function shownText(o, name) return Speech.clean(Game.widgetText(Game.field(o, name))) end

-- Papers that hold a picture and no text: what the picture shows. true: the picture is not in the game's files, and no table gives the paper to the player; "": blank parchment.
-- Only what the eye sees: which wall or bowl a drawing means is for the player to find out.
local PICTURES = { PuzzleRoom_ArithmancyNote = "PIC_BEASTS", Quest_COM_03_SiggsTreasureMap = "PIC_SIGGS", Quest_COM_28_ForestMap = "PIC_FOREST",
  Quest_COM_38_SwampMap = "PIC_SWAMP", Quest_EVC_01_Clue1 = "PIC_RUNES", Quest_EVL_01_03_CruciatusClue = "PIC_ARCH", Quest_EVL_02_Scroll = "PIC_RELIC",
  Quest_FFT_TreasureMap = "", Quest_FGM_02_Pages = "PIC_PAGES", Quest_GT02_Map = "PIC_DRILL", Quest_GT02_Notes1 = "PIC_DRILL", Quest_MTH_CampMap = "PIC_ROWLAND",
  Quest_MTS_TornMapPiece1 = "PIC_ROWLAND", Quest_MTS_TornMapPiece2 = "PIC_ROWLAND", Quest_MTS_TornMapPiece3 = "PIC_ROWLAND", Quest_NSL_BiomeDecoration = true,
  Quest_TR_Map = "PIC_ROWLAND", Quest_TV_01_ThiefsTreasureMap = "PIC_THIEF", Quest_TV_02_Gryff_HouseTreasureMap = "PIC_HOUSE",
  Quest_TV_02_Huff_HouseTreasureMap = "PIC_HOUSE", Quest_TV_02_Rav_HouseTreasureMap = "PIC_HOUSE", Quest_TV_02_Sly_HouseTreasureMap = "PIC_HOUSE",
  Quest_TV_03_AnotherMysteriousMap = true, Quest_TV_03_MysteriousMap = "PIC_STONES", Quest_TV_03_ThirdMysteriousMap = true,
  Quest_TV_04_01_DeadPoachersMap = "PIC_POACHER", Quest_TV_04_PoachersTreasureMap = "PIC_POACHER", Systemic_HouseMap_Gryff = "PIC_GRYFF",
  Systemic_HouseMap_Huff = "PIC_HUFF", Systemic_HouseMap_Rav = "PIC_RAV", Systemic_HouseMap_Sly = "PIC_SLY" }
M.PICTURES = PICTURES

function M.paper(id)
  local picture = PICTURES[id]
  if not picture then return "" end
  local function text(key) return Game.gameText(key) or Game.gameText(key:upper()) or "" end
  local about = text(id .. "_desc")
  if about == "" then about = text(id .. "_Desc") end
  local beasts = {}
  if picture == "PIC_BEASTS" then for n = 0, 9 do beasts[#beasts + 1] = n .. " " .. Loc.get("BEAST_" .. n) end end
  return Text.join({ text(id), about, picture == true and Loc.get("PICTURE_ONLY") or picture ~= "" and Loc.get(picture, table.concat(beasts, ", ")) or "" })
end

-- The question before a character is deleted names nobody.
function M.toDelete(menu)
  local id = Game.field(menu, "HoveredCharacterID")
  for i = 1, 4 do
    local slot = Game.field(menu, "characterSlot" .. i)
    if Game.valid(slot) and Game.field(slot, "CharacterID") == id and Game.field(slot, "isEmptySlot") ~= true then
      return Speech.clean(Game.str(Game.field(slot, "CharacterName")))
    end
  end
  return ""
end

-- More about the chosen entry, for F9: parts of the page the game's reader leaves out.
function M.more(screen, gather)
  local w = screen.widget
  local quest = Game.field(w, "selectedQuestDetails")
  if Game.valid(quest) then return gather(quest, 1) end
  local details = Game.field(w, "collectionDetails")
  if Game.valid(details) and Game.call(Game.field(details, "traitInfo"), "IsVisible") == true then
    return Text.join({ shownText(details, "ingredientName"), shownText(details, "TraitIngredientAmount") })
  end
  return ""
end

-- After a change of the graphics settings the game takes it back when the time is over.
local SETTINGS = "UI_BP_FG_SettingsScreen_C"
local told
function M.countdown(screen)
  if not screen then told = nil return end
  local w = screen.name == SETTINGS and screen.widget or Game.first(SETTINGS)
  if not w or Game.field(w, "InAcceptGraphicsChangeMode") ~= true then told = nil return end
  local left = math.ceil(tonumber(Game.field(w, "AcceptTimeRemaining")) or 0)
  if left <= 0 or left > 60 then return end
  if not told or (told > 5 and left <= 5) then
    told = left
    Speech.output(Loc.get("REVERT_IN", left), false, false)
  end
end

local GROWN = 2
local INPUT_HARVEST, PRESSED = 40, 0

function M.init(textOf)
  local function hook(path, f) Game.hook(path, function(ctx, ...) f(ctx:get(), ...) end) end
  hook("/Game/UI/RichPaper/UI_BP_RichPaper.UI_BP_RichPaper_C:SetRichPaper", function(_, id)
    local s = M.paper(Game.str(id and id:get()))
    if s ~= "" then later(300, function() Speech.output(s, false) end) end
  end)
  hook("/Game/UI/Menus/UI_BP_FrontEnd_Menu.UI_BP_FrontEnd_Menu_C:ShowDeleteCharacterPopup", function(w)
    local name = M.toDelete(w)
    if name ~= "" then later(900, function() Speech.output(name, false) end) end
  end)
  -- Shops: the result, then the money after its animation.
  local VENDOR = "/Game/UI/Vendor/UI_BP_Vendor.UI_BP_Vendor_C:"
  for f, key in pairs({ VO_OnItemPurchased = "BOUGHT", VO_OnItemSold = "SOLD" }) do
    hook(VENDOR .. f, function(w)
      Speech.output(Loc.get(key), true)
      later(1500, function()
        local bar = Game.valid(w) and Game.field(w, "MoneyBar")
        if Game.valid(bar) then Speech.output(Loc.get("MONEY", textOf(bar)), false) end
      end)
    end)
  end
  hook("/Game/UI/Interact/UI_BP_OptionPanel.UI_BP_OptionPanel_C:Maximize", function(w)
    local n = #Game.objects(Game.field(w, "OptionsArray"))
    if n > 1 then Speech.output(Loc.get("CHOICES", n), false, false) end
  end)
  -- A full bag: the plant page writes the reason but does not read it.
  hook("/Game/UI/Nurturing/Herbology/UI_BP_HerbologyMenu.UI_BP_HerbologyMenu_C:BlueprintOnUMGInputAction", function(w, action, event)
    if action:get() ~= INPUT_HARVEST or event:get() ~= PRESSED then return end
    later(500, function()
      if not Game.valid(w) then return end
      local plot = Game.field(w, "HerbPlot")
      local state = Game.valid(plot) and Game.try(function() return plot:GetPlotState() end)
      if Game.valid(state) and Game.try(function() return state:GetGrowthState() end) == GROWN then
        Speech.output(shownText(w, "ErrorMessageText_1"), true)
      end
    end)
  end)
end

return M
