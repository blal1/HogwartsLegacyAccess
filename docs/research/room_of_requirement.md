# Room of Requirement and crafting

Static research, nothing here was tested in the running game. "Phoenix.hpp:N" and "enums:N" are lines of the header dump (headers/Phoenix.hpp, headers/Phoenix_enums.hpp). "pos N" is a position inside a function of the dumped Blueprint. Paths are relative to Phoenix/Content. The header dump lost return types (all shown as void). Items marked "inferred" follow from the code but need a check in the game.

## General rules for this area

- Most screens are read by the game itself through `PhoenixUserWidget:ReadMenu(depth)` and `GatherMenuReaderStrings(depth)`. What is missing: world widgets, HUD prompts, icons, and moments (a gate opens, a brew is done).
- Many actions have no button. They are keys handled in `BlueprintOnUMGInputAction(InputAction, InputEvent)`. The keys (EUMGInputAction, headers/UMGFocus_enums.hpp:1; default PC keys in data/DefaultInput.ini):
  - 0 Confirm, 1 Back, 2 Up, 3 Down, 4 Left, 5 Right, 6 CloseScreen
  - 40 UMGNurturingCollect: F. 41 UMGNurturingDestroy: C
  - 42 UMGAddCreatureToInventory: F. 43 UMGSummonCreature: T
  - 44 UMGCreatureManagementScreen: H. 45 UMGCreatureHideHUD: Space
  - 46 UMGHarvestCreatureByproduct. 47 UMGRenameCreature: R. 48 UMGReleaseCreature: C
  - 49 UMGNextCreature: D. 50 UMGPreviousCreature: A
  - 51 UMGSelectBreedingPair: F
  - 81 UMGLoomUpgradeItem: right mouse button. 82 UMGLoomViewTraits: F. 83 UMGLoomCompareEquipped: C
- Time texts: `FL_NurturingFunctionLibary_C.GetTimeRemainingText(Timespan, World, out Text)`; keys `Menu_StationDuration_DaysHoursMinsSecs`, `_HoursMinsSecs`, `_MinsSecs`, `_Secs`, `Complete`. The out Text and the Timespan are awkward from Lua; compute from progress and known duration, or read the HUD text block (see each station).
- Screens hide the HUD parts "Finishers", "HealthItems", "Actions", "MiniMap", "OwlMail", "CreatureManagement", "QuickItem" (`ToggleHideHUDForNurturingScreen`).
- `FL_NurturingFunctionLibary_C.MoveCursorToCenterOfWidget(Widget, World)` puts the game cursor on a widget. It ends in `VirtualCursorFunctionLibrary:SetCursorPostion(PC, nx, ny)` with 0..1 viewport coordinates (Phoenix.hpp:47566, spelled like that). The game uses it itself in the conjuration screen, the potion recipe grid and the seed grid.

## Conjuration (placing and altering objects)

### Classes
- `AConjurationSpellTool` (Phoenix.hpp:10302): SelectedCategory, SelectedSubcategory, CurrentItemID, LastConjuredItems; ShowItemPreview, CanUndoLastItem, UndoLastConjuredItem, GetCategoryTextKey, StartHoldConjuring, FinishHoldConjuring. Blueprint `BP_ConjurationSpell_C`: conjuring takes a hold between 0.25 and 3 s (MinConjurationDuration, MaxConjurationDuration).
- `ATransfigurationSpellToolBase` (Phoenix.hpp:16842), base of conjuration, alteration and vanishing: ObjectCategoryName, TransformationOptions, SelectedTransformationOption (ItemName, bIsUnlocked, UnlockSource), ColorOptions, SelectedColorOption; CanPlaceItem, GetPlacementError, GetPreviewActor, AreResourceRequirementsMet, IsObjectRotatable, IsObjectScalable, IsObjectStationary, DoesObjectSupportSnapping, HasColorOptions, HasTransformationOptions.
- `ATransfigurationPreviewActor` (Phoenix.hpp:16730): MovementStyle, SurfaceNormal, Snapping, bSurfaceFound; CanPlace, IsReadyForPlacement, IsPreviewInTransition, GetIsPreviewMeshLoaded, GetPreviewBounds (out parameters: avoid). Position and yaw: ordinary actor location and rotation.
- `ATransfigurationMovementStyleBase` (Phoenix.hpp:16650): FootprintExtent, FootprintRegions, `RegionPlacementBlocked` (array of bool), event CanPlace(bool), Place, Lift.
- `UTransformationSpellToolComponent`: DefaultDistance, MinDistance, MaxDistance, TransformRotationAngle, CurrentPreviewActor.
- `UTransfigurationManager` (Phoenix.hpp:46318), static functions: HasEnoughConjurationBudgetToConjure, HasTransfigSlotAvailableToConjureFromObjectCategory, GetConjurationContext, GetLevelConjurationBudget, GetConjurationBudgetCurrentlyUsed.
- `AVanishmentSpellTool` (Phoenix.hpp:16997): nothing beyond the base. `BP_VanishmentSpell_C` has only ReceiveBeginPlay: the behaviour is native.

