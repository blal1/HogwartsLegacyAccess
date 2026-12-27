# HUD, map and orientation

Research notes for the accessibility mod. Read from the game's extracted files only; nothing here was tried in the running game.
Paths: `C/` means `Phoenix/Content/` of the extracted copy, `hpp` means `headers/Phoenix.hpp` (number = line), `pos` means the position inside a decompiled function.
The headers print `void` for every return type; the return types below come from `data/slim.txt`.

## Must be checked in the running game

- Whether the native map widget (`UMapBase:GetMapWidget()`) answers `IsInViewport` with true.
- Whether `MapSubSystem.MapIcons` and the `...LocationList` arrays are filled while the map is closed.
- Whether `GetGuidePath` keeps an old trail after the golden trail has ended.
- What `GetMissionLogDataBP` returns when the quest page was never opened.
- What `MapHogwarts:GetMapLocationName()` returns while the map is closed.
- Which distance unit the balloon group actors stream in at.

## Map screens

### Classes

- `UMapScreenBase` (hpp 34250) extends `UTabPageWidget` (hpp 45977) extends `UPhoenixUserWidget`. It is not a `UScreen` (hpp 44493).
- Concrete widgets: `UI_BP_OverlandMapScreen_C`, `UI_BP_HogwartsMapScreen_C`, `UI_BP_HogsmeadeMapScreen_C` (`C/UI/Map/`).
- The open `Screen` is `UI_BP_FieldGuide_C`. Its map tab holds `UI_BP_FG_Map_C`, an empty page that calls `MapSubSystem:ActivateMap()`. The real map widget is created natively.
- `MapSubSystem` (hpp 34336) is a game instance subsystem: `UIManager:GetMapSubSystem()` or `FindFirstOf("MapSubSystem")`.
- Detect an open map with `MapSubSystem:IsMapActive()` (hpp 34606), then `GetActiveMap()` (34670, may be null) and `GetMapWidget()` (33750, may be null).
- `GetActiveMapType()`: 1 overland, 2 dungeon, 3 Hogwarts, 4 Hogsmeade, 5 sanctuary, 6 tent, 7 tutorial.
- The field guide skips the map tab in dungeons (`ShouldSkipPage`, uses `MapSubSystem:IsDungeon()` and `UIManager:IsMenuTabHidden`). There is no map in a dungeon.

### Consequence in the mod

- `menus.lua` 70 looks only at `FindAllOf("Screen")` when it polls. Line 343 then waits for a name with "MapScreen": this can never be true, so `TRAVEL_HELP` is never spoken.
- Line 99 adds the Floo list for "MapScreen" or "FG_Map". Neither is a `Screen`; the list appears only if the key-press path finds the map widget as an in-viewport `PhoenixUserWidget`.

### Keys on the map (`data/DefaultInput.ini` 206-210, 355, 435-443, 615, 769)

- M opens the map (`UMGMapScreenToggle`), Z and X change the map, Space travels, right mouse sets the waypoint, F waits, A and D (with W and S) move the cursor.
- `EUMGInputAction` values: 23 waypoint, 24 fast travel, 27 go to quest log, 28 wait.
- Actions work only when `GetMapFadeState()` is 0.
- Waypoint: `UMapBase:PlaceWayMarkerBP()` (33733). It acts on the hovered icon: on a mission icon it tracks the mission, elsewhere it sets the waypoint at the cursor.
- Travel: castle and village icons switch the map (`ActivateMapByType`), others need `MapSubSystem:IsFTPointValidPreFIG01b(id)` (34613) and then `DoFastTravel()`.
- Wait: `MapBase:AdvanceTime()` (Overland screen, pos 2639), only if `IsWaitAvailable()`; that one returns a number, not a boolean.

### What the hover already says

- `C/UI/Menus/FieldGuide/Map/UI_BP_MapToolTip.txt`, `GatherMenuReaderStrings`: title, item counts, description, legend, open missions, requirements, level, rewards, tasks.
- It is spoken through the game's `ReadMenu`, but only when the mouse or stick cursor is on an icon. A blind player has no way to aim it.
- Not said even then: that the mission is the tracked one (`IsFocusMissionBP` only changes the look, line 2221), that the level is too high (red colour), that a needed spell is missing, and the distance.
- `MapSubSystem:MapLerpToIcon(X, Y, Z, Speed)` (34567) moves the map to a place; `UMapBase:SetHoveredIcon(icon)` (33728) makes an icon the hovered one.

### Map buttons

