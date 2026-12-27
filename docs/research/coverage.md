# Coverage: what a blind player still lacks to finish the game

Static comparison only. Nothing here was tested in the running game. Native function bodies are not available.

Paths: `C/` = `Phoenix/Content/` in the copy, H = `headers/Phoenix.hpp`, `data/` = the data folder of the copy. Numbers after "pos" are bytecode positions.

## How this was checked
- `data/ui_classes.txt` (526 screen classes) against all notes and the mod's Lua: 355 are not mentioned by exact name. Many are decoration or belong to a family that is described.
- Blueprints with logic (at least 4 functions and 3 signs of interaction): 276 are not named in any note. I read the ones that seemed to matter; **most of the 276 were only listed**.
- `MissionSteps` in `data/PhoenixGameData.sqlite` for tasks that need something no note describes.
- The mod's Lua as it was on 27 December 2026 around 18:45. Files were still changing that day, so check again before starting on an item.
- Only skimmed: world events, props, animations, `RPGSystems`, `Data`.

## Covered (described; much is already in the mod, untested)
| Area | Notes | Mod |
|---|---|---|
| Menus, saves, character creation, field guide pages | `menus.md` | `screens.lua`, `buttons.lua`, `menus.lua` |
| Options, shops, mods, tutorials | `options_shops_mods.md` | `screens.lua`, `buttons.lua` |
| HUD, map, Floo travel | `hud_map.md` | `hud.lua`, `travel.lua` |
| Walking, climbing, swimming, broom | `player.md` | `walk.lua`, `flight.lua` |
| Spells, tool wheel, combat | `spells_combat.md`, `enemies_npcs.md` | `combat.lua`, `wheel.lua` |
| Puzzles, trials, vaults, dungeons | `puzzles.md`, `dungeons_vaults.md` | `parts.lua` |
| Room of Requirement, beasts, stations, objects | `room_of_requirement.md`, `stations_objects.md` | `things.lua`, `scan.lua` |
| Quest data, warnings, beacons | `quests_data.md` | `guide.lua` |

## Not covered

### 1. Spell Menu (key T): putting spells on keys 1 to 4. Can block the story.
No note mentions it and the mod has nothing for it.
- Key: `UMGActionScreenToggle`, `data/DefaultInput.ini` line 449.
- Files in `C/UI/HUD/ActionBar/` (groups and ring items in its `SpellSelection/`, spell buttons in `C/UI/Common/Buttons/`): `UI_BP_ActionSelection_PC_C` holds `ActionSelectionSwitcher` with `UI_BP_ActionSelection_MKB_C` (keyboard and mouse) and `UI_BP_ActionSelection_C` (gamepad).
- **Keyboard and mouse: real drag and drop.** `UI_BP_SpellIconButton_C:OnDragDetected` puts the spell name in the operation's `Tag`; `UI_BP_SelectionRingItem_C:OnDrop` broadcasts `OnSpellDropped`; `UI_BP_SpellSelectionGroup_C:HandleSpellDrop(SpellName, GroupIndex)` (line 704) fills slot 0 to 3. A press or click does not assign. In the MKB file `OnSpellSelectedBP` (pos 4367) only plays an animation.
- Gamepad: hold the spell modifier and press a face button (texts `Legend_SlotTopNB`, `Legend_SlotRightNB`, `Legend_SlotBottomNB`, `Legend_SlotLeftNB`).
- Reading: when the mouse has rested on a spell for `HoverTimeGoal` (pos 5242), `HoverTimeMet` calls `ReadMenu`. So name and description may be spoken on hover. I found no reader text for the content of the four slots, the spell set, locked sets or the result.
- Where the game demands it:
  - ZSI_01 step 28.1 starts tutorial `EquippingSpells`. Closing the menu completes it only if `HasIncendioBeenSlotted` (MKB pos 1036-1249); otherwise `EquippingSpellsPC` starts (pos 2283).
  - `EvalSpellDiamond` ("Wait for the player to assign ..."): SNC_01 step 24.1 (Vanishment, main quest) and ZAB_01 to ZAB_05 step 29.1 (Accio).
  - Tools are slotted here too: `CaptureDevice`, `CreaturePettingBrush`, `CreatureFeed`.
- Options for the mod:
  - Call `HandleSpellDrop` on the group: same route as the mouse, so tutorial events should fire (to be tested). Groups are `loadout1` to `loadout4` in `UI_BP_CommonActions_PC_C`. Check `UIBlueprintFunctionLibrary:IsSpellOrToolBlacklisted` and that the set is unlocked.
  - `USpellManagerBPInterface`: `SetSpell(LoadoutIndex, SpellIndex, SpellName)`, `GetSpell`, `GetSpellsByGroup`, `NumLoadouts`. It may bypass the menu's own events. `GetSpell` and `GetSpellsByGroup` have out parameters.
  - State fields of `UActionSelectionScreenBase` (H 22711): `CurrentHighlightedItem`, `CurrentHighlightedItemIsUnlocked`, `CurrentHighlightedItemIsBlacklisted`, `TutorializedSpell`, `RequestedSpellSlotted`; event `OnRequestedSpellSlotted`.
