# Options, shops, stations, mods browser, photo mode

Static reading of the decompiled packages. Nothing here was checked in the running game.
Paths are relative to `Phoenix/Content/UI` unless they start with `Plugins/`. "Line" is the line in the .txt file, "pos" the bytecode position inside a function. Native function bodies are not available.

## 1. Mouse press, hold and real hover (affects many screens)

### What the mod does today
- `menus.lua` `focus` broadcasts `Button.OnHovered`; `M.click` broadcasts `Button.OnClicked` (lines 274 and 282). It never broadcasts `OnPressed` or `OnReleased`, and never moves the real cursor.

### Buttons that react to OnPressed / OnReleased, not to OnClicked
- `UI_BP_SortingHatButton_C.sortingButton`: bindings are OnHovered, OnPressed, OnUnhovered. OnPressed goes to pos 368: `OnHouseSelected.Broadcast()`. No OnClicked binding.
- `UI_BP_InventoryIconButton_C.TheButton` (Menus/FieldGuide/Inventory): pressed = pos 2361 (`pressedhere = true`), released = pos 2488, then if `pressedhere` and `Clickable`, pos 2213 `HermesExecuteOwnedEvent("InventoryIconButtonClicked", ParentWidget, self)`. `UI_BP_FG_InventoryScreen_C:InventoryIconButtonClicked` (line 1209) then calls `IconButton_Clicked`.
- The parent class `IconButtonWidget` also has the native delegates `OnIconButtonClick`, `OnIconButtonPress`, `OnIconButtonRelease` (headers/Phoenix.hpp). A click probably still reaches `OnIconButtonClick` natively (`ButtonClicked()`), so screens bound to that delegate should work: herbology seeds, fertiliser, `UI_BP_ItemScrollBox_C`, field guide index. Unverified.
- `UI_BP_CompanionSelectionButton_C.compButton`: OnPressed only, `OnCompanionSelected.Broadcast(self)` (pos 322).
- `UI_BP_Vendor_C.previewButton` and `UI_BP_Loom_C.invisibleButton`: OnPressed and OnReleased only.

### Buttons that must be held
- Vendor items: `CreateVendorItemButton` (line 2175, pos 2306-2393) and `CreatePlayerItemButton` (line 2485, pos 1001-1088) bind only `OnIconButtonHover`, `OnIconButtonUnhover`, `OnIconButtonPress`, `OnIconButtonRelease`. `IconButton_Clicked` (line 2568) is bound to nothing.
  - `Icon Button Pressed` (line 2630): `PressedButton = IconButton`, `itemDetails.LegendHoldItem:StartHolding()`.
  - `Icon Button Released` (line 2638): `StopHolding()`, `PressedButton = null`.
  - Hold finished: ubergraph pos 4660 (details) and 5075 (preview): `if HoldWasComplete then DoBuySell()`.
  - The legend item has `PressAndHold = true`, `HoldDuration = 1.0` (RefreshLegend, line 3000).
- Loom: section 6.
- `ULegendItem` (headers/Phoenix.hpp, about line 32875): `HoldReleasedEvent(LegendItem, HoldWasCompleted)`, `StartHoldEvent`, `mLegendItemData`, `mIsHolding`, `mProgress`, `mHoldTimeRemaining`, `StartHolding()`, `StopHolding()`.

### Real hover checks: a broadcast hover is not enough
`Widget:IsHovered()` asks Slate where the cursor really is. It is used in:
- `UI_BP_GadgetWheel_C` `Handle Cursor Wheel Selection` and `Handle Cursor Mount Selection`
- `UI_BP_CreatureManagementScreen_C:BlueprintOnUMGInputAction` pos 352 and 677 (keys F and T)
- `UI_BP_ItemScrollBox_C:FindHoveredSlot`
- Mods: `UI_BP_ContentCard_C`, `UI_BP_CategoryCard_C`, `UI_BP_ViewAllCard_C` (only visuals)