- `OverlandButton`, `HogwartsButton`, `HogsmeadeButton` carry a picture `MissionsAvailable`: "there are quests on that map". Shown by `ShowOverlandMissionsAvailable`, `ShowHogwartsMissionsAvailable`, `ShowHogsmeadeMissionsAvailable`. Never in the spoken text.
- Maps can be locked: lock names `MapHogsmeadeMapLocked` and `MapOverlandMapLocked`.

## Places and beacons

### Data

- `UBeaconInfo` (hpp 24669): `BeaconType`, `BeaconSubType`, `BeaconName`, `BeaconLocName`, `BeaconState`, `BeaconWorldPosition`, `FastTravelLocationID`, `BeaconHandle`, `DescriptionShort`, `ParentActor` (weak, often null).
- `UMapIcon` (hpp 33962): `BeaconInfo`, `IconType`, `GetBeaconName`, `GetBeaconDescShort`, `GetBeaconWorldPosition`.
- `MapSubSystem.MapIcons`: icons of the active map.
- Ready lists in `MapSubSystem` (hpp 34401-34431), arrays of `UBeaconInfo`:
  - travel: `OverlandFastTravelLocationList`, `HogwartsFastTravelLocationList`, `HogsmeadeFastTravelLocationList`
  - broom: `OverlandBroomPlatformLocationList`, `OverlandBroomRaceLocationList`, `OverlandBroomBalloonLocationList`
  - exploration: `OverlandSphinxPuzzleLocationList` (Merlin Trials), `OverlandTreasureVaultLocationList`, `OverlandAstronomyLocationList`, `OverlandAncientMagicLocationList`, `OverlandDungeonsLocationList`, `OverlandHamletLocationList`, `VendorsLocationList`
- `MapSubSystem:GetMapBeaconsNearLocation(Location, Radius)`, `GetMapBeaconFromName(name)`, `IsBeaconComplete(name)` (34621).

### Beacon types used here (`headers/Phoenix_enums.hpp` 735)

- 4 main mission, 5 side mission, 6 mission area, 7 active mission, 8 relationship mission, 60 assignment
- 9 waypoint, 10 dungeon, 17 treasure vault, 30 and 31 Floo Flames, 34 Merlin Trial, 40 ancient magic, 41 astronomy, 56 landing platform, 61 vendor, 70 broom race, 72 balloons

### Beacon states

- 1 hidden by fog, 2 undiscovered and hidden, 3 undiscovered, 4 discovered, 5 incomplete, 6 locked, 7 unlocked, 8 and 9 fast travel locked and unlocked, 11 completed.

### What a sighted player may see (`C/UI/Map/UI_DT_MapTIerTable.txt`)

- Each row is type plus state, with five zoom steps of dot, icon and name.
- Shown at some zoom: main and side missions, assignments, dungeons, Merlin Trials, vaults, astronomy tables, ancient magic, landing platforms (undiscovered and incomplete), discovered broom races, Floo Flames (over the fog too).
- Never shown: demiguise statues, bothies, balloon sets, undiscovered broom races, completed vaults, astronomy tables and platforms.
- A list that follows this table and skips states 1 and 2 gives no more than the map gives.

### Names

- Titles: `Map_SphinxPuzzle` "Merlin Trials", `Map_BroomPlatforms` "Landing Platforms", `Map_TreasureVault`, `Map_Astronomy`, `Map_AncientMagicHotspots`, `Balloons`, `BroomPlatform` "Landing Platform", `WayMarker` "Waypoint".
- Castle places: `HOG_*` keys, village shops `HM_*`, Floo Flames `FT_HW_*`, hamlets `Hamlet_*`, regions `RegionName*`. All resolve in the text file.

## Quests with positions, without the map

- `MissionManager` (hpp 35164), reached by its static `Get()`.
- `GetMissionLogDataBP(out OutTrackedMissionIndex)` returns an array of `FMissionLogData` (hpp 5236): `MissionID`, `MissionTitle`, `StepJournal`, `TaskStates` (`DisplayName`, `IsComplete`, `RuntimeValue1`, `RuntimeValue2`), `MissionLevel`, `SuggestedMissionLevel`, `IsTrackable`, `IsComplete`.
- `GetMissionBeaconWorldLocationBP(MissionID, out WorldLocation)` returns true with the position. `GetMissionBeaconBP(MissionID)` returns the `UBeaconInfo` or null.
- `SetMissionLogFocusMissionBP(MissionID)` tracks a quest; the quest page calls it (`C/UI/Menus/FieldGuide/Quests/UI_BP_FG_QuestsScreen.txt` 558).
- `SetMapCursorToMissionLocationBP(MissionID)` puts the map cursor on the quest (same file, 598).
- `IsFocusMissionBP(MissionID, "None")` tells whether it is tracked.

