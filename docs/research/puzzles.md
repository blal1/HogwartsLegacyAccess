# Puzzles and minigames: how they work, and what the mod can use

Static reading of the unpacked code, nothing was run in the game. Paths are relative to `Phoenix/Content` of the copy
unless noted; "at N" is the code position inside `ExecuteUbergraph_...` of that file. `Phoenix.hpp:N` is a line of the C++ dump.
Items marked (test) can only be settled in the running game.
Difficulty order in the code: 0 Story, 1 Easy, 2 Medium, 3 Hard.

## 1. Merlin trials

Files: `Gameplay/SphinxPuzzles/Blueprints/*`. Native base `ASphinxPuzzle` (Phoenix.hpp:15825), Blueprint base `BP_SphinxPuzzle_Base_C`.

### Life of a trial
- Fields of the trial: `State` (EInteractiveState), `Gazebo` (BP_Merlin_Gazebo_C), `PlayerSphere` (radius 750), `AlreadyOpen`,
  `SpellRequiredForPuzzle`, `bHasAValidSpell`, `bHasAlreadyPlayedNoSpellLine`.
- `NotifyCurrentState(CurrentObjectState)` fills `State`. Values (Phoenix_enums.hpp:4104): 0 normal, 2 locked, 4 open, 30 failed,
  33 unsolved = the trial is running, 34 solved.
- `OpenGazebo(Delay, Solved)`: a fresh success sets state 34, finishes the beacon and, after Delay + 7 s, calls `Gazebo.SetCollected()`.
  A trial that was solved in an earlier session only gets state 34 and gazebo `bSolved = true`; `SetCollected` is NOT called.
- Gazebo `bMissionLock`: true until mission MRT_01 is done; no interaction before that.
- Gazebo `InteractionInitiated` (at 3267) counts `Mallowsweet_Byproduct` in the backpack; none left: text key `Merlin_NoMallowsweet`.
- Text keys: `SphinxSingular`, `SphinxPuzzle_desc`, `TUT_display_MerlinTrial_desc`.

### Mistake in the mod
`puzzles.lua` `poll()` uses gazebo `bCollected`, and PARTS uses gazebo `bSolved`.
- solved earlier: `bSolved` true, `bCollected` false -> the trial is explained again, although it is over;
- solved just now: `bCollected` true after a while, `bSolved` stays false (Start(Delay, false), gazebo at 2263) -> no "done" in the list.
Use the trial's own `State`: 34 = solved, 33 = running, anything else = not started. Only say "place mallowsweet" when it is not 33 or 34.

### The nine kinds
- **A, light** (`BP_Sphinx_Puzzle_A_Lumos_C`). Crystals: `bCompleted`. `BP_Sphinx_Puzzle_A_GlowBugs_C`: `bIsActive` (they follow the light),
  `bAttached`, `bComplete`, `StartLOC`, `RetreatDelay` 20 s, then they fly home. The actor position moves with them.
  Functions that can be hooked: `OnEnteredLight`, `OnExitedLight`, `EndMove`, `retreat`, `Success`.
  Manager: `NumCrystals`, `SolvedCrystals`. Useful speech: butterflies follow / butterflies lost, plus their sound.
- **B, braziers** (`BP_Sphinx_Puzzle_B_Brazier_C`, manager `Columns`; part `BP_Sphinx_Puzzle_B_Part_C`). Part: `bIsLit`, `bFailed`, `bDone`,
  `bMoving`, `MovementSpeed` (base 18 units/s), `Column`, `RetractLOC`, `ExtendLOC`. A lit column sinks. One column at the bottom before all are lit
  = failure, all go out and rise again after 1 s. Arresto Momentum slows them. Manager events: `Lit_Event`, `Fail_Event`, `Restart_Event`.
  Progress = number of `bIsLit`. Time left = (column height - `RetractLOC` height) / `MovementSpeed` (test the coordinate space).