- Unknown: whether native `CanExitScreen()` refuses to close during the tutorial.

### 2. The haunted shop boss (SNY_01)
`dungeons_vaults.md` covers parts of the place, not the fight.
- `C/Gameplay/Blueprints/HauntedShop/BP_FastidioFight.txt`: phases in `FightSequence`, `CurrentPhase`, `CurrentPhaseActionINT`; attacks in `E_FastidioAttacks` (Taunt, LightsOut, CamFlip, Boo, TriggerHappy ...); functions `ScrewAttack`, `FindItemsToThrow`, `EndGame`; places Atrium, Library, Final. Contact does damage (pos 48636).
- `BP_FastidioRockSmash_C`: falling object with a ground mark (`Decal`). `BP_ShootingObjects_C`: `TargetPlayer`, `Throw`.
- Needed: position of the ghost, a warning for thrown and falling objects, camera flip and lights out announced.
- Not established: how the ghost takes damage in each phase.

### 3. The final battle (FGS_01) between the fights
- `C/Environment/Sanctum_Dungeon/Blueprints/BP_RepositoryFlow.txt`: `CurrFlowState`, `OnFlowEnterState`, `OnFlowExitState`, arena, flying and gauntlet states. `BP_BattleFlow_C`: `BattleState`.
- `BP_FireBreathSection_C`: burning floor (`DamageCapsule`, `DamagePerSecond`, `DamagePeriod`).
- `BP_Repository_BreakingBridge_G2_C:BreakBridge`: the ground breaks. `BP_Battle_RockPile*`: only listed.
- `combat.lua` has the conjured dragon's vulnerable and invulnerable states, not the floor or the route.

### 4. Features switched off during quests
`SetGameFeature` in `MissionSteps` turns off Fast Travel (100 missions), Mounts, Auto-save and Player Spell Casting. No reason is given to the player; no note says how to detect it.

### 5. World events (optional)
`C/Levels/WorldEvents/` (about 380 files), no note. Most are scenery. Playable:
- `BP_WE_WNAT_Archway_C`, `BP_WE_WNAT_MazeLayout_C`: hedge maze, `HOMEWORK_Misc_HedgeMaze`. Walls rise (`RaiseMaze`), so any route must be asked for again.
- `BP_Loose_Snitch_C`: `HOMEWORK_Broom_CatchSnitch`.
- `BP_WO_SeekDiveSpot_C`: diving spots with loot.
- `BP_WE_FollowButterfliesNative_C`: butterflies to a chest; also sends `COM_11ChestOpened`, so quest COM_11 probably uses it.
- Seen by name or skimmed: `BP_WE_GhostChase_main`, `BP_WE_MooncalfMoves`, `BP_Super_Smash_Peeves`, `BP_WE_CharitableContribution`, `BP_CleanSweep`, `BP_WE_EnchantedScarecrow`.

### 6. Quest objects nobody described
| Object | Where |
|---|---|
| `BP_DragonFireActor_C`, `BP_NTR_EggDeliver_C` | NTR_01, getting past the dragon, returning the egg |
| `BP_HST01_AccioPlatformPuzzleManager`, `BP_DragonPatformLever`, `BP_DragonShield`, `BP_ForcefieldBlocker` | castle and dragon quests |
| `BP_COM24_Door_01_C` | COM_24, Hall of Herodiana |
| `BP_GT03_BreakableBrick`, `BP_GT03_Drill_C`, `BP_GT03_CaveInProgression_C` | goblin mine, pillars |
| `BP_GM_WingardiumRockSteps`, `BP_GM_PullPlatformDock`, `BP_GM_TrainCart`, `BP_CallCart` | mines |
| `BP_HW_BAS_PaintingFrame_C`, `BP_HW_Wendelin_PaintingFrame`, `BP_HW_Barrufio_PaintingFrame` | Hogwarts secrets |
| `BP_HW_OwlBell_Unmounted_C` | COM_20, bells to carry back |
| `BP_DM_RavOwl` | Ravenclaw page quest |
| `BP_MoonStonePiece` family | SNS_01, gathering moonstone |
| `BP_SlytherinEntrance` | the only house entrance missing in `parts.lua` |
| `BP_DH_Cloak_C`, `BP_DH_Stone`, `BP_DH_Wand` | FGB_01. The cloak has beacon `Quest_FGB_Cloak`; the other two only listed |

Simple doors opened by the quest itself need nothing: `BP_FIG_07_TombDoor_C`, `BP_EVL_ComplimentDoor_C`, `BP_EVL_CrucioDoor_C`.

## Partly covered

