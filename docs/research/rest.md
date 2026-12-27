# The rest: loose data, rigged objects, effects, movies, weather, time, other plugins

Static reading of the copy only; nothing here was tested in the running game. `C/` = `Phoenix/Content/`, `P/` = `Phoenix/Plugins/`, `H/` = `headers/`. `@N` = position in the script of a file. Native code is not available, so callers written in C++ are unknown.

General limit: a hook on a native function hears only calls made through the script layer. Where a function is called by C++, only reading (polling) works.

## 1. What is in this area

- `C/Data` 4861 files: `CC` 623, `GearAppearances` 934, `AvatarPresets` 577, `AnimationArchitect` 265, 12 loose files at the top. The other subfolders belong to other notes.
- `C/RiggedObjects` 1453, `C/VFX` 744, `C/Movies` 127, `C/Editors` 127, `C/DbAssetMaps` 23, `C/Chaos` 7.
- `P/`: DayNight 102, Weather 51, DirectorCam 68, ModSupport 74, cfcore_ui 139, Flow 27, RenderSettings 24, FXUtil 21, WorldFX 18, LightCulling 17, HiveMind 12, HoverDrone 12, StencilManager 8, Mastermind 7, and small ones.
- There is no `Engine` folder in the copy.
- No player logic: Editors, Chaos, DbAssetMaps, Data/CC, Data/GearAppearances, Data/AvatarPresets, Data/AnimationArchitect, LightCulling, StencilManager, RenderSettings, WorldFX.

## 2. Viaduct bridge secret (four fire bowls and a manhole)

Files: `C/RiggedObjects/Props/Puzzle/ViaductBridge/BP_ViaductBridge_Torch.txt`, `BP_Viaduct_ManholeCover.txt`

Bowl `BP_ViaductBridge_Torch_C`
- `IsLit`, `InteractInitiated` (turning now), `Solved`.
- `ABP.CurrentNumber`, 1 to 4: the picture that faces the player. Turning adds one and starts again after 4 (@1545-2049).
- `CorrectPosition` and `CorrectNumber` hold the solution. Never speak them.
- Turning works only while the bowl burns. If it is out, the bowl only shakes (`RotateUnlit` @1947). No text explains this.
- Fire spells light it (`OnHitBySpell` @2245, `OnAttemptToSetOnFire`). Water and ice put it out (@2118, @2555).
- It has a `CognitionStimuliSource` with `Action_Interact` and no `TargetText`, so the scan can only say the action word.

Manhole `BP_Viaduct_ManholeCover_C`
- `Braziers` (array), `CanOpen`, `FirstTimeOpening`. `CheckTorches` runs after each change (@2517, @1478).
- When all are right it becomes usable with `Action_Open` (@1149). It opens for 10 seconds, then shuts unless the player is inside (@196-549).
- Child `Ladder` (`BP_Ladder_C`) is enabled while it is open (@3220).
- Success unlocks the challenge `FGC_Hogwarts_Secrets`.

For the mod: say "fire bowl, lit or not lit, symbol 1 to 4" on approach and after a turn; "manhole open" and "closed". Which picture belongs to each number cannot be known from code (texture); somebody sighted must look once. Until then "symbol 1" is enough to compare with the marks on the bridge, if those are described too.

## 3. Collectibles that never show a prompt

### Dragon brazier
`C/RiggedObjects/Environments/DragonBrazier/BP_Brazier_Incendio_Dragon.txt`, class `BP_Brazier_Incendio_Dragon_C`
- A field guide page flies out when it is lit. No cognition component, no prompt.
- `OnHitBySpell` @1974-2270: names `Incendio`, `IncendioMaxima`, `Confringo` light it; `Glacius`, `GlaciusMaxima` put it out.
- Then `PuzzleComplete`; the page is spawned as `BP_FieldGuidePage_Reward_C` in the field `Page`.
- State by `InteractiveObject:GetState`: 34 = solved and the page is out, 32 = finished.
- It can be targeted only after the spell is learnt: `SpellManagerBPInterface:IsUnlocked("Spell_Incendio")` (`UpdateTargetable` @4898-5062).
- It removes itself if `BeaconManager:IsActorBeaconComplete(self)` (@1628).