### Enums
- ETransfigurationPlacementError (enums:8177): 0 NoError, 1 NotOnSurface, 2 NotInPlayableSpace, 3 SpaceOccupied.
- ETransfigurationSnapping (enums:8185): 0 None, 1 ConjurationSurface, 2 Fixed, 3 PowerpointSnapping, 4 WallSnapping.
- ETransfigurationUnlockType (enums:8194): 3 Vendor, 4 CurriculumReward, 5 MissionReward, 6 Challenge, 7 LootDrop.
- EConjurationContext (enums:1128): 0 None, 1 Sanctuary, 2 Coastal, 3 Forest, 4 Grassland, 5 Swamp, 6 Tundra.
- ESanctuaryIdentity (enums:7363): 0 Default, 1 Potioneer, 2 Herbologist, 3 Magizoologist, 4 DarkWizard. Class suffixes _Potnr, _Hbgst, _Mzoo, _Dwiz are these styles.

### The choice screen
- `UI_BP_ConjurationScreen_C` (Screen) is well read by the game. Picking an item closes it and starts placement (`HUDWidgetRef.ShowTransformationUI(true, 1)`).

### The placement HUD
- `UI_BP_ConjurationHUD_C` (UI/HUD/ConjurationHUD) extends PhoenixUserWidget, not Screen.
- `UpdateErrorMessaging` (function at file line 2513) runs every tick:
  - option locked: `Menu_Transfig_Locked_Message`
  - for 4 s after a refused attempt (InvalidPlacementAttemptTimer): `Menu_Transfig_ResourcesMissing_Message`, `Menu_Transfig_ConjurationBudgetExcess_Message`, `Menu_Transfig_ConjurationSlotExcess_Message`
  - always: placement error, `Menu_Transfig_NotOnSurface_Message` ("Object must be placed against a flat surface"), `Menu_Transfig_NotInPlayableSpace_Message`, `Menu_Transfig_SpaceOccupied_Message`
- `DisplayErrorMessage(TextKey)` (line 2660) acts only when the key differs from `DisplayedErrorMessageKey`. The game reads the text at the end of an animation (ubergraph pos 967), so the error comes late.
- `RemoveErrorMessage()` (line 2674) runs every tick while the place is good, but returns early if `DisplayedErrorMessageKey` is already "". It says nothing. A hook on it fires every tick: poll `DisplayedErrorMessageKey` instead.
- The game does say: the new style on next or previous, budget, slots and resources after placing, the legend.
- Nobody says: that the place is now valid, where the object is, its distance, its angle, which side is blocked, that placing worked.

### What blocks the footprint
- `BP_TransfigurationMovementStyle_DefaultGround_C.UpdateBeamStates` maps RegionPlacementBlocked: 0 bottom left, 1 bottom centre, 2 bottom right, 3 centre left, 4 centre, 5 centre right, 6 top left, 7 top centre, 8 top right. In a Lua TArray the first element is index 1. Which edge is "top" relative to the player must be checked in the game (inferred: the frame turns with the object).

### Default keys
- Left mouse confirm, Escape back, left Ctrl held disables snapping, R or T or wheel rotate, Z and X size, F colours or styles, Q and E previous or next, Backspace undo.

### Confirmation window
- `UI_BP_TransfigurationConfirmWidget_C` extends PhoenixUserWidget and has no button: Confirm is EUMGInputAction 0, Cancel is 1 (`BlueprintOnUMGInputAction`), dispatchers OnConfirm and OnClosed. The mod's `screens()` walks Screen objects, so its legend is not announced by `M.poll`.

