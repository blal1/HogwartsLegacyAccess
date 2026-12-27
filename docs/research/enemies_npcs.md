# Enemies, creatures and people

Read from the extracted files only; nothing here was tested in the running game.
Paths are relative to the extract. `H` = headers/Phoenix.hpp, `E` = headers/Phoenix_enums.hpp, `C` = Phoenix/Content, `DB` = data/PhoenixShipData.sqlite.
Numbers after a Blueprint file are lines of the .txt file unless "position" is written.

## How to use these classes from Lua

- Native functions called from C++ and native delegate broadcasts are not seen by a hook. Hook Blueprint functions, or poll fields and getters.
- The header dump shows every return type as void. The real ones are in data/slim.txt (`...:Function:ReturnValue`). Checked there: `IsProtegoActive`, `IsVulnerable`, `IsInvincible` bool; `GetProtegoSpellLevel` and `GetBossState` enum; `GetHealthThresholdArray` array; `GetProtegoSpellTool` object (may be null).
- `CharacterStateInfo` functions exist only when the object from `GetObjectStateInfo()` is a CharacterStateInfo. Plain objects, such as orbs, have an ObjectStateInfo. Check the class first.
- Possible nulls: `GetTarget`, `GetProtegoSpellTool`, `BossHealthMeter.TargetActor`, `BP_GetCreatureStateByActor`, `CaptureDevice`, `GetGameChangerForm`, companion pawn.

## Attack signs

- `CallOutComponent.CurrentAttackStateInfo` (H 25139 ff) is what the ring over the player's head uses: `AttackThreatState` (None 0, Inactive 1, Active_Blockable 2, Active_Unblockable 3, PreAttack 4) and `bUnblockable`. One component per enemy, so direction is known.
- `EnemyAIComponent:IsAttacking()` (used by combat.lua `M.tick`) has no parry or dodge information.
- `NPC_Component:GetTarget()` tells whom the enemy attacks (null possible). Other ways: `EnemyAIComponent:GetInAttackWindow()`, `GetUnblockable(victim, force)`.
- The parry widget: `UI_BP_CombatParry_ButtonCallout_C` (C/UI/HUD/CombatParry).
  - `BlueprintSetParryType`: 0 Protego, 1 dodge.
  - `BlueprintSetPerfectTimingState(bPerfectTiming)`: the perfect Protego window opens or closes.
  - `OnOutroStarted(OutroType, Duration)`: 0 failed, 1 success, 2 neutral (positions 1566-1721).
  - `ExpectedLifetime`, `ParryTimeProgress`: time left. The parent has three of these widgets for simultaneous attacks.
- Timing in DB EnemyAttackData: usual lead-in 0.65 s plus 0.15 s to release; crossbow 1.2 s; heavy spells 1.3 s; spider spit 1.3 to 1.6 s.

### Which attacks need a dodge (DB EnemyAttackData.UnblockableByPlayer)

- Dark wizards: heavy attacks of Duellist, Assassin and Animagus; the Ranger's ranged attack; the Soldier's close attack; the Executioner's area attack and counter.
- Story bosses: area, heavy and escape attacks of Rookwood, Harlow and Solomon; Cassandra Mason's two unblockable throws.
- Goblins: Warrior spin, Ranger crossbow, Assassin dash, Commander area and jump slam. The Commander's overhead slam can be blocked.
- Inferi and mannequins: the run at the player. The swipe can be blocked.
- Trolls: charge and swings. Rock throw and smash can be blocked; the River Troll has no unblockable attack.
- Dugbog: bite, lunge, stealth attack. The tongue whip can be blocked.
- Spiders: Acromantula lunge, strike, summon; Matriarch lunge; Ambusher web shot; Scurriour burrow strike.
- Pensieve guards: all of the Protector; the Sentry's jump; the Guardian's stomp, area attack and orb. The Guardian's mace can be blocked.
- Death and its shadows: heavy attack. Dragon: bite. Ranrok: breath, pulse and one of two projectile kinds.
- Wolves, Venomous Tentacula, castle suits of armour: everything can be blocked.

## Breaking free (the player is frozen, tied, lifted, transformed)