- **C, platforms** (`BP_Sphinx_Puzzle_C_Platform_C`). Manager `ActivatedPlatforms`, `TotalPlatforms`, `bOnPlatform`; part `bActivated`, `bMounted`.
  Ground, swimming, flying or mounting resets everything (`DeactivateAllPlatforms`, `ResetFail`).
- **D, ball** (`BP_Sphinx_Puzzle_D_Ball_C`). `Boulder` (`bFinished`, `InitialTransform`), `Bowl.ChildActor`. The ball goes back to its start when it lies still
  for 30 s more than 800 units away from it, or touches a reset trigger (`Teleport`). Solved after 1 s in the bowl.
- **E, rocks** (`BP_Sphinx_Puzzle_E_RockStack_C`). `RockStacks`, `RockBases`, `NumSolved`, `Rocks`. Base: `NumLeft` (-1 = no rock yet, then 5 down to 0),
  `bSolved`, `bRocksSet`. Rock: `bSolved`, `bFlocking`, `bActivated`, `StackRef`. Moving one rock makes the rest of its group follow.
  Progress = `NumSolved` of the number of `RockBases`. (`BP_Sphinx_Puzzle_E_Stack` only partly read.)
- **H and I, stones** (`..._H_StupefyTarget_C`, `..._I_ConfringoTarget_C`). Manager `Stones`, `NumStones`, `DestroyedStones`. No flag on a stone:
  hook `BP_Sphinx_Puzzle_H_Part_C:Destroyed` / `BP_Sphinx_Puzzle_I_Part_C:Destroyed` and remember the address.
- **K, cubes** (`..._K_BlockMatch_C`). Manager `NumBlocks`, `SolvedBlocks`. Block: `bActive`, `bStarted`, `CurRot`, `InitRot`, `Block` (component),
  `NewSymbols`, function `RotateBlock90(HitLocation)`. A hit turns the cube a quarter turn; the point that is hit decides the axis
  (native `FlipendoPuzzle_GetRotationFromHitLocation`). Solved when the rounded rotation of the component equals that of the actor within 2 degrees
  (at 3384-3516 and 3695-4519); then `bActive` becomes false while `bStarted` is true: that is the "done" sign.
  The mod can state how many quarter turns are missing around which axis from these two rotations. Names of the symbols:
  `Structs/E_Flipendo_Block_Symbols.txt` (developer names, e.g. "Water Droplet").
- **L, statues** (`..._L_ReparoTrail_C`). Manager `Targets`, `NumTargets`, `CompletedTargets`, `ClosestIndex`. Part: `bActive` true = repaired.
  A repaired statue turns to point at the nearest broken one: that is the clue a blind player misses.
- Required spells in the code: B Incendio or Confringo, I Confringo or Expulso, K Flipendo.

### Where the trials are
`UMapSubSystem.OverlandSphinxPuzzleLocationList` (Phoenix.hpp:34404), and 95 rows in table `SphinxPuzzleLocations` of `data/PhoenixShipData.sqlite`.

## 2. Astronomy table

Files: `Gameplay/Telescope/BP_Telescope.txt`, `BP_Telescope_Camera.txt`, `DT_AstronomyMiniGame_Solutions.txt`.

- `BP_Telescope_C`: `Constellation` (E_AstronomyConstellations), `IsZZS`, `InMiniGame`, `AlreadySolved`, `TelescopeGame` (the camera actor, null outside the game),
  `UI_Widget`. Functions `InteractionInitiated`, `Solved_Event`, `Exit_Event`. `InMiniGame` is a cheap "is running" test.
- By day a hint appears on approach: key `Hint_Telescope_Day` (at 2890). Works only at night (rule `OnlyNight`).
- Table of the constellation names: `Gameplay/Knowledge/E_AstronomyConstellations.txt`; text key `CBC_Starchart_<Name>` exists for Pegasus.
- Camera actor `BP_Telescope_Camera_C`: `ExtraRot` (what the player sets), `FOV` (zoom), `SolutionEntry` (FOV, Rotator, MinFOV, MaxFOV, FOVTolerance 2,
  RotationTolerance 2.5), `MoveLimit` 30, `bSolveLerp` (solved, automatic end move), `bResettingRot`, `Autosolve_Timer`.