### Moving the real cursor: the game has a function for it
- `FL_NurturingFunctionLibary_C:MoveCursorToCenterOfWidget(Widget, __WorldContext)`, static, `Nurturing/FL_NurturingFunctionLibary.txt` line 544 ("Libary" is the real spelling). Checks IsValid(Widget), then: `SlateBlueprintLibrary:LocalToViewport`, `GetAbsoluteSize / 2`, divided by `WidgetLayoutLibrary:GetViewportSize`, then `VirtualCursorFunctionLibrary:SetCursorPostion(PC, nx, ny)` (0..1, real spelling).
- Used by the game on brewing recipes, seeds and conjuration.
- Native siblings on `UVirtualCursorFunctionLibrary`: `SetCursorPositionDirect`, `GetCursorPostion`, `IsCursorOverInteractableWidget`, `SetAllowMouseClickInput`.
- Caveats: cached geometry is zero before the first layout pass and wrong while a list is scrolling: scroll into view, wait a frame or two, then move. Moving the cursor makes Slate send its own hover, so skip the mod's OnHovered broadcast or drop the duplicate speech. Whether the call works with the plain mouse cursor (virtual cursor off) must be tested; `PlayerController:SetMouseLocation(X, Y)` (headers/Engine.hpp 8094) is the fallback.

### Suggested click
1. Press-only or hold classes: `UI_BP_SortingHatButton_C`, `UI_BP_InventoryIconButton_C`, `UI_BP_CompanionSelectionButton_C`, `UI_BP_Loom_TraitButton_C`, plus `invisibleButton` / `previewButton`.
2. Broadcast `OnPressed`. For a plain press broadcast `OnReleased` right after. For a hold wait until the hold time has passed (vendor 1.0 s, add about 0.2 s), check the button is still valid (a sale rebuilds the list), then broadcast `OnReleased`.
3. Keep `OnClicked` for everything else. Do not send both to a class whose OnClicked is also bound, except the loom trait button, where OnClicked does nothing for weaving.
4. Buying spends money: say "hold to buy" with name and price first, for instance one Enter to start and Escape or a second Enter to stop (`StopHolding`).

## 2. Vendor (`Vendor/UI_BP_Vendor.txt`)
- `UI_BP_Vendor_C` extends Screen. Fields: `PageIndex`, `IsSellPage`, `BuyPageHidden`, `HoveredButton`, `PressedButton`, `Quantity`, `itemDetails`, `previewDetails`, `equippedTooltip`, `ErrorMessageText`, `MoneyBar`, `IsPreviewing`, `IsPreviewingBroom`, `IsGearComparisonShowing`, `TargetVendor`.
- `HoveredButton.InventoryResult`: `ItemName`, `Variation`, `HolderID`, `CharacterID`, `ItemType`, `Sellable`. `HolderID == "UnavailableItem"` means out of stock.
- Hover: `IconButton_Hover` (line 2525) ends in `ReadMenu(4, 0)`. Good speech: name, stats, value, legend.
- Keys (line 2808): tabs 57 / 58, Q and E; preview 39, right mouse button; compare 34, F; back 1. `UMGConfirmPurchase` (38) is not handled in this screen.
- `DoBuySell` (line 3296): out of stock -> `Menu_OutOfStock`; player item -> sell; else `BuyItems`. Success ends in `VO_OnItemSold()` (3161) or `VO_OnItemPurchased()` (3147) and `MoneyBar.AnimateToNewAmount(Money)`; failure in `Failed_Buy` -> `DisplayErrorMessage(key)` (3092) -> `ReadMenu(7)`.
- After success `HoveredButton = null`, the details collapse and `RefreshAllInventories()` rebuilds all buttons: the mod's focus is lost and nothing is said.
- To speak a result: hook `/Game/UI/Vendor/UI_BP_Vendor.UI_BP_Vendor_C:VO_OnItemPurchased`, `:VO_OnItemSold`. Remember name and price of the last hovered item yourself, because the game has cleared it by then for a sale. New balance: the money bar's text once the animation ends.
- Comparison with worn gear: `UI_BP_GearStat_C:Compare Stat(CompareValue)` only sets colour and an arrow. `CompareValue` is not stored. Better / worse can be read back from `statArrow`: visibility 1 = same or not comparable, `RenderTransform.Scale.Y` 1 = better, -1 = worse. The equipped item is read in full, so the player can compare by ear.
- `UI_BP_FG_VDP_ItemValue_C`: "too expensive" is only a colour (`moneyBar.DisplayCostColor(bool)`); the spoken text has the price alone. A failed purchase does say `Menu_Error_NotEnoughFunds`.