- C/UI/HUD/CombatParry/UI_BP_CombatBreakout.txt: `Breakout State Change(Changed, ButtonStr)` shows one of four random buttons. Results: `Breakout_Success`, `Breakout_Failure`, `BreakoutTimeout`.
- Caller: C/UI/HUD/UI_BP_PhoenixHUDWidget.txt 1397-1403, from four events without spaces in their names (1742-1757), all with one bool:
  - `GameLogicElementEvt_BreakoutTop_K2Node_GameLogicBoolResultEvent_0`
  - `GameLogicElementEvt_BreakoutRight_K2Node_GameLogicBoolResultEvent_1`
  - `GameLogicElementEvt_BreakoutLeft_K2Node_GameLogicBoolResultEvent_2`
  - `GameLogicElementEvt_BreakoutBottom_K2Node_GameLogicBoolResultEvent_3`
- Text keys: `InputAction_Breakout_Top`, `_Right`, `_Left`, `_Bottom`. They hold a control token that must be resolved to the key name.
- A wrong button fails (C/Pawn/Shared/StateTree/BTT_Biped_Reaction.txt). Used by ABL_HitFreeze, ABL_HitPetrificus, ABL_Incarcerous_*, ABL_Levitated_*, ABL_Transform_* in C/Pawn/Student/Abilities/Reactions.

## Shields

- State: `CharacterStateInfo:IsProtegoActive()`. Kind: `EnemyAIComponent:GetProtegoSpellLevel()` or field `ProtegoDefenseLevel` (EEnemy_ProtegoLevel).
- Meaning (C/Gameplay/ToolSet/Spells/DarkWizardSpells/BP_ProtegoSpell_DW.txt 26 and 122-280; GoblinSpells/BP_Goblin_ProtegoSpell.txt 27; BP_ProtegoSpell_Boss.txt):
  - TypeA 1: yellow, Control spells
  - TypeB 2: purple, Force spells
  - TypeC 3 and TypeD 4: red, Damage spells
  - TypeDuelOpponent 7: orange like yellow
  - TypeBoss_Oppugno 12: white, thrown objects
  - TypeBoss_AncientMagic 13: blue
  - TypeBoss_Harlow 11 and TypeBoss_Solomon 14: special; the colour is not certain from the files
- Text keys: `Yellow`, `Purple`, `Red`, `White`, `Blue`, `SpellType_CrowdControl` (Control), `SpellType_Forceful` (Force), `SpellType_HeavyDamage` (Damage). Keys `SpellType_Control` and `SpellType_Damage` do not exist.
- Who has what: DB EnemyDefenseParams. Soldier types A, Mage types B, Captain types C, goblin Sentinel D, Cassandra and Rookwood Oppugno. Grunts, Rangers and Executioners have none.
- Which spells break: DB SpellDefinition.EnemyShieldBreaker and SpellKnowledge.SpellCategory. Texts LoadingScreen_Combat2 and 11: Stupefy breaks shields except on Hard; ancient magic throw and the Unforgivable Curses break all.

## Vulnerable, invincible, finisher

- `CharacterStateInfo:IsVulnerable()`: damage is 1.6 to 2.5 times higher (DB EnemyVulnerableDamageMods: Dugbogs, Executioners, large spiders, Pensieve Guardian and Protectors, trolls). `IsInvincible()`: damage has no effect.
- The game shows this by a different colour of the damage number: C/UI/HUD/DamageIndicators/UI_BP_DamageIndicators.txt 43 `OnNPC_Damaged(ScreenPos, Damage, IsVulnerableDamage)`, a Blueprint event and a cheap hook for "this hit counted more".
- `BP_AN_AnimEvent_C:Received_Notify` calls `HandleAbilityAnimEvent(EEnemy_AbilityEvent)`: 11/12 vulnerable begin/end, 13/14 invincible begin/end, 73/74 window of opportunity, 76/77/92 area warning, explosion, impact, 58 reinforcements, 95/97 wolf and back.
- `ObjectStateInfo:IsNearDeathKneeling()` for enemies and creatures that kneel instead of dying.

## Did the spell work?