- Solving is checked after every change (`CheckSolved`, at 3670, native `UpdateAstronomyMiniGameSolve`). No confirm key.

### The three values, and their start
- Rotation = **Yaw** of `ExtraRot`. Direction = **Roll** (left-right) and **Pitch** (up-down) of `ExtraRot`. Do not mix them up.
- `StartingRotator` keeps Roll and Pitch of the solution and draws only Yaw, between 135 and 180 degrees left or right.
  **So the direction is already right when the table opens.** Only zoom and rotation have to be found, as long as the mouse is not moved.
- `ResetRot` sets only Yaw back to 0; it does not repair a direction that was moved.
- Zoom starts away from the solution: `StartingFOV`.
- Signs: zoom input is added to `FOV` (at 6579). W = -1 (smaller FOV, "Zoom In"), S = +1. Rotation is added to Yaw (at 2535): A = -1, D = +1.
  (DefaultInput.ini 777-782). So the side to press is known: `FOV > SolutionEntry.FOV` -> W; shortest way Yaw to solution Yaw positive -> D.
- Movement slows down near the solution (native Approach...Lerp, scales 0.33, 0.33, 0.5).
- The solution values are data the mod can use to sound "warmer" and which side; it should not set them.

### Help of the game
- Story difficulty: after 120 s (`Autosolve_Timer`), then every 240 s, a yes/no window `Popup_StoryModeSkip` offers to skip (at 9366-9945).
- `CHEAT_SolveMinigame` exists: never call it.
- Legends: `Legend_PointTelescope`, `Legend_RotateTelescope`, `Legend_TelescopeZoomIn`, `Legend_TelescopeZoomOut`.

## 3. Alohomora lock

File: `RiggedObjects/Environments/AlohomoraLock/BP_AlohomoraLock.txt`.

- The mod's fields are right: `CurrentOuterDegrees`, `DistanceToOuterWin`, the same with Inner, `MaxErrorToWin` 5, `PuzzleComplete`, `ExitingPuzzle`.
- Win: both rings within 5 degrees, both "pressed", for more than `HoldtimeForWin` = 2 s without a break (at 9980-10341; `LastUnsolvedTime` starts again at 13054).
- Gamepad: `LeftStickPressed` and `RightStickPressed`, so both sticks must stay pushed for these 2 s.
- **Keyboard: letting go is right.** A key press sets `Outer KB Pressed` / `Inner KB Pressed` (at 6148-6214). Letting go only sets the input to 0 (at 23754-23823);
  the pressed flags stay true. They are cleared only when a stick is used (at 21733-21898 -> 15675). So: turn EACH ring at least once, stop both in place,
  take the fingers off and wait 2 s. A ring that happens to start in place but was never touched does not count.
- Keyboard: Q/E outer ring, A/D inner ring. The speed glides towards 120 degrees/s (`Keyboard Max Speed`) and glides out after release (`KB Interp Speed` 10):
  a ring runs on a few degrees, so "in place" can be lost again right after letting go. Short taps are best.
- 8 possible winning angles, 45 degrees apart, chosen at random for each ring.
- Story difficulty only: the game's own Auto Solve, key F (`MiniGame_AutoSolve`), legend `Legend_AutoSolve` (UpdateLegend; at 23829 -> 2159).
- Texts: `TUT_Display_AlohomoraMinigamePC`, `Legend_MoveRedSpark`, `Legend_MoveGreenSpark`.

## 4. Flying key

### Cabinet: `Environment/Hogwarts/Blueprints/BP_HW_FlyingKey_Cabinet.txt`
- `FlyingKey` is a SkeletalMeshActor. The mod calls `K2_GetComponentLocation` on it: that function belongs to components, so the position is never found
  and the minigame is silent. Use `K2_GetActorLocation`, or its `SkeletalMeshComponent:GetSocketLocation("KeyCenter")`.
- The side axis is wrong too. The game projects on the plane whose normal is the RIGHT vector of `SK_TreasureCabinet_Wall` (at 10829-11136);
  left-right is the cabinet's **forward** vector and height is up (debug circle, at 2368-2424).
