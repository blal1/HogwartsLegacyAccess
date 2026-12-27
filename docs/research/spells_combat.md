# Spells and combat: how the game works, for the mod

Sources: decompiled blueprints under `Phoenix/Content` (paths below are relative to it), the class dump
`headers/Phoenix.hpp` (cited as H:line), the game databases, `DefaultInput.ini`, the English texts.
A number after a blueprint function is its position in the dump. "Not proven" marks what only the running game can show.
The class dump prints every return type as `void`; most `Get...`/`Is...` functions do return a value.

## 1. Learning a spell (the tracing minigame)

Files: `UI/SpellUnlockMiniGame/UI_BP_SpellMiniGame.txt`, `UI_BP_SpellMiniGameSpark.txt`, `UI_BP_SpellMiniGameBadSpark`,
`UI_DT_SpellMiniGameData.txt`. Native bases: `SpellMiniGameBase` (H:45229-45288), `SpellMiniGameSpark` (H:45290-45329).

### Rules
- The spark can not leave the path. Steering only sets its speed.
- Steering input is a direction: cursor position minus spark position (mouse), or the left stick. No keyboard steering exists
  (`DefaultInput.ini` 726-727, 800-801).
- Speed: angle between path direction and input. Worked out from `UpdatePerformanceSpeedScaling` (Spark file line 660)
  and the curve `UI_C_SparkWanderSpeedCurve`: full speed up to about 65 degrees of error, about 0.6 at 90 degrees, about 0.13 backwards.
  So eight directions are more than precise enough.
- Maximum speed 150 path units a second; the path lies in a 1024 x 1024 square, Y goes down. A spell takes about 8 to 22 seconds.
- At checkpoints a key must be pressed. The window opens 150 or 200 units before and closes 75 or 100 units after:
  about 1 to 1.3 s before, 0.5 to 0.7 s after at full speed.
- A wrong or missed key does not fail the spell. It drops a boost that the red spark picks up (`OnInputFailure`, 4486).
- Failure only if the red spark catches the player: less than 1 % of the path between them (BadSpark `CalculatePlayerDistance` 426-748).
- The red spark starts after a delay that depends on difficulty. `StoryDelay` is -1 for all 29 spells and a delay of 0 or less
  never starts it (6713-6820): in Story difficulty the minigame can not be lost. Easy 1.4 to 4 s, Normal 0.7 to 2 s, Hard 0.3 to 1.4 s.
- After a failure the game resets itself and waits for the start key again.

### Keys
- Start: Space (`UMGStartSpellMiniGame`), only after the pre-draw animation.
- Key 1: Space / pad A. Key 2: F / pad X. Key 3: left mouse / pad Y. Key 4: right mouse / pad B (`DefaultInput.ini` 268-272, 513-517).
- Text keys: `SpellMinigame_Start`, `InputAction_UMGStartSpellMiniGame`, `InputAction_` + the ButtonKey given to `AddInputButton`.

### Events that exist in the blueprint and can be hooked
Path prefix `/Game/UI/SpellUnlockMiniGame/UI_BP_SpellMiniGame.UI_BP_SpellMiniGame_C:`
- `OnMinigameFullyLoaded`, `OnPreDrawComplete` (now Space starts it), `OnStartPressed`, `AddInputButton(ButtonKey, Position)`
- `OnUpdatePlayerProgress(Vector2D)`, `OnUpdateFailProgress`
- `OnInputSuccess(i)`, `OnInputFailure(i)`, `OnBadSparkBoost`
- `OnMinigameFailure(sender)`, `OnStartMiniGameReset`, `OnMinigameSuccess`
- `UpdateButtonGlow(Checkpoint, GlowOpacity)` (line 2318)

### Bug in the mod
`puzzles.lua` line 204 hooks `OnEnterInputWindow` on `UI_BP_SpellMiniGame_C`. The blueprint does not implement it; it is only declared in
the native base (H:45271). `StaticFindObject` finds nothing, so the hook is never installed, and `Game.brokenHooks` does not count
`/Game/` paths. The player never hears when to press a key. Hooking the native name is unlikely to help, as an event without a body is
normally not dispatched through a hookable function (not proven).