### 7. Following a companion
- 76 objective steps say follow, go with or stay close, from INT_01 on.
- The target is a walking person (339 beacons have a CharacterID). `guide.lua` treats less than 3 m (`ARRIVED = 3`) as arrived and switches off, so the player must switch it on again and again.
- About 20 steps have no beacon in the same step, for example EVC_01_CP00 6-7, EVL_03_CP03 4, WEK_01_*_CP2 9, OLI_01_*_CP6 19.
- Falling behind can fail the quest: AVM_02_CP00, 20 m from Poppy (`quests_data.md` line 102).
- Usable: `UCompanionManager` (H 26129): `HasPrimaryCompanion()` first, then `GetPrimaryCompanionPawn()` (can be null); `IsCompanionWaitingBP` (H 26164, out parameter).
- Needed: a follow mode that stays on, with distance and "companion waits". Air versions: HST_01_CP6, FLY_01_CP3.

### 8. Time of day and waiting
- The map key is in `hud_map.md` (`UMGMapScreenWait`, `AdvanceTime()`). The resulting time is not spoken.
- Not described: `UI_BP_FastTravelSave_Interaction_C` (`C/UI/`), the Floo flame menu with `companionItem`, `waitItem`, `backItem`, `currentOptionIndex`; no `GatherMenuReaderStrings`. In SNC_02 it cannot be left while `WaitingTutorialActive` (pos 2056-2095). Same kind of screen: `UI_BP_Station_Social_Interaction_C`.
- `EvalWaitUntilTimeRange`: ZSB_01, ZSD_01, ZSW_01, ZZE_01, ZZO_01, ZZT_01 (05:00-20:00) and COM_36 (18:22-06:00).

### 9. Riding on the ground
FIG_07: subdue the Graphorn and ride it (tutorial `GraphornCharge`, `BP_GraphornMountHandler_C`). `flight.lua` covers only the air.

### 10. Arenas and Summoner's Court
- `UI_BP_ChallengeInvitation_C` (`Title`, `Description`), used by `BP_Totem`.
- `UI_BP_ChallengeResults_C` (`RestartButton`, `ExitButton`), used by `BP_WaveSpawner`.
- `UI_BP_ChallengeHud_C`: `ShowWave`, `TimeText`, `ShowVictory` (mentioned in the notes).
- `UI_BP_AccioActivity_C`: `PlayerScoreText`, `OpponentScoreText`, `BallScoreText`, `SwitchPlayers`, `DisplayGameMessage`.
- `UI_BP_VaseCounter_C`: `CounterText`.

### 11. Collections
- `CollectionItems`: Exploration 150, Conjurations 140 (96 from chests), Gear 110, Traits 75, Enemies 69, WandStyle 42.
- There is no spoken progress per region. `UI_BP_RegionInfo` and `UI_BP_RegionInfoItem` are not described by name; `hud_map.md` mentions only the popup.
- Exploration items have speaking IDs (`LORE_BellTower...`) and a subcategory (Hogsmeade 30, Hogwarts 90, Overland 30), enough for a list of what is missing by area. That reveals more than the game does: a design choice.

### 12. Flying lesson (FLY_01)
`BP_BroomRingCourse_C` extends `Race`, `BP_RingCourseRing_C` extends `RaceGate`; events `FLY_HitRing`, `FLY_MissedRing`. `flight.lua` works only if `RaceManager:GetActiveRace()` returns this course: unknown.

### 13. Quest tasks without spoken state
- Beasts: `EvalNamedCreatureState` (Petted, Just Fed, Captured) in BEA_01, COM_23, 25, 27, 36, 40.
- People to protect: `ProtectNPC` in GT02, HER_01, HER_03, NTR_03, INT_01. Their health is not spoken.
- Small messages: `UI_BP_RevelioPageNotification_C`, `UI_BP_MissionCompleteBanner_C`.

### 14. Described in the notes, still open in the mod when read
- `hud.lua`: placeholders such as {0} spoken raw, raw second banner text, parry tone without direction, no breakout prompt.
- `guide.lua`: straight line when there is no route, no warning at edges, centre of a search area instead of the goal.
- `combat.lua`: no shield colour, no cooldowns, no duel tasks.

## No player content
Developer tools: `Mastermind` (test bots), `HoverDrone`, `WImguiFriendlyStats`, `HoloUI_TestAssets`, `CinematicBatchDailies`. `UI_BP_CrossGenSaveData_C` is for consoles only.

## To ask the running game
1. Does `HandleSpellDrop` assign the spell and complete `EquippingSpells`? Can the menu be closed without assigning?
2. Does the game's reader speak in the Spell Menu when focus, not the mouse, moves?
3. Does `GetActiveRace()` return the FLY_01 course?
4. Do follow steps without a beacon keep the beacon of an earlier step?
5. What does the player see when fast travel or the broom is switched off by a quest?
