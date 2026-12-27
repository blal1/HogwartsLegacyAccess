# Menus: how the game's menu code works, for the mod

Source: the decompiled packages of the game (not the running game). Paths are relative to `Phoenix/Content/UI/`.
A number after a function or file is the position inside the decompiled code of that function (ubergraph if nothing else is said).
Native function bodies are not available. Things marked "test in game" cannot be decided from the files.

## 1. Rules that apply to every menu

### 1.1 Reader
- Every page is a `PhoenixUserWidget`. `ReadMenu(DepthLevel, InterruptType, Owner)` is called by the page itself, then `GatherMenuReaderStrings(DepthLevel)` returns the texts of that depth. The mod already hooks this.
- The page decides which texts belong to which depth. A text that is only at another depth is never spoken by the game. The mod can call the gather function itself with that depth (section "Quest log" has the best example).
- Some pages read only after a hover time (`HoverTimeGoal`, 0.5 s): talents, collections. In this time the mod's fallback speaks first (see 1.5).

### 1.2 Which button events a page listens to (IMPORTANT)
The mod's Enter broadcasts only `Button.OnClicked` (menus.lua, `M.click`). These buttons do not listen to it, or use it for something else:
- `UI_BP_InventoryIconButton_C` in the inventory page: only OnPressed (2361: `pressedhere = true`) and OnReleased (2488: needs `pressedhere` and `Clickable`, then Hermes event `InventoryIconButtonClicked` to the parent). `UI_BP_FG_InventoryScreen` listens to that Hermes event only. OnClicked alone does nothing here. The same button in the gear page works with OnClicked, because `UI_BP_ItemScrollBox` (498-521) forwards the native `OnIconButtonClick`.
- `UI_BP_SortingHatButton_C` (`SortingHat/`): `sortingButton` has only an OnPressed handler. This is the choice of the house, in the main story.
- `UI_BP_CompanionSelectionButton_C` (`HUD/CompanionSelection/`): `compButton`, only OnPressed.
- `UI_BP_FG_TalentButton_C`: pressed starts a hold, released stops it. Its OnClicked is forwarded by the tree (`TalentClicked`), but `UI_BP_FG_TalentsScreen` binds no handler for it (only hovered, unhovered, pressed, released).
- `UI_BP_SavedGameButton_C` in the save menu: OnClicked saves only when the slot is empty (`SaveInfo.bIsUsed` false, MenuButtonClicked 60-74). A used slot needs a hold (pressed, wait, released).
- Outside this area: `UI_BP_Loom` (`invisibleButton`, pressed/released only), `UI_BP_Vendor` (`previewButton`, and item buttons through native `OnIconButtonPress` / `OnIconButtonRelease`, 2329-2393, 3593-3657).
- `UI_BP_FailButton_C`, `UI_BP_TextButton_C`: pressed only sets `IsButtonPressed`, the action is on OnClicked. No problem.

Complete click = `OnPressed:Broadcast()`, `OnReleased:Broadcast()`, `OnClicked:Broadcast()` (the engine order for a mouse click). After the release the widget may be gone: check validity again before OnClicked.

### 1.3 Hold actions
- `ULegendItem` (headers/Phoenix.hpp 32876): `StartHolding()`, `StopHolding()`, `SetHoldDuration(float)`, `mIsHolding`, `mProgress`, `mHoldTimeRemaining`, `HoldReleasedEvent(LegendItem, HoldWasCompleted)`. Native code counts the time; when it is over the event comes with `HoldWasCompleted` true.
- `FLegendItemData`: `ButtonString`, `CompletionButton` (EUMGInputAction), `TextString`, `TextStringIsLocalized`, `PressAndHold`. `ULegend.LegendItemData` and `ULegend.mLegendItems` are the lists. The reader does not say that a key must be HELD. The mod can: read `PressAndHold`.
- Most hold actions follow a key (press starts, release stops), so the player can hold the real key: gear destroy, wand confirm, salon confirm, calibration reset, settings reset, credits skip, generic popups with `CompletionActions[i].bMustHold`.
- UE4SS key binds give only the press, not the release. For a hold on a widget button the mod must release by itself after the hold time.