## 3. Sorting Hat (`SortingHat/`)
- `UI_BP_SortingHat_C` (Screen). `HouseStateIndex`: 0 = suggested house shown (import), 1 = the four crests, 2 = a house was picked, waiting for confirmation. `SuggestedHouse`, `NewHouse`, `HatTalking`, `ShowWWImport`.
- Houses: 0 Gryffindor, 1 Hufflepuff, 2 Ravenclaw, 3 Slytherin. Button fields: `gryffindor`, `hufflepuff`, `ravenclaw`, `slytherin` (`UI_BP_SortingHatButton_C`: `House`, `isSelected`).
- Hover sets `houseName` and `houseDescription` and calls `ReadMenu(0)`: spoken. Text keys: `Gryffindor`, `Gryffindor_desc` and so on.
- Picking = `OnHouseSelected` from the button's OnPressed -> `HouseSelected(n)`. **The mod's Enter only sends OnClicked, so nothing is picked.**
- Keys: F (`UMGHouseSelectSwitchMode`, 75) accepts in states 0 and 2, only when `HatTalking` is false and no transition is running. Esc (1): state 0 -> crests; state 1 -> picks `SuggestedHouse`; state 2 -> crests.
- So without a fix a player can get through (Esc, then F) but always with the suggested house.
- While the hat talks (`HatTalking`) the screen calls `LoseFocus()`. End of speech: `AudioDialogueLineEndedData` -> `AcquireFocus()`. Good moment to say the legend (`Legend_AcceptHouse` "Accept House", `Legend_ChooseHouse` "Choose a different House").

## 4. Tool wheel (`GadgetWheel/`)
- `UI_BP_GadgetWheel_C` is a PhoenixUserWidget, added with `AddToViewport(0)` by the state tree `Pawn/Shared/StateTree/BTS_Biped_TopLevel.txt` (line 4366, field `ItemWheelWidget`); the game is paused with the reason "GadgetWheel".
- Eight slots `UI_BP_GadgetWheelItem_C`, by angle (`GetItemForAngle`, line 1559): `ItemTop`, `ItemTR`, `ItemRight`, `ItemBR`, `ItemBottom`, `ItemBL`, `ItemLeft`, `ItemTL`. Fields: `ItemName`, `IsLocked`, `BoundingBox` (Button).
- Mount slots `UI_BP_GadgetWheel_StandaloneItem_C`: `BroomButton`, `FlyingMountButton`, `GroundMountButton` with `ItemName`, `HolderID`, `BroomMountIsUsable`. `FelixFelicisButton` only if `FelixFelicisAvailable`.
- With a mouse, `Handle Cursor Wheel Selection` (line 1854) sets `SelectedWheelItem = null` each time axis input arrives and then picks the item whose `BoundingBox.IsHovered()`. Then `Set Active Item Text`, then `CheckForItemChangeForMenuReader` -> `ReadMenu(1)` with name, unlock hint, release hint, duration, recipe.
- `Confirm Item Selection` (line 1988) does nothing if both `SelectedWheelItem` and `SelectedMountItem` are null. With the mod's arrows both stay null, so Enter does nothing and no name is read. `UI_BP_GadgetWheelItem_C:GatherMenuReaderStrings` returns only the count.
- Working way for Lua, in one game-thread step: `wheel.SelectedWheelItem = item`; `wheel["Set Active Item Text"](wheel)`; `wheel:CheckForItemChangeForMenuReader()` to speak. On Enter set the field again and call `wheel["Confirm Item Selection"](wheel)`; it sends "WheelItemSelected" with the ItemName and closes the wheel. Check `item.IsLocked` first. Alternative: move the real cursor (section 1).
- Keys that need no aim: 1 ground mount, 2 flying mount, 3 broom, 4 Felix Felicis (tap; holding 0.3 s only shows it). Confirm = left mouse button.
- `PlayerOnGround == false`: only mounts can be picked.