`BP_Enemy_Character_C` (C/Pawn/NPC/Enemy/BP_Enemy_Character.txt 526-613) has events `OnSpellEffective`, `OnSpellTooWeak`, `OnSpellIneffective`, `OnFailedToBeDamaged`, `OnFlipendoFailed`, `OnDepulsoFailed`, `OnLeviosoFailed`, `OnAccioFailed`, `OnWingardiumFailed`, `OnFailedToFreeze`, `OnHealed`, `OnCriticalHealthReached`, `NearDeathKneeling`. Native code calls Blueprint events through ProcessEvent, so a hook should see them. Test how often they fire.

## Names, level, health of the target

- `ObjectStateInfo:GetDbId()` gives an ID whose Name is a text key for nearly all enemies. It needs no widget. Missing texts: ChompingCabbage_Enemy, Death, DeathlyDreamer, DeathlyNightmare, Dragon_*, RanrakBoss, SpiderWoodlouse, TombProtectorBoss, VenomousTentacula_Enemy, TrainingDummyMetal, LeapingToadstool_Enemy.
- `GetHealthBarType()`: Normal 0, Boss 1, Named 2, Student 3, None 4. Bosses use C/UI/HUD/BossMeter/UI_BP_HUD_BossMeter.txt, creatures use C/UI/Actor/UI_BP_CreatureCallout.txt. Both have `TargetName`/`TargetName_Label` and a level text.
- hud.lua `nameOfTarget` searches only UI_BP_EnemyCallout_C, so bosses and creatures give "" and the hook says nothing.
- `GetLevel()`: the game colours the level red when it is above the player's (boss meter positions 1178-1230).

## Bosses in general

- `NPC_System:Get()`: `IsBossFightActive()`, `GetBossFightNameFromBossCharacter(actor)`, `GetBossFightState(name)` (None 0, Phase1 to Phase3 1-3, Defeated 4, Victory 5, Finished 6), `GetBossFightData(name)` with BossCharacterPtr. Names seen: TombProtectorBossFight, TombProtectorBossFight1Phase3 (attack weights).
- `CharacterStateInfo:GetHealthThresholdArray()`: entries HealthValue, bHealthValueIsPercent, bDamageStop, bShowInUI. The meter draws them as marks: "next phase at 50 percent".

### Pensieve Guardian

- Orb: `BP_TombProtectorBoss_Orb_C` (C/Pawn/NPC/Enemy/Character/TombProtector). Field `OrbColor`: 0 red, 1 purple, 2 yellow (positions 1761-3175). The colour is only on the effect and light; no text says it.
- The matching spell staggers the boss and destroys the orb (`OnHitBySpell`, positions 6311-7655):
  - red: Confringo, Diffindo, Expelliarmus, Expulso, Incendio
  - purple: Accio, Depulso, Descendo, Flipendo
  - yellow: Arresto Momentum, Glacius, Levioso, Transformation
  - Oppugno (ancient magic throw) always works.
- Moments: hook `OrbPoweredUp` (about to throw), `OrbThrown`. `BeingHeldByBoss` is set only when the orb is hit; do not read it earlier. Test with GetOwner().
- The colour is chosen after a delayed step at 0.1 s: read it a moment after the actor appears. Wrong colour gives no reaction at all in the code.
- Area attack: BP_TombProtector_Master_C events `StartAOE`, `WarningAOE`, `ExplodeAOE`, `EndAOE` (400-420). Sun rays: `StartTombBossSunRay`, fields SunrayGracePeriodSeconds 5, SunrayLength 2400, SunrayCenterRadius 500, function `LocationIsInSunray(Location, out InSunray)`. Not known whether the final game still uses the rays.

### Ranrok as a dragon