### 1.4 Arrow keys also belong to the game
`UMGUINavigateUp/Down/Left/Right` = arrow keys AND W/S/A/D (data/DefaultInput.ini). UE4SS does not consume the key, so when the mod uses an arrow the open page reacts too:
- Inventory `Menus/FieldGuide/Inventory/UI_BP_FG_InventoryScreen`, BlueprintOnUMGInputAction: Up/Down change the category (214-395, 891-1072), Left/Right change the sort (2070-2271).
- Quests `UI_BP_FG_QuestsScreen`: Up/Down change the category (1047-1194).
- Settings `UI_BP_FG_SettingsScreen`: Up/Down change the page, or open the "unsaved changes" question (872-1532); Left/Right change the control tab (1092-1323). `UI_BP_SystemMenu` the same (650-1310).
- `Common/Popup/UI_BP_AudioLegendPopup` 978-1030: Up/Down/Q/E close it.
- `Menus/Store/UI_BP_Store`: Left/Right move the carousel. `UI_BP_HydraMenu`, `UI_BP_LatestEula` use Up/Down.
- The first accessibility page does not handle them. That is why docs/game-api.md says "no effect seen".

Ways out (test in game):
- `UInputSettings` (Engine.hpp 12099): `GetInputSettings`, `GetActionMappingByName`, `RemoveActionMapping(KeyMapping, bForceRebuildKeymaps)`, `ForceRebuildKeymaps`: remove only the four arrow keys from the four actions; W/A/S/D keep the game's function. Do not save the settings.
- `UScreen.IgnoredFocusInputActions` (TArray of EUMGInputAction, Phoenix.hpp 44493): add 2,3,4,5 on the open page. Then W/A/S/D are lost too, so the mod must offer category change itself.
- `UUMGFocusWidget:UnregisterUMGInputAction(action, event)`.

### 1.5 Label and state fields of buttons
Extra id fields the mod does not know (`ID_FIELDS` in menus.lua):
- `TalentID` (UI_BP_FG_TalentButton_C): is a text key. `GEN_SpellLoadouts_1` = "Spell Knowledge I", plus `_desc` and `_Requirements`.
- `CoreOptionName` (UI_BP_WandCore_C), plus `_desc` in `CoreOptionDesc`; also has its own reader text.
- `rewardTitle` (UI_BP_FG_ChallengeRewardButton_C).
- `ItemName` of `UI_BP_CollectionItemButton_C` is known to the mod, but look at `ItemState` first (section 6).

State fields:
- Selected: `isSelected`, `IsButtonSelected`, `isButtonSelected` (inventory), `isActive` (UI_BP_GenderTextButton_C, UI_BP_BreedPairTextButton_C), `IsActive` (UI_BP_PhxComboBoxItem_C = current choice of a drop-down), `Selected` (UI_BP_WandCore_C), `isSelectedItem` (owl post letter), `IsFocusMission` (tracked quest).
- Empty: `isEmptyButton` (inventory), `isEmptySlot` (character slot), `SaveInfo.bIsUsed` false (save slot). The mod looks for `IsEmpty` only.
- New: `newIndicator`, but `new` in UI_BP_InventoryIconButton_C and UI_BP_WandStyleButton_C (both UI_BP_NewIndicator_C), `newItem` in the owl post button.
- Talent: `TalentState` (EPerkState: 0 unavailable, 1 available, 2 purchased, 3 upgrade unavailable).
- Check box: `isCheckmarkChecked`, words `Menu_On` / `Menu_Off`.
- Is a Lua field name case sensitive in UE4SS? `IsSelected` versus `isSelected`: FName compares without case, so probably no difference. Test once.

### 1.6 Real mouse needed
`IsHovered()` asks Slate where the real mouse is. The mod's broadcast does not change it. Used in:
- `UI_BP_FrontEnd_Menu` GetHoveredCharacterButton (471): see section 10.
- `UI_BP_SimpleScrollBox` 702: only stick scrolling.
Native helpers: `UVirtualCursorFunctionLibrary:SetCursorPostion(PC, nx, ny)` (spelled like this; 0..1 of the screen, used by the game with 0.5, 0.5 in the death page) and `SetCursorPositionDirect`; `MoveCursorToButton()` exists on ULegendBox, UMenuTextButton, USavedGameButton only.

### 1.7 Pop-ups
- `Common/Popup/UI_BP_GenericPopupScreen_C` (parent `UPopupScreen`, 39782): title, text, legend are read at the end of the intro. No Button widgets. Keys come from `CompletionActions` (`InputAction`, `bMustHold`). Direct ways: `PopupButtonPressCompleted(index)`, `ClosePopup(index)`. For delete character, load, restart and quit index 0 = yes. NOT for the talent reset: there index 1 does it (UI_BP_FG_TalentsScreen 4701). Read the legend, never assume.
- The mod's `find()` already accepts this page without buttons and reads the legend on Enter.
- Exception with no reader and no button: the amount window (section 3).

