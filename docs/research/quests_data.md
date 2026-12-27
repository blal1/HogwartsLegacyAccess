# Quests, story, scenes and databases

All of this comes from reading the decompiled copy. Nothing was tested in the running game.
Paths: `C/` = `Phoenix/Content/` in the copy, `hpp` = `headers/Phoenix.hpp`, `slim` = `data/slim.txt` (real return types), "pos" = position inside the ExecuteUbergraph of the named file.
Already described in `hud_map.md` and not repeated: beacons, path, map, hot spots, challenge notices.

## 1. Mission banner (new quest, new step, progress, end)

File: `C/UI/HUD/Mission/UI_BP_MissionBanner_New.txt`. Native parent: `UMissionBannerWidget` (hpp 35104).

### Events
- `ShowBPMissionBanner`, `ShowBPStepBanner`, `ShowBPCelebrationBanner`, `UpdateExistingStepBanner`.
- First parameters: updateType, updateTitle, bannerText, bannerText2, bShowTrackMission, then parallel arrays: objective text keys, checked flags, "checked state changed" flags, runtime value 1, runtime value 2.
- The step event adds MissionDescription, MissionTypeIcon, MissionObjectiveIcon, ObjectiveTintColor.

### What the parameters mean
- `updateTitle`: the HEADER, for example `Mission_NewQuest` ("QUEST STARTED"). Goes to MissionBannerHeaderText (pos 8708-8745). The step banner does not use it.
- `bannerText`: the QUEST TITLE key. Goes to MissionTitleText (pos 8294-8331) and StepTitleText (pos 2249-2286).
- `bannerText2`: the MISSION ID, used only to choose an icon: `UIBlueprintFunctionLibrary:GetDisplayedMissionIcon` (pos 3851 and 7226; hpp 46874). Never speak it.
- `MissionDescription`: journal text of the step. Special value `BroomRace_Desc` (pos 5271); can be empty.

### Mod bug
`hud.lua` `banner()` stores translated(updateTitle) as `Hud.mission` and speaks bannerText2. Result: the stored quest name is "QUEST STARTED" and an id such as FIG_01 can be spoken.

### Update types (`BannerUpdateType`)
- 0 new mission, 1 mission available, 2 complete, 3 ended, 4 failed
- 5 new step, 6 step complete, 7 step updated, 8 redisplay
- 9 no focus mission, 10 journal updated, 11 waypoint, 12 show complete screen, 13 none

### Text keys
`Mission_NewQuest`, `Mission_NewQuestAvailable`, `Mission_QuestComplete`, `Mission_QuestFailed`, `Mission_QuestUpdated`.

### Objective text and progress (pos 858-1556)
1. `PhoenixBPLibrary:AVATranslate(key, "")`
2. `KismetTextLibrary:Format`, argument "0" = runtime value 1, argument "1" = runtime value 2
3. `CheckboxText:ReplaceInputActions(string)`: turns `{Protego}` and similar tokens into the player's key
4. `SetCheckmarkData(text, ...)` on a new `UI_BP_MissionBannerCheckbox_C`

- An objective that is checked but NOT just changed is not shown (pos 249-404): old completed objectives must be skipped.
- Checked and just changed = completed now; the game plays ShowStepComplete (pos 1738-1979).
- 857 objective keys exist in the database; 30 contain braces, 24 contain `<img>` markup.
- Examples: `COM_04_BookIt_CollectBooks_Task` "... ({0}/{1})"; `INT_01_ProtegoCast_TaskObj` "Protego {Protego} incoming enemy attacks ({0}/{1})"; `INT_01_BasicCastStatues_TaskObj` "Tap {Stupefy} to destroy statues with Basic Cast"; `Mission_Common_QuestLevelRequirement_TaskObj` "Reach Level {0}".
- About 20 keys are missing in French, mostly for a developer quest.

### Mod bugs
- `steps()` only translates: "{0}/{1}" and "{Protego}" remain in speech. `Text.format` exists and can fill the numbers.
- `UpdateExistingStepBanner` compares unformatted text, which does not change when a counter goes from 1/5 to 2/5: progress is never announced. Compare the formatted text.
- The two flag arrays are ignored: completed objectives are read like open ones.