### Fields and functions to read
- Widget: `PlayerSparkBP`, `BadSparkBP` (both null after the end: test validity), `SpellName`, `ThreatChaserDelay`, `PreDrawTime`.
- Widget functions: `GetIsInInputWindow()`, `GetIsMiniGameActive()`, `GetIsWaitingForStart()`, `GetMiniGameName()` (H:45276-45283).
- Player spark: `GetTotalDistanceAsPercent()`, `NormalizedPerformanceSpeed` (H:45302; 1 = steering well), `ConeDirectionInput`, `IsRunning`,
  `GetCurrentPathSegmentIndex()`.
- Red spark: `NormalizedDistanceFromPlayer`.
- The game already plays a screech that grows with the steering error (RTPC `Spell_MiniGame_Screech`) and one for danger
  (`Spell_MiniGame_FailurePercent`, lines 1598 and 1980).

### Suggested guidance
- Put the table below in the mod, keyed by `SpellName`. Do not read the arrays of path structures live.
- At `OnMinigameFullyLoaded`: say the spell name and the shape ("up, up-right, right, ...").
- At `OnPreDrawComplete`: say the start text and key.
- Every 60 ms: progress from `GetTotalDistanceAsPercent`; find the current run; at 4 to 5 % before a change say the next direction.
  Keep a soft tone: stereo = left/right, pitch = up/down of the wanted direction; stop it or change it when
  `NormalizedPerformanceSpeed` falls under about 0.9.
- When `GetIsInInputWindow()` becomes true: a clear sound plus the key name ("Space", "F", "left button", "right button").
  Because `GetCurrentCheckpointData` returns a structure or index of unknown form, take the key from the table by counting windows.
- Failure: a sound for `OnInputFailure`, a word for `OnMinigameFailure`, because the start key is needed again.
- How a blind player gives a direction with a mouse: the cursor should be far from the spark on the wanted side, so one large push in the
  new direction is right, small ones may not be. The left stick is much easier; say so in the help text.

### Shapes and keys of all 29 spells
Read as: name (length): direction and share of the path in percent, in order. Then key number and where on the path (percent).
"Window a/b" = units before/after. Computed by script from the segments; neighbouring segments with the same rounded direction are merged,
runs of 1 to 3 % are only corners of a curve and can be skipped in speech.