- Success: distance in that plane between "KeyCenter" and socket "KeySocket" of `SK_TreasureCabinet_Wall` < `DistToWin`
  (48 Story, 35 Easy, 22 Medium, 13 Hard). Height counts as well.
- Movement: `OnLeftSide`, `KeyTargetPosition`, `CurrentLocation` 0-3, `LocationChanges`, `NumTimesChangeLocationBeforeCrossing` (new 2-4 after each crossing).
  `ChooseNextLocation`: the key changes place on one side, and crosses when `LocationChanges == NumTimesChangeLocationBeforeCrossing`.
  Hook `BP_HW_FlyingKey_Cabinet_C:ChooseNextLocation` (runs after): if `OnLeftSide` changed, the key starts to cross NOW -> warning sound.
- A wrong press costs nothing (0.2 s pause). Key: Space, legend `Legend_Slap`. `FlyingKey` can be null after the end.
- `CheatEnabled` exists: do not touch.

### Key in the castle: `BP_FlyingKeySplineFollower.txt`
- The key flies between points within `ActivationDistance` 1000, then follows its spline to the cabinet. `KeyActive`, `CloseEnoughToMove`,
  `ReachedLocation` (it has arrived at `Cabinet`), `Cabinet` (the target actor: the guide can lead straight there), `KeyLocked` (stat M_COM_19_AllFlyingKeysLock).

## 5. Parseltongue door

File: `.../HW_ParselTongue_EvilMaze_Puzzle/BP_Parseltongue_Puzzle.txt`, class `BP_Parseltongue_Puzzle_C`.

- `InteractInitiated`, `PuzzleSolved`, `PuzzleFailed`. Per dial: `CurrentTopRotation`, `DesiredTopRotation`, `TopUnlockRotation`, `TopMoving`, and the same with Bottom.
- 8 symbols, 45 degrees each. Steps left = round(((Desired - Unlock) mod 360) / 45). A press to the right subtracts 45, to the left adds 45.
  Done when both dials agree; at least 0.2 s between presses.
- Keys: Q/E top dial, A/D bottom dial (DefaultInput.ini 410-413). Hint key `Hint_EVL_Snakepuzzle`; legends `Legend_RotateUpperDial`, `Legend_RotateLowerDial`.
- Time: `TimeToSolvePuzzle` (10 to 16 s) x 1.7 Easy, 1 Medium, 0.7 Hard, no limit in Story. Failure: 10 % of health, stagger, start again.
  `FailedTimer` counts. Functions `Failed`, `ParselTongueTopAxis`, `ParselTongueBottomAxis`.
- The mod only lists the door ("snake door"): no sound in the minigame.
- `BP_EVL_ParseltongueDoor` was not read.

## 6. Arithmancy doors

Files: `RiggedObjects/Environments/ArithmancyPuzzle/BP_Arithmancy_Door.txt`, `BP_ArithmancyDice.txt`.

- Door: `PuzzleNumber` (1-3 Easy01-03, 4-6 Medium01-03, 7-9 Hard01-03, 10 Easy04, 11 Medium04, 12 Hard04 in the order of the construction script;
  the case order of the switch was not decoded one by one), `OddDice`, `EvenDice` (both may be null), `PuzzleSolved`, `firstTime`.
- Order of play: use the door (chalk symbols appear) -> use the two dice -> use the door again.
- Die `BP_ArithmancyDice_C`: every interaction goes on to the next of 6 faces. `AnimBP.DiceValue` 0-5 = face shown, `Even` = which die,
  `Interacting` = turning, `Solved` = right face (at 245-487). After a turn it calls `Door.CheckSolved()`.
- The mod lists only the door. Add the two dice and speak the face after each turn.
- `SolvedDiceValue` is the answer: do not speak it. `Solved` has no visible sign on the die in this file; saying it is help beyond the game (decide with the player).
- The sums on the door and the beast-to-number page exist only as textures (`T_ArithmancyChalkBoard_*`, `UI_T_Arithmancy_Study_Guide`; page text key
  `PUZZLEROOM_ARITHMANCYNOTE_desc`). Somebody who sees must write down 12 sums, the page and the 6 faces of each die once, then the mod can speak them.
  Without that the player can still try faces: at most 36 combinations.