- `BP_ConjuredDragon_C` (C/Pawn/NPC/Enemy/Character/RanrakDragon) is invulnerable until the floating sources of corruption are destroyed. Hint key: `Hint_RanrokBossFight`.
- Source: `BP_BossFightControlPoint_C` (C/Gameplay/Blueprints/Sanctum_Dungeon). Field `MySpawnParameters`, member `ShieldType_12_E497A6394B399871CBF79EBEE9D2593A` (E_SpellCategoryBossfight): 0 yellow Control, 1 purple Force, 2 red Damage. `OnHitBySpell` compares the category of the spell; ancient magic throw always works (positions 9294-9581).
- `Enable Hits` (name with a space): it can be hit now. `ActiveTime_4_2734685E462E46A9563DBF86E5CFCC14`: life in seconds, about 5 to 17. `Warning Flicker` comes 1.5 s before the end. `Explode(PlayerExploded)`: true when the player destroyed it, false when time ran out. Walking into it hurts and pushes back (11705-11828).
- Rhythm: `StartTransitionToVulnerable` / `MakeDragonVulnerable`, then `MakeDragonInvulnerable`. The vulnerable time is `BP_GauntletManager_C.DragonVulnerableDuration` times a difficulty factor (28 s in later parts, unlimited in the last).
- Attacks: `Fire Attack` picks E_ConjuredDragonAttacks (breath straight, breath sweep, pulse, two projectiles). In the ground phase also lunge and swipes. `NoParryWindow` exists on the dragon.

### Others

- Armoured troll in the crate boss fight (BP_Troll_Crate_C): phases through BossFightChanged; not targetable and invulnerable for 6 s while it changes phase (positions 13777-13868).
- `BP_DarkWizard_PoacherMage_C`, the Animagus: becomes a wolf (`EnemyAIComponent:GetGameChangerForm()`; animation names StartAnimagusMorph, MorphToAnimalComplete, AnimagusFormDead). The first body is hidden meanwhile, so an enemy count can be wrong for some seconds.
- `BP_DarkWizard_ThiefMage_C`, the Scourge Sorcerer: makes copies of himself (`ApplyReplicaFX` runs on copies, names GameChangerStartReplication, GameChangerReplicaDied). Copies are counted as enemies.
- Dragons in story missions: mostly scripted. C/.../Dragon/BP_DragonWagon_Temp.txt: rings to pull with Accio.
- Inferi: fire is what hurts them (`Inferius_desc`; `OnCaughtFire`, `OnFireExtinguished`, `BeginCharredState`). Critical health is 20 percent.
- Goblin Assassin and apparating wizards vanish and return behind the player: events 6 and 7 in HandleAbilityAnimEvent.
- Tentacula and Chomping Cabbage are fixed in place and move only heads or flowers.

## Weakness texts

Collections texts are full advice for every kind: `<EnemyID>_desc`, `<kind>_tip_one_desc` to `_tip_four_desc` (ForestTroll, TombProtectorBoss, GoblinSniper, Wolf, Dugbog and so on). Duel techniques have `DT_*` texts (DB DuelTechniques.DescriptionKey, DuelTechniquesEnemyIDRequirement). The game shows the tips once the collection entry is found; reading them earlier would give more than a sighted player has.

## Creatures

### Catching with the nab-sack

- Tool: `BP_Capture_Device_New_C` (parent `CaptureDeviceItemTool`, H 10041) with `GetNumGatesPassed`, `GetTotalNumGates`, `GetIsGateActive`, `GetProgressTowardNextGate`, `GetMaxCapturingDistance`, field `CurrentDistance`. Blueprint events: `OnCaptureStateChanged(PreviousState, NewState)`, `OnCompletedGate(bIsFinalGate)`.
- ECaptureState: 1 PreStart, 2 Progressing, 3 Succeeding, 4 Succeeded, 5 Cancelling, 6 Cancelled, 7 Interrupted, 8 Failing.
- Widget `UI_BP_CapturingWidget_C` (C/UI/Nurturing/Creatures): `OnButtonPressBecomeAvailable` = press confirm now; `OnCompleteIntermediateGate`; `OnCompleteFinalGate`; `HideWhenReady(HideAfterTime)` = target lost, that many seconds of grace; `Show` = target back. Key text: `InputAction_CaptureDevice_ConfirmCapture`.
- The game plays capture sounds, but the button moment is shown only by a ring animation in the widget; no sound was found at that point.
- DB CreatureDefinition, time/presses/range: Puffskein 1/1; Jobberknoll 2/2/13.5 m; Toad, Mooncalf, Niffler 3/3/12.5; Diricawl, Fwooper, Kneazle 4/4/12.5; Hippogriff 5/5/12.5; Thestral 5/5/14.5; Unicorn 6/6/12.5; Graphorn 2/1/17.5, only while kneeling.
- Reasons for failure are texts: Error_CaptureDevice_OutOfRange, _LOSBlocked, _NoTarget, _TamedBeast, _CagedBeast, _MustBeNearDeathKneeling, _DeviceTooWeak, _CreatureWounded.
- Beasts flee: `Creature_AIComponent.FleeRange`, `FleeRunDistance`; approach unseen. `IsCreatureTame` in the callout tells wild from tame.