- Revelio (2195): up 32, up-right 11, right 7, down-right 12, down 8, down-left 10, left 6, down-right 14. key 1 at 15, key 1 at 67. Window 150/100.
- Lumos (1754): up-right 49, down-right 51. key 1 at 27, key 1 at 73. Window 200/100.
- Accio (1301): up 15, up-left 25, left 31, down-left 24, down 4. key 1 at 20, key 1 at 52, key 1 at 82. Window 150/100.
- Levioso (1807): right 27, up 8, left 15, up-left 18, up 25, up-right 7. key 1 at 36, key 1 at 60, key 1 at 84. Window 150/100.
- Conjuration (2383): down-right 31, down 9, down-left 8, left 5, up-left 6, up 9, up-right 32. key 1 at 26, key 2 at 49, key 3 at 70, key 1 at 86. Window 150/100.
- Switching (1807): right 27, up 8, left 15, up-left 18, up 25, up-right 7. key 3 at 22, key 1 at 57, key 2 at 85. Window 200/75.
- Vanishment (2302): right 35, up-right 2, up 1, up-left 1, left 27, up-left 1, up 1, up-right 3, right 14, up-right 1, up 2, up-left 1, left 4, up-left 3, up 3. key 3 at 21, key 1 at 44, key 2 at 62, key 3 at 81. Window 200/100.
- Transfiguration (1164): down 7, down-left 30, left 34, up-left 23, up 6. key 3 at 22, key 1 at 51, key 2 at 78. Window 200/75.
- Alohomora (3154): down-right 8, down 9, down-left 12, left 8, up-left 11, up 8, up-right 8, right 6, down 28. key 1 at 8, key 2 at 24, key 3 at 43, key 4 at 57, key 1 at 84. Window 200/100.
- ArrestoMomentum (2768): up 26, down 27, up 26, down 21. key 3 at 14, key 1 at 40, key 2 at 66, key 4 at 90. Window 200/100.
- Confringo (2443): right 31, down-left 42, right 27. key 3 at 19, key 1 at 42, key 1 at 62, key 2 at 85. Window 200/100.
- Depulso (1211): down 7, down-right 28, right 32, up-right 25, up 7. key 2 at 16, key 1 at 50, key 3 at 84. Window 150/100.
- Descendo (1941): up 38, up-right 8, right 11, down-right 14, down 10, down-left 11, left 8. key 1 at 16, key 2 at 38, key 4 at 62, key 3 at 86. Window 200/100.
- Diffindo (1741): up-right 26, down 49, up-right 26. key 1 at 18, key 2 at 39, key 2 at 63, key 3 at 85. Window 200/100.
- Disillusionment (2017): down-left 35, down 20, up-right 46. key 2 at 11, key 1 at 33, key 2 at 60, key 1 at 87. Window 200/100.
- Expelliarmus (1700): right 52, down 48. key 1 at 21, key 1 at 46, key 2 at 68, key 1 at 86. Window 150/100.
- Flipendo (1573): down-right 21, up 29, up-right 15, right 3, down-right 3, down 4, down-right 9, right 5, up-right 3, up 8. key 2 at 24, key 4 at 46, key 1 at 67, key 1 at 87. Window 150/100.
- Glacius (2523): up-right 13, down-right 7, up-right 21, down-right 29, down-left 11, left 19. key 4 at 27, key 1 at 48, key 3 at 66, key 2 at 86. Window 200/100.
- Incendio (2212): up-right 40, down-right 42, left 18. key 2 at 22, key 1 at 59, key 1 at 89. Window 200/100.
- Reparo (3271): up-left 5, up 13, up-right 9, right 12, down-right 10, down 10, down-left 9, left 9, up-left 8, up 8, up-right 7. key 2 at 34, key 1 at 53, key 1 at 73. Window 200/100.
- WingardiumLeviosa (2043): down 8, down-right 13, right 18, up-right 18, up 6, down 37. key 4 at 15, key 3 at 40, key 1 at 70, key 2 at 90. Window 200/100.
- Oppugno (1807): right 27, up 8, left 15, up-left 18, up 25, up-right 7. key 1 at 20, key 2 at 55, key 1 at 85. Window 200/100.
- Fiendfyre (1807): right 27, up 8, left 15, up-left 18, up 25, up-right 7. key 1 at 20, key 1 at 42, key 2 at 60, key 1 at 85. Window 200/100.
- Alteration (2466): left 21, up-left 5, up 7, up-right 6, right 5, down-right 8, down 28, left 19. key 3 at 20, key 2 at 44, key 1 at 67, key 1 at 87. Window 150/100.
- Crucio (2438): down-left 27, right 24, left 25, right 24. key 3 at 16, key 1 at 37, key 2 at 65, key 4 at 87. Window 150/100.
- Bombarda (2108): down-left 15, down-right 28, left 37, up-right 20. key 2 at 22, key 4 at 51, key 4 at 69, key 1 at 92. Window 150/100.
- Transformation (1164): down 7, down-left 30, left 34, up-left 23, up 6. key 3 at 22, key 1 at 51, key 2 at 78. Window 200/75.
- Imperius (2152): up 13, left 32, up-right 26, down 28. key 3 at 18, key 2 at 38, key 4 at 64, key 1 at 87. Window 150/100.
- AvadaKedavra (1489): down-left 33, right 31, down 35. key 3 at 20, key 1 at 49, key 2 at 82. Window 150/100.

The table's `FinalCheckpoint` (key 1) is a separate field with a 0/1 window; it is not listed above. Whether it asks for a key: not proven.

### Where it starts
`Cinematics/SceneActions/Minigames/BP_SceneAction_SpellMiniGame`, `Gameplay/Blueprints/Classroom/Blueprints/BP_Class_SpellMiniGame`.
`UI/SpellUnlockMiniGame/SpellMinigameCreatorTool` (5 files) is a developer tool.

## 2. Spells: categories, cooldowns, slots