### Reading it at any time, also after loading a save
- Widget: `UI_BP_PhoenixHUDWidget_C.UI_BP_MissionBanner_New`, or `GetMissionBanner()`.
- `StepTitleText`: quest title. `MissionDesc_Text`: step journal text, already translated.
- `ObjectiveList` (VerticalBox): children `UI_BP_MissionBannerCheckbox_C`, field `CheckboxText`: finished text with numbers and keys.
- The list is cleared only when the next one is built (pos 3221), so it stays readable while invisible.
- `ExpandSteps()` shows the banner again with the description. HUD: event `AnimateTrackingInfoWidget` calls it (pos 10105); holding calls `StartExpandHold` / `CancelExpandHold` (pos 11415, 11378). Description expansion state: `DescExpanded`.
- If the banner has not been built since loading, the fields are empty. Whether the game shows a banner by itself after each load must be checked in the game. `ExpandSteps()` does not fetch data.

### Game sounds
`UI_Missions_New_Step`, `_Step_Complete`, `_Step_Updated`, `_Step_Redisplay`, `_No_Focus_Mission`, `_Step_Waypoint`, `_Mission_Available`, `_Journal_Updated`, `_New_Mission`, `_Mission_Complete` (prefix `UI_Missions`). The player already hears these: no extra sound is needed.

## 2. Mission manager

`UMissionManager` (hpp 35164), static `Get()`.
- `GetMissionLogDataBP(out OutTrackedMissionIndex)` returns an array of `FMissionLogData`
- `GetMissionLogDataSingleBP(index)`
- `GetMissionStepBP(MissionID)`: step nickname as a string
- `GetMissionStatusBP(MissionID)`
- `IsFocusMissionBP(MissionID, CharacterID)`
- `GetMissionBeaconWorldLocationBP(MissionID, out Vector)`: returns whether a place exists
- `FailureReasonTextKey`: field, FName. Last failure text.
- `UpdateBlueprintTaskProgressBP(MissionID, nickname, increment, goal)`: called by blueprints for progress. Callers are BP_IceWallDoor, BP_HER_Clues, BP_LFM_BramblehengeTree. It changes progress: observe only, never call.

`UMissionBPLibrary` (static): `IsExclusiveMissionActive`, `GetCurrentMissionStepName`, `GetMissionStatus`, `IsFocusMission`, `TrackMission`.
- `EMissionStatus`: 0 PreActive, 1 Activating, 2 Active, 3 PostActive, 4 Complete, 5 Failed, 6 Invalid.

`FMissionLogData` (near hpp 5236):
- MissionID, MissionLevel, SuggestedMissionLevel, PrereqLockID1/2
- MissionTitle, QuestJournal, StepJournal (text keys)
- TaskStates: array of `FTaskData` {DisplayName, IsComplete, RuntimeValue1, RuntimeValue2}
- RewardIDs, RewardData, ProgressLockRewards
- MissionLine: 0 Main, 1 Side, 2 Assignment, 3 Relationship, 4 Utility
- IsExclusive, IsTrackable, IsComplete

Risk: an array of structs with arrays inside, plus an out parameter. UE4SS may read it badly. Prefer the banner texts and use this only after a test.

`AMissionEntryPoint` (trigger box): `m_missionID`, `m_ringRadius`, `CalloutLocator`, `BeaconableObjectID`: the ring where a quest starts.

`UMissionLogWidget`: `GetTrackedMissionId(out)`, `GetTrackedMissionData(out)`, `CanAbandonMission`. All quest log widgets in `C/UI/Menus/FieldGuide/Quests/` implement GatherMenuReaderStrings.

## 3. Failure and warnings

### Leaving the quest area
- HUD events (`C/UI/HUD/UI_BP_PhoenixHUDWidget.txt`): `ShowOutOfAreaAlert(Message, InitialTime)` line 1519, `UpdateOutOfAreaAlertTimer(Time)` line 1510, `HideOutOfAreaAlert()` line 1515.
- Widget `C/UI/HUD/UI_BP_OutOfAreaNotification.txt`: `StartNotification`, `UpdateNotificationTime` (shows seconds rounded up), `StopNotification`; field `CountTime`. HUD field `OutOfArea`.
- Menus are blocked during the countdown. A loop sound plays (`UI_Missions_Out_Of_Area_Loop_Start` / `_Stop`).
- The mod speaks only the message: no seconds, no "you are back", no direction.
- Do not hook every timer update for speech: speak the start value, then 10, 5, 3, 2, 1, once each.