### 1.8 Drop-down
`Common/UI_BP_PhxComboBox_C`: `DropdownItems`, `SelectedIndex`, `IsExpanded`, `TogglePopout(Bool)`, `SetSelectedIndex(NewIndex, TriggerValueChangedEvent)`, `LastHoveredItem`. Closes on mouse leave and on focus loss, so a real mouse outside can close it.

### 1.9 Sliders
- `Menus/UI_BP_SettingsSliderButton`: hover (937-957) broadcasts `SettingsSliderHovered` and calls `AcquireFocus`. After that the widget itself handles Left/Right in BlueprintOnUMGInputAction (155-452): press = StepDown / StepUp, release = `SettingsSliderFinished.Broadcast(self, LastValue)` (366).
- Same in `UI_BP_SettingsSliderButton_Snapping` and `UI_BP_BrightnessSlider`.
- The mod calls StepUp / StepDown too, so one press = two steps.
- If the arrows are taken from the game, the mod must do both: step, then `SettingsSliderFinished:Broadcast(owner, owner.LastValue)`. Pages apply values such as voice pitch and wand parts from the slider events.
- Value text: `selectionText`, `PhoenixTextBlock_SliderNumber`.

## 2. Field guide frame
`Menus/FieldGuide/UI_BP_FieldGuide`
- Q / E = previous / next page. One key per page: L inventory, I gear, J quests, M map, Y collections, U challenges, O owl post, N talents, P or F10 settings. They work only when the last input device was keyboard or mouse.
- During `InMenuTransition`, `InMapTransition`, `IsWaitingForFade` input is dropped without a message.
- `LockedToPage` and some tutorials (HogsmeadeMap, FastTravel, Overland) block closing. `CurrentTabIndex` = page.
- Pages sit in `MenuWidgetSwitcher` as AsyncLoadWrapper: `ChildInstantiated`, `ChildWidgetInstance`.
- Start page `Index/UI_BP_FG_Index`: a button is locked until `LockManagerInterface:IsUnlocked("MenuTab_Character" | "MenuTab_Inventory" | "MenuTab_Talents" | "MenuTab_Map" | "MenuTab_Collections" | "MenuTab_Mail" | "MenuTab_Quests")`. A click on a locked one does nothing and says nothing.
- `Common/UI_BP_PlayerLevelMeter`: level is read (`playerLevelTitle`, `playerLevel`). The experience bar has no text.

## 3. Inventory
`Menus/FieldGuide/Inventory/`
- Hover on an item: ReadMenu(3) reads amount and details (name, description, sell value, beast notes). An empty slot returns without reading. The grid is padded with empty slots; the mod says "unlabelled button" for each. Say `Empty` for `isEmptyButton`, or better skip them in `buttonsOf` and say the number of filled slots.
- Button fields: `ItemID`, `ItemVariation`, `InventoryResult`, `ItemRarity`, `isEmptyButton`, `isButtonSelected`, `new`, `Clickable`.
- Page fields: `Current_IconButton` (set by hover), `CurrentCategory`, `Category`, `AvailableTabNames`, `CurrentInventorySort`, `InventorySortText`, `menuBoxTitle`.
- Actions are in `UI_BP_ViewingState_C:HandleUMGInputAction`: F uses, equips or inspects (`GetIsInspectableBP`), C drops one item or opens the amount window when the count is above 1; for a captured beast C releases it (lock `Nurture_AbandonCreature`). Items that cannot be dropped only play `ErrorAnimation`: silent.
- V sorts.

### Amount window
`UI_BP_HowMany_C` extends Screen. No button, no reader function.
- Opened by `ShowAmountWidget` (drop a stack, transfer). Starts at the maximum.
- `InitAmounts(Min, Max)`, `SetCurrentAmount(Int)`, fields `CurrentIntAmount`, `MaxAmount`, title key `How_Many`, action text `Menu_Transfer` or `Menu_Drop`.
- Left / Right change the amount; Space or C confirms; Escape or Backspace cancels.
- Hook `/Game/UI/Menus/FieldGuide/Inventory/UI_BP_HowMany.UI_BP_HowMany_C:SetCurrentAmount` and say the amount and the maximum; say title and keys at `InitAmounts`. The blueprint class is loaded late: install the hook when the inventory opens.