### Limits (PhoenixGameData.sqlite)
- Slots at start (TransfigurationSlotPools): beast feeder 1, chopping table 3, description desk 1, dung composter 3, hopping pot 3, material refiner 3, toy box 1, herbology workstation 1, potion workstation 1.
- Budget (ConjurationContext): room 500000, vivariums 300000.

## Capture bag (nab-sack)

### Classes
- `ACaptureDeviceItemTool` (Phoenix.hpp:10041), Blueprint `BP_Capture_Device_New_C`: CurrentCaptureState, CurrentDistance, CaptureWidget, GracePeriodTime, bEnableIntermediateGates; GetTargetActor, GetTotalNumGates, GetNumGatesPassed, GetProgressTowardNextGate, GetIsGateActive, GetMaxCapturingDistance, GetCapturingProgress; events OnCaptureStateChanged(PreviousState, NewState), OnCompletedGate(bIsFinalGate).
- ECaptureState (enums:975): 0 None, 1 PreStart, 2 Progressing, 3 Succeeding, 4 Succeeded, 5 Cancelling, 6 Cancelled, 7 Interrupted, 8 Failing.
- `UI_BP_CapturingWidget_C` (UI/Nurturing/Creatures), events: Show, OnButtonPressBecomeAvailable (entry 4828, called from Tick at pos 3966), OnCompleteIntermediateGate, OnCompleteFinalGate, OnCapturingPaused, HideWhenReady(HideAfterTime).

### How it goes
- The bag fills toward a gate. When `GetIsGateActive` turns true the player must press the capture button (default F; mapping CaptureDevice_ConfirmCapture). Then the next gate starts.
- The opening of a gate is shown by a button prompt, a flame and controller vibration. The only Wwise event there is Nurturing_Capturing_Progress_Motion (pos 4854), posted on the player controller; the name says vibration. No ReadMenu: a keyboard player without sight gets no cue.
- State changes do have game sounds (Nurturing_Capturing_PreStart, _Succeeding, _Succeeded, _Cancelled, _Interrupted; CompleteGate, CompleteGateFinal).
- Too far away: the range circle changes colour, the progress pauses, after GracePeriodTime it fails.

### Gates, seconds and range in cm (CreatureDefinition)
- Puffskein 1 gate, 1 s, 1250. Jobberknoll 2, 2 s, 1350. Niffler, Mooncalf, Giant Purple Toad 3, 3 s, 1250
- Diricawl, Fwooper, Kneazle 4, 4 s, 1250. Hippogriff 5, 5 s, 1250. Thestral 5, 5 s, 1450. Unicorn 6, 6 s, 1250
- Graphorn 1, 2 s, 1750 (the young one: 6 gates, 6 s). Phoenix 0 gates

### Refusals
- `UI_BP_ErrorMessage_C` (UI/HUD/Notifications): `HermesDisplayErrorMessage(Caller, String)` (line 231) and `DisplayErrorMessage(Key, DisplayTime)` (line 241). It shows a text key for 2 s, no ReadMenu. The mod has no hook on it.
- Keys: `Error_CaptureDevice_NoTarget`, `_NoBeastsInRange`, `_OutOfRange`, `_LOSBlocked`, `_CagedBeast`, `_CreatureDead`, `_CreatureWounded`, `_DeviceTooWeak`, `_IndividualNotCapturable`, `_MustBeNearDeathKneeling`, `_TamedBeast`, `_TypeNotCapturable`; `Error_Tool_AlreadyFed`, `Error_Tool_BeastNotCaptured`, `Error_Tool_NoBeastsInRange`.
- Only two of these keys are compared in the Blueprint (to choose the picture); that the others arrive by the same event is inferred.

## Beasts