### Categories (`ESpellCategory`)
- 1 control (yellow): Glacius, Levioso, Arresto Momentum, Transformation. Text key `SpellType_CrowdControl`.
- 2 force (violet): Accio, Depulso, Descendo, Flipendo. Text key `SpellType_Forceful`.
- 3 damage (red): Confringo, Diffindo, Expelliarmus, Bombarda (internal name Expulso), Incendio. Text key `SpellType_HeavyDamage`.
- 4 tool, 5 sanctuary, 6 dark arts.
- Colours: `UI/ColorTables/UI_DT_ColorTable`. Some texts end with a blank: clean them.

### Is a spell ready?
- Slot widget `UI_BP_ActionRingItem_C` (`UI/HUD/ActionBar/UI_BP_ActionRingItem.txt`), base `ActionRingItem` (H:22670).
  `OnUpdateMeter(pct, IsASpell)` is native and calls the blueprint `FillMeter(NewPct, IsASpell)`.
- `FillMeter`: 0 = just cast, 1 = ready. From 0.999 it plays `ShowSpellFull` and sets `isSpellFull = true`.
- Fields: `isSpellFull`, `IsBlacklisted` (the spell may not be used now), `directionIndex`; `GetSpellCategory()`.
- Events: `MarkSpellAsBlacklisted`, `ClearSpellAsBlacklisted`, `OnSpellCastFailed`.
- The four slots are `actionItem_1` to `actionItem_4` of `UI_BP_ActionHUD_PC_C`.
- `Biped_Player:GetCooldownPercentByName(FName)` (H:9663) and `GetCooldownPercent(SpellToolRecord)` (H:9664): no blueprint calls them,
  so the sense (rising or falling) is not proven. Read one while the slot shows `isSpellFull` to settle it.
- `OnSpellCooldownChanged(SpellName, CooldownPct)` is a delegate of the player (H:9492).

### Cooldowns in seconds (database, table SpellDefinition with `Spell_X_Base`)
Accio 8, Levioso 8, Glacius 10, Arresto Momentum 15, Transformation 20, Depulso 10, Descendo 10, Flipendo 5, Confringo 10, Diffindo 15,
Expelliarmus 10, Bombarda 15, Incendio 8, Avada Kedavra 90, Crucio 20, Imperio 30, tool spells 0.5, Revelio 1.
Stupefy, Protego and ancient magic throw 0. Range 3000 units (30 m), but Incendio only 500 (5 m): worth a hint when the target is farther.

## 3. Enemy shields

### Type and colour
- `EnemyAIComponent.ProtegoDefenseLevel` (H:28486) or `GetProtegoSpellLevel()` (H:28732), enum `EEnemy_ProtegoLevel`.
- 0 none; 1 TypeA yellow, broken by control; 2 TypeB violet, by force; 3 TypeC and 4 TypeD red, by damage;
  7 duel opponent, drawn yellow; 11 Harlow, 12 Oppugno boss (white), 13 ancient magic boss (blue), 14 Solomon.
- Colour source: `ToolSet/Spells/DarkWizardSpells/BP_ProtegoSpell_DW.txt` line 26, `BP_ProtegoSpell_Boss`, `ToolSet/Spells/GoblinSpells/BP_Goblin_ProtegoSpell`.
- Always break a shield: ancient magic, ancient magic throw, unforgivable curses, reflected projectiles; Stupefy too, except on Hard
  (`LoadingScreen_Combat11`).

### Is it up now?
- `CharacterStateInfo:IsProtegoActive()` (H:25650). `GetObjectStateInfo()` of an enemy returns that class.
- Character delegates `OnProtegoStart`, `OnProtegoEnd`, `OnProtegoDeflected` (H:9212-9216).
- `GetProtegoSpellTool()` (H:28731) can be null: do not call methods on it without a test.
- The level says what the enemy can raise, not that it is raised.

### Words
Keys `Yellow`, `Red`; violet only inside longer texts (`TUT_Display_BlueShieldCharms` = "Violet Shield Charms").
Best speech: "shield: " + category text, e.g. "shield, Force". Hints: `Hint_BreakShields`, `HintWrongSpell`, `Hint_CCSpells`.

