# Things in the world: chests, doors, switches, mechanisms, mission objects, stations

Source: offline dump of the game (Phoenix/Content text files and C++ headers). Nothing here was tested in the running game.
Paths are relative to `Phoenix/Content`. `@1234` is a position inside the big `ExecuteUbergraph_...` function of the file.
"hpp N" is a line of `headers/Phoenix.hpp` unless another header is named.
Header functions lose their return type in the dump (everything prints as `void`), so a return value must be checked once in the game.

## How the game marks a thing as usable

### The cognition component
- Class `CognitionStimuliSourceComponent` (Cognition.hpp 395-451), child of `AIPerceptionStimuliSourceComponent` (AIModule.hpp 524).
- It is on almost everything the player can press E on or aim at. 2021 components were listed over the whole dump.
- Fields: `TargetText` (text, usually a text key), `CalloutAction`, `CalloutType`, `CalloutBlipType`, `CalloutInteractDistance`, `FarDistance_Override`, `ChargeTime`, `bGrayOutButton`, `bDisallowInteractInCombat`, `bDisallowInteractInMountOrTransition`, `CustomTargetPoint`, `CalloutOffset`.
- Functions: `IsRegisteredForSense(SenseClass)`, `ChangeInformation(FCalloutInformation)`, `RegisterForSense`, `UnregisterFromSense`, `UnregisterFromPerceptionSystem`.