### State object
- `UCreatureManager` (Phoenix.hpp:26553), static Get(). `BP_GetCreatureStateByActor(actor)` can be null: wild beasts, or not loaded. `BP_GetCreatureStateByFName`, FindCreatureActorByUID, GetAllCreaturesInNurturingSpace(id, unborn, eggs, sort), HasCapturedCreatureInventoryEnoughSpace.
- `UCreatureState` (Phoenix.hpp:26741): IsNeedMet(ECreatureNeed: 0 Fed, 1 InteractedWith), AreAllNeedsMet, GetIsByproductReady, IsByproductOnCooldown, GetByproductCooldownTimeLeft, GetByproductCooldownProgress, GetIsMale, IsAlbino, IsEgg, IsPregnant, IsIncubating, GetHappiness, GetTypeID, GetTranslatedCreatureDisplayName, GetDefinition, GetCanRename, GetCanReturnToWild. Delegates: NeedsChangedDelegate, ByproductHarvestedDelegate, ByproductCooldownEndedDelegate, PregnancyStateChangedDelegate.
- By-product cooldown is 1500 s for every beast.

### Callout above a beast
- `UI_BP_CreatureCallout_C` (UI/Actor): SetupWidget sets ParentActor and CreatureCharacter and writes `TargetName_Label` from ObjectStateManager:GetDbId (ubergraph pos 40-193). LevelText, health bar, gender and albino icons, CreatureStatusSummary.
- The mod's `nameOfTarget` (hud.lua:52) searches only `UI_BP_EnemyCallout_C`. A targeted beast gives "", so nothing is spoken.
- `UI_BP_CreatureStatusSummary_C`: FeedNeed, InteractionNeed, MasterSwitcher (1 = product ready). Its GatherMenuReaderStrings returns only the cooldown time: the two needs and "ready" are never read, anywhere, including the management and follow screens that reuse it.

### Feeding, brushing, playing
- `ACreatureInteractionTool` (Phoenix.hpp:10554): TargetCreature, InteractRange, OnInteractionStarted, OnInteractionEnded. Children: `ACreatureFeedingTool`, `BP_CreaturePettingTool_C`.
- `BP_CreaturePettingBrush_C`: automatic, no aiming. Sounds Nurturing_Petting_BrushAppear and _BrushDisappear mark start and end.
- Toys: `BP_BallToy_Base_C` launches by itself. PreferredToy in CreatureDefinition: Niffler gold ball, Kneazle yarn ball, Puffskein bogey ball, Mooncalf moon ball, Hippogriff and Graphorn dummy (WeebleToy), Jobberknoll, Fwooper and Phoenix quaffle, Diricawl and toad tumbleweed, Thestral bone ball, Unicorn UnicornBallToy.
- Text keys usable: `Feed_Use`, `Action_Pet`, `Interact_Play`, `ActionID_HarvestByproduct`, `CreaturePregnant` ("Nesting"), `Creature_Albino`, `Male`, `Female`. There is no game text for "hungry" or "needs brushing": the mod needs its own.

### Beast list
- `UI_BP_CreatureManagementScreen_C` (Screen; opens with H in a vivarium). Hovering sets HoveredCreatureButton and reads it. But F (to the bag) and T (summon) also test `HoveredCreatureButton.IsHovered()` (BlueprintOnUMGInputAction pos 306 and 631), which is the real cursor.
- The mod broadcasts OnHovered without moving the cursor, so F and T do nothing for a beast chosen with the mod's keys (inferred from Slate's rules).
- A click on a beast opens the follow screen. A click on a beast of the bag puts it in the vivarium. No game text confirms either.
- Errors: `DisplayErrorMessage(Message)` sets ErrorMessageText and has no ReadMenu, so refusals are silent. Keys: `Beast_inventoryFull`, `Menu_Error_CreatureBreeding`, `Menu_Error_CaptureUnbornCreature`, `Menu_Error_Biome_CreatureLimit`, `Menu_Error_Biome_SpeciesLimit`.

### Follow screen
- `UI_BP_CreatureFollowScreen_C` is a PhoenixUserWidget, not Screen. Everything is keys: A and D previous or next, T summon, R rename, C release, Space hide, 46 harvest, Escape back.
- SwitchToNextCreature and SwitchToPreviousCreature set CreatureState, CreatureNameText and the status widget, then end with UpdateLegend. No ReadMenu: with A and D the new beast is silent. ReadMenu(0) runs only when the screen opens (ubergraph pos 6749) and when the release window closes (pos 1122). The screen's own GatherMenuReaderStrings(0) gives name and status, so one call after the switch is enough.
- "Start or Harvest Byproduct": refusals `Error_NeedsNotMet`, `Error_ByproductNotReady`, `Error_ByproductLocked` are compared and then ignored: the key press just does nothing, for everybody.
- Release opens `UI_BP_CreatureAbandonWidget_C` (Screen, keys only).