## 7. Moths, paintings, wheels

Files in `Gameplay/Blueprints/Cairn_Dungeon`.

- `BP_Moth_C.CurrentState` (E_MothState): 0 looks for a place, 1 follows the light, 2 sits on its place, 3 hovers, 4 flies home. Other fields: `StartLOC`,
  `TargetOBJ`, `MaxDistanceCheck` 1500 (a place farther than 15 m is not used), `MinDurationInLight` 2 s, `LightsOut`, `MothFree`.
  Hook `BP_Moth_C:UpdateMothState(NewState)` (it returns at once when nothing changes, so compare with the last value).
  When Lumos goes out: a place in reach -> 0 then 2; none -> home after some seconds (`ReturnHomeCounter`, every 2 s).
- `BP_MothTarget_C`: `Occupied`, `Moth`, `MothAttached`, `Active`.
- Painting `BP_MothPictureFrame_C`: `Ready` false while its mission is locked, `Complete`, `Moth` (the moth that belongs to it; may be null),
  `SelectScreenLocation` (E_LumosPictureScreen_Textures: which place the picture shows), `PageSpawned`, event `FrameSolved`.
  The picture is the clue for the moth's place; `Moth` gives the actor itself, so a guide from the painting to its moth is possible. Its page then has to be collected.
- Door `BP_MothDoor2_C`: `Counter` of 3 moths, `IsOpen`, event `MothJoined(count)`. Missing in the mod's PARTS.
- Wheel `BP_MothSpinner2_C`: needs the moth in place (`MothTargetActor.Occupied`), then Depulso turns it, Arresto Momentum freezes it for 5 s
  (`Frozen`), other spells only shake it. `bSpinnerSuccess`, `Active`, `CanSpin`. The mod gives no spell hint and no state.

## 8. Eye chests and doors

`Environment/Hogwarts/Blueprints/BP_Disillusionment_Chest.txt`, `BP_Disillusionment_Door.txt` (door class `BP_Disillusionment_Door_C`, missing in PARTS).

- Chest: wakes when the player is visible within 1200 (12 m); locks within 600; gets suspicious within 500 even when the player is hidden.
  While awake the interaction is switched off. It sleeps again beyond 1200 or without line of sight; the lock opens beyond 1400, or when hidden and beyond 600.
- Door: 1600 wake, 700 lock, 1000 suspicious, 1400 unlock, 2400 asleep; `Activated` false until mission GT02 allows it.
- "Hidden" for the chest = player `InStealthMode` or `bIsInvisible`; for the door only `InStealthMode`.
- State: `AnimBP2.Awake/Locked/Suspect/Open` on the chest, `AnimBP.` with the same names on the door. AnimBP can be null before BeginPlay.
- Important: when seen inside 6 m, hiding on the spot is not enough: the chest stays locked until the player is farther than 6 m while hidden.
- Useful speech: "the eye sees you" (Awake becomes true), "the chest sleeps", "locked, go back and hide".

## 9. Field guide pages, revealed objects

- Hot spot `BP_FieldGuideHotSpot_C` < native `AFieldGuideHotSpot` (Phoenix.hpp:12002): `HotSpotRadius` 1000, `OuterRadius` 2000, `HotSpotHeightAllowed` 800,
  `bInsideOuterRadius`, `bInsideHotSpotRadius`, `bHotSpotActive`, `bPageCollected`, `FieldGuidePageRevealed`.
  Children: `BP_Knowledge_Investigatable_Object_C`, `BP_Overland_Knowledge_Investigatable_C`, `BP_Astronomy_Investigatable_Object_C`.
- Flow: enter the outer radius -> `EnteredOuterRadius`; Revelio inside -> `RevealedByRevelio`; then interact -> page collected.
  Functions `EnteredHotSpotRadius`, `ExitedHotSpotRadius` can be hooked. Needs lock `MenuTab_Collections` open.