### Caring

- `CreatureManager:Get():BP_GetCreatureStateByActor(actor)` (null for ordinary animals), then `IsNeedMet(0)` fed, `IsNeedMet(1)` brushed, `GetHappiness`, `GetIsByproductReady`, `GetIsMale`, `IsAlbino`, `IsPregnant`, `GetTranslatedCreatureDisplayName` (returns text).
- Brush and feed: `CreaturePettingTool`, `CreatureFeedingTool` with `TargetCreature`, `InteractRange`; events `OnInteractionStarted`, `OnInteractionEnded`.

## Devil's Snare

`BP_DevilsSnare_C` and `BP_DevilsSnareDyn_Base_C` (C/Pawn/NPC/Creature/DevilsSnare). Lumos drives it back (full at 1 m, 60 percent at 3 m, 30 percent at 5 m), fire spells more. Fields `CurrentState`, `CurrentPercent`, `bPlayerIsUsingLumos`, `ActorsInArea`, `DamagePerSecond`, `PlayerDiesOnMinSpeedReached`; event `DamageDealtEvent`. Dangerous without sight because it only slows the player first.

## Companions and people

- `CompanionManager` (H 26129): `Get()`, `HasPrimaryCompanion()`, `GetPrimaryCompanionPawn()`, `GetPrimaryCompanionNameBP()`, `TryCompanionTeleportBehindPlayer()` (changes the game; do not use as information). Companions fall down and need no action from the player.
- `Enemy_Character:IsCompanion()`. Companions also have an EnemyAIComponent, so combat.lua `M.tick` gives an enemy attack sound for a companion's attack.
- Perception: each kind has a sense asset in C/Pawn/NPC/Enemy/Perception; the callout state used by stealth.lua is the right source. Noise ranges in DB: small 10 m, medium and distraction shot 20 m, large 40 m, huge 50 m.
- `NPC_Character.bCanBePickpocketed` exists; no use of it was found in the Blueprints read.

## Smaller findings

- scan.lua gives creatures the kind "person". Better: class name or parent `Creature_Character` -> own kind "beast".
- `UI_BP_TargetBlip_C:AttackThreatDataChange` (C/UI/Actor/UI_BP_TargetBlip.txt 1412) jumps into real code; the one in UI_BP_EnemyCallout does nothing. The other callout widgets were not followed.
- `BP_Enemy_Character_C:AudioStateHeartbeat(ENPC_AudioState)` reports unaware, alerted, attacking.
- `AAncientMagicHotSpot` (H 8808): `bInsideOuterRadius`, `bInsideInnerRadius`, `bInsideHotSpotRadius`, `bHotSpotActive` give a "warmer, colder" sound for the ancient magic traces.
- `BP_HogwartsProtector_C` also carries the Protego lesson and a reflection puzzle (`OnReflectionAligned`, `OnReflectionUnaligned`).
- Spiders have an arachnophobia mode (`SetBlobbyMode`); the attacks stay the same.
- Plugins/HiveMind is a developer's bug tracker, Ambulatory one style asset, Data/Mercuna flight-map settings, Data/HoverDrone test data. Nothing for the mod.
- Known on this computer: enemies_inferi_akb.bnk on the game disk cannot be read; a crash near Inferi is the disk, not the mod.

## Coverage

- Fully or mostly read: base enemy character, Pensieve orb, Ranrok control point, capture widget, boss meter, parry and breakout widgets, shield spells.
- Read in parts by pattern: Ranrok dragon, gauntlet manager, Pensieve Guardian, crate troll, Animagus, Scourge Sorcerer, creature callout, Devil's Snare, Inferi.
- Only function lists: other enemy families, dragons, Death, plants, castle armour, companions.
- Only names of files: animations and abilities (most of the 2308 + 670 files), behaviour trees, Student schedules, Tier3, Tier4, Ghosts.