### Breeding
- `BP_Sanc_UniversalBeastPen_C` (`ACreaturePen`, Phoenix.hpp:10694): IsOccupied, IsReadyToSlotCreature, OnBreedingStarted(Offspring, Mother), OnBreedingFinished, OnCreatureSpawned, RequestGateOpen, RequestGateClose. The gate has sounds. The interaction point is a child actor `BP_Sanc_BeastPen_InteractionPoint_C` with TargetText `Biome_CreaturePen`. It is not interactive while occupied and for 15 s afterwards.
- `UI_BP_CreaturePenScreen_C` (Screen): BreedingStep 0 species, 1 pair. F customises the pair, Escape goes one step back.
- `UI_BP_CreatureToBreedButton_C` has no GatherMenuReaderStrings, no text block and no id field of the mod's ID_FIELDS; only `creatureState` and a CreatureAlbinoIcon. With keys it is "no label", though ReadMenu(2) of the screen reads the chosen male and female.
- `UI_BP_CreatureSpeciesButton_C` has TypeID (in ID_FIELDS): fine.
- Duration (CreatureFamilies): egg layers 900 s nesting and 900 s hatching; Graphorn, Kneazle, Mooncalf, Puffskein, Thestral, Unicorn 1800 s.
- Pen progress `UI_BP_CreaturePenProgress*` is a world widget without reader. Birth and hatching: `BP_CreatureGiveBirthHandler_C` and `BP_CreatureHatchHandler_C`, event OnNewCreatureReady.

### Feeder
- `BP_GroundFeeder_01_C` (`ACreatureFeedingStation`, Phoenix.hpp:10483), TargetText `Biome_BeastFeedingStationLarge`. State `UCreatureFeedingStationState` (Phoenix.hpp:26443): HasFeedAvailable, HasEmptySlot, GetNumFeedSlots. Events OnFeedAdded, OnFeedDispensed(CreatureFeed, Creature). No feed: `Menu_Error_Converter_NoFeed`.

### Limits
- NurturingSpaceDefinition: 12 beasts and 4 species in each vivarium.

## Potions

- `ABrewingSite` (Phoenix.hpp:9841): LeftNeighbor, RightNeighbor (null at the ends), GetBrewingSiteState (can be null; the game checks it), BP_NotifyBrewingStateChange(NewState, bIsInitialState).
- `UBrewingSiteState` (Phoenix.hpp:25028): GetBrewingState, GetBrewingTimeRemaining, GetBrewingProgressRatio, GetPotionID, GetUncollectedYield, GetHasInventorySpaceToCollectPotion.
- EBrewingState (enums:879): 0 None, 1 Brewing, 2 Brewed.
- `BP_BrewingSite_C` TargetText `Cauldron`. HUD `UI_BP_BrewingSite_HUD_C`: world widget with TimeRemaining, visual only.
- `UI_BP_BrewingMenu_C` (Screen), ContentWidgetSwitcher: 0 recipes, 1 in progress, 2 complete.
  - Left and right change cauldron, F collects (state 2), C destroys (state 1; needs lock Nurture_DestroyBrewingPotion).
  - In panels 1 and 2 there is no action button. The mod's Enter only reads the legend. `NavLeftButton` and `NavRightButton` are in the walk.
  - Input is ignored for 0.2 to 1 s after a change (bIsInputLocked).
  - Collecting with a full bag: ErrorMessageText is set and read (ReadMenu(2)). Good.
- Recipe ingredients and time are read through the details panel (`brewingDetails.ReadMenu(0)`).

## Plants