### Who has what (table EnemyDefenseParams)
Captains C, mages B, soldiers A, grunts, snipers and tanks none; goblin assassin A, chieftain B, mage D; duel club students mixed.

## 4. Attack warnings

### Callout above the player
- `UI_BP_CombatParry_ButtonCallout_C` (`UI/HUD/CombatParry`), base `CombatParryButtonCallout` (H:25980).
  Fields `CombatParryType` (0 parry, 1 dodge), `bInPerfectTimingWindow`, `ExpectedLifetime`.
- Holder `CombatParryWidget` (H:25994): `CombatParryButtonCallout0` to `2`: up to three attacks at once.
- Hookable: `BlueprintSetParryType(type)` (used by the mod), `OnIntroStarted(IntroType, IntroDuration)`,
  `BlueprintSetPerfectTimingState(bool)` = the perfect Protego window (10-270),
  `OnOutroStarted(OutroType, Duration)` with 0 failed, 1 success, 2 neutral (1566-1721), `OnOutroEnded`.

### Attack line from enemy to player
- `Pawn/Player/BP_AttackIndicatorVFX.txt`, class `BP_AttackIndicatorVFX_C`, base `Player_AttackIndicator` (H:14615).
- Implemented, so hookable: `ReceiveIndicatorStart(bIsParryIndicator, bIsUnblockableIndicator, InFX2Handle, InEstimatedTime)` (line 110),
  `ReceiveIndicatorStop(...)` (103), `ReceivePerfectParry(...)` (118).
- It says the kind and the time in seconds until the hit, but not the attacker. The player field is `AttackIndicatorActor` (may be null).
  `CreateLinkToAttackingActor` and `HandleDodgeUnblockable` have out parameters: avoid.
- Leave the `InFX2Handle` parameters alone: they are structures.

### Attacker and kind of attack
- `EnemyAIComponent`: `IsAttacking()`, `GetAttackState()`, `GetInAttackWindow()`, `GetUnblockable(InVictimPtr, bForce)`.
- Delegate `ThreatStateChangedDelegate`, enum `EEnemy_AttackThreatState`: 0 none, 1 inactive, 2 active blockable, 3 active unblockable, 4 pre-attack.
- Proposal: at the rise of `IsAttacking`, call `GetUnblockable(player, false)` in protected mode and choose between two growls.
  Return value and moment at which it is right: not proven. If it fails, combine: on `ReceiveIndicatorStart` with unblockable, play the dodge
  sound at the side of the enemy whose `IsAttacking` rose last.

### Data
- Table EnemyAttackData: 336 attacks, 105 with `UnblockableByPlayer`. Typical `ParryLeadIn` 0.65 s, large attacks 1.3 s.
- Unblockable: trolls (charge, all swings), captains' and mages' large attacks, tanks' ground blast, goblin assassin dash, chieftain slam,
  goblin spin, goblin crossbow, inferius run, spider lunge/burrow/web, dugbog bite/lunge, all pensieve protector heavy attacks,
  dragon breath and pulse, students' Crucio.
- Difficulty (EnemyDifficultyScaling), Story / Easy / Normal / Hard: parry window x5 / 3.5 / 1 / 0.6; damage x0.2 / 0.65 / 1 / 1.3;
  time between attacks x3.5 / 1.75 / 1 / 0.75. Good advice for the help text: Story or Easy.
- Texts: `Hint_DodgeUnblockables`, `TUT_Display_UnblockableAttack_desc`, `LoadingScreen_Combat1`.

### Munitions (`Gameplay/Munitions`, 149 files)
- Projectiles, blasts, hit boxes. They derive from `MunitionType_Base` (`headers/Munitions.hpp` 66). Families: `BP_AOE_*` (blast),
  `BP_SubSonic_*` (visible projectile), `BP_SuperSonic_*`, `BP_Hitbox_*` (melee), `BP_Physics_*` (thrown things).
- Three separate classes have a field `bUnblockable` (`Munitions.hpp` 55 and 165, `Phoenix.hpp` 13492); others use the tag `Combat.Attack.PlayerUnblockable`
  in `MunitionImpactTags`; 34 files set one of the two.