## Route and destination

- `PathNavigationManager` (hpp 38261).
- `GetPath()` (38331): the live route of the minimap. `GetGuidePath()` (38337): the points of the golden trail, which exists only after the guide charm. `HasGuidePath()` (38326) tells if there is one.
- The trail actor `AGuideSpline` (hpp 12511) has a time limit and a maximum distance from the player, so its points begin where it was cast. The mod asks for `GetGuidePath` first (`guide.lua` 17).
- `FindPath(Start, End, out OutPath, out OutMissingHogwartsSection)` (38343) returns a boolean: a route between any two points. Usable for a thing chosen in the scan, where the mod points straight at the thing and so through walls.
- `HasDestinationLocation(false)` is false when the goal is only a search area, `HasDestinationLocation(true)` is true then. `IsLocationInAreaBeaconArea(Location)` (38324) tells whether a point lies inside it. The minimap keeps the same as `InSearchAreaState` (34830).
- `GetElevationChangePoints()` (38338): places on the route where the floor changes; the minimap draws them as up and down arrows. `UMinimapBase` holds the thresholds (`MinYElevationDist`, `MinYElevationDistHogwarts`).
- `SetWaypointPathTarget(points)` (38308), `AddWaypointPathTarget(point)` (38352), `SetStaticPathTarget(point)`, `ClearWaymarkerTarget()`. The map itself uses `PlaceWayMarkerBP`; the path functions have no caller in the scripts, so test them before use.
- `UPathNavigationManager` has a delegate `OnNavigationPathUpdated`.

## Where am I

- Outside: `MapSubSystem:GetCurrentPlayerRegionInfo()` (34661) returns `FMapWithinRegion` (4948): `Region`, `SubRegion`, `LevelRegion`, `InnerLevelRegion` (actors, may be null) and `RegionName`.
- Region names and enemy levels: `C/UI/Map/UI_DT_RegionSplineNames.txt` (`RegionLocName`, `EnemyLevelMin`, `EnemyLevelMax`); in memory `MapSubSystem.RegionSplineLocNameMap` and `RegionSplineEnemyLevelMap`. After a new game plus, the `_NGP` table counts. Text key for the level: `RegionEnemyLevel` "Enemy Level".
- In the castle: `MapHogwarts:GetMapLocationName()` (33951) and the event `HandleMapLocationChanged(Caller, CurrentMapLocationName)` (33944). Names are `HOG_*` keys.
- Room markers: `UMapMarkupComponent` (hpp 34090) with `RegionName`, `Type`, `ShowBannerWhenEntering`, `IsRoom`, `IsStairs`, `IsFloor`. Rooms with `ShowBannerWhenEntering` false pass without a banner, so the mod says nothing there.
- Database `PhoenixShipData.sqlite`: `MapHogwartsLocations` (42 places with coordinates and wing), `HogsmeadeMapLocations` (17), `HamletLocations` (11), `DungeonEntrances` (47), `FastTravelLocations` (176), `HogwartsMapIconTable` (flame to place).

## Floo Flames

- Data: `FTravelLocation`: `LocationID`, `BeaconLocation`, `WorldName`, `bIsFloo`, `bShowOnMap`. `BeaconLocation` gives the distance, `WorldName` the group.
- `travel.lua` sorts by name only (line 33), tests only the general `IsFastTravelAvailable()` (line 13) and not `IsFastTravelAvailableForLocation(id)` (hpp 31144) nor `IsFTPointValidPreFIG01b(id)`, which the game's map uses.
- The game's own list `FastTravelList` on the map shows locked entries with 50 percent opacity and ignores clicks on them.
- The map can travel to the flame nearest a quest: legend `Legend_TravelClosest`, field `UMapBase.ClosestFastTravelIcon`.
- The flame actor `BP_FastTravel_C` plays a loop sound (`BP_FastTravel_Flame_Loop_Start`), so it is audible from near.

## Broom targets

### Balloon sets