- `AHerbPlot` (Phoenix.hpp:12570): LeftNeighbor, RightNeighbor, GetPlotState (can be null), GetPlantedHerb, events NotifyHerbPlanted, NotifyFertilized, NotifyBeginGrowth, NotifyCompleteGrowth, NotifyHarvested(bIsMultiHarvest), NotifyHerbDestroyed.
- `UHerbPlotState` (Phoenix.hpp:32154): GetGrowthState, IsGrowing, GetGrowthTimeRemaining, GetGrowthProgressRatio, GetRegrowthTimeRatio, GetYield, GetPlantID, GetFertilizerID.
- EHerbGrowthState (enums:3818): 0 None, 1 Growing, 2 Grown, 3 Harvested, 4 Regrowing.
- `AHerb` (Phoenix.hpp:12550): CurrentStage, NotifyStageChange(NewStage, bIsInitialState). `BP_Herb_C` plays Nurturing_Herbology_Grow, _Complete, _Pickup at the plant.
- `BP_PlotStandard_C`: TargetText is set in BeginPlay to its database id (pos 1403-1518), so its name is the pot, never the plant. UpdateCanHighlight: a growing pot is not highlighted.
- Watering is only decoration: "Water Plot" plays rain by itself at growth thresholds; StartWetness and IncreaseWetness return false.
- Growth in seconds (PlantDefinition): small plants 600, medium 720 (chomping cabbage, shrivelfig), large 900 (fluxweed, venomous tentacula). Regrowth the same. Yield 5, but 1 for cabbage, mandrake, tentacula.
- `UI_BP_HerbologyMenu_C` (Screen): F harvests (plant grown), C empties the pot, left and right change pot, seeds and fertiliser are buttons.
- Game bug: when the bag is full, the text goes into `ErrorMessageText_1` (pos 797) but GatherMenuReaderStrings at depth 2 reads `ErrorMessageText` (pos 766). ReadMenu(2) speaks an empty or old text.

## Item makers and other furniture

- `BP_SanctuaryItemGenerator_C` (`ASanctuaryItemGenerator`, Phoenix.hpp:15288). Kinds and seconds: Sanc_DungComposter 240, Sanc_ChoppingStation 540, Sanc_MaterialRefiner 600, Sanc_HoppingPot 720.
- `USanctuaryManager` (Phoenix.hpp:41733): Get(true), GetSanctuaryItemGeneratorProgress(actor), GetSanctuaryItemGeneratorTimeRemaining(actor), GetSanctuaryItemGeneratorItemHeld(actor, out item, out quantity).
- `UI_BP_ItemGenerator_HUD_C`: OnItemHeldUpdated(HeldItem) fires when an item is ready or taken; HeldItem "None" means empty. ItemGenerator is the actor, ItemName the text. A hook avoids the out parameters. It may run at load too (inferred).
- `BP_Sanc_IdentificationStation_C`: TargetText `Menu_Gear` or `Menu_No_Unidentified_Gear` by itself. Good.
- `BP_ToyChest_C`: CalloutAction 5 open, 6 close; `UI_BP_ToyChest_C` is a Screen with reader.
- `BP_BillywigHive_01A_C`: TargetText `Billywig_Sting`, pick up.
- `BP_Sanc_TrashPileBase_C` and its _Static children: to be vanished; no TargetText found. Loot flies to the player by itself (CollectTrashloot, within 10 m).
- `ASanctuaryDesk`, `ASanctuaryLoom` (TargetText `Loom`).

## Loom

- `UI_BP_Loom_C` (Screen). MenuIndex 0 gear list, 1 traits, 2 upgrade. Opening by keys: 81 (right mouse) upgrade, 82 (F) traits, 83 (C) compare. They use HoveredItem, set by the OnHovered event: so the mod's selection works for them.
- Weave a trait: `UI_BP_Loom_TraitButton_C` starts on OnPressed (IsHoldingButton, HoldTime_Requirement 1 s) and stops on OnReleased. OnClicked only sends OnTraitClicked; the loom binds no weaving to it. The weave itself comes from `traitCostPanel.LegendWeaveTrait` StartHolding, then OnWeaveTraitHoldReleased(HoldCompleted) (loom pos 4396-4617).
- Upgrade: `invisibleButton` (a Button of the loom) OnPressed starts `upgradePanel.UpgradeLegendItem.StartHolding()` (pos 4027), 1 s; OnReleased stops it (pos 4256); completion calls ApplyGearUpgrade (pos 4381).
- The mod's Enter broadcasts only OnClicked (menus.lua, M.click): neither weaving nor upgrading can happen. invisibleButton is in the mod's list, without a name.
- Success is an animation (PlayUpgradeAnimation, PlaySuccessAnimation); after an upgrade the panel is read again (pos 3694).
- `UI_BP_Loom_TraitButton_C` gather gives name and description, not the check mark `isCheckmarkChecked` nor `canApplyTrait` nor `isUnlocked`.
- Errors: HermesDisplayLoomErrorMessage(Caller, String) then ShowErrorPopup; `Menu_Error_Trait_NotEnoughIngredients`, `Menu_Error_Trait_AlreadyApplied`.