- `GetTarget()`, `GetMunitionOwner()`, `IsDeflectedMunition_K2()` exist; target and owner can be null.
  Following projectiles is possible, but the callout events above carry the same news more cheaply.

### Struggle prompt
- `UI/HUD/CombatParry/UI_BP_CombatBreakout.txt`, class `UI_BP_CombatBreakout_C`: shown when the player is held or cursed and must press a key.
- Hookable: `Breakout State Change(Changed, ButtonStr)`, `BreakoutIconRamdomizer(Button, IsRandom)` (spelled like this),
  `Breakout_Success`, `Breakout_Failure`, `BreakoutTimeout`. Field `BreakoutButton` holds the key as rich text.
- Text keys `InputAction_Breakout_Right`, `_Left`, `_Bottom`, `_Top`; keyboard D, A, S, W (`DefaultInput.ini` 371-374). The mod says nothing here.
- With `IsRandom` true the key is drawn by the widget itself; the parameter `Button` is then not the shown one: read `BreakoutButton` after the call.

## 5. Ancient magic

### Meter
- `UI/HUD/FinisherMeter/UI_BP_FinisherMeter.txt`: bars = `GetBonusAncientMagicBars()` + 2; filled = bars x `GetFocusPercent()` (79-267).
  `GetFocusPercent` is 0 to 1. A bar counts as full from 0.999.
- So "3 of 5" = floor(bars x percent + 0.001) of bars. One full bar = one finisher.
- `IsFinisherAvailable()` stays true from the first to the last bar, so the mod's announcement does not come for the second bar.
- Event `PlayerFocusChanged(Target, InFocusChange)` is bound to the player's `OnFocusChanged`; hookable on the widget.
  Section widget `UI_BP_FinisherMeterSection_C:SetMeterPercent(NewPercent)`.
- Combo: `GetComboPoints()` rounded; `UpdateComboCount(Caller, Int)` is hookable. Every 10 hits the counter flashes and power-ups appear.

### Power-ups on the ground
- `Gameplay/Blueprints/Universal/BP_CooldownPickup_All.txt`, class `BP_CooldownPickup_All_C`, base `CooldownPickup` (H:10448).
  `CanPickup()`, `PauseAndHide()`, `OnPickedUp(InActor)`. They fill the ancient magic meter a lot and heal a little (`TUT_Display_AMMeter_desc`).
- Collected by walking into the sphere; pooled actors are hidden, so test `bHidden` and `CanPickup()`.
- No `CognitionStimuliSourceComponent`: the mod's scan does not find them. The game plays a bounce sound at the place.
- Hits: `CooldownPickupCollected` on the meter widget.

### Finisher and throw
- Finisher keys come from `TUT_Display_AMMeter2_desc` and `TUT_Display_AMMeter2PC_desc`.
- `UI/HUD/Reticles/UI_BP_Reticule.txt`: `HandleSetState(state)` with `EReticuleState` 0 unlocked, 1 locked, 2 finisher active, 3 frozen, 4 fire, 5 idle.
  In "finisher active" the ring and circle turn red when they overlap (`HandleOverlapping`, `HandleBestOverlapping`): useful only if this older
  timing mode is still used (not proven).
- Ancient magic throw (internal name Oppugno): `UI_BP_Oppugno_Indicator_C` appears over the object that can be thrown, `..._OffScreen_C` when it is out of
  view, with `RotateIndicator(Caller, Vector)` giving the direction. `Construct` of either means: something can be thrown now.
  Text `AncientMagicThrow_gameplay_desc`, key `{OppugnoButton}`.