## 4. Gear
`Menus/FieldGuide/Gear/UI_BP_FG_GearScreen`
- Read by the game: slot, name, rarity word, required level, numbers, upgrades, traits, sell value, legend, errors (depth 10).
- Not read: the comparison with the worn piece. `UI_BP_PlayerStats_C:CompareAttack(Equipped, Comparison)`, `CompareDefense(Equipped, Comparison)` (integers), `CompareHealth(Equipped, Comparison)` (floats) run on hover, after the reader (GearItemHovered 676 and 872). Hook them and say the difference with `Menu_Offense`, `Menu_Defense`, `Menu_Health`.
- Not read: `filledSlots` / `maxSlots` (how full the gear bag is), new marks on slots, `canUpgrade`, `isLocked`, hood up or down.
- F on a slot opens the appearance list; F on an item switches the comparison to the worn piece; hold C destroys (nothing is read afterwards); right mouse toggles the hood; Escape leaves the list.
- Category: 1 gear, 2 wand, 3 mount, 4 broom, 5 appearance. Unused grid buttons are disabled (`canShowButtonEvents` false).

## 5. Talents
`Menus/FieldGuide/Talents/`
- Main page: five cards. Hover reads title and "{0} out of {1}" (`Number_OutOf_Number`). Click opens the tree: `TransitionToTalentTrees`.
- Hover on a talent: `currentTalent`, then 0.5 s later `HoverTimeMet` builds the panel and reads title, message, description, required level, requirement.
- Buying: hold. `StartHold` (needs `HasHoldLegend`, filled by HoverTimeMet, and a valid `talentDetails.LegendHoldItem`) -> `LegendHoldItem:StartHolding()` -> `HoldReleasedEvent` -> 2980 -> `Purchase Talent` (needs `PerksTree:GetPerkPoints() > 0`, calls `PerksTree:PurchasePerk(TalentID)`).
- The same hold on a purchased talent gives it back for money: 3083 -> `ReturnTalent`, cost = level x `GetCost("Talent_Reset_Cost")`. So a second long press on the same talent REMOVES it. The mod must not repeat the hold, and should say the action first (`NewTalentLegend.TextString` / `ReturnTalentLegend.TextString`; keys `Legend_PurchaseTalent`, `Legend_TalentPurchased`).
- After buying nothing is read. Say `currentPointText` and the new state. Hook `/Script/Phoenix.PerksTree:PurchasePerk` or compare `TalentState` after the hold.
- F = reset all talents (popup, read). Too little money: ReadMenu(4), read.
- Direct test fields: `TalentID`, `TalentState`, `LevelRequirement`, `hasPrerequisites`, `ArePointsAvailable`.

## 6. Challenges and collections
Challenges: `Menus/FieldGuide/Actions/`
- Main page reads the overall percent and each category with description.
- Details: `UI_BP_ChallengePanel_C` with five `tier1`..`tier5` buttons. Hover on a tier reads title, progress, completed, reward title and reward at once. Click claims (only when `CanClaimRewards`), then the reward window is read. Good without changes.
- To find what can be claimed: `CanClaimRewards` on the tier button, `HasClaimableRewards` on the panel, `AchievementManager:GetDelayedRewards()`.

Collections: `Menus/FieldGuide/Collections/`
- Category hover reads name, description, found and total.
- Item hover reads after 0.5 s: name and description. For `ItemState` = "Unknown" the game shows only `Unknown` / `Unknown_desc`. The mod's fallback says the real name from `ItemName` before that: it tells the player something a sighted player does not see. Use `Unknown` when `ItemState` is "Unknown"; say "Known" (seen) versus "Obtained".
- Traits: `traitInfo` with `ingredientName` and `TraitIngredientAmount` ("have/need") is not in the gather function (UI_BP_FG_CollectionsDetails, SetTraitsData 961-1710). Read both fields when `ParentCategory` is "Traits".
- Subgroup titles: `UI_BP_CollectionsSubgroup_C.ItemCategoryLabel`, not read. Say it when the owner group changes.

## 7. Quest log
`Menus/FieldGuide/Quests/`
- Hover: `selectedQuestDetails` ReadMenu(0): title, description, requirements, required level, open objectives.
- Rewards and required spells are only at depth 1 (`UI_BP_FG_QuestsDetails` gather, 1717-3301). No call with depth 1 exists on hover. A mod key can call `gather(selectedQuestDetails, 1)`.
- Click or right mouse = track (`FocusMissionPressed`, `SetMissionFocus`). Afterwards only the legend is read. Read `IsFocusMission`.
- Click on the tracked quest can open `Menu_AbandonQuestConfirm` or show `Quests_TrackingUnavailable`.
- F = show on map, if `CanLocateOnMap`. C = details.
- Button: `questTitle`, `newIndicator`, `MissionData` (`IsComplete`, `IsTrackable`, `IsExclusive`, `MissionID`), `MissionIconName` (main or side quest: only a picture), `IsLocked`.