- Its perception component has TargetText `FieldGuidePage`, so the mod's Page Down list already names it - before Revelio, and also when it was already collected:
  the list does not look at `bPageCollected` or `bHotSpotActive`.
- Flying pages `BP_FieldGuidePage_Reward_C` (and `BP_FieldGuidePage_C`): caught with Accio; other spells push them away; interaction also works.
  Component text `FieldGuidePage` as well.

## 10. Balloons and landing platforms

- Set: `VFX/Mechanics/Broom/Balloons/BP_BalloonGroup.txt`, class `BP_BalloonGroup_C`: `BalloonPoppedArray` (5 flags), `BalloonArray`, `Time to respawn` 30 s,
  child actors `Balloon 0` ... `Balloon 4` (names with a space). A popped balloon comes back after 30 s, so all five must go in that time.
  Function `BalloonPopped(Caller)` can be hooked; count the flags for "3 of 5". Appears only when lock `Vendor_Broom_Acquired` is open.
- Balloon `BP_BroomBalloon_C`: `IsHidden` (popped, waiting), popped by touching it on the broom. It bobs up and down.
- Platform: `RiggedObjects/Props/FlyToTarget/Meshes/BP_FlyingBroom_Platform.txt`, class `BP_FlyingBroom_Platform_C`: `PlatformActive` true = still to do;
  stepping on it finishes it. Tag `AllowBroomDismount`.
- Neither has an entry in the mod. Loaded ones: FindAllOf on the two classes.
- Far ones: `UMapSubSystem` (Phoenix.hpp:34336) `OverlandBroomBalloonLocationList` (34428) and `OverlandBroomPlatformLocationList` (34426), arrays of `UBeaconInfo`:
  `BeaconWorldPosition` (vector), `BeaconState`, `bIsBeaconActive`, `BeaconType` (72 balloons, 56 platform, 34 Merlin, 41 astronomy, 42 Demiguise).
  When the game fills them, perhaps only after the map was opened, is unknown (test).
- Without the lists: table `MiscLocations` in `data/PhoenixShipData.sqlite`, rows `FlyingBroom_Balloon...` and `FlyingBroom_Platform...` (20),
  columns XPos, YPos, ZPos. These 52 rows can be shipped as a small Lua table; whether each is done is then unknown when it is not loaded.
- Texts: `Map_BroomPlatforms`, `BroomPlatform`, `BroomPlatform_desc`, `Balloons`, `FGC_Broom_Activities_desc`.

## 11. Puzzles of single missions

- **Astronomy pillars** `Gameplay/Blueprints/Classroom/Blueprints/BP_AstroPuzzle.txt` (NTR_03, tundra gate): two `Pillars` (`BP_AstroDoorPillar_C`), turned with Accio on
  their handles `Handle_1`, `Handle_2`. Solved when both pillar points are within 75 units of a solution (`SolveCheck`, `PassCount` 2). On release a pillar snaps to
  `ClosestValidPoint` when closer than 150. Pillar `RotationScale` = distance to the nearest valid point, 150 = none near: a direct value for a "warmer" sound.
  `Movable` false = off. First the moonstone on `Pedestal`. The mod lists the pillar only.