## 5. Brewing and herbology (`Nurturing/Brewing`, `Nurturing/Herbology`)
- `UI_BP_BrewingMenu_C`: `ContentWidgetSwitcher` 0 recipes, 1 in progress, 2 done. Keys: left / right arrows (4 / 5) = neighbouring station (`SwitchToLeftSite`), F (40) collect, C (41) destroy. **Left / right also reach the mod's own menu step.** Destroy has no confirmation.
- Hovering a recipe reads `brewingDetails` (ingredients, time, yield, error). Choosing with too few ingredients (`BrewingManager:AreOwnedIngredientsEnough`) only plays an animation: `PlayErrorAnimation`, no message.
- `UI_BP_HerbologyMenu_C`: same keys. A seed that does not fit (`CanPlantInPlot` false) gives no reaction at all (SeedSelection ubergraph pos 426).
- State without opening the menu:
  - `BrewingSite:GetBrewingSiteState()` -> `UBrewingSiteState`: `GetBrewingState()` 0 idle, 1 brewing, 2 done; `GetBrewingTimeRemaining()`, `GetOutputItemID()`, `GetUncollectedYield()`, `GetBrewingProgressRatio()`.
  - `HerbPlot:GetPlotState()` -> `UHerbPlotState`: `GetGrowthState()` (0 empty, 1 growing, 2 grown, 4 regrowing by the way the widget uses it), `GetPlantID()`, `GetGrowthTimeRemaining()`, `GetYield()`, `GetFertilizerID()`.
  - Item generators: `SanctuaryManager:Get(true):GetSanctuaryItemGeneratorTimeRemaining(actor)` and `...Progress(actor)`.
  - Both state objects can be null (the game's own widgets test IsValid): test before every call.
- World widgets `UI_BP_BrewingSite_HUD_C`, `UI_BP_HerbPlot_HUD_C`, `UI_BP_ItemGenerator_HUD_C` show ring and time as pictures only: fields `BrewingSite`, `HerbPlot`, `ItemGenerator`. Not read by anything.

## 6. Loom (`Nurturing/Loom`)
- `UI_BP_Loom_C` (Screen). Hovering gear reads `loomDetails` and the legend.
- Keys: right mouse button (81) upgrade panel, F (82) traits, C (83) compare with worn, Esc back. The state flags are `UpgradesShowing`, `TraitsListShowing`, `isDetailsShowing`.
- Upgrade: hold on `invisibleButton`, OnPressed (pos 4027): needs `UpgradesShowing` and `CurrentUpgradeButton.canUpgrade`, then `upgradePanel.UpgradeLegendItem:StartHolding()`; end at pos 4381, `ApplyGearUpgrade(UpgradeItem)`. Success reads `upgradePanel` (pos 3694).
- Weave trait: `UI_BP_Loom_TraitButton_C.TheButton` OnPressed -> `OnTraitPressed`, `IsHoldingButton = true`; the screen starts `traitCostPanel.LegendWeaveTrait` (pos 4415); end at pos 4583 with HoldCompleted -> `Available Trait Selected(HeldLoomTraitButton)`. `OnTraitClicked` (from OnClicked) is not bound in `UI_BP_Loom_C`.
- **The mod's Enter therefore can neither upgrade nor weave.** Fields to say: `isUnlocked`, `canApplyTrait`, `isCheckmarkChecked` (already woven) on the trait button.
- Errors go to `ShowErrorPopup(Text)`.

## 7. Beasts (`Nurturing/Creatures`)
### Capture with the nab-sack
- Tool actor: `ACaptureDeviceItemTool`, blueprint `BP_Capture_Device_New_C`. Widget: `UI_BP_CapturingWidget_C` (HUDElementGroup): fields `CaptureDevice`, `ButtonPromptShown`, `CapturingPaused`, `GracePeriodTime`, `bIsProjectedFromOffscreen`, `ProjectionDirection`.
- All feedback is visual, plus sounds `Nurturing_Capturing_PreStart_Play`, `_CompleteGate_Play`, `_CompleteGateFinal_Play`, `_Succeeded_Play`, `_Interrupted_Play`, `_Cancelled_Play`.
- Flow: keep the beast in range and in view; the ring fills (`GetProgressTowardNextGate()` 0..1). At a gate `GetIsGateActive()` becomes true and the button prompt shows: press **F** (`CaptureDevice_ConfirmCapture`). Gates: `GetNumGatesPassed()` of `GetTotalNumGates()`. Losing the beast starts a grace period, then the capture ends. Esc cancels.
- Hooks:
  - `BP_Capture_Device_New_C:OnCaptureStateChanged(PreviousState, NewState)`; `ECaptureState`: 0 None, 1 PreStart, 2 Progressing, 3 Succeeding, 4 Succeeded, 5 Cancelling, 6 Cancelled, 7 Interrupted, 8 Failing.
  - `BP_Capture_Device_New_C:OnCompletedGate(bIsFinalGate)`.
  - `UI_BP_CapturingWidget_C:OnButtonPressBecomeAvailable()` = "press now"; `:OnCapturingPaused()` = "losing it".
- Fields on the tool: `CurrentCaptureState`, `CurrentDistance`; `GetTargetActor()` (null possible), `GetMaxCapturingDistance()`.
- Text keys: `SettingsControl_CaptureDevice_ConfirmCapture` "Confirm rescue", `CaptureDevice` "Nab-sack", `InputAction_CaptureDevice_ConfirmCapture` (key placeholder).

### Generic error line of the game world
- `UI_BP_ErrorMessage_C` (`HUD/Notifications/UI_BP_ErrorMessage.txt`): `HermesDisplayErrorMessage(Caller, String)` -> `DisplayErrorMessage(Key, DisplayTime)` (line 241), shown for 2 s, no ReadMenu, not hooked in `hud.lua`. The argument is a text key.
- Known keys: `Error_CaptureDevice_NoBeastsInRange`, `_OutOfRange`, `_LOSBlocked`, `_NoTarget`, `_TamedBeast`, `_CagedBeast`, `_CreatureWounded`, `_CreatureDead`, `_DeviceTooWeak`, `_TypeNotCapturable`, `_IndividualNotCapturable`, `_MustBeNearDeathKneeling`. Only the first two are named in the blueprint; that native code sends the others here is likely, not proven.

### Vivarium screens
- `UI_BP_CreatureManagementScreen_C`: beasts in the vivarium (`UI_BP_CreatureButton_C`) and in the bag (`inventoryScroll`). F (42) puts the beast into the bag, T (43) calls it, H (44) or Esc closes. F and T test `HoveredCreatureButton.IsHovered()` (line 1864, pos 352 / 677): with the mod's arrows nothing happens and nothing is said. Direct call possible: `ReturnCreatureToInventory(HoveredCreatureButton, out)` (out struct: risky) or the real cursor.
- `UI_BP_CreatureButton_C` gathers name, sex, albino, status, time: good.
- `UI_BP_CreatureFollowScreen_C`: A / D previous / next beast, F harvest, T call, R rename, C release (popup), Space hides the interface.
- `UI_BP_CreaturePenScreen_C`: `BreedingStep` 0 species, 1 first parent, 2 second. F (51) customise the pair. Species buttons (`UI_BP_CreatureSpeciesButton_C`: `TypeID`, `IsSelected`, `Enabled`) and parent buttons (`UI_BP_CreatureToBreedButton_C`) have no reader text of their own; the screen speaks the step and the amounts of males and females.
- Toy chest, abandon popup and text input have full reader text.

## 8. Conjuration (`Conjuration/`, `HUD/ConjurationHUD/`)
- Menu `UI_BP_ConjurationScreen_C`: hover reads `detailPanel` (name, description, unlock text). Up / down change the sub-category (repeat events, `InputEvent == 2`), so they collide with the mod's list step. Esc is held to go back.
- Placement `UI_BP_ConjurationHUD_C`, tool `AConjurationSpellTool` (base `ATransfigurationSpellToolBase`). `GatherMenuReaderStrings` depth 0 name and cost, 1 budget, 2 style, 3 error, then description and resources. Item changes call `ReadMenu(2)`.
- Errors **are** read: `DisplayErrorMessage(TextKey)` (line 2660) shows the text and `ErrorMessageVisible` calls `ReadMenu(3, 3)`. Keys `Menu_Transfig_SpaceOccupied_Message`, `_NotOnSurface_Message`, `_NotInPlayableSpace_Message`, `_ResourcesMissing_Message`, `_ConjurationBudgetExcess_Message`, `_Locked_Message`. When the place becomes valid again nothing is said: hook `RemoveErrorMessage` (line 2674) for a short sound.
- `GetPlacementError()`: `ETransfigurationPlacementError` 0 NoError, 1 NotOnSurface, 2 NotInPlayableSpace, 3 SpaceOccupied. `CanPlaceItem()`, `GetPreviewActor()` (null possible) for the position, `IsObjectRotatable()`, `IsObjectScalable()`.
- Keys: left mouse button (hold) confirm, Esc back, R / T rotate, Z / X smaller / larger, Q / E previous / next, F switch item / colour, left Ctrl free placement, Backspace undo.
- Not spoken: distance and direction of the preview, what is near it, rotation angle.

## 9. Key mapping (`OptionsMenu/`)
- `UI_BP_KeyMapping_C` (settings tab): rows read action, key and "unassigned" (`HandleInputActionHovered`, `HandleInputAxisHovered`). F reset, X unbind.
- Choosing a row: `ToggleRebindingMode(true, primary)` (line 715) creates `UI_BP_MKBInput_C`, a PhoenixUserWidget, `AddToViewport(0)`, `SetFocus()`, `ReadMenu(0)`. Field on the parent: `InputKey_Presentation`.
- `UI_BP_MKBInput_C`: `IsWaitingForInputForRebind`; `ContentSwitcher` index 0 waiting, 1 and 2 results. `OnKeyDown` (line 605) takes any key. Only Escape, F12, the mouse axes and the Command keys are forbidden (`ForbiddenKeys`).
- Conflict page: Enter = `ConfirmRebindButton`, Space = `RetryRebindButton`, Esc cancel.
- Problem 1: the mod sees no button in this widget, so `find()` falls back to the settings screen below. Enter on the conflict page also broadcasts OnClicked on the row: a second rebinding window opens over the finished one.
- Problem 2: while waiting, arrows, F5 to F9, Del or Page Up get bound and also trigger the mod. Whether the Enter that opened the window can bind itself depends on timing; must be tested.
- Fix: while a `UI_BP_MKBInput_C` is in the viewport, mod keys do nothing, and `M.click` returns false.

## 10. Tutorials (`Tutorial/`)
- `UI_BP_Tutorial_Modal_C` and `UI_BP_Tutorial_NonModal_C` (native `UTutorialScreen`): `TutorialName`, `TutorialAlias`, `TutorialStep`, `CompletionButtons` (action -> must hold).
- `ReadMenu(0)` at the end of the intro animation: body and legend. The title is not in the gathered text; for a modal it usually names the topic.
- `UI_DT_NewTutorials`: 248 sequences, 322 steps; 129 modal; 68 must hold the button; 74 visible over menus; 123 steps have an expiry timer between 5 and 17 s. Default completion is `UMGConfirm` = Space, some `UMGPauseMenu`, `UMGMapScreenToggle` or `UMGBack`.
- Bodies differ for keyboard: `BodyPC`.
- `UTutorialSystem`: `CurrentTutorialScreen`, `CurrentTutorialStepData`, `CompleteTutorialStep(Name, Step)`. The current text can be repeated from there after it has vanished. A modal ignores its keys while `IsVideoLoading` is true.

## 11. Dialogue options (`Interact/`)
- `UI_BP_OptionPanel_C`: W / S or wheel move (repeat events), Enter or Space confirm, Esc cancel if `BCancelAllowed`. `SetCurrentActiveOption` -> `ReadMenu(0)`. `currentIndex`, `OptionsArray`, `Minimized`, `PreventMoreSelections`.
- `UI_BP_InteractButton_C` says text and the reason if disabled (`disabledText`). Not said: `UI_BP_OptionStateEnum` 0 used, 1 available, 2 unavailable (already asked topics are only dimmed) and the type icon (`Icon_InteractType_Mission` marks the option that moves the mission on). In `CachedConversationOptions`: `Icon_ID`, `isOptionAvailable`.

## 12. Mods menu (`Plugins/ModSupport/Content/UI`)
`Plugins/cfcore_ui` holds 139 packages of a generic CurseForge interface. No ModSupport or Content package refers to it by path; the game's menu is entirely ModSupport.

### Main screen: `UI_BP_ModMenuMain_C` (Screen)
- `CurrentTab` (`E_ModUITab`): 1 Discovery, 2 Browse, 3 Library, 4 Saves. `MenuWidgetSwitcher_1` index 0..3. Children `UI_BP_Discovery`, `UI_BP_BrowseMods`, `UI_BP_MyMods`, `UI_BP_Saves`. `SwitchToTab(Tab, ShowMods)`, Q / E.
- `HiddenButtonForHoverEvents`: transparent button, noise in a button list. `UI_BP_ModInputButton`: search box, 40 characters, search starts 1.5 s after the last letter and jumps to Browse.
- Start: `UI_BP_WelcomePrompt_C`, `UI_BP_DisclaimerPrompt_C` (epilepsy), sign-in `UI_BP_WBPNSignIn_C` (`LinkAccountsButton`, `skipSignInButton`, `RetryConnectionButton`).
- `CreateNotifManager` (line 1342): `UI_BP_NotificationManager_C`, a PhoenixUserWidget, `AddToViewport(55)` for the whole session. The mod's `windows()` ranks it above all screens (order 100000+), so F9 (`readScreen`, `readable(true)`) reads this empty widget instead of the menu. Add "NotificationManager" to the skipped names, or skip windows without text and buttons.

### Reader support
Only `UI_BP_ModCharacterSelectButton_C`, `UI_BP_ModInputButton_C`, `UI_BP_ModStageButton_C` and `UI_BP_WBPNSignIn_C` have reader text. Everything else must be read from widgets and fields.

### Mod cards: `UI_BP_ContentCard_C`
- Texts: `modTitle`, `authorName`, `downloadsStats` / `likesStats` / `diskSpaceStates` (`statText`, meaning only by icon).
- State fields: `isInstalled`, `isActiveMod`, `isInstalling`, `Progress`, `isFavorited`, `isNotifying`, `isErrorNotification`, `CardMode` (`E_ContentCardMode`: 0 mod, 1 author, 2 category), `InstallProgressMod.installStatus` (`EInstallStatus`: 0 Default, 1 Installing, 2 Installed, 3 InstalledButNeedsUpdate, 4 Updating, 5 Uninstalling, 6 InstalledButNeedsUpdateMyMods).
- The mod's `stateOf` knows none of these names.
- Hover through the broadcast works (`OnHoverEventContentCard`, sets `Mod Detail`), so the game's keys act on it: U install / uninstall, O favourite, R update (line 1444). Uninstall asks for confirmation.
- `favoriteRibbon.TheButton`: a second button per card without a text. `UI_BP_ContentCardEmpty_C`: empty placeholder with a button; skip.
- Words: `MOD_Browser_ModCardTxtInstalled` "Installed", `MOD_Browser_FilterNeedsUpdate` "Needs Update", `MOD_Browser_BtnLabelInstalling`, `MOD_Browser_HeaderFavMods` "Favourited", `MOD_Browser_ModalTextError` "Mod Error", `MOD_Browser_TxtProjectDetailsTotalInstalls`, `MOD_Browser_TxtProjectDetailsRating` "Ratings", `MOD_Browser_TxtProjectDetailsFileSize`.

### Mod page: `UI_BP_ModPage_C` (Screen)
- `TEXT_ModTitle`, `TEXT_ModAuthor`, `RT_Description`, `T_NotesTitle`, `UI_BP_ModDetailPanel`. Content arrives later: `SetIsLoading`, `HandleGetModSuccess`.
- Picture buttons: `B_Favourite.IsFavorited`, `UI_BP_ModDetailPanel.RatingBtn_Up` / `RatingBtn_Down` (`UI_BP_RatingBtn_C`: `VoteAction`, `IsChecked`), `Button_CarouselLeft` / `Button_CarouselRight` (screenshots only), `B_Report.IsReported`.
- Warning: `SetDisclaimer(Type, TitleLocKey, DescriptionLocKey)` (line 1741). Progress: `UpdateInstallProgress(Percentage, Mod)` (line 1529).

### Results: toasts
- All go through `UI_BP_NotificationManager_C:Create Notify(TitleText, DescriptionText)` to `UI_BP_ToastNotification_C:CreateAndPlayAnimation(MainText, SecondaryText)`, visible 10 s, never read.
- Hook the latter, read `T_Primary` and `T_Secondary` a frame later. Keys `MOD_Browser_ToastTextSuccessInstall`, `_ToastTextInstalled`, `_ToastTextSuccessUninstall`, `_ToastTextSuccessUpdate`.

### Saves tab ("Enable Mods"): `UI_BP_Saves_C`
- `Mode` (`E_SaveTabMode`): 0 choose save, 1 new character, 2 edit. `LeftColumn`, `RightColumn` (`StagedMods`, `InactiveMods`, `currentHoveredBtn`), `UI_BP_ModDetails` (`T_Errors`, `T_Warnings`, `T_PlayTime`, `T_SaveTime`, `T_CurrentMap`, `T_SlotText`).
- `OnUMGInput` (line 754): Enter (128) start game, R edit, C copy, T pin, B apply changes, G switch a mod on or off, U install, Backspace delete.
- Enter reaches both the mod (OnClicked) and the game (`TryPlay` -> popup `MOD_Browser_ModalLoadModSaveSlot`). The popup asks first, so nothing starts silently, but two things happen on one key.
- `UI_BP_ModStageButton_C`: `IsStaged`, `StageOrder` (0-based, shown +1), `IsInstalling`, `IssueStatus` (0 none, 1 warning, 2 error), `ModName`, `ModId`. The button the mod finds belongs to the inner `UI_BP_MenuTextButton_C`, so its state is never looked up. The widget's own reader text (line 222) says "Inactive" in English only. Say `MOD_Browser_ModFELabelActiveMods` / `MOD_Browser_SavesHeaderInactiveMods`, position and issue.
- Changing the load order: `MoveCurrentModOrderByOne(IsUp)`; the actions 137 to 139 have no default key. Reachable from Lua only.

### Lists that change while you walk
- Browse / Library: `UI_BP_ModSearch_C`: more pages load on scrolling (`ScrollReachBottom`, `AdjustPages`), at most `MaxNumPages` (3) pages are kept, so "x of y" shifts. `OnModListFilled` = results ready; `LoadingSpinner`, `OfflineMessage`, ``TotalModsResult Count``.
- Discovery: sections load on scrolling (`PopulateNextSection`); section titles (`UI_BP_DiscoverySectionTitle`) are not announced when crossing into a new row.

## 13. Photo mode (`Plugins/DirectorCam/Content/PhotoMode/UI`)
- `UI_BP_PhotoModeHUD_C`: PhoenixUserWidget; "HUD" in its name keeps it out of the mod's window list, which is right: it is driven by the game's own arrows.
- Speech is complete: `OnNewOptionSelected` -> option `OnSelect` -> `ReadMenu(0)`; value changes `ReadMenu(2)`. Values: checkbox `onOffText`, cycle `OptionText`, slider `PhoenixTextBlock_SliderNumber`.
- Keys: K opens, arrows choose and change, Esc hold = close, X hold = reset, Z hides the interface (no speech), G thirds, 1 / 3 field of view, Q / E camera down / up. No game function for taking the picture was found: outside tools do it.
- The photo HUD is not a Screen, so the mod's arrow keys must stay passive while it is open.
- Not told: what is in the picture. Possible: project nearby actors (`PlayerController:ProjectWorldLocationToScreen`) and say left / middle / right.

## Smaller findings
- `UI_BP_FlooSelect_C`: old test menu of text buttons (`CreateButtons`, `GetAvailableFloos`, `EnterFloo`); no sign it is still opened. The map is the live way.
- `UI_BP_FastTravelInteraction_Item_C`: `itemButton` OnHovered / OnClicked, works with the mod; `Enabled` false gives no reaction.
- `UI_BP_LookAtWidget_C`, `UI_BP_FauxCalloutScreen_C`: decoration and a key prompt; no text of their own.
- Loose files (dummy actors, eye aim data, diagnostics): nothing for the player. `UI_BP_BlueprintFunctionLibrary` has `GetSaveWarningString`, `ContainsBannedWord`.
- `UI_BP_CapturingWidget_C` prints debug strings ("Capture Switcher 0"); ignore them.
- Any call on `GetBrewingSiteState()`, `GetPlotState()`, `GetTargetActor()`, `GetPreviewActor()`, `GetCreatureState()`, `HoveredButton`, `SelectedWheelItem` needs an IsValid test first.

## To test in the game first
1. OnPressed broadcast on a Sorting Hat crest.
2. OnPressed, 1.2 s, OnReleased on a cheap vendor item: does `HoldWasComplete` arrive as true?
3. `SetCursorPostion` with the plain mouse cursor; does Slate hover follow without a mouse move?
4. Setting `SelectedWheelItem` and calling `Confirm Item Selection` in one step.
5. Enter in the key mapping: is Enter itself bound?