## Things to collect (Gameplay/InventoryObjects)

- `BP_Foragable_C` (AForagable): TargetText set to InventoryItem in BeginPlay (pos 582), Delta is the amount. Children override it: Leaping Toadstool, Horklump, Lacewing Fly, Leech, Ashwinder nest, Bitterroot, Bicorn horn, Boomslang skin.
- CurrentState, EForageableState (enums:3453): 0 Inactive, 1 Idle, 2 Collected. A collected toadstool stays in the world and only calls UnregisterFromSense: scan.lua still lists it, because it lists every CognitionStimuliSourceComponent whose owner is not hidden.
- Toadstools and horklumps react to the player at 3 to 6 m (cower sound), but do not run away.
- `BP_StoneResource_C`: TargetText `Moonstone`. `BP_InventoryObject_C` base: NotifyPickedUp(ItemId, ItemCount).
- Enemy drops: wolf fur, troll mucus, spider fang, Inferius, dugbog. Quest items are the same base with other meshes; `BP_QuestItem_FIG2_JackdawStatue_C` must be repaired first.
- Pick-up refused when CanAddItem is not 0: AddToInventory returns false and nothing else happens in the Blueprint.

## Sanctuary folder, kinds

- 1326 Blueprint classes: 456 TransfigurationStructureBase (walls, floors, ceilings, windows in four styles), 275 TransfigurationObjectBase (furniture, pictures, plants), 553 plain Actor (dressing, trash), 22 animation classes. Real logic only in the stations named above, lamps, a frog choir, clocks, and pens per beast (dressing).

## Data folders

- Data/StationArchitect is not about crafting stations: it holds places where characters sit, lean, or act. Kinds: Animations 632, PoseGroups 111, SceneRigs 57, Stages 29, Collision 14. Nothing for the player.
- Data/Station: pool of hand-held meshes. Data/Nurturing: hatch and birth handler classes, colours of brewing effects.

## Null and crash risks

- Check with IsValid before any call: GetPreviewActor (null between items and while a mesh loads), its MovementStyle, GetBrewingSiteState, GetPlotState, LeftNeighbor, RightNeighbor, BP_GetCreatureStateByActor, FindCreatureActorByUID, GetTargetActor, CaptureWidget, CreatureState in a status summary.
- Avoid out parameters: GetPreviewBounds, GetSanctuaryItemGeneratorItemHeld, GetIsByproductHarvestableByPlayer, CanCreatureBreed, GetTimeRemainingText.
- Do not hook functions that run each tick: UpdateErrorMessaging, RemoveErrorMessage, Tick of any HUD widget.

## Smaller findings

- Items from the conjuration grid keep their name in `DataField`; add it to ID_FIELDS as a fallback.
- Gender, albino and "new" are read by the management buttons through their gather; the callout shows them only as icons.
- Legends change when a panel inside a screen changes (brewing 0 to 1 to 2, loom 0 to 1 to 2, pen step 0 to 1). The mod reads the legend only for a new screen; the game reads ScreenLegend itself in most of these cases.
- The locked options tell how to get them: `GetUnlockTextFromUnlockSource` with keys `Menu_Transfiguration_Unlock_Vendor`, `_VendorCurriculum`, `_Curriculum`, `_Mission`, `_Challenge`, `_Loot`.
- Naming a beast uses `UI_BP_TextInputScreen_C` (native TextInputScreen), which has a reader and NamingErrorMsg.
- Trash piles have no name in the scan; use the mod's own word and the class prefix BP_Sanc_Trash or BP_Sanc_CauldronPile.

## Needs the running game

- Whether the capture gate has an audible cue inside the Wwise event of the gate itself.
- Direction of the footprint regions relative to the player.
- Whether SetCursorPostion makes IsHovered true in the same frame (expect one frame later).
- Whether broadcasting OnPressed is enough for the loom hold (the timers live in Tick and in LegendItem, not in Slate, so it should be).