### What makes a quest fail (table MissionSteps, fail steps)
- `EvalPlayerDeath` 174, `EvalProximity` 172, `EvalEnterWorld` 25, `EvalStat` 14, `EvalNever` 4.
- `EvalProximity` keywords: 1 character, 2 distance in metres, 3 second character, 4 location id, 5 named volume, 6 dungeon entrance, 7 check ("Outside Radius"), 8 grace seconds (mostly 15), 9 mounts allowed.
- So the player is too far from a companion or outside a volume (`Locations.VolumeOrigin` / `VolumeExtent`, `LocationNamedVolumes`). Example: AVM_02_CP00, Player0, 20 m, PoppySweeting, 10 s.
- Text columns: `StepFailTextKey`, `StepFailWarning`. Warning keys: `Message_LeaveArea` (130 uses), `Message_AVM_LeavePoppy_Warning`, `Message_HER_LeaveNatty_Warning`, `Message_WEK_01_LeftWeasley_Warning`, `INT_01_Intro_QuestAvailable_TaskFail_Warning`.
- Way back: an offline Lua table from warning key and mission id to companion id or volume centre. Simple fallback: keep the last player position before the alert and point to it.

### Being seen once ends the quest (EvalStat)
- COM_22 CP1-3 (`M_COM_22_Spotted`)
- FGB_01_CP4 (`M_FGB_01_Cloak_Caught`)
- FIG_01 library steps (`M_FIG_01_Spotted`)
- GDW_01 CP2-3 (`M_GDW_01_Spotted`)
- `StatsManager:Get()`, `ReadStat(key)`, delegate `StatChangedEvent(Key, Value, Delta)`.
- The game says nothing beforehand that was found in the data; the player learns it by failing.

### Fail screen
`C/UI/Death/UI_BP_MissionFailScreen.txt`: a UScreen, calls `ReadMenu(0,0)` at the end of the intro (pos 2167), so the game's own reader has the title and text. Buttons: Continue, RestartMission (hidden when the quest cannot be abandoned), LastSave.
`EUIGameOverReason`: 0 Death, 1 Azkaban, 2 MissionFailed.

### Timers
- No quest countdown was found except the grace seconds.
- `BP_HUDTimer_C` (StartCountdown, CurrentCount) has no caller in the readable scripts.
- Flying class keys `FLY_01_FarFromEverett_Warning`, `FLY_01_MissedRing_Warning`, `FLY_01_OffCourse_Warning`: which widget shows them is unknown.

## 4. Key prompts inside scenes (quick time events)

The game calls them PIM. The mod does not read them at all.

### Why the mod misses them
- `UI_BP_SceneRigGeneralInput_C` (`C/UI/Vignette/SceneRigUI/UI_BP_SceneRigGeneralInput.txt`, 1100 lines) extends `USceneRigInputScreen` (hpp 44040), which extends plain `UUserWidget`.
- `menus.lua` looks only for PhoenixUserWidget and Screen.

### Events to hook
- `SetTextKey(TextKey)` line 1026
- `SetButtonCallout(ButtonLegend)` 1031
- `SetModifierButtonCallout(ModButtonLegend, DisplayModifierFirst)` 1011
- `SetPromptImage(PromptImageName, Color)` 1036
- `SetFeedbackAnimation(anim)` 996: 0 pulse, 1 rotate clockwise, 2 rotate counter-clockwise, 3 back and forth, 4 none
- `SetPressAndHold(IsPressAndHold, HoldDuration)` 982
- `OnPrimaryInputStateChanged(IsDown)` 960, `OnPressAndHoldStateChanged` 977
- `OnCorrectInput()` 1017, `OnEndInteraction(Success)` 1021
- Text widgets: `PIMText`, `Legend`, `ModifierButtonLegend`. The modifier is visible only for some devices (`UpdateModifierVisibility`, 1042).

The setters arrive separately: collect them, then speak one sentence after a short delay (about 100 ms).