- **Solved by the Bell** `Gameplay/Blueprints/Overland/BP_MusicPuzzle.txt` (COM_38): bells hit by spells; note names are the component names.
  Fields `SongNotes` (the tune: F#3 B3 D4 C#4 B3 F#4 E4 C#4 with the enum names of E_Note), `NotesPlayed`, `bSongPlaying`, `Sequence`, event `OnBellRung`.
  The tune is on a map picture that has to be described. Speak the note of each bell (component name) and after a round how many were right.
- **The Hippogriff Marks the Spot** `Gameplay/MissionObjects/Blueprints/BP_COM_28_BrazierPuzzle.txt`: 8 braziers, each should be on or off (`OnOffArray`,
  map `BrazierStateMap`), `intBrazierCount` right ones of `NumberOfBraziers` 6, `bSolved`. The clue is the map picture.
- **Treasure tiles** `BP_TV_FlipendoPuzzle_C`: 8 tiles turned with Flipendo, `ActiveStoneArray` compared with `PuzzleAnswer`; the clue is a picture.
- **Clock tower doors** `Gameplay/Blueprints/Hogwarts/BP_HW_ClockTower_Doors.txt`: doors A-D open only while the pendulum `Clocktower_BP` is over their sign;
  Arresto Momentum on the pendulum holds it there (`bArresto`, `bFrozen`); `bDoorA_Overlap` ... `bDoorD_Overlap` tell the moment, door `DoorOpenAlpha` 1 = passable.
  `TimeToOpenGate` 8 s. A sound when an overlap flag becomes true would make this playable.
- **Depulso rooms**: entrance `BP_DADA_BlockDoor_C` with `BP_DoorDepulsoButton` (`IsActive`), only after GT01_01, GDW_01, BEA_01 and with COM_24 running or done.
  Inside: turning blocks `BP_MerlinBlock_Rotator_C` (`CurrentRotation`, `Rotate()`), `BP_MerlinBlocks_C` (pushed along `Direction`, `Ready`),
  `BP_MerlinBlockManager_C`. Names of the rooms: `DADA_Forgotten_2_Dungeon`, `DADA_Forgotten_3_Dungeon`. How these rooms are assembled is in the level files, not in the copy that was read.
- **Chess lock** `BP_ChessLock_C`: `Count` of `NoOfSwitches`.
- **Portrait stairs** `BP_AccioPuzzle_C` (COM_03): ring to pull with Accio, `AccioPuzzleState` 0-3.
- **Hints** `Gameplay/Blueprints/Universal/BP_PuzzleHint.txt`: spoken hints of the game after 15, 45, 60 s near a puzzle. The actor destroys itself when tutorials are
  switched off (`GetShowTutorialElements`, at 1965-2042): **tutorials must stay on**, otherwise these spoken hints are lost.
- `BP_BarrelPuzzle_C`: barrel pulled with Accio, pushed with Depulso, `InBox`.
- `BP_DepulsoDoor_C`: `DoorOpen`, opened with Depulso.
- `BP_FootstepPuzzleRuneMarker_1_C`: runes that appear on the ground in an underwater vault, stats `OL_Vault_UnderwaterB_Puzzle1`...

## 12. Smaller findings

- Story window `Popup_StoryModeSkip` is a normal yes/no window: check that the mod reads it while the telescope is open.
- Merlin D: no direction from the ball to the bowl, no message when the ball goes home.
- Merlin E: no progress in TRIALS although `NumSolved` is on the trial.
- Moonstone `BP_Moonstone_S/M/L_C`: `CurrentState` (EBreakableState, 0 whole); broken by spells, the pieces fly to the player by themselves. Nothing to add.
- `BP_HW_Knowledge_GrimbaldWeftSkull`, Mastermind and Peeves plugins: a test/debug side (one tooltip widget, debug commands); nothing for the player.
- `Data/WizardWordsData/DT_WizardWords`: word list per language with hashed rows, no player text.
- `BP_GuideSpline_C`: drawing of the charmed compass path; `SmoothedSpline` holds the route, `PlayerDistanceAlongSpline` the progress.
- `BP_Boat`, `BP_BatScare` and similar in `Universal` are scenery.

## 13. Not read or only skimmed

- Skimmed: `BP_HW_Collectible_FlyingBook`, `BP_MothTorch`, `BP_PuzzleCube_*`, `BP_RewindBlocks`, `BP_S_Puzzlestone`, `BP_Cairn_Pillar_Puzzle_*`, `BP_BlockShifter`,
  Sanctum puzzle rooms, `BP_FIG_07_Tomb_PressurePlate`, `BP_EVL_ParseltongueDoor`, the UI widgets of the minigames.
- Native bodies (telescope check, cube rotation, hot spot radius) are not available.
- Textures were not looked at.