### Levioso statue
`C/RiggedObjects/Environments/Hogwarts/Statues/Guardian_Leviosa_Statue/BP_Guardian_Leviosa_Statue.txt`, class `BP_Guardian_Leviosa_Statue_C`
- Same plan: `OnLevioso`, page in `SpawnedFieldGuidePage`, needs `Spell_Levioso` (@3917-4081), states 34 and 32.
- A child actor `BP_HM_HW_MappedItems_Marker` puts it on the minimap.

## 4. Things the scan cannot find

`scan.lua` lists owners of `CognitionStimuliSourceComponent`, puzzle parts and HUD beacons. The game's high contrast mode marks more: every actor below calls `AddActorToHighContrastGameplayBucket` in its Blueprint, but its own file declares no cognition component. (An inherited or child component is possible; check in the game.)

- Ways and doors: `BP_BreakableDoor`, `BP_DepulsoDoor`, `BP_Ladder`, `BP_GryffindorEntrance`, `BP_HufflepuffEntrance`, `BP_RavenclawEntrance`, `BP_CavDun10_HiddenWall_A`, `BP_HST01_Portcullis_Spinner`, `BP_Vault_Castle_Door_StairsRepair`, `BP_GM_GoblinGrate`.
- Puzzle parts: `BP_Moth`, `BP_MothSpinner2`, `BP_WindSpinner`, `BP_Reparo_Leviosa_Platform`, `BP_GM_Boiler` (its child `InternalBurner`), `BP_GM_PressureReleaseHandle`, `BP_HauntedSwitch`, `BP_HauntedLantern2`, `BP_EVJ_LeviosoKey2`, `BP_MessGroup2`, `BP_MessGroup3`, `BP_MessGroup4`, `BP_Brazier_Incendio_Dragon`, `BP_Guardian_Leviosa_Statue`.
- Collecting: `BP_Moonstone_L`, `BP_Moonstone_M`, `BP_Moonstone_S`, `BP_FlockingButterflies`.
- Flying: `BP_FlyingBroom_Platform`, `BP_BroomBalloon`, `BP_RingPostsGeo`, `BP_RingCourseEnd`, `BP_RaceMarkingArrow`, `BP_RaceTurboBubble`, `BP_RaceGhostOrb` (bucket 3).
- Danger, bucket 3: `BP_DevilsSnareAmbient_Base`, `BP_DevilsSnareAmbient_Mound`.
- Travel: `BP_FastTravel_Brazier`.
- `BP_SuitOfArmor` only takes itself out of the bucket (decor).

Class names have `_C` at the end. Use a fixed list of classes with own words; other notes describe the state fields of most of them.

### The game's own rules for "useful thing"
`P/FXUtil`
- `DA_AutoTrigger_HighContrast_Item`: registered for `AISense_CogGroup_Interact`, not hidden, and class not `PersistentBreakable` or `SpiderWeb_Interactive`.
- `DA_AutoTrigger_HighContrast_Lockable`: class `Lockable`, within door distance, and either it can open or its action is one of Interact, Open, Close, Enter, Use, Unlock, Search, Start, Investigate and it is not greyed out.
- `DA_AutoTrigger_HighContrast_Character`: leaves out actors tagged `Ghost`, `PortraitCharacter`, `FleshCached`.
- `DA_HighContrastGameplay_Conditions_Default`: high contrast is off in cinematics, on a black screen and in the front end.

### Useful fields of the component
`UCognitionStimuliSourceComponent` (`H/Cognition.hpp` 395)
- `TargetText`, `CalloutAction`, `CalloutType`, `CalloutBlipType`, `CalloutInteractDistance`.
- `bGrayOutButton`: the prompt is grey, the thing cannot be used now.
- `bDisallowInteractInCombat`.
- `IsRegisteredForSense(sense)`: a thing used up is unregistered, not destroyed. `scan.lua` tests neither this nor `bGrayOutButton`.

## 5. Doors and boxes that refuse in silence

### Room of Admittance
`BP_RoomOfAdmittance_Door_C`, action `Action_Open`
- Needs the item `KeyOfAdmittance` (`InventoryManagerInterface:GetCount` @1411).
- Without it only the animation `AnimBP.OpenFailed` shakes the door (@2279); no text at all.
- With it the controls are off for about 19 seconds (@1563, @647).

### House chest
`BP_HouseChest_C`, `TargetText` key `HouseChest`, action `Action_Place`, item `HouseToken`
- `CognitionStimuliSource.bGrayOutButton` is true when the player holds no token (@1892, @2897).
- `AnimBP.NumTokens` out of 16 is shown by the chest itself only. A voice speaks at 2, 6, 10, 14 and 16.
- `House` must be the player's own house (@3181).