### Native side
- `USceneAction_PIM` (hpp 43416): PIMType, bHasFailureTimeout, FailureTimeout, JoystickSuccessTime, SuccessDecayRate, ButtonLegend, ModifierButtonLegend, TextKey, BackgroundImage, FeedBackAnimType.
- `EPIMTypes`: 0 PressAccept, 1 PressAndHoldAccept, 2 JoystickClockwise, 3 JoystickCounterClockwise, 4 JoystickSmileyFace, 5 JoystickWaggleLeftRight, 6 Left, 7 Right, 8 Up, 9 Down, 10 TelescopeFocus, 11 SpellCast, 12 PressWildcardAction.
- `USceneActionState_PIM` (hpp 42287): `InputScreenWidget`, `TelescopeWidget` (either can be null), `FinishNow(bSuccess)` (do not call: it would play for the player).

### Images to words
- `PIM_ArrowUp/Down/Left/Right`: direction
- `PIM_ArrowRotateLeft/RotateRight`: turn in circles
- `PIM_ArrowRightLeftBottom`, `PIM_ArrowRightTop`, `PIM_ArrowUpDown`: back and forth
- `PIM_PressHoldButtonRing`: hold

### Text keys
PIM_Bow, PIM_CastAccio, PIM_CastLevioso, PIM_CastTransfiguration, PIM_CrushIngredients, PIM_AddCrushedIngredients, PIM_AddDrops, PIM_DanceToTheLeft, PIM_DanceToTheRight, PIM_Focus, PIM_HoldSteady, PIM_PullMandrake, PIM_RepotMandrake, PIM_SmoothDirt, PIM_StayAwake, PIM_StirCauldron, PIM_SummonBroom.

### Input
- Axes `PIM_StickLeftX/Y`, `PIM_StickRightX/Y`, `PIM_MouseX`, `PIM_MouseY` (`data/DefaultInput.ini` 749-752, 808-809): with keyboard and mouse, the circles are mouse movements. Say "move the mouse in circles, clockwise".
- The scene assets holding the actual settings are not in the copy: which scene uses which key and timeout is unknown.

## 5. Skipping scenes

- `C/Cinematics/UI/UI_BP_Skip.txt`: a PhoenixUserWidget. Any input calls `Show()`; text `Menu_Skip`, legend `InputAction_UMGSkipCinematicOrConversation`; hold for 2.0 s (line 153); disappears after 3 s; on completion sends "SkipSceneRig" (pos 400).
- Default: right mouse button (`data/DefaultInput.ini` 427); gamepad top button.
- Also `USceneRigPlayer.SkipWidget` and `ShowSkipUI(bShow)`.
- In conversations the same action moves to the next line (`UI_BP_Subtitle`, line 133).

## 6. Dialogue choices

- `C/Cinematics/Conversations/BP_ConversationMenuAction.txt` creates `UI_BP_OptionPanel_C`; functions BuildOptions, Maximize, SelectionMade; field IsCancellable. A single option is taken automatically (pos 274-396).
- `FConversationOption`: Text_ID, Icon_ID, MenuNode_ID, Disabled, Reason_Tooltip, ReasonName, PreviouslyUsed, Conversation_ID.
- `UI_BP_InteractButton_C:SetOptionState`: 0 already used (grey), 1 available (white), 2 unavailable (dark red, field `disabledText`, default key `Menu_Locked`).
- The button's reader strings (line 693) contain the text and the reason, but neither "already asked" nor the icon meaning.
- Readable state: `OptionColor` red part about 0.35 = already asked; `isOptionAvailable` false = unavailable. Hooking SetOptionState is safer than comparing colours.
- Icons: `Icon_ConversationType_Info`, `_InfoHub`, `_StraighPath` (spelled so), `_Special`; `Icon_InteractType_Mission`, `_Vendor`, `_Exit`. Info = only more talk; StraightPath = the story goes on.
- Panel fields: `OptionsArray`, `currentIndex`. Announce the number of choices when the panel opens.
- Graphorn choice: `C/Cinematics/Missions/FIG_07/BP_SR_Fig_07_TamingChoice.txt`, same panel; no timeout by default (-1).

## 7. Scenes and films without speech

### Detecting
- Scene actor `ASceneRigActor`: fields SceneRig, LookupAlias; functions IsPlaying, GetTimeRemaining, GetSceneRig; delegate OnSetPlaying(bPlaying).
- Film: widget `BP_UI_PlayBinkMedia_C`; action `USceneAction_PlayBinkMedia` with MediaSource and SubtitlesDataTable; state `USceneActionState_PlayBinkMedia` with Widget, BinkMediaPlayer and `OnMediaOpened(OpenedUrl)`: the URL contains the film name. Whether this native-bound function can be hooked must be tested.