### Senses (hpp 18808-18840), all `/Script/Phoenix.`
- `AISense_CogGroup_Interact`: E prompt possible.
- `AISense_CogGroup_AutoTarget` and `AISense_CogGroup_Aim`: a spell can be aimed at it.
- `AISense_CogGroup_Station`: a sit / stand / social station.
- `AISense_CogGroup_TargetOfInterest`: looked at. Some props have only this until the player is near (Honeydukes cotton candy machine, Zonko's jack in the box and marionette: they swap to Interact in `Perceived_Interact` or after a delay).
- `AISense_CogGroup_Climb`, `_Oppugno`, `_Reparo`, `_StealthInteract`.

### The important rule: used up means "not registered", not "component gone"
- Blueprints switch a thing off with `UnregisterFromSense(AISense_CogGroup_Interact)` or `UnregisterFromPerceptionSystem()`. The component normally stays on the actor.
- So a list built from all components shows used things. Test: registered for Interact, or for AutoTarget / Aim, or for TargetOfInterest. To check once in game: that `IsRegisteredForSense` returns false after both kinds of unregistering, and that it does not depend on distance.
- Some objects drop the registration only for a moment while an animation plays (globes, sinks, toilets, piano: they register again).

### Callout type (ECalloutType) says which text the game shows
- 0 `Interact`: only the key, no words. Text in `TargetText` is NOT shown and may be rubbish.
- 1 `Interact_Blip_Action`: the action word only.
- 2 `Interact_Blip_Action_Descriptor`: action and name.
- 3 `Interact_Blip_Descriptor`: only the name (the game puts it in the widget's ActionText).
- 4 `Interact_NoBlip_Action`: action word, no dot.
- Code: `UI/Actor/UI_BP_InteractBlip`, function `ActionSetup` @462-1650.

### Actions (ECalloutActions)
- 1 Action_Interact, 2 Action_Loot, 3 Menu_Pickup, 4 Action_Steal, 5 Action_Open, 6 Action_Close, 7 Action_Locked, 8 Action_Enter, 9 Action_Join, 10 Action_Use, 11 Action_Search, 12 Action_Sleep, 13 Action_Place, 14 Action_To, 15 Action_ReadMail, 16 Action_Sit, 17 Action_PickPlant, 18 Action_ForcePlant, 19 Action_Empty, 20 Action_Pet, 21 ActionID_Water, 22 ActionID_HarvestByproduct, 23 Action_LightTorch, 24 Action_WhisperPassword, 25 Action_Exit, 26 Action_TicklePear, 27 Action_Collect, 28 Action_Rotate, 29 Action_Unlock, 30 Action_Reveal, 31 Action_Roll, 32 Action_Travel, 33 Action_Wait.
- Missing in the mod's list: 34 Action_Begin, 35 Action_StealthTakedown, 36 Action_Identify, 37 Action_Inspect, 38 Action_Equip, 39 Action_Investigate, 40 Action_Start, 41 Action_Invoke, 42 Action_PlaceToken, 43 Action_Talk, 44 Action_View, 45 Action_Read, 46 Action_Dive, 47 Action_ViewPensieve.
- No English text in the table for: Action_ForcePlant, Action_Rotate, Action_Equip, Action_Invoke. `action_begin` exists in lower case.
- Action_PlaceToken is a format, `Place {0}|plural(one=Token, other=Tokens)`: it must be filled or replaced.
- Action_StealthTakedown reads "Petrificus Totalus".

### Name keys that exist
- Chest, Door, Enemy, Plant, Category_Character, S_BagContainer ("Bag"), CombatChallenge ("Battle Arena"), Cauldron, Dungeon, HouseCabinet, FieldGuidePage, Moonstone, Cloak, Book, Bed, RaceLeaderboard.
- No text, the raw word is shown: DisillusionmentChest, Pouch, Container, Station, Torch, Brazier, Lever, Ladder, Portrait, Statue, Lock, Barrel, Vase, Rune, Key. The mod must bring its own words for these.

### The prompt widget (UI_BP_InteractBlip)
- `bGrayOutButton` true: the key picture is disabled, the prompt is visible but cannot be used (ActionSetup @56-107).
- `ChargeTime` above 0: the key must be held (MeterVisibility @43-126, Tick @935-1070).
- The designer text of `DescriptionText` is `[Description]` (file line 407). It is replaced only for type 2. Reading the widget for the other types returns that placeholder.
- `SetupWidget` @1444: if the player is already in range when the widget is made, the opacity is set at once. The dump shows no `ShowButtonInfo` call on that path, so a hook on that function can miss it (check in game).
- `Destruct` (@2058-2463) does not call `ShowButtonInfo(false)`.
- Useful fields: `ParentActor`, `CallOutComponent`.

### The game's own list of "important objects" (high contrast mode)
- `/Script/AccessibilitySettings.PerWorldAccessibilitySettings` (AccessibilitySettings.hpp 13-35) has static functions `AddActorToHighContrastGameplayBucket(Actor, Bucket)`, `RemoveActorFromHighContrastGameplayBucket(Actor, Bucket)`, `ActorIsInHighContrastGameplayBucket(Actor, Bucket, out bFound)`.
- Buckets: 0 Player, 1 Companion, 2 FriendlyNPC, 3 EnemyNPC, 4 Item, 5 Creature, 6 Mount.
- 62 Blueprints add themselves to bucket 4. The set is a hand-picked list by the developers of what a player with poor sight must notice, and it includes things with no E prompt, for example:
  - BP_Ladder, BP_AccioSwitch, BP_MagicSwitch, BP_AccioRing, BP_AccioPuzzleRing, BP_BoneCluster, BP_BoneContainer, BP_BreakableDoor, BP_DepulsoDoor, BP_WindSpinner, BP_Reparo_Leviosa_Platform, BP_Rune, BP_Moth, BP_MothSpinner2
  - BP_GM_Boiler, BP_GM_GoblinCrank, BP_GM_GoblinGrate, BP_GM_PressureReleaseHandle
  - BP_HauntedBox, BP_HauntedLantern2, BP_HauntedSwitch, BP_Vault_Castle_Door_StairsRepair, BP_Portcullis_Base, BP_HST01_Portcullis_AccioRing, BP_HST01_Portcullis_Spinner, BP_Swing_Open_Gate_GobTempCamp, BP_CavDun10_HiddenWall_A, BP_Disillusionment_Door
  - BP_FastTravel_Brazier, BP_FastTravel_PillarPlaque, BP_GryffindorEntrance, BP_HufflepuffEntrance, BP_RavenclawEntrance
  - BP_FieldGuidePage, BP_FieldGuidePage_Reward, BP_HER_Clues, BP_SNY_Chest, BP_COM_04_FlyingBook, BP_EVJ_LeviosoKey2, BP_FlyingKeySplineFollower, BP_HW_FlyingKey_Cabinet, BP_Moonstone_L/M/S, BP_BroomRace_ActivityPad, BP_BroomBalloon, BP_RaceTurboBubble, BP_RingPostsGeo, BP_RingCourseEnd, BP_FlockingButterflies, BP_Brazier_Incendio_Dragon, BP_Guardian_Leviosa_Statue
- The remove call is a ready "this is done" signal for several of them.
- Example call: `Gameplay/Blueprints/Universal/BP_Ladder` @56 (add) and @212 (remove).
- Not known offline: whether the registry fills while high contrast mode is off (the Blueprint calls are unconditional), and whether UE4SS can walk the map `PrimitiveStateBuckets` (keys are weak pointers). Safer: a hook on the Add/Remove functions, or simply the class list above.

## Chests and containers

- `BP_M_TreasureChest_C` (Universal): fields `Open`, `LootDrop`. An already opened chest loads with `Open` true, is unregistered (@111), but stays in the world. Text "Chest", action Search.
- `BP_M_Container_C` and the coloured ones (Blue, Red, Yellow, Green, Blue_Sanctuary), native parent `Container` (hpp 10369): `Open`, `LockLevel`, `PadlockComponent`. Empty at load: only unregistered (@2181-2316). Looted: component destroyed (@1715).
- `BP_S_Container_C`: `Open`, `Empty`, `Opening`, `Searching`. Empty at load: unregistered (@4525).
- `BP_S_BagContainer_C`: `BagEmpty`. Text S_BagContainer.
- `BP_LootDrop_Container_C`: drops of enemies. `Collected`. No name, action Collect, distance 1000.
- `BP_Corpse_Container_Base_C`: `HasLoot`. Callout type 0 with the text "NOT_SET".
- `BP_Disillusionment_Chest_C`: `Open` (already handled in puzzles.lua).
- `BP_DRB_ThiefsMarkChest_C`, `BP_SNY_Chest_C`: mission chests with `Open` or a registration change.
- `BP_OL_Chest_C` is only a spawner of the classes above.
- Loot test common to most: component `LootDropComponent` (hpp 33357), function `IsContainerEmpty()`.
- Map state: `BeaconManager:IsActorBeaconComplete(actor)` (hpp 24705). Beacon types 46 TREASURECHEST, 47 TREASURECHEST_SMALL.

## Doors and locks

### Ordinary doors have no prompt
- `BP_Door_Template_C` extends `PadlockDoor` (hpp 14222) extends `Door` (hpp 11136) extends `Lockable` (hpp 12975).
- The Blueprint has no cognition component of its own. Only the lock has one. An unlocked door opens when the player walks in, so nothing in the component list tells where it is.
- Fields of Door: `Open`, `KeepDoorOpen`, `ChildDoor`, `FrontIsExterior`, `BackIsExterior`, `ForwardArrow`, `PlayerNearTrigger`, `FastTravelComponent`, `BeaconableObjectID`, `RegisterNamedDoor`, `BellSound` (shop doors).
- From Lockable: `IsLocked`, `GetIsLocked()`, `SharedCognitionStimuliSource` (can be null).
- Hookable functions: `Door:OpenDoor`, `Door:CloseDoor`, `Door:SetState(EDoorState, ...)`, `Door:OnPlayerNearTriggerBeginOverlap`. EDoorState: 0 Locked, 1 Unlocked, 2 Open, 3 OpenEvenIfStreaming, 4 Sealed. Whether native calls pass through the hook must be tried.

### Lock details
- `LockableComponent` (hpp 33225): `Locked`, `PerceptibleWhenLocked`, `ShowLock`, `Inventory_KeyName`, `DatabaseLock_KeyName`, `ScheduleUnlockedTime`, `ScheduleLockedTime` (text like an hour: shops closed at night), `CalloutLocator`.
- Functions: `CanPlayerOpenLock()`, `CanPlayerUseAlohomoraOnLock()`, `HasKey()`.
- `PadlockComponent` (hpp 38107) `LockDifficulty`, `PadlockDoor:GetLockDifficulty()`: 0 Level_1, 1 Level_2, 2 Level_3, 3 NeedsKey.
- Text keys: `Alohomora` "Alohomora", `Alohomora_L2` "Alohomora II", `Alohomora_L3` "Alohomora III", `Action_Locked` "Locked".
- The game's reason enum: EUnlockFailedReason 0 KeyNotFound, 1 AlohomoraLevelNotMet. It is only passed to a sparse delegate (`OnPlayerFailedToUnlockLock`); no Blueprint in the dump listens to it, so it cannot be hooked by name. Compute the reason from the functions above.
- DoorStates in the database: Locked, Open, Sealed, Unlocked. The `LockMessages` table holds only internal event names, no text for players.

### Doors that do have a prompt
- BP_MagicGate (Open; `Locked`, `MoonLock`, `SunLock`), BP_GobMine_DoubleDoor (`IsLocked`, `Open`), BP_GobMine_SteamDoor (`bDoorOpen`), BP_IceWallDoor (Enter), BP_LevelChange (blip Door), BP_WorldTeleport (Enter or Exit; `IsActive`, `ExitPrompt`, `RequireSwitch`), BP_WorldTeleport_Swimming (Dive), BP_DungeonInteract, BP_TentEntrance, BP_RolandOaksDoor (Talk), BP_AVM_02_EggroomDoor.
- Secret doors: `Stations/SecretDoor1P/BP_SecretBookshelf`, `BP_secretBookshelf2`, `BP_SecretDoor_Enter` (portrait travel; `Exit` is the other side).

### Doors opened only by a puzzle (no prompt; the player must know why they are shut)
- BP_CairnRuneDoor_C and BP_MagicDoor_C: `Counter`, `#ofSwitches`, `IsOpen` / `Ready`.
- BP_MothDoor2_C: `Counter`, `MothTargets`, `IsOpen`.
- BP_OneWayDoor_C and BP_OneWayDoor_Alohomora_C: a beam on the other side; `Stat`, `ForceOpen`.
- BP_SanctumDoor_C, BP_MagicJailDoor_C (`#OfSwitches`, `Count`, `StayOpen`), BP_HauntedShop_LanternDoor_C (`RightDoorLit`, `LeftDoorLit`, `IsOpen`), BP_HER_BarrelEntrance_C (`Counter`, `#ofSwitches`, `Open?`), BP_GhostDoor_C, BP_VoidDoor_C.
- A field whose name begins with `#` or holds a space or `?` must be read with brackets: `actor["#ofSwitches"]`.

### Clock tower doors (Hogwarts)
- `BP_HW_ClockTower_Doors_C`: `DoorA`..`DoorD`, `bDoorA_Overlap`..`bDoorD_Overlap` (the pendulum is over that symbol), `bArresto`, `bFrozen`, `Clocktower_BP`.
- The pendulum must be stopped (Arresto Momentum or Glacius) over the symbol of the wanted door: @2300-3519.
- Each `BP_ClockTower_Door_C`: `EnableGate`, `TimePendulumOverTarget`, `TimeToOpenGate`, `DoorOpenAlpha` (0 to 1), `DoorHasBeenOpened`.
- Good feedback: a tick when an overlap field turns true, with the letter of the door.

## Spell targets and the spells their code checks

The spell name comes to `OnHitBySpell` or `OnAffectedBySpell` as `SpellType`. The lists are the names compared in the code; other spells may still act through the native base.
- BP_AccioSwitch: Accio pulls, Depulso pushes back. State `Activated`, `Busy`, `SwitchDisabled`, `Timed`, `WaitTime`.
- BP_MagicSwitch: Stupefy, that is the basic cast. `Flip`, `DoOnce`, `Targets`.
- BP_Rune: timed rune, hit it. `Locked`, `Cleared`, `ReadyToPlay`, `Time`, `AdjustedTime` (longer in easy mode).
- BP_DepulsoDoor: Accio, Depulso, Expulso, basic cast; `DoorOpen`.
- BP_BreakableDoor, BP_LargeBreakableWallBase, BP_HippogriffStatue: Confringo, Depulso, Expulso.
- BP_BoneCluster: Accio, Depulso, Wingardium; `BonesBroken`. Goal: BP_BoneClusterTarget (`Assembled`, `Bone count`, `Current`). BP_BoneContainer: Accio.
- BP_WindSpinner, BP_WindSpinner_Short: Depulso turns, Arresto Momentum holds. `Active`, `Frozen`, `Lock`, `RotationProgress`.
- BP_MothSpinner2: Accio, Arresto Momentum, Depulso, Descendo, Diffindo, Flipendo, Reparo, basic cast.
- BP_AccioRing: Accio, usually part of something else (platform, cube, grate). `Disable Auto-Targeting` true destroys its component. BP_AccioPuzzleRing: `isTargetingDisabled`.
- BP_FloatingPlatform with BP_FloatingPlatformAnchor: Accio on the ring pulls the platform to the player.
- BP_PlatformRock: Wingardium. BP_Reparo_Leviosa_Platform: Reparo, Levioso.
- BP_BarrelPuzzle: Accio and Depulso; `InBox` true means in place, `SolutionDistance`.
- BP_MerlinBlocks: Accio, Depulso. BP_MerlinBlockManager: basic cast starts or resets.
- BP_Vault_Castle_Door_StairsRepair, BP_ReparoCottage (`AllowRepair`), BP_L_HangingCage: Reparo.
- BP_HangingSpiderSack, BP_ExplosiveBarrel: Confringo, Expulso. BP_EggSackA: Diffindo, basic cast. BP_SpiderEggs: Incendio; `bIsBurst`, `bIsOnfire`, `bIsActive`.
- BP_SpiderWeb, BP_HW_BurnableVines: fire. The web is destroyed or its component removed.
- BP_HW_Collectible_FlyingBook, BP_COM_04_FlyingBook: Accio; `Collected`.
- BP_AstroDoorPillar, BP_CrokinoleBall: Accio.
- BP_TV_FlipendoTile: Flipendo, Descendo, Depulso, Confringo and more; `bActive`. Board: BP_TV_FlipendoPuzzle (Tile1..Tile8).
- BP_TV_LeviosoWorldObject, BP_EVJ_LeviosoKey2: Levioso.
- BP_NifflerKnuts_*, BP_GhostSteps, BP_EVL_01_CrucioEtching: Revelio.
- BP_HauntedLantern2: Accio, Depulso, Wingardium.
- BP_StatueHiddenDoor, BP_TrickWall, BP_MagicJailDoor, BP_HW_GrandfatherClock: Arresto Momentum stops the movement.

### Targets with an aim sense and no text at all
The scan drops anything whose name is empty, so these never appear:
- BP_AccioSwitch, BP_AccioRing, BP_AccioPuzzleRing, BP_GM_AccioRing, BP_HST01_Portcullis_AccioRing, BP_MagicSwitch, BP_Rune, BP_BoneCluster, BP_BoneContainer, BP_FloatingPlatform, BP_FloatingPlatformAnchor, BP_PlatformRock, BP_Uni_M_PlatformB, BP_Uni_M_PlatformD, BP_BossFightControlPoint, BP_SpiderEggs, BP_SpiderSpawnerNest, BP_EggSackA, BP_LargeBreakableWallBase, BP_ReparoCottage, BP_TrainingDummy, BP_COM_04_FlyingBook, BP_HW_Collectible_FlyingBook, BP_FieldGuidePage, BP_Overland_WoodBridge, BP_PercivalDungeon_BridgeRepair, BP_COM03_LeviosaScaffold_01, BP_Destructible_IceWall_Animated, BP_Hamlet_TrapDoor, BP_CrokinoleBall, BP_OwleryCover.

## Goblin mine machines
- BP_GM_ElevatorLever_C (`bIsActivated`), BP_GM_ElevatorSwitch_C (`bIsBoilerActivated`, `bIsElevatorHere`), BP_GM_Elevator_C (`bIsDoorOpen`, `bOnTheMove`, `bAtInitPosition`, `bIsBoilerActivated`).
- BP_GM_Boiler_C: light with Incendio or Confringo; functions `LightItUp`, `ExtinguishItUp`.
- BP_GM_GoblinCrank_C: `bHasPower`, `Turning`. BP_GoblinLift_C: `isTop`, `inMotion`, `bLiftHasPower`, `bNeedsSteam`.
- BP_GM_PlayerCart_C: `BiSaTTACHED`, `bCartOnTheMove`, `bAllowDismount`. BP_GM_PlayerCartPlatform_C: `bCartDoorsOpen`, `bPlayerDoorsOpen`, `bMineCartCalled`.
- BP_GM_PullPlatform_C: Accio on its rings while standing on it; `bIsMoving`, `bCanMove`, `bIsAtDockA`, `bIsOnPullPlatform`, `Dock_A`, `Dock_B`.
- BP_GM_PressureRelease_C (`bIsValveOpen`, `GuageState`) with BP_GM_PressureReleaseHandle_C (Accio, `ValveOpen`).
- BP_GM_SwitchPaddle_C: any hit turns it. BP_GM_CartTrackJunctionSwitch_C: `bHasPower`, `bNeedsPower`.
- BP_GM_SteamWaterPump_C: `bIsSwitchOn`, `bIsSteamedUp`, `bIsWaterMoving`. BP_GM_WaterScaleDoor / Sphere: Aguamenti, `CurrentWaterLevel`.
- BP_GM_GoblinGrate_C and BP_GM_GrateCrawlSpace_C (`bIsGrateOpened`). BP_GM_DoubleMechanicalDrawBridge_C (`bIsBridgeDown`). BP_GM_ExplosiveColumn_C (`CanBreak`; Confringo, Expulso).
- Helpful hint: machine present, but `bHasPower` or `bIsBoilerActivated` false = "no power" / "boiler is cold".

## The switch interface
- Most mechanisms talk through interface `BPI_Switch_C` with `SwitchOn(Caller)` and `SwitchOff(Caller)`. Doors and platforms implement it.
- A Blueprint function hook works per class (`BP_X_C:SwitchOn`), after the class is loaded.
- `BP_ControlledObjects_C` moves platforms and bridges along a path: `Ready`, `CanMove`, `Counter`, `#ofSwitches`, `Loop`, `Auto Oscillate`, `Move Value`, `MoveSpeed`.
- `BP_MultiSwitch_C`: `AccioSwitches`, `Counter`, `Combination Length`: order puzzle.

## Haunted shop
- Lanterns are carried with Wingardium or Accio to hand-shaped holders. `BP_HauntedLantern2_C`: `Attached`, `Locked`, `InWingardium`, `HauntedSwitch`.
- `BP_HauntedSwitch_C`: `SwitchActive`, `ActiveLantern` (null when empty), `Targets`. It takes a lantern that enters `ActivateSphere`.
- `BP_HauntedBox_C` (jack in the box) and `BP_HauntedLadder_C`: E prompt, unregistered after use.

## Repository and keeper trials
- `BP_AncientGate_C`: arch with two worlds; the colour seen through it decides which objects are solid. Tags "Red" and "Blue" on actors; `BP_SanctumPortKey_C` tests them @1537-1584. A blind player cannot see through the arch: naming which side is active needs in-game tests (`RedSide`, `BlueSide`).
- `BP_SanctumPortKey_C` (Use) and `BP_SanctumPortKey_Pedestal_C` (Recall; `ChildAttached`).
- `BP_TombProtectorStatue_C` wakes and becomes an enemy (`SwitchOn`, `ToggleStatueState`).
- `BP_BossFightControlPoint_C`: orbs of the last fight, to be hit; has no text; protected while its Protego shield is up (`ActivateProtegoShield`, `DeactivateProtegoShield`).
- `BP_SlideStairs_C`, `BP_PensieveRoomShift_C`, `BP_SlideActors_C`: rooms that move by themselves when the player enters.

## Puzzles and games in class rooms and the castle
- Summoner's Court: `BP_CrokinoleMangager_C`: `CurrentBall`, `Player1Score`, `Player2Score`, `RedBalls`, `BlueBalls`, `BallsDoneMoving`, `E_AccioBallPosition`, `ChallengeHUD` (UI_BP_AccioActivity_C). Boxes `PointBox 10`, `PointBox 20`, `PointBox 30`, `PointBox 50`, `FallBox`. `CalculateScore` runs when all balls stand still, then BallsNotMoving is broadcast (@2022-2078).
  - Ball `BP_CrokinoleBall_C`: `isred`, `Active`, `Scored`, `Score`, `Fell`, `Ball Velocity`. Pull with Accio and let go in time.
  - Sonification: distance of the pulled ball to the next score box; say the zone when it changes; too far = `Fell`.
- Chess: `BP_ChessPiece_C` (`Type` = E_ChessType, `Slot`), `BP_ChessSlot_C` (`Open`; `Key` is the solution), `BP_ChessLock_C` (`Count`, `NoOfSwitches`).
- Braziers (COM_28): `BP_COM_28_BrazierPuzzle_C`: `intBrazierCount`, `NumberOfBraziers`, `bSolved`, `BrazierStateMap`. `OnOffArray` is the solution: do not read it out.
- Music bells: `BP_MusicPuzzle_C`: `PossibleNotes`, `NotesPlayed`, `bSongPlaying`; `SongNotes` is the melody that is also drawn on the staff. Hook `BellHit` / `Place Note(Note)` to say the note that was hit. Hits are compared as a whole at the end (Array_Identical @7822).
- Owl bells: `BP_HW_OwlBell_With_Mount_C`: `Bell Broken`, `swingActive`, `UnmountedBellRef`.
- Werewolf tapestries: `BP_HW_WerewolfTapestry_C`: `bSolved`, `InProx`, `Tapestry Index`; solved by Lumos light while near.
- Smashing pumpkins: `BP_SmashingPumpkins_Pumpkins_C`: `Active`.
- DADA tower door: `BP_DADA_BlockDoor_C`: `isOpen`.
- Astronomy: `BP_AstroPuzzle_C`, pillars `BP_AstroDoorPillar_C` (in puzzles.lua), `BP_SimpleMoonstonePedestal_C` (Place).
- Firefly trail: `BP_TV_FireflySpline_C`: `bActivated`, `bInRange`, `FollowDistance`. Niffler trail: `BP_COM_36_NifflerTrail_Manager_C`: `TrailOn`, `LastPickup`.
- Algernon barrel: `BP_SFS_AlgernonBarrel_C`: `CurrentSpellSet`, `SpellCounter`, `NbrSpellsRequired`, `bFailState`.

## Battle arena and waves
- `BP_Totem_C`: prompt CombatChallenge / Start. `VasesToBreak`, `VasesDestroyedCounter`, `VasesNeeded ToBreak`, `totemActivated`. The vases (`BP_Vase_CombatChallenge_C`) must be broken before the challenge can begin. Counter widget: `UI/HUD/Challenges/UI_BP_VaseCounter`.
- `BP_WaveSpawner_C`: `CurrentWave`, `TotalWaves`, `EnemiesInWave`, `EnemiesStillAlive`, `IsFinalWave`, `TotalEnemiesKilled`.

## Hot spots
- Ancient magic trace: `AncientMagicHotSpot` (hpp 8808): `bInsideOuterRadius`, `bInsideInnerRadius`, `bInsideHotSpotRadius`, `bHotSpotActive`; function `UpdateOuterRadius(AngleRatio, DistanceRatio)`, implemented in `Gameplay/AncientMagic/Blueprints/BP_AncientMagicHotSpot`: a ready direction and distance signal.
- Field guide: `FieldGuideHotSpot` (hpp 12002): `bPageCollected`, `IsRevealed`, `bInsideOuterRadius`, `bInsideHotSpotRadius`; events `EnteredOuterRadius`, `ExitedOuterRadius`, `EnteredHotSpotRadius`, `PageCollected`.

## Ladders, slides, crawl spaces
- `Ladder` (hpp 12916), Blueprint `BP_Ladder_C`: no cognition component. `bPlayerClimbingEnabled`, `bPlayerMountTopEnabled`, `CanPlayerClimbLadder()`, `GetLadderTopZ()`, `GetLadderBottomZ()`.
- `BP_ButtSlide_C`: slides. `BP_NavCrawl_C`: a low passage, `SpeedMode`; enter and leave by `ReceiveActorBeginOverlap` / `ReceiveActorEndOverlap`.

## Dangers
- `BP_KillPawn_C`: death volume (`KillOnlyAI` true means harmless for the player).
- `BP_ResetTrigger_C`: puts the player back or hurts. `Reset`, `KillPlayer`, `Damage`, `ChipDamage`, `ResetLOC`. Broadcasts PlayerReset @4387.
- Their position can be used for a warning tone near pits. Many are large flat boxes below the floor, so warn by the bounds and not by the centre.
- `BP_MagicBarrier_C`: blocks flying (`BroomMount`, `BroomDismount`).

## Torches
- `Torch` (hpp 16478), `TorchComponent` (hpp 46221): `bIsLit`, `bTargetable`, `bStartLit`. Thousands are plain lamps. Only those with `Switch Target` filled (BP_Torch) matter for puzzles.

## Interaction folder (props to play with)
- 21 Blueprints extend `SimpleInteractObject` (hpp 15503), the rest are their children: cakes, candy, cups, apple bowls, globes, armillary spheres, toilets, sinks, piano, phonograph, fireplaces, display cases, skeleton dog, shrubs, spittoon, anvil, grindstone, axe stump, honking daffodils, stone skipping, Zonko's jokes.
- None has a name or an action in its own defaults, so a list shows "Interact" or nothing. A name can only come from the class name.
- Function to hook for "used": `SimpleInteractObject:InteractionInitiated` or the child Blueprint's own.
- They give no reward: put them last or behind an option.

## Mission objects
- Pattern: hidden or unregistered until the mission step, then `RegisterForSense`; after use `UnregisterFromSense`. The registration test is therefore also the test "is this part of the task now".
- `BP_HER_Clues_C`: `ObjectName` (text), `MissionName`, `RequiredStep`, `NumberOfCluesNeeded`.
- `ObjectName` is a text field on many of them: BP_COM_01_Tentacula, BP_COM_22_Tentacula, BP_EVC_CurseObject1..3, BP_EVC_MagicalWell, BP_EVC_MarredPortrait, BP_EVC_Overlook_Station, BP_FGM_BirdBath, BP_OLI_HandBell, BP_ROT_OwlPellets, BP_TTR_Coffin, BP_TV_01_TalkingWell. It is often the better name.
- `BP_FGM_01_StatuePerch_C` and `BP_FIG_02_StatuePerch_C`: `LeftStatuePlaced`, `MiddleStatuePlaced`, `RightStatuePlaced`.
- `BP_LFM_RevelioRock_C`: `bHasBeenRevealed`, `Interact Prompt`.
- `BP_EVC_TriptychStation_C`: `CenterRevealed?`, `RightRevealed?`.
- `BP_BeastCages_C`: `Open`, `LockLevel`, `Creature`.
- `MissionEntryPoint` (hpp 13375): `m_missionID`.

## Odd texts that must not be spoken
- "NOT_SET" (corpses), "INTERAC STATION" (one-eyed witch, a camp gate), "action_place" with action WhisperPassword (EVC objects, bird bath), "Container", "Reveal", "Turn Crank" and "Use" / "Recall" (raw English, the last ones are understandable).
- The corpse sets callout type 0 itself (nothing but the key is shown). The others leave `CalloutType` at the native default, which the dump does not show, and some may replace the text at run time with `ChangeInformation` (they hold an `ObjectName`). Read `CalloutType` on the live component before trusting `TargetText`.

## Stations
- `BP_Station_C` extends `Station` (hpp 16303) with `StationComponent` (hpp 45499). Sense Station, no TargetText. 605 files; nearly all are poses for people of the crowd.
- `StationComponent.InteractionText` is an ECalloutActions value. In the files: Interact 111 times, Sit 9, Sleep 8, Use 4 (Hogwarts bulletin board), LightTorch 1, ReadMail 1 (BP_OwlStation), NOT_SET 8 (house elf).
- Useful for the player: beds (Sleep), owl post, bulletin boards, chairs (Sit). The rest is noise in a list.
- Other fields: `m_IsActive`, `IsVisible`, `EavesdropStation`, `PIP`.

## ToolSet
- 549 files, nearly all spell effects, projectiles and tool records. Little that belongs to objects.
- `BP_RevelioSpell` @555 sends the Hermes event "AffectedByRevelio" to each target.

## Data
- `Data/ObjectArchitect`: 150 files (AbilityBranching, DynamicBranching, CharacterDefinitions, CreatureAudio, VFX): animation choice data, no object states.
- `Data/ActorMeshStates` does not exist in this dump.
- Database: `LockDefinition` 4757 rows (LockID, type), `WorldObjectDefinition` 156 ids, `BeaconDefinition` 21 names. No display names.

## Beacons
- `BeaconInfo` (hpp 24669): `BeaconType`, `BeaconSubType`, `BeaconLocName`, `BeaconState`, `ParentActor`, `BeaconWorldPosition`.
- EBeaconState: 5 INCOMPLETE, 6 LOCKED, 7 UNLOCKED, 8 FAST_TRAVEL_LOCKED, 9 FAST_TRAVEL_UNLOCKED, 11 COMPLETED, 12 MISSION_LEVEL_NOT_ENOUGH, 13 VENDOR_ACTIVE, 14 VENDOR_INACTIVE.

## Other state sources
- `ObjectStateManager:GetObjectStateInfo(actor)` gives `ObjectStateInfo` (hpp 37434): IsLocked, IsUsable, IsTargetable, IsBroken, IsRepairable, IsOnFire, IsHidden, IsRevelioResource. Null for actors without state: test before any call, a call on null crashes.
- `InteractiveObjectComponent` (hpp 32532): `GetState()` with EInteractiveState (2 Locked, 3 Unlocked, 4 Open, 5 Closed, 19 Destroyed, 33 Unsolved, 34 Solved, 35 Harvested).

## Smaller findings
- Beacon state is not spoken for proximity beacons; "completed" and "locked" would save useless walks.
- `BP_LootDrop_Container_C` has no name: say "loot" with its own sound; a light pillar appears after 3 seconds for sighted players.
- `BP_PuzzleHint_C` plays spoken hints by itself after a delay while the player stands in its volume; nothing to add.
- `UnlockSound`, `UnlockFailSound`, `BumpedIntoLockSound` exist on locks: the game itself gives sound for locks.
- Hogwarts password doors need Action_WhisperPassword or their house entrance classes; both are in the prompt.
- Elevator, lift and cart arrival are candidates for a short "arrived" message.

## What was read and what was not
- Read as condensed code (variables, events, state changes): Blueprints of all dungeon groups, Universal, Hogwarts, Classroom, Traps, Triggers, Overland (those with logic), all MissionObjects, all BP files of Interaction, station base, beds, secret doors, boards, mission stations.
- Read in detail: the prompt widget, chests, containers, clock tower door, Accio and magic switches, parts of Summoner's Court, music, brazier and chess puzzles.
- Only searched by pattern: the crowd stations, ToolSet spells, breakables, markers, population files, Copper missions, Evil, Azkaban, bandit camps, ObjectArchitect.
- Placed objects in the levels were not in the area: how many of each exist, and what their instance fields hold, is unknown.