### Hotspots in the open world
- `Gameplay/AncientMagic/Blueprints/BP_AncientMagicHotSpot.txt`, native `AncientMagicHotSpot` (H:8808). They raise the number of bars.
- Outer radius 3000 units, inner 800 (leaves at 1000). `EnteredOuterRadius`, `EnteredInnerRadius`, `EnteredHotSpotRadius` and the `Exited...` events are hookable.
- Fields `bInsideOuterRadius`, `bInsideInnerRadius`, `bInsideHotSpotRadius`, `bHotSpotActive`, `IsActivated`, `NumberOfUses`.
- Sound of the game: `ancient_hotspot_steps` RTPC = distance, 3000 = off. So a distance cue exists already.
- Steps: walk to the centre, interact (`CalloutAction` = `Action_Investigate`, line 219); after 1.75 s the traces (`Pickups`) are revealed (1010-1371).
  Walk through each: `BP_AncientMagic_Pickup_C`. Done when `PickupsAbsorbed` reaches `PickupNum` (12319-12514).
- If the time `Cooldown` runs out, `RevealTimerExpired` hides the traces and the player starts over (8265-8372).
- Traces have no `CognitionStimuliSourceComponent`; the scan can not list them. They extend plain `Actor`; field `bBroken` = taken. They hum
  (`ancient_magic_hotspot_pickup_Play`) while revealed.
- Text keys: `AncientMagicSingular`, `FGC_Ancient_Magic` ("Collect Ancient Magic Traces"), `UI_Counter` ("{0}/{1}").
- Bug in the mod: `scan.lua` turns `CalloutAction` into a name with a list of 33 actions, but `ECalloutActions` (`headers/Cognition_enums.hpp` 1-50)
  has 47. Missing: 34 `Action_Begin`, 35 `Action_StealthTakedown`, 36 `Action_Identify`, 37 `Action_Inspect`, 38 `Action_Equip`, 39 `Action_Investigate`,
  40 `Action_Start`, 41 `Action_Invoke`, 42 `Action_PlaceToken`, 43 `Action_Talk`, 44 `Action_View`, 45 `Action_Read`, 46 `Action_Dive`, 47 `Action_ViewPensieve`.
  A thing without `TargetText` then has an empty name, and `add` drops things with an empty name. Lost in the scan: ancient magic hotspots,
  the pensieve, mission clues (`BP_AVM_02_Poacher_Clue*`), broom race pads, swimming teleports, the talking well, some quest papers.
  Texts exist for all but `Action_Begin`, `Action_Equip`, `Action_Invoke`; `Action_PlaceToken` has a plural form. As a safety net,
  use a general word ("thing") instead of dropping a thing with no name.

### Trails and waypoints in the trials
- `BP_AncientMagicWaypoint_C`: the player's footsteps glow toward the target; the target is the component `ArrivalSphereTrigger`; `FootplantsActive` is true
  while it matters; arrival completes a mission step (277-386). A good source for a guide sound: a sighted player is shown the way here.
- `BP_AncientMagicTrail_C`: wisps along `Spline` to `IntensityPoint`, started by `SwitchOn` or its box.
- `BP_AncientMagic_Mirage_C`, `BP_AncientMagicENV_Marker_C`, the burst and post-process files: effects only.

## 6. Target information
- Lock or change of target: `UI_BP_NPCHealthMeter_C` (`UI/HUD/NPCHealthMeter`). Name = text of the key `ObjectStateManager:GetDbId(Target)` (415-489).
  This works without searching for a callout widget.
- Level: `ObjectStateManager:GetObjectStateInfo(Target):GetLevel()`, shown only if `NPC_Character:GetShowBadge()`. Red number = above the player's level.
- Health shown by the game: `GetUIHealthPercent()`, 0 to 1.
- Boss: `UI/HUD/BossMeter/UI_BP_HUD_BossMeter.txt`: `UpdateBossTarget(BossTarget, ShowBossName, ShowBossHealthBar)`, `BossHealthChanged(BossTarget)`,
  field `TargetActor` (may be null). `CharacterStateInfo:GetHealthThresholdArray()` holds the phase marks (1658-2473): an array of structures.
- Mouse aiming: `GameLogicElementEvt_HasAimTarget_...(CachedResult)` and `..._HasAutoTarget_...` on the reticule tell whether something is under the aim.

## 7. Duelling feats (optional tasks in a fight)
- `UI/HUD/DuelTechniques`, base `DuelTechniquesHUDBase` (H:27967).
- Easiest hook: `UI_BP_DuelTechnique_Item_C:SetTechniqueData(ShowCount, ShowTime, TaskDesc, ID, MaxValue)`: plain values; `TaskDesc` is a ready text or a key,
  so pass it through translate. Fires once for each task at the start.