### Films with a subtitle table
CIN P0, P1A, P1B, P2, P3, P4, P5 (`DT_CIN_*` tables; rows Key, StartTime, EndTime).

### Films without subtitles
- `CIN_Intro3_HogwartsReveal`, `CIN_Intro3_HogwartsMontage`, `CIN_Intro3_HogwartsLoop`
- `CIN_FGT_01_02_SummerToFall`, `CIN_PRC_01_FallToWinter`, `CIN_FGF_01_01_WinterToSpring`
- `CIN_HCP_01_01_EndOfYear_OWLs_Charms`
- `CIN_TimeOfDay_BINK` (time passing)

### Descriptions
- `MissionSteps` has 251 `PlaySceneRig` steps; Keyword1 is the scene name. Names that suggest little speech: CIN_FGM_01_02_FeatherTornado, CIN_FIG_07_01_GraphornReveal, SR_PhoenixIntro, *_WakeUp_*.
- The copy holds no description of the pictures. Somebody who has seen the scenes must write them. Suggested: a Lua table from scene or film name to a short text per language. The season films can be told safely from their names ("Summer turns into autumn").

## 8. Reading quest requirements from the data

### Quests that start only at certain hours
Task `EnableMissionEntryPoint`, Keyword2 = begin, Keyword3 = end, Keyword4 = place, Keyword5 = character. Hours in 24 h form:
- AVM_02 6-11, BEA_01 8-12, FGT_01 8-14, NTR_01 7-11
- EVC_01 10-13, FGD_01 10-14, FIG_01 10-14, NTR_02 11-15, TIO_01 11-15
- HER_01 and HER_02 12-18, PRC_01 14-15, GDW_01 15-18
- CNF_01 19-22, EVT_01 19-23, EVJ_01 19-2, HER_03 19-5
- HST_01 20-4:30, ZZS_01 20-3, FGM_02 21-2, EVL_01 23-2, NTR_03 1-5
- classes FLY_01, ZZD_01, ZZH_01, ZZI_01, ZZP_01 6-18; most relationship quests 6-22
- What the game does outside these hours (moves the clock itself, or hides the ring) cannot be known from the files. Check one in the game before announcing anything.
- Texts mentioning night: `COM_25_..._TaskObj01`, `COM_36_..._TaskObj01`, `FIG_01_..._TaskObj03`, `SNC_02_..._StepJournal08`, `Hint_Telescope_Day`.

### Requirements
`MissionDefinition` (725 rows): MissionTitleTextKey, SuggestedMissionLevel, MissionPrereqLockID1/2, DisableAbandonment, MissionAvailableTextKey, MissionActiveTextKey.
The step journal text often states the requirement ("I need to complete Professor Hecat's assignment before..."): 2316 steps have one, 761 different texts. This is why reading `MissionDesc_Text` matters.

### Beacon types of objectives (`EvalAddBeacon`)
Standard 736, Area20 83, Area40 56, Area10 51, Area60 35, SpeechBubble 26, Area15 26, Area80 8, Area30 4, Area200 2.
AreaN is a search circle, N presumably the radius in metres: the goal is somewhere inside, and the beacon centre is NOT the goal. See `hud_map.md` for `IsLocationInAreaBeaconArea`. The game has a tutorial `SearchAreas`.

### Task types
155 types. Most frequent: EvalProximity 1085, EvalAddBeacon 1027, EvalStat 697, EvalBlueprint 277, EvalTalkTo 273, PlaySceneRig 251.

## 9. Databases

GameData: 560 non-empty tables (with DEV_ tables). ShipData: 426 (same content without DEV_). No function for SQL queries from Lua was found by class name; generate Lua tables offline. Some DEV_ views fail with an SQL error.

### Quests
- MissionDefinition 725, MissionSteps 15886 (MissionID, Step, TaskTypeID, StepNickname, Keyword1-11, StepJournalTextKey, StepObjectiveTextKey, StepFailTextKey, StepFailWarning), MissionTaskTypes 155, MissionRewards 111
- DEV_BrianMissionFails 392: compact list of failure steps
- DEV_UDSHints 39: hints of the first steps

### Locks
- LockDefinition 4757, LockProgression 77 (for example Progression_Mission_CNF_01 unlocks Spell_Confringo), LockMessages 19
- In game: `ULockManagerInterface:IsUnlockedPure(LockId)`, `GetState`. Never call Unlock, Lock or SetLock.