## 8. Owl post and papers
Owl post `Menus/FieldGuide/OwlMail/UI_BP_FG_OwlMailScreen`
- Sender hover reads the sender. Click opens the first letter and reads it.
- Letter buttons `UI_BP_FG_OwlMailItemButton_C` (`MailKey`, `Sender`, `newItem`, `isSelectedItem`): no reader. The mod names them from `MailKey`; 203 of 334 paper ids have a text.
- Escape goes from the letters to the senders.

Papers `RichPaper/`
- `UI_BP_RichPaper_C:SetRichPaper(RichPaperID, sender)` -> `ProcessRichPaperID` -> `UI_DB_Library:GetRichPaperData`. Then `MenuReadRichPaper` of the type widget reads it.
- `UI_BP_RP_TreasureMap_C` has no reader and no text, only a picture. ProcessRichPaperID gives it an empty text (1186). 31 papers (table RichPaperDefinition, `RichPaperTypeID` = TreasureMap):
  - PuzzleRoom_ArithmancyNote (picture Arithmancy_Study_Guide; by its name the key to the Arithmancy doors, the picture itself was not seen)
  - Quest_COM_03_SiggsTreasureMap, Quest_COM_28_ForestMap, Quest_COM_38_SwampMap
  - Quest_EVC_01_Clue1, Quest_EVL_01_03_CruciatusClue, Quest_EVL_02_Scroll, Quest_FFT_TreasureMap, Quest_FGM_02_Pages
  - Quest_GT02_Map, Quest_GT02_Notes1, Quest_MTH_CampMap, Quest_MTS_TornMapPiece1 to 3, Quest_NSL_BiomeDecoration, Quest_TR_Map
  - Quest_TV_01_ThiefsTreasureMap, four Quest_TV_02 house maps, three Quest_TV_03 maps, Quest_TV_04_PoachersTreasureMap, Quest_TV_04_01_DeadPoachersMap
  - Systemic_HouseMap for the four houses
- For many of them the id and id + `_desc` are text keys (COM_03, COM_28, COM_38, EVC_01, TV, ArithmancyNote). No text for CruciatusClue, MTH_CampMap, MTS pieces, NSL, FFT, house maps.
- What the pictures show is not in the files read here. Somebody must look at the exported pictures and write a description for each.
- Letters without text: Quest_IRY_CompleteLetter, Quest_LDN_FrenchDictionary, Quest_TFF_Drawing.

## 9. Settings
`Menus/FieldGuide/Settings/UI_BP_FG_SettingsScreen` (game), `Menus/UI_BP_SystemMenu` (main menu)
- Page titles, options with descriptions, save and load results (`Menu_SaveSuccessful`, `Menu_SaveFailed`, `Menu_SaveInProgress`, `Menu_LoadFailed`) are read.
- After a graphics change a question runs out: `InAcceptGraphicsChangeMode`, `AcceptTimeRemaining`, `GraphicsAcceptCountdownText`. At 0 the change is taken back. The remaining time is not spoken. Say it at the start and at 5 s.
- Reset = hold R. Calibration pages: text read; the picture test cannot be made accessible, keep the default.
- Controller page: long list, read at once.