- `UI_BP_DuelTechniques_C:OnDuelTechniqueProgressCompletedByID(TechniqueID, IsNew)`, `...FailedByID(TechniqueID, IsNew)`,
  `OnDuelTechniqueUpdatedByID(TechniqueID, newValue)`, `OnDuelTechniquesDone`.
- `OnTimedTechniqueUpdated` fires often and has an out text: do not hook. `OnDuelTechniquesInitialized` has an out array: do not hook.
- 73 tasks in the database, texts `DT_...`, e.g. `DT_BreakShieldThrow`, `DT_DodgeUnblockable`.
- They give experience, they are never needed to win.

## 8. Combination training (duelling practice)
- `UI/HUD/ComboHelperHud/UI_BP_ComboHelperHud.txt`, base `ComboHelperHud` (H:26070).
- The required spells are a list; after `OnRequiredSpellsChanged` the field `Spell Names` (with a blank) holds it.
- Single spell, plain hook: `UI_BP_ComboHelper_SpellItem_C:SetSpellName(SpellName)`.
- `OnSpellSucceeded(NumSucceeded)`, `OnSpellFailed(NumSucceeded)`, `OnComboCompleted`, `OnComboReset`; field `currentSpellIndex` = next one, from 0.
- The game has sounds for success, failure, reset and completion, but the names of the wanted spells are only drawn.

## 9. Potions and plants in a fight
- `UI/HUD/QuickAction/UI_BP_QuickItemHUD.txt`: the thing in hand (tool wheel). `SelectedItemName`; `SetItem(ItemName)` on change.
- Count: `InventoryManagerInterface:GetCount("Player0", ItemName, 0, 0, "SanctuaryWheel", "None")` (56).
- Time left: `UIBlueprintFunctionLibrary:GetAbilityDurationRemaining(player, ItemName)`, whole length `GetPotionDuration(ItemName)`, `GetAbilityActive(player, ItemName)`.
- `SetTimerActive(Active, ShowAnimation, ForceOperation)`: Active false = the potion has run out. Called again with false while idle: remember the state.
- `AMFillPotion` = Focus potion.
- Plants out now: `GetChompingCabbageCount()` / `GetChompingCabbageMax()`, `GetVenomousTentaculaCount()` / `GetVenomousTentaculaMax()`; the game
  shows them with `UI_Counter`.

## 10. Smaller findings
- `Game.brokenHooks` ignores missing `/Game/` functions, because the class may not be loaded yet. Better: if the class of the path exists
  (`StaticFindObject` of the part before the colon) and the function does not, count and log it. That would have shown the bug in chapter 1.
- `combat.lua` `call(e, "IsCompanion")` etc.: fine. `FindAllOf("EnemyAIComponent")` every 150 ms: `M.enemies` could give the list instead.
- `Gameplay/CombatChalleges` (5 files, spelled like this): only a map marker, a breakable vase and an enum of the arenas
  (HogwartsSouth, HogwartsNorth, DigitalDeluxe...). No rules of the challenges are here.
- `Data/SendTargetData`: how a pushed enemy flies toward another target; no cue.
- `Data/ObjectStateData`: effects and sizes. `Data/Able`: preview scenes for developers. `Data/Spells`: animation curves and helper data.
- `Gameplay/Weapons/BP_GoblinSword`: a mesh.
- `UI_BP_AncientMagicCollectionHUD_C:UpdateAncientMagic(Pct)`: short meter while absorbing in the story.
- `SpellHelper:SpellWillKillTarget` drives the stealth kill mark in the target meter.

## 11. To check in the running game
1. Sense of `GetCooldownPercentByName`.
2. Return and timing of `EnemyAIComponent:GetUnblockable`.
3. `GetIsInInputWindow` returns true exactly in the window; `GetTotalDistanceAsPercent` is compared with 1.0 (14188), so 0 to 1.
4. Order of `BlueprintSetPerfectTimingState` when several callouts are shown.
5. Whether `SelectedItemName` and the potion functions work from Lua on the class default object.