### Dragon platform lever
`DragonPatformLever` (the game's spelling), mission AVM_02
- Accio ring in the field `As BP Accio Ring`; it can be aimed at only after the Hermes event `PrepareAccioRing` (@693-1254). Completes the condition `BlueprintPullRing`.

### Beast in a trap
`BP_BeastInTrap_C`: `Locked?`, component `BP_PadlockComponent`, Interact sense, no text. Say "trapped beast, locked".

### Toad statue
`BP_FastTravel_Statue_Toad_C` (file `BP_FastTravel_Statue_TOad.txt`): `TargetText` = `FastTravel`, action `Action_Enter`, Hermes driven, cognition is taken off during the trip. The scan can name it.

## 6. Time, season, weather

### Time
`UScheduler` (`H/GameScheduler.hpp` 40); `StaticFindObject("/Script/GameScheduler.Default__Scheduler"):Get()` (path derived from the header name; the result can be null in the front end)
- `GetSimulatedHourBP()`, `GetSimulatedMinuteBP()`, `GetSimulatedTime24BP()` (2130 = 21:30). The game's scripts use these three.
- `IsNight()`, `IsDay()`, `GetCurrentSeason()`, `GetDayOfTheWeek()`, `GetMoonPhaseBP()`. `GetActive()` first tells whether there is a clock.
- Delegates `OnStartNewDay`, `OnInitiateEndOfDay`.
- Night is not one thing. Astronomy tables: before 5:00 or from 20:00 (`C/Gameplay/Telescope/BP_Telescope.txt` @5775-5909). Firefly bridge of the treasure map: before 6 or from 18 (`BP_TV_FireflySpline.txt`, `CheckNighttime`). Night locked dungeon entrance: `IsNight()` (`BP_DungeonLOCs.txt`, `DayNightCheck`).

Why the player needs it: the game says "at night" in many places, for example the keys `CURR_Infiltrator_Token_desc` (Demiguise moons only at night), `CreatureAttribute_Nocturnal_desc`, `COM_25_BirdsofaFeather_QuestActive_TaskObj01`, `COM_36_FamilyJewels_QuestActive_TaskObj01`, `FIG_01_TomesandTribulations_QuestActive_TaskObj03`, `Hint_Telescope_Day`. Changing it: `Menu_Wait`, `Menu_Wait_Description` on the map.

### Season
- `ESeasonEnum` (`H/Engine_enums.hpp` 2981): Invalid 0, Fall 1, Winter 2, Spring 3, Summer 4.
- Text keys: `PhotoModeSeasonFall`, `PhotoModeSeasonWinter`, `PhotoModeSeasonSpring`, `PhotoModeSeasonSummer`; label `Menu_Season`.
- There are no text keys for "night", "day" or kinds of weather: use own words.

### Weather
`UWeatherMasterComponent` (`H/Weather.hpp` 1735), static functions with out parameters
- `IsRaining(ctx, out bIsRainStorm, out RainStormType, ...)`, `IsSnowing(...)`, `GetCurrentWeather(ctx, out)`, `GetWeatherWind`.
- Out parameters are awkward in UE4SS. Safer: the live component's fields `CurrentLocalSequence` (name, for example `Winter_Snow_01`, `Fall_LightRain_01`, `Summer_Stormy`) and `CurrentSeason`. Names are in `P/Weather/Content/D_WeatherSequences.txt`; search in them for Snow, Rain, Stormy, Misty, Overcast.
- `EWeatherSurfaceStormType`: None 0, Light 1, Normal 2, Heavy 3, Torrential 4.
- Rain, wind and thunder have sound; snow and mist do not. Weather has no effect on play that was found in scripts, so it is comfort only.

## 7. Movies

### How they run
- Prerendered films are Bink. `USceneAction_PlayBinkMedia` (`H/SceneRig.hpp` 1943): `MediaSource`, `SubtitlesDataTable`, `BinkMediaPlayer`. State `USceneActionState_PlayBinkMedia` (1480): `Widget`, `BinkMediaPlayer`, `OnMediaOpened(OpenedUrl)`.
- Widget `BP_UI_PlayBinkMedia_C` (`C/Cinematics/SceneActions/PlayBinkMedia/`): text block `Subtitle`. It is not the normal subtitle widget, so the hooks in `hud.lua` do not hear film subtitles. The voices are heard anyway; it matters for people who play in a language with no voices of its own.
- `UBinkMediaPlayer` (`H/BinkMediaPlayer.hpp` 14): `URL`, `GetUrl()`, `GetTime()`, `IsPlaying()`, delegates `OnMediaOpened`, `OnMediaReachedEnd`.
- To know the film: when a `BP_UI_PlayBinkMedia_C` is constructed or appears, read `MP_PlayBinkMedia`'s `URL`. It ends in the file names below. The value of `URL` in the running game must be checked.

### Films with speech and subtitle tables
Rows are `SceneAction_PlayBinkMedia_SubtitleLine` {`Key`, `StartTime`, `EndTime`}; `Key` is a text key such as `guardian1_10358`.
- P0 intro, P1A and P1B Rackham, P2 Charles, P3 Niamh, P4 Isidora, P5 Bakar. Tables `DT_CIN_P*-subtitles` beside the film.

### Films without speech tables: need one spoken sentence
- `CIN_SF` summer to autumn, `CIN_FW` autumn to winter, `CIN_WS` winter to spring: the season changes for good.
- `CIN_OWL` end of year examinations, `CIN_SUN`, `CIN_TL` time of day.
- `CIN_HW` first sight of Hogwarts, `CIN_HM` montage of the first weeks, `CIN_HL` castle loop behind the intro loading screen (`UI_BP_IntroLoadingScreen`).
- `CIN_CREDITS` (`UI_BP_Credits`), `CIN_EU` legal notice.
- Contents above are taken from the folder names; somebody must watch the films to write true descriptions.

### Small films in menus
- `C/Movies/SpellPreviews`, Talents, Tutorials; used from `C/UI/MediaPlayer/UI_DT_Videos` and `C/UI/Tutorial/UI_DT_NewTutorials`. The text beside them says the same.
- `USceneAction_AccessibilitySubtitle` (`LocDirectKey`, SceneRig.hpp 1586) exists. A search of the scripts found no user.

## 8. Subtitles

`C/UI/HUD/Subtitles/UI_BP_Subtitle.txt`, native parent `USubtitles` (`H/Phoenix.hpp` 45863)
- `BPAddSubtitleEvent(SubtitleData, ResolvedSubtitle)` and `BPAddStandaloneSubtitle(ResolvedSubtitle)`: hooked.
- `BPUpdateStandaloneSubtitle(ResolvedSubtitle)` (@15): changes the text of the standalone line. Not hooked in `hud.lua` (lines 129-130), so the new text is not spoken.
- `FAudioDialogueLineData`: `VoiceName`, `bIsEmote`, `bForceSubtitle`, `AudioPriority`, `LineID`, `DurationSeconds`. The game does not show emotes unless `bForceSubtitle` (@974-1117); the mod speaks them.

## 9. The game's own accessibility

### Audio visualiser
- Option `PhoenixGameSettings:GetAudioVisualizer()`. Manager `UUIAccessibilityManager` at `MapSubSystem.AccessibilityManager` (Phoenix.hpp 34434, 46820).
- Event numbers and functions: see hud_map.md and dungeons_vaults.md.
- Widget `BP_HUD_Audio_C` (`C/UI/HUD/AudioVisualizer`): on `Construct` (@114-278) it calls `ActivateAudioCues` with its `CuePanel` only when the option is on, otherwise `DeactivateAudioCues` (@413).
- Ranges in `C/UI/HUD/Accessibility/UI_DT_AccessibilityAudioCueIconTable`: mostly 2000 cm; alert, destructible, door and negative 1000; hit 10000.
- Script callers, the only ones a hook will surely hear: `BP_HW_Revelio_Chest` @45 (type 0), `BP_GhostDoor` @711 (type 7), and the ability task `AblPostAccessibilityAudioCueTask` in `ABL_Creature_BecomeAware` and the Graphorn taunts. The rest is native.
- So it is no replacement for the polling in combat.lua and stealth.lua. If wanted, read the children of `CuePanel` with the option on.

### Menu reader
- `UUIManager` static functions (Phoenix.hpp 47030-47116): `IsMenuReaderSupported`, `IsMenuReaderCurrentLanguageSupported`, `SetMenuReaderEnabled`, `IsMenuReaderEnabled`, `IsMenuReaderBusy`.
- The first start screen `UI_BP_FirstFlowAccessibility_C` turns the reader on by itself in its special mode (@764). `menus.lua` 331 already warns once when it is on.
- `UI_BP_Settings_Accessibility_C` hides the reader rows when unsupported (@9833-10345). Hint keys: `AudioVisualizer_desc`, `HighContrastMode_desc`, `TextHighContrastMode_desc`, `PathLine_desc`, `Menu_MenuReader_desc`, `MenuReaderLanguageNotSupported_desc`.

### Settings that can harm the mod
`UPhoenixGameSettings` (Phoenix.hpp 38815-38880)
- `MonoAudio`: the game's own sounds lose their direction. The mod's own sounds are played outside the game, so they should not be touched (test).
- `UseMinimalHud`, `ShowNotificationElements`, `ShowTutorialElements`, `ShowMissionElements`, `ShowEnemyDamageElements`, `ShowTargetName`, `ShowTargetHighlights`, `ShowHudBeacons`: they hide widgets. Hooks on hidden widgets may stop (guess; test).
- `SubtitlesEnabled` false: no subtitle hooks (guess; test).
- `ControllerRumble`, `AlwaysUseCameraAiming`, `bAccessibilitySpellToggle` are useful to know when giving help.

### High contrast
- `APerWorldAccessibilitySettings` (`H/AccessibilitySettings.hpp` 13): `CurrentTarget` and `OutlineTarget`, weak pointers to the actors that are targeted and outlined now. Possibly filled only while the mode is on. `hud.lua` already gets the target from `SetCurrentTargetActor`, which is good enough; `OutlineTarget` would be new.
- `ActorIsInHighContrastGameplayBucket(Actor, Bucket, out bFound)`.

## 10. Roads

- `C/Data/DA_MapRoadSplines` = `UMapPathData.AllPaths`, each a `UMapPath` {`Path` array of points, `Length`, `Width`, `IntersectedPaths`, `PathTags`} (Phoenix.hpp 34207-34231).
- In memory: `UPathNavigationManager.AllRoads` (38295) and `UOverlandPathFinder.AllRoads` (38054). `UOverlandPathFinder.ClosestPathToStart` is the road nearest to the start of a search.
- Use: "on the road", "road 40 metres north-east", or a guide goal at the nearest road point. Roads are flat and free of obstacles, so a blind player walks best on them.
- `DA_MapFlightSplines` is empty.
- Many points: search once a second at most, or keep a coarse copy.

## 11. Place names

`C/Data/DA_CleanNameToDisplayName.txt`: `CleanNameToDisplayNameMap` {`Key` volume name, `DisplayName` text key, `bShowBanner`, zoom values}
- 211 entries, 71 without a banner: castles (`SubregionNameJerpointCastle` and others), vendors' stands (`HM_ThomasBrown`), Dark Arts arenas, bandit camps with raw names (`Cluster_...`).
- Useful for a "where am I" key: the castles. Skip values that start with `Cluster_` or a tab character, they are not real names.

## 12. Effects that look like warnings

- Low health: `C/VFX/Screen_FX/Danger/VFX_BP_ScreenFX_LowHealth` red edges. The game plays a heartbeat with it (`UI_LowHealth_Heartbeat_Loop_Start`), so nothing is missing.
- Ground blasts with a warning time: a mark on the ground, then the blast. Base class `AMunitionType_AOE_MultiFX` (Phoenix.hpp 13478): `AnnounceTime`, `WarningTime`, `AnnounceHomingSpeed` (above 0 the mark follows its target during the announcement), `m_radiusEnd`, `bUnblockable`. The actor exists from the start of the announcement; its position is the centre. Values in `C/Gameplay/Munitions`:
  - `BP_AOE_GoblinChieftain_C`: announce 2.0 s, warning 1.0 s, radius 250. Shows the decal `VFX_BP_Decal3D_GChieftani_AOE_C`.
  - `BP_AOE_DWPoacher_C`, `BP_AOE_DWExtortionist_C`: 0.5 s and 0.3 s, radius 250.
  - `BP_AOE_TombProtectorBoss_C`: 10 s and 10 s (upper limits, ended by the boss), radius 1250.
  - All four are unblockable. They have announcement sounds of their own (`AnnounceMotionFX`), but nothing says how far the edge is. Only these four files set the two times.
  - For the mod: `NotifyOnNewObject` on these classes, wait one tick for the position, then a tone at the centre and "ground blast, move out" while the player is within `m_radiusEnd`; a second short sound once outside. Whether the parry callout of the HUD also comes for them must be tested, to avoid saying it twice.
- Puzzle door signs: `VFX_BP_PuzzleDoor_Symbol_C:Pass()` and `Fail()`, `Setup(Index)`: a sign lights up right or wrong. Blueprint events, can be hooked. See dungeons_vaults.md for the doors.
- `BP_VFX_PensieveLightWall_C`: `StartWall()` / `EndWall()`, `SwitchOn` / `SwitchOff`: a wall of light that blocks the way until the fight ends. Say "way closed" and "way open".
- `BP_VFX_CorruptionGooField01_C`: picture only, no damage and no overlap in it.
- `VFX_BP_BattleAreaLight`, `VFX_BP_Fiendfyre`, `VFX_BP_BoH_BGDestructible`, tower melt doors: picture only.
- `VFX_BP_FeatherTornado_C`: moves the player by itself, controls are off (`FullBodyBusy`).
- `VFX_BP_HM_TScrolls_BookcaseStairs_C`: stairs out of a bookcase in Tomes and Scrolls. `Stairs Active` tells if they can be walked, `Blocking Volume` bars them before.

## 13. Decor only

Suit of armour kit (dances), busts that look after the player, gargoyle that talks, toad choir, book shelves that wake, squid tentacles and fish in the lake window, gorgon painting (`SimpleInteractObject` without text), portrait paintings (the Fat Lady speaks different lines at night and to other houses).

## 14. Never call or hook

- Weather: `SetOverrideWeather`, `SetDefaultWeather`, `PushWeatherOverride`, `PopWeatherOverride`, `NextSequence`.
- Scheduler: `Advance*`, `SetCurrentTime`, `StartNewDay`, `InitiateEndOfDay`, `StopTime`, `Pause`, `BeginFirstDay`.
- `UPhoenixMMCommandImplementations` (Phoenix.hpp 39230, `QAGodMode`, `QAKillNearestEnemy`, `QAGoToPosition`, `QALevelUp` ...), `UGmCheatManager` (31981), plugin Mastermind, HiveMind (bug reports to the developers), HoverDrone, ConsoleMacros, WImguiFriendlyStats.
- `CheatButtonSuccessPressed`, `CheatButtonFailPressed` (47621, 47651) in the lock and spell minigames.
- `MapSubSystem:TeleportToListIndex`, Hermes event `EnableAllSpellsChanged`.
- `UMenuReaderTestScreen`, `PhoenixGameSettings:TestHighContrastMode`, and functions with `ImmediateVeryDangerous` in the name.
- PeevesPlugin is developer interface, not the poltergeist.
- Developer key bindings stand in `data/DefaultInput.ini` 518-602 (for example Page Up and Page Down `UpdateAbleDebugTarget`, Ctrl+H `DEBUG_ToggleHoverDrone`, Ctrl+P `DEBUG_TogglePause`, W and S `DEBUG_CheatMiniGame` / `DEBUG_FailMiniGame`). They seem dead in the shipped game. If a mod key on one of them does something odd, look there first.

## 15. Smaller findings

- Armour kit prints debug text to the screen; do not read raw `PrintString` output.
- Colours in the avatar creator: the colour presets (`AvatarPresets`, hair, eye, skin, make-up) have empty values in the copy, so no colour names can be made from data. They need one look by a sighted person.
- `SubtitleSettings:GetAudioPriorityCutoff` could be used to skip unimportant chatter.
- Emotes in subtitles could be skipped as the game does: test `bIsEmote` and not `bForceSubtitle`.
- A field guide marker child `BP_HM_HW_MappedItems_Marker` shows which statues the minimap marks.

## 16. Cannot be known without the game

- Which bowl picture each number shows.
- Whether listed classes without a component get one from a parent or child actor.
- Whether widget hooks still fire with the Show options off or subtitles off.
- What `UBinkMediaPlayer.URL` holds, and what the silent films show.
- Whether `CurrentTarget` and `OutlineTarget` are filled with high contrast off.
- Whether audio cue events pass the script layer when C++ sends them.

## 17. What was read

- Read: scripts of the RiggedObjects and VFX Blueprints that react to the player, movie and subtitle Blueprints, loose Data files, weather and time headers, accessibility headers and tables, FXUtil rules.
- Searched by pattern only: meshes, materials, animation Blueprints, Niagara, avatar and gear presets, DayNight and Weather curves, Editors, DirectorCam apart from photo mode, cfcore_ui, ModSupport (see options_shops_mods.md).
