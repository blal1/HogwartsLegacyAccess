# Dungeons, treasure vaults, trials and world places

Reference for coding. Source: the extracted Blueprints and headers (read only).
Paths are relative to Phoenix/Content, without .txt. "pos N" is the bytecode position in the ubergraph of that class.
"Header" means headers/Phoenix.hpp unless said otherwise. Nothing here was tested in the running game.
"Unverified" marks what only the game can show.

## 1. How puzzle parts are wired

- Almost every part implements the interface BPI_Switch_C: `SwitchOn(SwitchActor)` and `SwitchOff(SwitchActor)`.
- The part that is solved calls SwitchOn on every actor of one of its arrays: `Target`, `Targets`, `SwitchTargets`, or `TagetBPs` (spelled like this in BP_MagicTrigger_C).
- Doors count these calls in `Counter` against `#ofSwitches` (field name starts with #: use `door["#ofSwitches"]` in Lua).
- So "2 of 3 switches on" can be read from any door, and "what does this switch open" from the arrays of the switch.
- The arrays can hold null actors: check validity before any call.
- Spells arrive in `OnHitBySpell(SpellTool, Instigator, SpellToolRecord, SpellType, Hit)`. SpellType is a name: Accio, Depulso, DepulsoMaxima, Expulso, Stupefy, Incendio, IncendioMaxima, Glacius, Revelio, Reparo, Wingardium, Confringo, Oppugno, Flipendo.
- Saved puzzle state: `StatsManager:ReadStat(name)` with the `Stat` / `Save Stat` / `SaveStat` field of the part.

## 2. The game's own list of usable things (high contrast)

- Header AccessibilitySettings.hpp, class `APerWorldAccessibilitySettings`.
- Functions: `AddActorToHighContrastGameplayBucket(Actor, Bucket)`, `RemoveActorFromHighContrastGameplayBucket(Actor, Bucket)`, `RemoveActorFromHighContrastGameplayBuckets(Actor)`, `AddPrimitiveToHighContrastGameplayBucket(Primitive, Bucket)`, `RemovePrimitiveFromHighContrastGameplayBuckets(Primitive)`, `ActorIsInHighContrastGameplayBucket(Actor, Bucket, out bFound)`.
- Buckets: Player 0, Companion 1, FriendlyNPC 2, EnemyNPC 3, Item 4, Creature 5, Mount 6.
- 71 Blueprint calls, 67 of them with bucket 4. They run in BeginPlay without asking for the option, and the actor is removed when it is used or solved.
- Use: hook Add and Remove as native UFunctions and keep a set of addresses; an actor in the set is still usable. Or ask ActorIsInHighContrastGameplayBucket for a known class.
- Unverified: whether hooks catch calls made while a level loads (some BeginPlay may run before the mod starts), and whether the lists fill when the high contrast option is off.
- Classes that register with bucket 4: BP_AccioSwitch, BP_AccioRing, BP_AccioPuzzleRing, BP_Rune, BP_MagicSwitch, BP_DepulsoDoor, BP_BreakableDoor, BP_BoneCluster, BP_BoneContainer, BP_WindSpinner, BP_Moth, BP_MothSpinner2, BP_Ladder, BP_HauntedLantern2, BP_HauntedSwitch, BP_HauntedBox, BP_GM_Boiler (its burner), BP_GM_GoblinCrank, BP_GM_GoblinGrate, BP_GM_PressureReleaseHandle, BP_Portcullis_Base, BP_HST01_Portcullis_AccioRing, BP_HST01_Portcullis_Spinner, BP_COM03_LeviosaScaffold_01, BP_Reparo_Leviosa_Platform, BP_CavDun10_HiddenWall_A, BP_Disillusionment_Door, BP_FlyingKeySplineFollower, BP_HW_FlyingKey_Cabinet, BP_Vault_Castle_Door_StairsRepair, BP_FieldGuidePage, BP_CrokinoleBall, BP_Guardian_Leviosa_Statue, BP_Brazier_Incendio_Dragon, BP_Moonstone_L/M/S, BP_SNY_Chest, house entrances, BP_FastTravel_Brazier, BP_FastTravel_PillarPlaque, BP_MessGroup2 to 4, BP_Swing_Open_Gate_GobTempCamp, BP_FIG01_ReparoObstacleTemp and some race and mission props.
- Bucket 3: BP_DevilsSnareAmbient_Base, BP_DevilsSnareAmbient_Mound.

## 3. Falling, edges, water, ladders

### Edges on foot (native state on the player)
- Class `ABiped_Player` (header 9327): `EdgeState`, `EdgeLocation`, `EdgeNormal`, `EdgeDistanceToGround`, `EdgeDistanceFromEdge`, `EdgeImpulse` (header 9356-9361).
- Enum EEdgeState (Phoenix_enums.hpp 1864): None 0, FirmlyOnGround 1, EdgeBlocked 2, SlightlyOverEdge 3, FullyPastEdge 4, MovingBackToEdge 5.
- Pawn/Player/DA_BipedPlayer_TraversalSettings, DropDownSettings: MinTeeterOnEdgeHeight 400, TeeterEdgeDistance 10 (cm). So the game itself reports an edge late, at about 10 cm, and only teeters over 4 m drops.
- Unverified: how often the fields are refreshed, and whether they are valid while moving fast. EdgeDistanceFromEdge may stay stale when EdgeState is 0.
- For an earlier warning: trace down from points 1 m and 2 m ahead of the player along GetLastMovementInputVector (or facing). flight.lua `trace` already calls KismetSystemLibrary:LineTraceSingle with success, the same call can be used. No hit within 1.5 m below the feet means a drop; the hit distance gives the depth.
- `ABiped_Character` has `LastGroundHeight`, `bIgnoreFallDamage` (header 9225-9227), and the function `IsCurrentLedgeAnOverhang`. `CharacterMovementComponent:IsFalling()` is in the engine.
- `UBiped_MovementComponent.bEnableStickyLedges` and `MaxSpeedForStickyLedges` (header 24928): a native help that holds the player at edges at low speed. Reading is safe. Writing it would change play; decide first. bCanWalkOffLedges (Engine.hpp 10322) is a bit field.
- `RecordSafeLocation()`, `GetLastSafeLocation()` on ABiped_Player: where the game puts the player back.

### Volumes that put the player back or kill
- Gameplay/Blueprints/Triggers/BP_ResetTrigger_C: box under pits. Fields Reset, ResetDelay 1.0, CameraFadeOnReset, ResetLOC (TargetPoint, can be null), Damage, ChipDamage (damage over time), KillPlayer, KillDelay, ActorsToReset; delegate `PlayerReset` (pos 4387). Function "Kill Player Cue".
- Order: overlap at 5038, damage, fade to black at 1664, teleport, fade in at 3661, PlayerReset.
- Triggers/BP_KillPawn_C (KillOnlyAI), Sanctum_Dungeon/BP_RepositoryKillVolume_C, engine KillZVolume.
- Vaults: BP_CrumbleTeleport_C (invisible path, section 5).
- A blind player sees none of these fades. Say "fell, put back" on PlayerReset. The delegate itself cannot be hooked simply; hook the ubergraph `BP_ResetTrigger_C:ExecuteUbergraph_BP_ResetTrigger` only when loaded, or detect a jump of the player position of more than 5 m in one tick with no loading screen.
- Triggers/BP_FallingDebris_C: rocks fall when the player enters; only show, no damage in the shown code.
- Triggers/BP_ChessTileWhite_C is not here: see haunted shop.

### Water
- `ABiped_Player:IsSwimming()` (header 9606). `AWaterVolumeBase` has WaterBox and WaterHeight (header 17318).
- Triggers/BP_WorldTeleport_Swimming_C: dive spots to underwater vaults. CognitionStimuliSource, StartActivated, "Teleport Destination", "Location ID (Destination)". Uses UIManager FadeIn/FadeOut. For underwater vaults it sends Hermes "EnterTent" with "Vault_Underwater_B_J_Nav", and "ExitTent" on the way out.

### Ladders
- Class `ALadder` (header 12916): bPlayerClimbingEnabled, bPlayerMountTopEnabled, GetLadderTopZ, GetLadderBottomZ, GetLadderHeight. Blueprint: Universal/BP_Ladder_C.
- On the ladder: EFullBodyState ClimbingLadder 11. Progress = (player Z - bottom) / height.
- "Mount from top" happens at the upper end: say "ladder down" or "ladder up" from the player Z.

## 4. Built-in puzzle hints

- Gameplay/Blueprints/Universal/BP_PuzzleHint_C and BP_PuzzleHint_NoAutoActivation_C.
- Fields: Hints (array of DialogueConversationReference with EventID), HintDelays (15, 45, 60 s), HintLevel, IsInside, VOCharacter, "Use Look At", "Look at Actor", LookAtCamHintLevel.
- Events: StartHint, HintCheck, KillHint, RepeatLastHint, SwitchOn, SwitchOff.
- Destroyed at BeginPlay when PhoenixGameSettings:GetShowTutorialElements() is false (pos 2027-2042). The player should keep tutorials on.
- "Look at Actor" is the thing the hint is about: a ready guide target, when it is set. It can be null.
- The hint is spoken by a voice (own or companion). Subtitles are already read by the mod if subtitles are on.
- The EventIDs are set in the level instances, which are not in the copy, so their texts could not be checked.

## 5. Treasure vaults

### What kind of vault
- Actor Gameplay/Vaults/Blueprints/BP_OL_Vault_C, field `Vault List` (enum E_AVA_OL_VaultList). Read the name with KismetNodeHelperLibrary:GetEnumeratorUserFriendlyName(enum, value); the name carries puzzle and spells. The byte value is the order in the enum, not the number in NewEnumeratorN: always use the name.
- The same names are the row names of PhoenixGameData.sqlite, table VaultLocations (113 rows with XPos, YPos, ZPos), for example "Vault_CairnB_Stack1-Wingardium_HN_AO_F". This gives the kind by position even when the actor is not loaded.
- Kinds and what to explain:
  - Stack1 to 3, Wingardium: put the cube with a symbol on the base with the same symbol, turned the same way.
  - SwitchGrid1, 2, Accio: pull only the blocks that carry the symbol.
  - Trigger1, 2, Levioso Incendio Glacius Wingardium: put a cube on the plate and cast the spell of the plate.
  - Torch, Incendio Glacius: light or put out the turning braziers.
  - Floor1, 2, Wingardium Accio.
  - RockShift1, Depulso: turn the spinner to move the rock arch.
  - Bone, Accio Wingardium Levioso: gather bones to build a bridge.
  - Chess1, 2, Transfiguration Wingardium: change an object to the missing chess piece and put it on the board.
  - HiddenDoor1 to 3, Incendio Glacius (CastleC): statue with a brazier turns the wall.
  - TrickWall1, Revelio (CastleD): a wall that turns.
  - Arch1, 2, no spell (CastleD): something appears when seen through the arch.
  - Sequence, no spell (CastleE, CaveD): follow a whirl of leaves from place to place.
  - Vortex, Stupefy (CaveB): hit each stone that flies in a circle.
  - UnderwaterB Footstep and others: invisible path, Revelio shows it.
- Entrance kind, field `DoorName` of BP_OL_Vault_C: NoDoor, CairnAccio, CairnCrawl, CairnDepulso, CairnDepulsoSpinner, CairnMPGlacius, CairnMPIncendio, CairnMPLeviosa, CastleAlohamoraL1 to L3, CastleMPGlacius, CastleMPIncendio, CastleMPLeviosa, CaveBombarda, CaveCrawl, CaveDevilsSnare, CaveSpiderWebs, CaveStupefy, GoblinAlohamoraL1, GoblinBombarda, GoblinCrawl, GoblinDisallusionment. "MP" is a magic plate (BP_MagicTrigger_C) with that spell. Bombarda doors need a strong blast; Crawl means a low passage.
- Entering: BP_OL_Vault_AvatarApproaching sends AcknowledgementManager:UpdateMiscStatStatic("PlayerApproachingLocation" / "PlayerEnteredRegionSub", "Vault").
- Reward marker: the `Beacon` field (BP_OL_Chest_VP_Marker_C) on most vault puzzles; a chest is BP_M_Container_C.

### Puzzle classes (Gameplay/Vaults/Blueprints)
- BP_StackKey_C (cube): Lock, Busy, Moveable, ErodedSymbol, Beacon. BP_StackLock_C (base): On, Full, Key, Target.
  - When the cube enters the box it is turned to the nearest quarter turn. It counts only when its turn matches the lock within 15 degrees (pos 189-281). Taken away: On = false.
  - Full true and On false means "it lies there, turned wrongly": say so. Difference = cube yaw minus lock yaw, rounded to 90.
- BP_SwitchGrid_Puzzle_C: Switches, SwitchSolution, SwitchError (arrays of BP_AccioSwitch_C, 175 cm apart), Solution, SolutionCount, GridX, GridY, Randomize.
  - Right one: SolutionCount grows, at Solution length the target opens. Wrong one: all go back (ForceOff), SolutionCount 0, FailedEvent.
  - Which blocks are right is shown by a symbol on them. Speaking "with symbol / without symbol" gives exactly what a sighted player sees: BP_AccioSwitch_C.CorrectSwitch or membership in SwitchSolution.
  - `Solved` is read at 3457 but never set in the code read: do not rely on it.
- BP_PathPuzzle_C (UnderwaterB): active, Spline, Locations (transforms every "Step Distance" 100 cm), KillDistance 300, "Puzzle Number".
  - Revelio while active shows footsteps one after the other (BP_FootfallManager_C, BP_Footfall_C).
  - ReceiveTick 3388-3804: farther than 300 cm from the path calls BP_CrumbleTeleport_C: the body crumbles and the player is put back.
  - Solved is saved in the stats OL_Vault_UnderwaterB_Puzzle1 to 4.
  - The same idea without the kill: HauntedShop/BP_GhostSteps_C (active, Locations, delegate Cleared).
- BP_FloatingTorch_Puzzle_C: TorchBP (array of BP_Torch_C), AllLitTarget, AllOffTarget, LitCheckFail. State of a brazier: BP_Torch_C.bIsLit; delegates OnLit, OnExtinguished. If AllLitTarget is not empty, all must burn; if AllOffTarget is not empty, all must be out.
- BP_SequenceTreasure_C: Locations, CurrentIndex, Sphere radius 200, Chest. Go to Locations[CurrentIndex] each time (Lua arrays from UE4SS start at 1: index + 1). The game has its own sound, puzzle_sequencevault_leaftornado_lp.
- BP_TreasureArch_C: TargetCircleCount, CurrentCircleCount, LineOfSight, HiddenItem, PlayerInGate, UseChest, Sphere 1500. The player passes through the arch (PassOverlap) the needed number of times, or looks through it.
- BP_Vortex_C: PuzzleStones (BP_S_PuzzleStone_C), Phys (still flying), Target, Sphere 1500. A stone needs a hit of more than 40 damage.
- BP_DropChest_C: Counter, `#ofSwitches`; then the chest drops.
- BP_RockShift_C: moves with the spinner; the parts settle only while the player is more than 300 cm away.
- Doors: BP_Vault_Door_Bombarda_C, BP_Vault_Door_DepulsoTrigger_C.

## 6. Cairn, castle and cavern dungeon parts

(Gameplay/Blueprints/Cairn_Dungeon unless another folder is named.)
- BP_AccioSwitch_C: Activated, Busy, LockSwitch, SwitchDisabled, Timed, WaitTime, CorrectSwitch, Targets; delegates SwitchedOn, SwitchedOff. Accio turns it on, Depulso off unless Timed or LockSwitch. There is another class of the same name in Environment/Sanctuary/Biome_Tundra with the field `Activate` instead of Activated.
- BP_CairnRuneDoor_C: Counter, `#ofSwitches`, Lock, IsOpen, Target, Beacon. BP_MagicDoor_C: Counter, `#ofSwitches`, Ready.
- BP_DepulsoDoor_C: DoorOpen, delegate DepulsoDoorOpened. Accio, Depulso and Expulso open it; the basic cast only shakes it.
- BP_BreakableDoor_C: Count (hits), "Save Stat"; Confringo, Depulso, DepulsoMaxima, Expulso; second hit breaks (pos 1362).
- BP_HangingObject_C: IsBroken, SwitchTargets, HangingObject (child BP_HangingPlatform_C). Confringo, Depulso, damage or Descendo cut it. It falls on BP_BreakableFloorGrate_C (GrateBroken): the way is then down.
- BP_MultiSwitch_C: AccioSwitches, Counter, "Combination Length".
- BP_WindSpinner_C: Depulso turns it. RotationProgress 0 to 1, HitCount, ForceRequired 6, Frozen, Lock, StandingSwitch, ControlledObjects. Arresto Momentum holds it for ArrestoDuration 5 s; otherwise it turns back.
- BP_MothSpinner2_C: needs a moth in MothTarget (Occupied) and bOk2Hit true. Depulso turns it for SpinTimeDuration 4.025 s, then PauseTime, then it goes back. Fields bSpinnerSuccess, SpinnerFinished, Frozen, ControlledObjects. The way it opens is open only for this time.
- BP_MothDoor2_C: Counter of 3, MothTargets, IsOpen; delegates MothJoined, MothLeft, OpenMothDoor. BP_MothTarget_C.Occupied. BP_Moth_C follows only within MaxDistanceCheck 1500 cm with Lumos.
- BP_BoneContainer_C: Accio pulls it out; "ContainsBones?", Opened. BP_BoneCluster_C: Accio or Wingardium; BonesBusy, BonesLocked. BP_BoneClusterTarget_C: "Bone count" against length of PointCloud, Assembled, BridgeComplete; trigger DissalowZone: nothing is built while the player stands there. BP_BoneDoor_C: DoorOpen.
- Universal/BP_MagicTrigger_C (plate): `Spell` is E_SpellType: Glacius 0, Incendio 1, Aguamenti 2, Levioso 3. ClearCheck, Opening, AltFire, InTrigger, TagetBPs. Opening true = pressed and accepted. Glacius check at 5561, spell name compared at 5515.
- Universal/BP_ControlledObjects_C (moving platform, lift, bridge, wall): TimeStamp, "Current Move Value" 0 to 1, "Auto Oscillate", MoveSpeed, `#ofSwitches`, Counter, "Attached Actors", StartingTransform, TargetLocation; delegates ControlledObjectActivated, MovementFinished; events BeginOscillation, Move, Reverse.
- Universal/BP_Rune_C: Cleared, Locked, Time 6, AdjustedTime (difficulty: x2, x1.2 or 2.0 fixed), RuneTimer (timeline). Any spell except Reparo and Revelio counts (pos 4767-4927). Delegates RuneShot, RuneReset, RuneCheck, RuneLockCheck. All must be hit in time; Locked true = solved for good.
- Universal/BP_Totem_C (arena start): VasesToBreak, VasesDestroyedCounter, "VasesNeeded ToBreak". BP_WaveSpawner_C: Waves, CurrentWaveStruct, UseWaveUI.
- Universal/BP_BarrelPuzzle_C: pull by the ring (AccioRing) with Accio, push with Depulso; MaxTravel 300, SolutionDistance 200, InBox.
- Universal/Chess: BP_ChessSlot_C (Key = accepted pieces, In = pieces there, Open, Target), BP_ChessPiece_C (Type, Slot, CurrentClosest), BP_ChessLock_C (Count, NoOfSwitches, delegate ChessPuzzleSolved, "Save Stat").
  - E_ChessType bytes: WhitePawn 0, BlackPawn 1, WhiteKnight 2, BlackKnight 3, WhiteBishop 4, BlackBishop 5, WhiteRook 6, BlackRook 7, WhiteQueen 8, BlackQueen 9, then the kings 10 and 11.
  - The piece needed is seen on the board by its absence. Naming the pieces already on the board is fair; naming Key is the answer.
- Traps/BP_StatueHiddenDoor_C: turning wall with statue. Link (partner), Rotating, Busy, bTorchAttached, TorchRef. Lighting or putting out its brazier turns it (TorchRef_OnLit 9525, OnExtinguished 9530). When the player stands on it, it carries the player to the other side: position and view jump, view target changes, input is held.
- Traps/BP_TrickWall_C: Open, Opened, Trap, OneWay, UseSwitch, LeaveOpen, "Save Stat", delegate TrickWallOpened. The player is pulled through and stumbles.
- Traps/BP_MagicJailDoor_C: Count, `#OfSwitches` (capital O here), StayOpen, BP_OnOffState.IsOn. It has no Fail sound of its own in the code read.
- Castle_Dungeon/BP_OneWayDoor_C (Stat, opens from one side when the beam breaks), BP_MagicGate_C (Action_Open), BP_ObjectMoveVolume_C (platforms move with the way the player walks: CurrentValue 0 to 1, Retractable).
- Overland/BP_MusicPuzzle_C (bells, mission COM_38): Song (notes in order), NotesPlayed, PossibleNotes, bSongPlaying, delegate SongComplete, OnBellRung. Fully audible, but the order is written on a page: section smaller findings.
- Overland/BP_RevealEntryStairs_C: stairs appear after a mission step.

## 7. Trials of the Keepers

### Conjured archway (portal between two versions of the room)
- Gameplay/Blueprints/Sanctum_Dungeon/BP_AncientGAte (class BP_AncientGate_C, parent AAncientGate, header 8780).
- Two sets of things: RedTarget and BlueTarget. IsRed says in which version the player is. Delegate OnRedChanged; function `Set Is Red`. isOn = the portal is open. Current, PassThroughCheck, InGateArray.
- An object has the tag Red or Blue (ActorHasTag). Crossing the plane of `Box` turns IsRed over (17651), then SetAllCollisions.
- Only things of the version the player is in can be touched; the others have no collision and are taken out of the perception system (SetCollision 541-1446). But their actor stays and is not bHidden, so the mod's list (all CognitionStimuliSourceComponent) can still name things that are not there.
- Rule for the list: for each open or used gate, an actor in RedTarget counts only when IsRed, an actor in BlueTarget only when not IsRed. Which side is "true at start": DEF IsRed = true, and BlueTarget is hidden at first (2433). Unverified in the game: test at the first gate of the first trial.
- Enemies behind the gate come awake with ResumeEnemies (10769).
- Opened by the hot spot: Gameplay/AncientMagic/BP_AncientMagicHotSpot (parent AAncientMagicHotSpot, header 8808): bInsideOuterRadius, bInsideInnerRadius, bInsideHotSpotRadius, bHotSpotActive, OnCompletedDelagate. CalloutAction Action_Investigate. The interact turns the gate on through its SwitchTarget.
- For the player: gate name, direction and metres to the plane, "open" or "closed", and a clear sound when crossing.
- BP_AncientGateRotator_C: Gate, ROT, Attach: the archway stands on a turning base; its yaw decides where the player comes out. Say gate facing again after a turn.
- BP_AncientGate_EntangledObject_C: Parent and Child, one object seen in both versions; moving one moves the other.

### Doors, runes and platforms
- BP_SanctumDoor_C: Counter, `#ofSwitches`, IsOpen, UseRunes, GateAOpen, GateBOpen, GateCOpen, SwitchTargets; delegates "Door Activated", DoorOpened, PuzzleSolved.
- BP_MagicSwitch_C (large crystal, basic cast): Flip, Master, Targets; delegates Hit, Fire, FlipOn, FlipOff.
- BP_FloatingPlatform_C: PlayerOn, Pulling, Ready, Rings, Target, MaxVelocity. Stand on it and cast Accio on a ring of the anchor BP_FloatingPlatformAnchor_C (Ring). It flies to it. Say start, direction, and "arrived" when Pulling goes false.
- BP_SlideStairs_C, BP_SlideActors_C: steps form while the player walks: On, Speed, TargetSwitch. The way exists only under the player: do not warn about the drop ahead while On.
- BP_RaiseActors_C and HauntedShop/BP_AssembleFloor_C: floor parts rise when the player enters; Raising, Counter, `#ofSwitches`, UseHealthCheck, delegates ActorsRaising, ActorsLowering.
- BP_Falling_Bridge_BOH_C: falls when touched or hit, delegate BridgeFell.
- BP_SanctumPortKey_C (Action_Interact, "Use"): moves the player to Target; BP_SanctumPortKey_Pedestal_C ("Recall", ChildAttached).
- BP_IceWallDoor_C: way out (TargetText FT_HW_Haven = "The Map Chamber", Action_Enter).
- BP_PensieveRoomShift_C: a corridor that moves the player to another room without a loading screen (InRoom, ExitRoom overlaps): position jumps.
- Stone guardians: BP_TombProtectorStatue_C: Stone (still a statue), UseTrigger, TriggerDelay, SpawnType, Enemy, Unbreakable; delegates ProtectorAwake, Destroyed. Before waking SetTargetable(false). The enemy inside exists already as TombProtector.ChildActor: do not announce it as an enemy while its ObjectStateInfo is not targetable.
- Bridges in the first cavern: Environment/Sanctum_Dungeon/Blueprints/BP_BridgeStage1 to 3 and BP_SanctumCavern_BridgeActivationController: scenes that build the bridge; controls are held.
- Water room: BP_AnteChamberFlow_C: water rises about 40 s, moves held, no danger. PlayerWalkLock, BubbleHasBeenRemoved.
- Boss: BP_GauntletManager_C with BP_BossFightControlPoint; BP_SpikeOppugnable_C are pieces that can be thrown back with ancient magic throw (spell name Oppugno; SetSpecialTargetPerceptionActive).
- Pensieve: Environment/Hogwarts/Blueprints/BP_Pensieve_C, TargetText set by mission: SanBakarsMemories, NiamhFitzgeraldMemories, CharlesRookwoodsMemories, PercivalRackhamsMemories, Memory. Already named by the mod through TargetText.

## 8. Goblin mines (Gameplay/Blueprints/GoblinMines)

- BP_GM_Boiler_C: burner (StaticTorch or InternalBurner) lit with Incendio or Confringo; delegate BoilerLit; Target gets SwitchOn; `Stat`. Glacius freezes it. BIsChainInterupted_01, _02, _05 with BP_GM_BoilerPipeBase_C.bIsBrokenLink: a broken pipe stops the steam: tell where the first broken pipe is.
- BP_GM_Elevator_C: bIsBoilerActivated (power), bAtInitPosition, bOnTheMove, bIsDoorOpen, PlayerInBox, TravelHeight. A person under it is killed (KillBox, 325).
- BP_GM_GoblinCrank_C: "Turn Crank", bHasPower, Turning. BP_GM_ElevatorLever_C: bIsActivated. BP_GoblinLift_C: isTop, inMotion, bNeedsSteam.
- BP_GM_PullPlatform_C: Accio on the ring moves it between Dock_A and Dock_B: bIsAtDockA, bIsMoving, bIsOnPullPlatform, Movable.
- BP_GM_PlayerCart_C: BiSaTTACHED (player sits), bCartOnTheMove, bGoingReverse, SplineLenght, DistanceOnSpline, CartSpeed; platforms BP_GM_PlayerCartPlatform_C. Pure ride: say start and end.
- BP_GM_WaterScaleDoor_C: SphereRight.CurrentWaterLevel must reach 50 plus or minus 1; BP_GM_WaterScaleSphere_C, each Aguamenti hit moves 1.666667. A mission door (Stat GT03CostalDoor_Unlocked), done by a companion in the story: unverified.
- BP_GM_SwitchPaddle_C (hit it: changes a track or a pump), BP_GM_PressureReleaseHandle_C (ValveOpen), BP_GM_GoblinGrate_C (any attack spell opens a crawl space), BP_CaveInEvent_C with two BP_GM_ExplosiveColumn_C (BreakCount).

## 9. Minding Your Own Business (HauntedShop)

- BP_HauntedLantern2_C (floating lantern, Accio or Wingardium): Locked, Attached, InWingardium.
- BP_HauntedSwitch_C (hand that holds the lantern): Active, SwitchActive, "Lock Lantern", ActiveLantern, Targets, Stat. The lantern snaps in within 300 cm (AttachSphere), goes out over 1200 cm. Firm hands keep the lantern, loose ones give it back.
- BP_HauntedShop_LanternDoor_C: RightDoorLit, LeftDoorLit, IsOpen. BP_BossDoor_C: LockAOpen, LockBOpen, DoorOpen, stat D_SNY_BossDoor.
- BP_ChessTileWhite_C (Environment/HauntedShop/Blueprints): floor of tiles, some break. NoTrap (safe), Broken, CanBeRevealed, Time 2 s, InstantBreak. Revelio or Accio shows the trap tiles for a moment (3186-3242). After a Revelio only, tell which of the tiles around are cracked: the same information, held longer.
- BP_LookAtTrigger_C: Active, TargetedActor, "Look Precision" 15 degrees, Triggered: something happens only when the player LOOKS at a point. A blind player may stand there for ever. BP_GhostTarget_C and BP_MovingMannequin_C change only when not looked at.
- BP_GhostSteps_C: invisible ghost steps, Revelio.
- BP_GhostDoor_C: slams, calls MapSubSystem:TriggerAccessibility(7, self) = door open or close.

## 10. Deathly Hallows and other mission places

- Environment/DeathlyHallows_Dungeon/Working/Blueprints/BP_DH_Item_C: ItemType Cloak, Stone or Wand; Action_Collect; taking it sends the Hermes event "DeathlyHallowsItemChosen". Actions: Pawn/Shared/StateTree/BTT_DeathlyHallows_Action (UseCloak, EquipStone, EquipWand).
- Sanctum_Dungeon/BP_DeathlyHallowsLevelWipe_C: Lock holds the player, Time 10 s, while the ink world changes.
- VFX_BP_DHL_InkDoor_C: StartVisible, Dissipate, Appear: ink walls that go away. BP_DH_Blocker_Toggle_C: BlockerToToggle.
- BP_DH_PTforDreamer_C: scripted enemies.
- FIG_07: BP_FIG_07_Tomb_PressurePlate_C needs the graphorn on the plate (step PresentGraphorn).
- DM: BP_DM_IsidoraPortal_C (book, Action_Use), BP_DM_ToastPedestal_C (needs Quest_FGM_SLY_Toast), BP_Guardian2Hang_C (Menu_Pickup).

## 11. Entrances and exits of dungeons

- Gameplay/Dungeons/Blueprints/BP_DungeonLOCs_C: DungeonName, DungeonNameList, WorldToLoad, InteractActor. BP_DungeonInteract_C: DungeonName, TargetText = row name, translated through the game text key.
- Game text keys: row name = title, row name + "_desc" = one sentence (24 dungeons at least). Examples: Cairn_Dungeon_2 = Tomb of Treachery, Castle_Dungeon_10 = Henrietta's Hideaway, Cairn_Dungeon_13_desc = An overgrown garden where Fwoopers tend to roost. Castle_Dungeon_10_desc speaks of traps. Not every dungeon has a _desc: check with Game.gameText.
- PhoenixGameData.sqlite, table DungeonEntrances: position, ReqSpell1 to 5, CompletionSpell1 to 5, Chest1 to 3. Filled for: Cairn_Dungeon_2 (Incendio, Revelio), _3 (Incendio), _5 (Depulso, Incendio), _8 (Levioso, Incendio, Reparo, Confringo, Accio), _13 (Accio), Castle_Dungeon_1 (Alohomora, Depulso, Revelio, Confringo, Accio), Castle_Dungeon_10 (Glacius, Incendio, ArrestoMomentum, Accio), Cavern_Dungeon_21 (Incendio), Pensieve_Tomb_1 (Accio), Pensieve_Tomb_2 (Accio, Wingardium). The column order Req / Completion was not separated here, and a Lua mod cannot read the database directly: put the list in a small table.
- Lock kinds: E_DungeonEntranceLockTypes: NoLock 0, MissionLock 1, StatLock 2, DatabaseLock 3, TimeOfDayLock 4, RequiresSwitchLock 5.
- Exit: Triggers/BP_WorldTeleport_C: IsActive, RequireSwitch, OneWay, LoadingToLevel, "This is a second _EXIT"; TargetText is set from the table only when the player is near (UpdateInteractText 653, 839-964). It registers with BeaconManager:RegisterDungeonExit(position, UID, false) (624): the exit exists as an actor with a position, a good "way out" target.
- Tents: BP_TentEntrance_C (IsEntrance, FastTravelManager:StartFastTravelUsingID). Walking speed is reduced near it.
- Hogwarts: BP_Hog_DungeonWall_C (IsOpen, PlayerInTrig), BP_RoomRequirementDoor_C (appears when near: IsDoorShown), BP_HeadMaster_Staircase_C (Action_WhisperPassword, GoingUp), BP_Portcullis_Base_C (open 6 to 20 o'clock: openTime, closeTime, isLocked, alohomoraLevelRequired), BP_Disillusionment_Door_C (LockDist 700, SuspectOnDist 1000, UnlockDist 1400, AwakeDist 1600; AnimBP.Locked, Awake, Suspect, Open).
- BP_HW_RevelioSlidingDoor_C with BP_DoorDepulsoButton_C (IsActive, Resets, ResetDelay): Depulso opens.
- BP_HST01_Portcullis_C: Accio ring and spinner lift a gate; ApexWaitTime 5 s; Arresto holds it.
- BP_OneEyedWitch_Elevator_COM07_C: broken shaft with a reset trigger until repaired (Fixed, AtTop, stat M_COM_07_Elevator).
- BP_Overland_WoodBridge_C: "Start Broken"; repair with Reparo (ObjectStateInfo:IsBroken). BP_PercivalDungeon_BridgeRepair_C: ReadyForRepair.
- BP_SpiralTrappedStairs_C: stairs to the girls' rooms turn to a slide for male characters: engaged, triggeredActor.

## 12. Sounds for the hard of hearing (a native event stream)

- `UMapSubSystem:TriggerAccessibility(Type, Actor)` (header 34446) and `UUIAccessibilityManager:TriggerAccessibilityEvent / EventEnter / EventLeave / EventDamage` (header 46820).
- EAccessibilityAudioCueEventType: INTERACT 0, FOOTSTEPS 1, SPELLCASTER 2, ALERT 3, BEAST_ROAR 4, DESTRUCTIBLE 5, RUNNING_WATER 6, DOOR_OPENCLOSE 7, SHOW_NEGATIVE_INTERACTIONS 8, BROOM 9, LOOT 10, BEAST_AWARE 11, HIT 12, AMBIENT_CONVERSATION 13, STEALTH_DETECTED 14, REVELIO_BELL 15.
- Only two calls from Blueprints; the rest is native and may bypass UFunction hooks. Test with a hook that only counts.

## 13. Places with little logic

- BanditCamps, BeastDens, Clusters, Hamlets: markers, encounter creators and props. "Bandit Camp Beacon Name" (for example MediumBanditCamp) is the only useful field. The map beacons already carry the names.
- BroomRaces: BP_RaceRing_C, BP_RaceEndGate_C on ARaceGate; each active ring is also beacon type 57, "Map_RaceGate". Already in flight.lua.

## 14. State of the mod in this area

- scan.lua lists owners of CognitionStimuliSourceComponent and the PARTS of puzzles.lua. An owner of class kind "place" with no TargetText and no known action gets an empty name, and `add` drops it. BP_Rune, BP_AccioRing, BP_BoneCluster, BP_MagicSwitch, BP_FloatingPlatform have such a component without text. BP_DepulsoDoor, BP_BreakableDoor, BP_WindSpinner, BP_StackKey, BP_StackLock, BP_MagicTrigger, BP_ChessSlot, BP_HangingObject, BP_Vortex have none at all.
- Result: in a trial or a vault Page Down finds the chest, but not the parts that open the way to it.
- An exit BP_WorldTeleport_C far away has TargetText from its construction; fine.
- Bug, ACTIONS list in scan.lua: it stops at Action_Wait (33). The enum ECalloutActions (headers/Cognition_enums.hpp) goes on: Action_Begin 34, Action_StealthTakedown 35, Action_Identify 36, Action_Inspect 37, Action_Equip 38, Action_Investigate 39, Action_Start 40, Action_Invoke 41, Action_PlaceToken 42, Action_Talk 43, Action_View 44, Action_Read 45, Action_Dive 46, Action_ViewPensieve 47. The names are text keys (Action_Investigate = Investigate, Action_ViewPensieve = View the Memory), except Action_Equip and Action_Invoke, which have no text; Action_PlaceToken has a plural pattern with {0} and must be avoided. A thing with one of these actions and no TargetText has no name and is dropped: the ancient magic hot spot that opens the portals is one (Action_Investigate, no TargetText in its Blueprint), the arena totem has Action_Start.
- Walls: walk.lua warns after a collision only. There is no warning for a drop.
- guide.lua leads in a straight line to a chosen thing: over a pit this leads into the pit.

## 15. Smaller findings

- Raw English: TargetText "Turn Crank", "Recall", "Use" have no key in the text table (loctext search), so Game.translate returns the English word. Give the mod its own words.
- "Stupefy" as a key gives "Basic Cast": right for "hit with the basic cast".
- Bells (BP_MusicPuzzle_C): NotesPlayed against Song length gives progress; after a wrong order the array starts again.
- Boiler with broken pipe: name the first BP_GM_BoilerPipeBase_C with bIsBrokenLink.
- Mine cart, elevators, room shift, turning statue: the player is moved without a key press. One sentence at start and end, and turn off the wall sound.
- One way doors and trick walls: say which side when IsOpen or Opened is false.
- BP_LookAtTrigger_C with Active true and the player inside the sphere for 5 s: offer TargetedActor as a guide target.
- Portcullis at school: say opening hours.
- Doors that slam in the haunted shop make sounds of their own; no need for speech.
- Dungeon map: table DEV_DungeonMinimaps only holds texture settings; there is no text about rooms.

## 16. Cannot be known without the game

- The values set per level instance (hint EventIDs, target arrays, which gate colour is first).
- If EdgeState is fresh every frame.
- If delegates such as RuneShot can be caught; reading Cleared or Locked twice a second is the safe way.
- Bodies of native functions.
- FindAllOf for many classes costs time: poll only classes seen in the current level, for example once after each load, then every few seconds.