- `BP_BalloonGroup_C` (`C/VFX/Mechanics/Broom/Balloons/BP_BalloonGroup.txt`): one actor per set, five child actors `Balloon 0` to `Balloon 4` (`ChildActorComponent`, field `ChildActor`), `BalloonPoppedArray` (five booleans), `Time to respawn` = 30 seconds.
- All five must be popped before the popped ones come back. When the fifth goes, the group sends "BeaconCompleted", unlocks `FGC_Broom_Collect`, writes the save and destroys itself. A set that exists is therefore not done yet.
- `BP_BroomBalloon_C`: `IsHidden` tells whether it is popped at the moment; tag "BroomTargetable"; capsule 200 cm radius and 400 cm half height; bobs up and down. Fly into it to pop it. It plays `Zonkos_BalloonLauncher_Pop`.
- Hook for progress: `BP_BalloonGroup_C:BalloonPopped(Caller)`. The Blueprint path is `/Game/VFX/Mechanics/Broom/Balloons/BP_BalloonGroup.BP_BalloonGroup_C`; it must be loaded before it can be hooked.
- The set stays hidden while the lock `Vendor_Broom_Acquired` is closed (no own broom yet); check `IsHidden` of the balloons before announcing a set.
- Balloon sets are never drawn on the map. Announce them only by nearness (sight), not as a map list.
- Quest balloons use the flags `IsZSG`, `IsZSG2`, `IsZZM1`, `IsZZM2` and count as homework.

### Landing platforms

- `BP_FlyingBroom_Platform_C` (`C/RiggedObjects/Props/FlyToTarget/Meshes/BP_FlyingBroom_Platform.txt`): `PlatformActive` true = not done yet. Active ones carry the tag "GameplayRelevant".
- Done when the player overlaps the component `Cylinder` while active (pos 4666-4772 to 1054): then the ring turns, the braziers light up and the beacon is completed.
- Beacon type 56, set by `BP_OL_BroomActivity_Marker_M` pos 1286. Shown on the map from zoom 4.
- Texts: `BroomPlatform`, `BroomPlatform_desc` "Land your broom atop one of the landing platforms.", `FGC_Broom_Landing`.

### In the mod

- `scan.lua` 63-67 reads only `BeaconManager.CurrentProximityHudBeacons`. Neither actor class is a source of the scan or of `Flight.beacon`, which already guides through race rings.

## Minimap signals

`C/UI/HUD/MiniMap/UI_BP_MiniMap.txt`

- `InPOIRange(Caller, Int)` line 1314, `DistanceToPOI(Caller, Float)` 1308 (0 to 1), `POICollectedNotification(Caller)` 1295: pulse rings for something hidden near. Only with the talent tag `RPGAbility.Talent.PoiMap`; the game does the check itself.
- `SetIntrusionAlertOnBP(Enable)` line 1320: the player is in an area where they must not be seen. A picture only. State: `MinimapManager:GetIntrusionAlertOn()` (hpp 35021).
- `TurnOnCloudyMiniMapEvent` and `TurnOffCloudyMiniMapEvent`: the minimap is switched off by the place.
- The perception icons are the sight cones of enemies. A sighted player sneaks by them.

## Field guide pages (hot spots)

- `AFieldGuideHotSpot` (hpp 12002), Blueprint `BP_FieldGuideHotSpot_C`.
- Fields: `OuterRadius`, `HotSpotRadius`, `bInsideOuterRadius`, `bInsideHotSpotRadius`, `bHotSpotActive`, `bPageCollected`.
- Events: `EnteredOuterRadius`, `ExitedOuterRadius`, `EnteredHotSpotRadius`, `ExitedHotSpotRadius`, `UpdateOuterRadius(AngleRatio, DistanceRatio)`.
- The two ratios are the game's own "warmer and colder" for direction and distance; the controller rumbles by them. A mouse and keyboard player gets nothing but the picture.
- `Biped_Player:SetFieldGuideHotSpot(self)` is called on entering, with null on leaving. The page also has a shimmer sound.
- `POICollectedNotification` is sent on collection.

## HUD notices

`C/UI/HUD/UI_BP_PhoenixHUDWidget.txt` 1407-1762 lists the events. The mod hooks pickups, special items, ticker, flames, mail, out of area, hints and target. Not hooked:

- `OnAddChallengeUpdatedNotification(ChallengeID, ChallengeCategory, CompletedAmt, TotalRequired)` line 1472
- `OnAddChallengeCompleteNotification(ChallengeID, ChallengeCategory, CompletedLevel, TotalLevels, TotalInstancesForLevel)` 1501
- `OnAddCollectionObtainedNotification(CollectionItemID, CollectionCategory)` 1489 and `OnAddCollectionKnownNotification` 1495
- `ExperienceChangedBP(ExperienceChangedData)` 1713: `ExperiencePoints`, `PreviousExperiencePoints`, `ExperienceLevel`, `ExperienceLevelChanged`. Texts `Menu_ExperienceGain` "+{0} XP", `Menu_TalentPointGain`
- `OnAddCompanionLevelUpNotification(CompanionName)` 1647
- `UpdateOutOfAreaAlertTimer(Time)` 1510 and `HideOutOfAreaAlert()` 1515