### Collections
- CollectionItems 640, CollectionCategories 11, CollectionActions 743, AchievementChallenges 24, ExperienceActions 115
- In game: `UKnowledgeManager`: `GetFieldGuideCompletionPercentage`, `IsCollectionItemObtained(item)`, `GetRegionKnowledgeCardFromLocation(Vector)` (a useful region name source; output format unknown). It also has functions that change the save (`CompleteAllCollections` and others): never call.

### Places
- Locations 4718, MiscLocations 1682, LocationNamedVolumes 112, FastTravelLocations 176
- DungeonEntrances 47 (ReqSpell1-5, CompletionSpell1-5: spells needed; worth saying at the entrance)
- HogsmeadeMapLocations 17, HamletLocations 11, MapHogwartsLocations 42, HogwartsMapIconTable 37, MapMarkup 183
- RuinLocations 40, BeastDenLocations 56, EnemyDenLocations 33, BanditCampLocations 47
- KnowledgeInvestigatable 236, KnowledgeLocations 140, VaultLocations 113, SphinxPuzzleLocations 95, AncientMagicLocations 20: hidden things. Listing them all would be a cheat; use them only for things the map already shows.

### Races and activities
- BroomRaceDefinition 5; BroomRaceTimesDynamic 15 (RacerName, RaceName, BestTime: ElsieMorgan BRR_01 153.12): times to beat
- ActivityDefinition 1320: daily plans of characters, little use

### Texts
- RichPaperDefinition 334 (posters: HeaderTextKey, BodyTextKey, FooterTextKey), SecretFactsDefinition 380, UILoadingScreenTips 43, DuelTechniques 73 (DescriptionKey), KnowledgeTutorialFacts 13
- EavesdropConversations 215, EavesdropLocations 10

## 10. Tutorials

`UTutorialSystem` (hpp 46662), static `Get()`: `CurrentTutorialStepData`, `CurrentTutorialScreen` (null when none), `IsTutorialActive(name)`. `CompleteTutorialCurrentStep` changes the game: do not call.
MissionSteps starts 42 tutorials with `PlayTutorial`, among them Overland, FastTravel, HogsmeadeMap, MapMissionTracking, SearchAreas, Waiting, Alohomora, OwlMail, Challenges.

## 11. Special quest objects

- `C/Gameplay/MissionObjects/Blueprints/BP_COM_36_NifflerTrail_Manager.txt`: Niffler trail. `TrailActors` are coin piles to pick up; `LastPickup` is the position of the last one; the game shows its own return beacon when the player wanders off (`StartTrackingBeacon`, `Stop Tracking Beacon`). A sound on the nearest visible trail actor makes this quest playable. Only when `TrailOn` is true.
- `.../BP_COM_28_BrazierPuzzle.txt`: braziers. `BrazierArray`, `BrazierStateMap` (lit or not), `NumberOfBraziers` 6, `bSolved`. Say lit or unlit; do not say the solution (`OnOffArray`).
- `BP_HER_Clues`, `BP_LFM_BramblehengeTree`: clues that count up through the mission manager.

## Smaller findings

- `C/Gameplay/RPGSystems` (635 files) is data only: difficulty, perks, gear, potions. No functions.
- `C/Data/Conversations` (7 files): cameras, poses, moods. No texts and no choices.
- `C/Cinematics` (412 files): mostly presets for camera, light and animation.
- `BP_PlayerControlAction` in scenes disables movement and spells with counters (MovingDisabledStack and others): the reason why controls are dead in a scene.
- `Text.clean` gives raw names for map icons in objectives such as `Map_Vendor_TomesScrolls` or `Map_Balloon`. Replace by "marked on the map with ..." or drop.
- The banner shows "Track Quest" (`Legend_MakeMissionActive`) when bShowTrackMission is true: the player can press the tracking key to change the tracked quest. The mod does not say so.
- `UMissionManager.FailureReasonTextKey` can be read on the fail screen if the game's reader leaves out the reason.

## To test in the game

1. Read `ObjectiveList` children and `CheckboxText` after loading a save.
2. Order and timing of the PIM setters; first test possible in the potions or herbology class.
3. `GetMissionLogDataBP` with nested arrays.
4. What happens at a quest ring outside its hours.
5. Radius unit of AreaN beacons.