### Save menu
`Menus/UI_BP_SaveMenu`
- Hover: slot texts and legend are read.
- Empty slot: click saves. Used slot: hold the button; `MenuButtonPressed` -> `StartStopOverwrite(true, 0)` -> legend hold -> OnLegendItemHoldEnd (5082-5306, compares `mLegendItemData.TextString` with `Legend_SaveGame_Overwrite`) -> `OverwriteHoveredSave`.
- Delete: hold right mouse -> `StartStopDelete(true, 1)` -> `DeleteHoveredSave` (needs `HoveredSlot`, set by hover, works with the mod's hover).
- `HoveredSlot.SaveInfo.bIsUsed` tells which case applies.

### Load menu
`Menus/UI_BP_LoadMenu`: hover reads the slot; click opens a question (0 = load).

## 10. Main menu and character slots
`Menus/UI_BP_FrontEnd_Menu`
- Hover on a slot reads it and sets `HoveredCharacterID`. Click on an existing character loads its last save (10323); on an empty one starts the creator.
- F (choose a save) and Backspace (delete the character) first call `GetHoveredCharacterButtonID`, which uses `IsHovered()` of `characterSlot1..4` = the REAL mouse:
  - mouse not on a slot: nothing happens, silent.
  - mouse on another slot than the one chosen with the mod: F opens the saves of the wrong character (`UI_BP_LoadMenu.SetLoadSaveData(id)`).
  - delete asks with a text that has no name (`DeleteCharacterConfirm_Desc`) and then deletes `HoveredCharacterID` = the last hover event, from the mod or from the mouse.
- Safe way for F: move the real mouse onto the slot before the key counts, or call `UI_BP_LoadMenu:SetLoadSaveData(HoveredCharacterID)` and then `OnShowLoadOptions()` from the mod. When the delete question opens, say the name of the slot with `CharacterID == HoveredCharacterID`.
- Slot fields: `CharacterName`, `CharacterLevel`, `House` (only a crest, not read), `isEmptySlot`, `LatestSaveGame`.
- Right mouse = settings. Backspace is also UMGFrontend_DeleteCharacter: warn the player.

## 11. First start, creator, wand
- `FrontendFlow/`: calibration, benchmark, performance, sign-in, rewards, linking, autosave note, welcome letter are read by the game. All of them continue with F (`UMGFirstPlayProgress`), not with a button. `UI_BP_FirstTimeFlow` itself only calls ReadMenu, `UI_BP_LetterReveal` is animation only.
- Creator `CharacterCreator/UI_BP_AvatarCreator`: Q / E change tabs (ignored while `inTransition`, before `InitialLoadComplete`, and on the letter page). F leaves the letter page only when `InitialLoadComplete`, not `WaitingOnPresetLoad` and `FirstTabIconsLoaded` are all right: before that F is silent. Escape on the first pages goes back to the letter.
- Final page `UI_BP_CharCreator_Finalize`: name fields, tone, pitch (plays a voice sample), dormitory, difficulty; errors `PlayerNamingError_Empty`, `PlayerNamingError_Restricted` are read.
- Salon: hold F to confirm; Escape throws the changes away without a question.
- Wand `UI_BP_WandSelection`: Q / E tabs, hold F to confirm. All values are read. The selected core is only a picture (`UI_BP_WandCore_C.Selected`). `CanCancel`.
- `UI_BP_HouseSelection` / `UI_BP_HouseSelectButton` are used by no other package in the copy: the real house choice is `SortingHat/`.

## 12. Death, loading, credits
- `Death/UI_BP_GameOverScreen`, `UI_BP_MissionFailScreen`: title, reason and buttons are read; clicks work. In the mission fail page Space restarts at once when `MyReason` is 0.
- Loading page: hints are read at every `TipKey`. Keys D / Right next, A / Left previous. No end sound or text; the intro of the next page is the sign.
- `LoadingScreen/Intro/UI_BP_IntroLoadingScreen`: install progress `InstallProgressBar` has no text (`UIOnlineManager:GetFullGameInstallCompletionPercent`). Only for a not completely installed game.
- Credits: any key shows the skip text (read), hold right mouse to skip; Escape leaves when opened from the menu. The credits themselves are not read (rows of `UI_DT_Credits`).

## 13. Smaller findings
- Silent failures: item not droppable (`ErrorAnimation`), locked index button, keys during transitions. A short "not possible" after an action with no speech and no change would cover all.
- `UI_BP_MapFilterItem_C` (`FilterID`, `ShowFilter`) is in the folder, but no other package of the copy uses it.
- `UI_BP_Map_HogwartsFastTravel`, `UI_BP_MapToolTip`: tooltip fully covered by the gather function (missions, requirements, rewards, objectives), so a mod can call gather on the tooltip widget.
- `UI_BP_Store`: arrows move the carousel, active item is read.
- Owner classes with `Slider` in the name are the only ones where Left/Right step; `UI_BP_PhxComboBox_C` could use `SetSelectedIndex` for the same keys.
- Lighthouse style quest cards: completed goals are only struck through.
- `UI_BP_CinematicPicker`, `UI_BP_TempFEButton`, `UI_BP_ScrollingTextTestButton`, `UI_BP_SceneRigTest`, `UI_BP_HydraMenu`: development pages, not read.

## 14. Order of work suggested
1. Complete click (1.2). 2. Hold for talents and saves. 3. Arrow keys (1.4) together with sliders (1.9). 4. Amount window. 5. Map papers. 6. Main menu slots. 7. States and labels (1.5).