How the challenge text is made: the id is the text key and holds "{0}", filled with the total (for example `FGC_Broom_Landing_000`). `UI_BP_ChallengeNotification` puts the counts behind it as separate numbers.

Error line: `UI_BP_ErrorMessage_C:DisplayErrorMessage(Key, DisplayTime)` (`C/UI/HUD/Notifications/UI_BP_ErrorMessage.txt`) shows a text key such as "not possible now". Not hooked.

## Counters and clocks

- `UI_BP_ChallengeHud_C` (`C/UI/HUD/Challenges/`): `SetChallengeTitle(Title)` text key, `ShowWave(WaveNumber)`, `ShowReadyText()`, `StartTimer()`, `StopTimer()`; field `TimeText`. Battle arena waves.
- `UI_BP_VaseCounter_C:VaseBroken(Caller, Int1, Int2)`: "Int1 of Int2".
- `UI_BP_AccioActivity_C` (Summoner's Court): `SetPlayerScore(PlayerNo, NewScore)`, `DisplayGameMessage(Caller, String)`, texts `ActivityAlertText` and `OpponentTitleText_1`.
- `UI_BP_FightClub`: duelling club, only skimmed.
- `UI_BP_LoadDoor_C:OnDoorLoaded()`: the area behind a door is ready; before that the player stands and waits at a picture.
- `BP_HUDTimer_C`: `StartCountdown(seconds)`, field `CurrentCount`, event `OnCountdownEnded`. In the readable scripts only found in its own file, so perhaps unused.

## The game's own sound picture

- `UUIAccessibilityManager` (hpp 46820), reached by `MapSubSystem:GetAccessibilityManager()`.
- `TriggerAccessibilityEvent(EventType, EventActor)`, `TriggerAccessibilityEventEnter`, `...Leave`, `TriggerAccessibilityEventDamage(EventActor, Location, Angle, Damage)`.
- Types: 0 interact, 1 footsteps, 2 spell caster, 3 alert, 4 beast roar, 7 door, 10 loot, 11 beast aware, 12 hit, 14 stealth detected, 15 Revelio bell.
- Meant for deaf players. Useful because it names the actor of an event: 14 "seen", 11 "a beast has noticed you", damage direction as an angle.
- Native code may call these without going through the script layer; then a hook hears nothing. Also they may only fire when the visualiser is on (`PhoenixGameSettings:GetAudioVisualizer()`).

## Smaller findings

- No-dismount and no-fly pictures: `UI_BP_NoDismount_C:HideNoDismount(CanDismount, CanFly)`. The picture tells the player beforehand that they cannot get off here. No script calls it; the caller is native. Zones: `ANoDismountZoneVolume` (hpp 14064), `ANoMountZoneVolume` (14071), `AMountHeightLimitVolume` (13386, field `FlyHeightOverride`).
- Wanted picture: `UI_BP_Wanted_C:ToggleWantedState(isWanted)`, driven through `HandleSetElementVisibility` pos 3127.
- Region popup `RegionInfoPopup`: enemy level and collected counts for the region under the cursor. Good candidate for a "what is left here" key.
- Dungeon entrance: `UI_BP_Dungeon_Interact_C:SetLocationName(Location)` holds the place name as a text key. `BeaconManager:GetDungeonReqirementsByName(DungeonName, out RequiredSpells, out CompletionSpells)` gives the needed spells (the spelling is the game's).
- Compass icons: `UHUDCompassIcon` (hpp 32074) knows `ShowDistance`, `SetDistanceValue`, `IsInPathedState`, `IsInLockedState`.
- `UI_BP_BroomChallengeAccept_C`: race name from `RaceId` as a text key, `PlayersBestTime`, `PlayersBestTimeName`.
- Boss meter: `UI_BP_HUD_BossMeter_C:TargetAcquired(Target)`, `TargetLost()`, with name and level.
- `DA_MapRoadSplines` and `DA_MapFlightSplines` hold the road and flight lines. `FindPath` is the simpler way to use them.
- `Data/MapData`: dungeon floor geometry only, no names.
- `Gameplay/Navigation`: obstacles and links for people and beasts, nothing for the player.
