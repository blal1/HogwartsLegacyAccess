# Player: movement, interaction, input, camera

Research notes for the accessibility mod. Read from the extracted game files only; nothing here was tried in the running game.
Paths: `C/` = `Phoenix/Content/` of the extracted copy, `hpp` = `headers/Phoenix.hpp`, `amb` = `headers/Ambulatory.hpp` (number = line), `pos` = position inside a decompiled function.
Native function bodies are not available: where a rule is native, that is said.

## 1. How the player is built

- Pawn: `Biped_Player` (hpp 9327) <- `Biped_Character` (9180) <- `Base_Character` (9082) <- `Ambulatory_Character` (amb 322). Blueprint: `BP_Biped_Player_C`.
- Controller: `Biped_PlayerController` (hpp 9720). Blueprint: `C/Pawn/Player/BP_Phoenix_Player_Controller`.
- Behaviour = two behaviour trees in `C/Pawn/Shared/StateTree`: `BT_Biped` (whole body) and `BT_BipedUpper` (arms and wand). Service `BTS_Biped_TopLevel_C` handles nearly all buttons.
- State changes go through `LeafNodeSwitcher(GameplayTag)`. The current state is `player.BehaviorComp_Primary.LeafNodeTag` (a GameplayTag, read `.TagName`). The component also has the multicast `LeafNodeSwitchedDelegate`. The game compares the tag itself in `BTS_Biped_Swim` pos 3760.

### Leaf tags of the whole body (prefix `BT.Mode.Gameplay.`)

- `BasicMobility.MoveAndIdle.{Idle, Move, Steal}`
- `BasicMobility.JumpMechanic.{Jump, Fall, Land}`
- `ClimbLedge.ClimbLedge`, `Slide.ButtSlide.{Slide, SlipAndFall}`, `Slide.Recovery`
- `Swim.Swimming.Swim`, `Swim.SwimExit`
- `Dodge.{Dodge, ShadowBlink, StealthBlink}`
- `Reaction.{Reaction, RagDoll}` (hit, frozen, bound, knocked over)
- `FullBodySpell.{CriticalFinisher, ProtegoParry, Retaliate, ShadowBlinkAOE, WandCastCombo}`
- `Loot.OpenChest`, `InteractWithStation.{Abort, InteractWithStation, JoinStation, StationUI}`, `Potion.PotionStation`, `IdentificationStation.IdentificationStation`, `PuzzleMiniGame.PuzzleMiniGame`
- `Carry.{CatchCarry, PutDownCarry, DropCarry}`, `BeastCapture.BeastCaptureSuccess`, `SpreadFeed.SpreadFeed`, `UseInventoryItem.UseInventoryItem`
- `HoverBroom.HoverBroomFly`, `RailTravel.Rail`, `RideMineCart.RideMineCart`, `FlooPowder.FlooPowder`, `Teleport.Teleport`, `Transition.Transition`, `Talk.Talk`, `EnterTotem.EnterTotem`, `DeathlyHallows.DeathlyHallowsAction`
- Outside the prefix: `BT.Mode.Death.Death`, `BT.Mode.AnimagusForm.AnimagusForm`
- The tree also has the nodes `ClimbLadder` and `TeeterOnEdge`; no blueprint switches to them by tag, so they are entered natively and their exact tag text is unknown.

### Leaf tags of the upper body (prefix `BT.ModeUpper.Gameplay.`)

`None`, `OpenDoor.OpenDoor`, `RideCreature.RideCreature`, `CallOut.CallOut`, `Bucket.BucketCarry`, `TwoHandCarry.TwoHandCarry`, `Inventory.UseInventoryItem`, `Wand.{Wand_Idle, AttackAnticipation, Loot, WandCast.PartialBodySpell}`.

### Finer state (native getters)

- `GetMobilityActionState(out)`: 0 idle, 1 walking, 2 jogging, 3 sprinting, 4 jumping, 5 falling, 6 side-stepping.
- `GetMobilityModeState(out)`: 1 free, 2 free in combat, 3 strafe, 4 strafe in combat, 5 crawling, 9 combat.
- `GetClimbingLedgeState(out)`: 0 none, 1 step up, 2 half metre, 3 1 m, 4 2 m, 5 3 m, 6 land climb, 7 land hands, 8 land hands (outcrop), 9 land waist, 10 land waist (outcrop), 11 jump hands (hanging), 12 pull up, 13 fall hands, 14 leapfrog, 15 swim.
- `GetClimbingLadderState(out)`: 0 none, 1 mount, 2 mount downwards, 3 climbing, 4 descending, 5 paused, 6 dismount top, 7 dismount bottom, 8 jump onto it.
- `GetJumpingType(out)`: 5 falling, 6 dropping, 7 climb fail, 8 vault, 10 ladder slide, 12 slide, 13 swim dive, 14 high dive, others are normal jumps.
- `GetFullBodyState(out)`, `GetPartialBodyState(out)`: see `EFullBodyState`, `EPartialBodyState` (10 climbing, 11 ladder, 12 falling, 14 reacting, 27 swimming, 28 sliding, 30 cinematic).
- `CharacterMovement.MovementMode`: 1 walking, 3 falling, 4 swimming, 5 flying (also used on a ladder).
- Plain fields are the safest in UE4SS. The getters above have enum out parameters: pass a table and read the filled field.

## 2. What blocks the player

- The game keeps bools, stacks and expressions in `player.ContextFilterComponent` ("GameLogic"). States set names such as `noMoving`, `noJumping`, `noDodging`, `noInteract`, `noLockOnMode`, `noHealthUseAllowed`, `noNavigation`, `noItemQuickAction`, `noClimbing`, `noProtego`, `noLightWandCastAllowed`, `noHeavyWandCastAllowed`.
- Read an expression: `GameLogicComponent:GetExpression_OnActor(player, Name)`; expressions seen: `Move`, `Jump`, `Dodge`, `ClimbLadder`, `InteractButtonWatcher`, `StealthAttackButtonWatcher`, `ProtegoParry`, `NoInteractDueToCombat`, `ItemUsage`, `ItemQuickActionAllowed`, `CasualCast`, `ShadowBlink2`. Read a bool: `player:GetGameLogicBoolVariable(...)`. Both take a struct holding a name; untested from Lua.
- Swimming sets `isSwimming`, `noLockOnMode`, `noHealthUseAllowed`. Sliding sets `noLockOnMode`, `noHealthUseAllowed`, `noNavigation`. So the health potion does nothing in water: tell the player.
- `BP_LimitPlayerToSpline_C` (children `BP_SplineLockStairs`, `BP_SplineLockSlide`, `BP_SplineLockDuelingTable`): the player is tied to a line, `player.SyncToSplineComponent` is then valid, and jump, dodge or sprint may be off. Sideways input has no effect: not a wall.
- `BP_CautionTrigger_C` raises `player.CautiousMode`: the player walks slowly and cannot run. Not a fault of the keyboard.

## 3. Interaction (what "F" acts on)

### How a target is chosen

- Sense `AISense_CogGroup_Interact`, configuration `AISenseConfig_CogGroup_0` in the player controller blueprint: far distance 700 cm (buffer 1100 to 1300), height +-400 cm, must be on screen (`CogGroupEvaluation_OnScreen`, border 30), needs line of sight, nothing in combat (`Interact_DisallowInCombat`).
- So the player must **turn the camera** to the thing, not only stand beside it.
- Exact current target: `controller.CurrentInteractTarget` (hpp 9740) and `controller.bNearInteractable` (hpp 9739). Null when nothing.
- Service functions a hook can use: `BTS_Biped_TopLevel_C:OnInteractTargetSighted(Target)`, `:OnInteractTargetChanged(NewTarget)`, `:OnInteractTargetLost(OldTarget)`, `:SetInteractTargetAllowed(Allowed)`.
- `CheckInteractTargetAllowed` tests one of four filters by kind: `LootPickup`, `InteractOpenChest`, `SimpleInteractObject`, `InteractDefault`. The answer goes into context `InteractTargetAllowed`.
- On the press, `InteractInitiated` asks `CognitionComponent:GetBestTarget(@AISense_CogGroup_Interact)` again. No target -> `InteractCanceled()`: useful for "nothing to use here".
- `InteractInitiated` also asks `OwnershipComponent:IsTakingObjectStealing(target, player)`; true -> `Steal` state.
- An object with `CurseComponent:IsCursed()` hurts the player instead of opening (`Interact` pos 1653 to 1966).
- A plant with no room left in the bag is refused without a pick-up (`Interact` pos 2740).

### The prompt widget `C/UI/Actor/UI_BP_InteractBlip`

- `ShowButtonInfo(Condition)` is called by the event of the expression "InteractButtonWatcher" (pos 2526) and by the delayed `DefferedShowButtonInfo` (0.33 s, when `bDisallowInteractInMountOrTransition` is set).
- When the widget is created while the expression is already true, it is shown through opacity only; `ShowButtonInfo` is not called.
- The default of `DescriptionText` is the literal `[Description]` (line 407). For callout types without a description the widget is collapsed, the text stays.
- Data for the prompt is on the target's `CognitionStimuliSourceComponent`: `TargetText`, `bIsTargetTextTranslatable`, `CalloutAction`, `CalloutType`, `CalloutBlipType`, `bGrayOutButton` (`headers/Cognition.hpp` 428), `ChargeTime` (432; above 0 = hold the key), `bDisallowInteractInMountOrTransition`.
- `ECalloutType`: 0 interact, 1 blip+action, 2 blip+action+description, 3 blip+description, 4 action without blip.
- `ECalloutBlipType`: 0 diamond, 1 dot, 2 door, 3 vendor, 4 fast travel.
- `ECalloutActions` above 33: 34 `Action_Begin`, 35 `Action_StealthTakedown`, 36 `Action_Identify`, 37 `Action_Inspect`, 38 `Action_Equip`, 39 `Action_Investigate`, 40 `Action_Start`, 41 `Action_Invoke`, 42 `Action_PlaceToken`, 43 `Action_Talk`, 44 `Action_View`, 45 `Action_Read`, 46 `Action_Dive`, 47 `Action_ViewPensieve`.
- Texts exist for these except `Action_Equip` and `Action_Invoke` (not found in the English table). `Action_Begin` is stored as `action_begin`; whether the lookup cares about case is unknown. `Action_PlaceToken` holds a plural pattern: `Place {0}|plural(one=Token, other=Tokens)`: do not speak it raw. `Action_StealthTakedown` = "Petrificus Totalus".

## 4. Stealth takedown

- `BP_StealthTakedownInteractActor_C` (`C/Pawn/Player`): `Perceived_Interact(Caller)` = takedown possible now, `NoLongerPerceived_Interact(Caller)` = over. Fields `AutoTargetEnemy`, `StealthAttackDisabled`. The live object is `StealthInteractActor` of the TopLevel service.
- `EnemyAIComponent:GetIsStealthAttackCurrentlyDisabled()` for a single enemy.
- The HUD shows it with `UI_BP_NPCHealthMeter_C:CanStealthKill(Caller, Int)` (1 yes, 0 no).
- It is a separate button watcher (`StealthAttackButtonWatcher`), cooldown 1.5 s.

## 5. Edges, falling, sliding

- `BTT_Biped_Idle` (pos 3508) and `BTT_Biped_Move` (pos 693) call `player:DetectEdgeChange(location, 5.0, true, false)` themselves. The results are plain fields (hpp 9356 to 9360): `EdgeState`, `EdgeLocation`, `EdgeNormal`, `EdgeDistanceToGround`, `EdgeDistanceFromEdge`.
- `EEdgeState`: 0 none, 1 firmly on ground, 2 edge blocked, 3 slightly over edge, 4 fully past edge, 5 moving back to edge.
- This only tells about an edge under the feet. The detection has a 5 cm trace radius; when running it comes too late for a warning. For a warning ahead: trace down 100 to 250 cm in front, as flight.lua does for obstacles.
- The game itself makes the character teeter from a drop of 400 cm, within 10 cm of the edge (`DA_BipedPlayer_TraversalSettings`: `MinTeeterOnEdgeHeight`, `TeeterEdgeDistance`). Nothing stops a player who keeps walking.
- Fall damage, `BTS_Biped_TopLevel_C:DoFallDamage()`: height = `player.MaxAirHeight` minus landing height. `InjuryHeight` 600 cm, `DeathHeight` 1600 cm. From 6 to 10 m the damage value is 25, from 10 to 16 m it is 50, above 16 m the player dies. The talent `RPGAbility.Talent.Scholar.Shadow_FallDamage` adds 5 m to the limits. No damage with `bIgnoreFallDamage` or context `RevertUniversalFallDeath`.
- `player:GetLastSafeLocation()` exists (native).
- Steep ground: slide starts by itself (`Slide.ButtSlide`), the player only steers. There are sounds already (`Start_Stu_BM_Slide_Loop`), so a short word once is enough.

## 6. Jumping and climbing

- One key: Space (`AM_Jump`) both jumps and climbs. Text `TUT_display_Climb_desc`, word `Climb` ("Climb") and `SettingsControl_AM_Jump` ("Jump").
- Heights in `DA_BipedPlayer_TraversalSettings`:
  - ledge found from 35 cm; up to 75 cm is climbed without a key while moving (`MaxAutoTraverseHeightOnGround`)
  - vault or jump up to 170 cm (`MaxJumpUpOrVaultHeight`); out of water 140 cm (`MaxSwimClimbHeight`)
  - in the air a ledge is caught up to 180 cm above, within 200 cm (`JumpFallTraversalSettings`)
  - a wall counts as blocking up to 20 degrees off the direction (`MaxBlockingWallAngle`), stop distance 50 cm
- `BTS_Biped_TopLevel_C:HandleLedgeDetected(OwningActor)` and `HandleLedgeDetected_NoJump(OwningActor)` ask `player:CalculateClimbingLedgeState(out state, out type)`. State 0 = plain jump, anything else = climb. Only the first is tied to the jump key.
- A Lua poll of `CalculateClimbingLedgeState` could tell "climbable ahead" before the press. It is only called by the game at the moment of a jump; whether calling it freely is harmless (it probably stores ledge data used by the climb) must be tested. Safer: own traces at 40, 170 and 200+ cm height.
- Hanging on a ledge: state 11 and context `AllowLedgeDropOrPullUp`; jump or forward pulls up, dodge drops. If `ShouldAutoPullUp` is true the pull-up is automatic (stick held).

### Ladders

- Class `Ladder` (hpp 12916), blueprint `BP_Ladder_C` (`C/Gameplay/Blueprints/Universal`), also `BP_Ladder_Div`. No `CognitionStimuliSourceComponent`, so no prompt and not in the mod's list of things.
- `CanPlayerClimbLadder()`, `GetLadderTopZ()`, `GetLadderBottomZ()`, `bPlayerClimbingEnabled`, `bPlayerMountTopEnabled`.
- Found by the sense `AISense_CogGroup_Climb` (hpp 18816; `controller:GetClimbSense()`), switched off while climbing. While on a ladder `player.LadderActor` is set.
- Below the middle of the ladder the player mounts from the bottom, above it from the top (`BTT_Biped_ClimbLadder` pos 1686 to 1812).
- Up and down follow the forward and back keys; top and bottom are left automatically within 4 rungs. How the mount itself is triggered (walking into it or a key) is native.

## 7. Water

- `CharacterMovement.MovementMode == 4` or leaf tag `Swim.Swimming.Swim`. Fields on the movement component: `SwimDepth`, `WaterDepth`, `WaterLevel`.
- Enter: Hermes event `OnSwimmingStart` with the player as owner. Game sounds: `Stu_Swim_Enter_Water_Motion`, `Stu_Swim_Exit_Water`.
- Leaving the water: walk out, or a ledge up to 140 cm.
- No drowning was found: no breath value in the player classes read.
- Swimming key help: `TUT_Display_SwimmingFasterSystemic_desc`. Diving at dive spots is an interaction (`Action_Dive`).

## 8. Breaking free (quick time event)

- Happens when frozen, petrified, tied up (also spider web), levitated or transformed. In `BTT_Biped_Reaction_C`, event `AllowBreakout`, pos 8236 to 9151.
- The game picks one of four directions at random (`RandomIntegerInRange(0, 3)`), opens context `AllowBreakoutTop/Left/Bottom/Right` and sends the Hermes event `BreakoutTop_ShowWidget` (`BreakoutLeft_...`, `BreakoutBottom_...`, `BreakoutRight_...`), plus `BreakoutMinigame_Started`.
- The sound `BTT_Biped_Reaction_Breakout_Popup` is the same for all four: without sight the key is a guess.
- Keys: actions `Breakout_Top` W, `Breakout_Left` A, `Breakout_Bottom` S, `Breakout_Right` D (DefaultInput.ini 371 to 374), can be rebound.
- A wrong key ends the chance (`BreakoutTimeout`, sound `..._Breakout_Wrong_Button`); right key: Hermes `Breakout_Success`. The parry display is suppressed meanwhile.
- The window is short: when frozen it opens 7 frames in and closes after 3.0 s (`ABL_HitFreeze`).
- Widget: `UI_BP_CombatBreakout_C` inside `UI_BP_PhoenixHUDWidget_C`, function `Breakout State Change(Changed, ButtonStr)` with ButtonStr `InputAction_Breakout_Top` and so on. Those are text keys that resolve to the bound key. Word: `Menu_Breakout` ("Break Out").
- The hook path contains spaces. If UE4SS refuses it, hook `UI_BP_CombatBreakout_C:BreakoutIconRamdomizer(Button, IsRandom)`; skip when `IsRandom` is true, since the text then shown is a random decoration.

## 9. Wand duel (beams meet)

- `AWandLinkObject` (hpp 17056), `BP_WandLink_Object_C`, widget `UI_BP_WandLink_Indicator_C` <- `UWandLinkWidget` (hpp 47655).
- Default game: `WandLinkUIMiniGame_ButtonMash`: press one key again and again. Enemy pushes the bar to 50 %, win at 80 %, `ButtonMashTimeOut` 0.75 s between presses. Enemy speed: none on story, 7 medium, 10 hard.
- Key on the keyboard: `MKB_WandLinkMash`, Space (DefaultInput.ini 612). Text `InputAction_MKB_WandLinkMash`, words `SettingsControl_MKB_WandLinkMash` ("Mash Button").
- Start: `BP_WandLink_Object_C:WandLinkStarted()`; end `:WandLinkEnded()`. Bar: `UWandLinkWidget:GetSuccessRatio()`, copied each tick to the widget field `ProgressStart`. When the bar is full the widget gets `SuccessMeterFilled(InputType, SuccessInputType, MiniGameType)`; for the "new" variant another key is then needed, `SuccessButtonPressed` / `SuccessButtonFailed`.
- `EWandLinkMiniGameType`: 0 stick and button, 1 button mash, 2 new button mash.
- No other blueprint in the copy refers to the object, so which fights start it cannot be told from here; it may be placed by missions or native code.

## 10. Combat controls

- Lock-on: `controller.TargetingMode` (hpp 9725): 0 none, 1 auto target, 2 lock-on (also set by `StartAimMode`). `player:IsLockedOn()`, `player:GetLockedOnActor()` (may be null), `player:GetBestAutoTargetActor()`. Words: `LockOnMode` ("Lock-On Mode"), `LockOn`.
- Auto target range 3500 to 4000 cm, aim ray 3220 cm.
- Setting **Camera-Relative Targeting** (`Settings_AlwaysUseCameraAiming`, `PhoenixGameSettings.AlwaysUseCameraAiming`, `GetAlwaysUseCameraAiming()`), on by default. Off: the target is chosen with the movement direction and enemies outside the view count too. The settings page hides it when `AllowOptionToSetAlwaysUseCameraAiming()` is false; whether that is so with a keyboard is unknown.
- Dodge: cooldown 1.1 s, invulnerable 0.69 s (`BTT_Biped_DodgeStart.InvulnerableTime`).
- `APlayer_AttackIndicator` / `BP_AttackIndicatorVFX_C:ReceiveIndicatorStart(bIsParryIndicator, bIsUnblockableIndicator, handle, InEstimatedTime)` gives the time to impact in seconds and, through `AttackingEnemy`, the attacker. The live actor is `player.AttackIndicatorActor`. `ReceiveIndicatorStop`, `ReceivePerfectParry`.
- `player:HandleDodgeUnblockable(OutAttacker)`, `player:NotifySucessfulBlock()`, `player:DamageDirectionEffect(InActor, InInstigator, InDamage, Hit)` (direction of a hit; native callers may bypass a hook).
- Failed casts: custom events `CastFailed...`, `CastFailedInCoolDown...` on the TopLevel service.
- Death: `CustActionEvt_PlayerDied_...` -> a companion may rescue (`CompanionManager:TryCompanionPlayerRescue()`), otherwise after 3 s `UIManager:CreateGameOverScreen(0)`. `player:GetCauseOfDeath()`: 1 = fall.

## 11. Broom and mounts

- On a broom: player's attach parent is a `FlyingBroom` (hpp 12227). `FL_Brooms_C:GetPlayerBroom` does the same.
- Mount errors are shown as hints with keys from the map `BroomMountErrors` (filled natively; these matching text keys exist): `Error_BroomMount_BroomDisabled`, `..._InsideNoMountingZone`, `..._InsideNoMountingArea`, `..._SpeedBoostUnavailable`, `..._SpeedBoostOnCooldown`; `Error_CreatureMount_*` and `Error_mount_*` for beasts. They should reach the mod through `SetAndShowHintMessage`. For "not enough space" (enum 5) only the beast text exists.
- `GroundDismountHeight` 200 cm: up to there the rider steps off, higher is a diving dismount. `AllowDismount()`, `SafeDismountHeightCheck()`, `IsForceLanding()`, `IsBoostRecharging()`.
- Ceiling: component `MountHeightLimitComponent` (hpp 35803), `GetFlyHeight()`; per region in `DA_BroomFlyHeights` (world Z).
- Zone warnings: `Error_NoMount_NoFlyZone`, `Error_NoMount_NoMounts`, `Error_NoMount_OutOfBounds`, `Error_NoMount_LeavingRaceTrack`, `Error_NoMount_AbandoningRace`.
- Landing word: `TUT_DismountBroom_desc`.

## 12. Input

- Defaults in `data/DefaultInput.ini`, can be changed by the player. Always show names through the `{Action}` text keys.
- Movement W A S D, jump/climb Space, dodge LeftCtrl, sprint LeftShift, walk/jog C, interact F, lock-on CapsLock, aim right mouse, basic cast left mouse, Protego Q, finisher X, Oppugno/throw Z, Revelio R, navigation V, potion G, tool wheel Tab, spells 1 to 4, loadouts F1 to F4.
- **The arrow keys are bound to `CameraMove_X` / `CameraMove_Y`**: they turn the camera without a mouse. `docs/game-api.md` line 25 names only their menu action ("no effect seen"); the play binding is missing there.
- Page Up / Page Down are bound to a debug action (`UpdateAbleDebugTarget`), Insert to `ReloadDynDb`. No effect in play is known.
- Settings that help without sight: `bEnableKeyboardSprintWalkToggle` (sprint stays on), `bAccessibilitySpellToggle` (aim as a toggle, text `Menu_toggleAimmode`), both on `PhoenixGameSettings` (hpp 38824).
- Text of keys: `InputAction_<Action>` = `{<Action>}`; names of actions: `SettingsControl_<Action>`.

## 13. Camera

- Behaviour tree `C/Data/Camera/BehaviorTree/BT_Camera_Main`, stacks in `C/Data/Camera/Stacks`.
- The camera turns by itself in the direction of walking: `BP_InputToYaw_Default` (sideways input to turn speed), strength = setting **Follow Camera Speed** (`Settings_FollowCameraSpeed`, option `SpeedFollowCamera`, `PhoenixCameraSettings:GetSpeedFollowCamera()`). So holding A or D slowly turns the view, and "forward" changes.
- On stairs with a camera line it looks along the stairs (`BP_StairCameraSplineLookahead`, active within 2.5 to 3 m).
- With a locked target it follows at up to 180 degrees per second (`BP_LookAt_LockOnLoose`). Quests can add a strong or soft look-at.
- 1.5 s without camera input are needed before a look-at takes over (`BTDecorator_CameraInputTimeout`). A mod turning the view with `SetControlRotation` is not camera input in that sense.

## 14. Smaller findings

- Walk/jog toggle (C) has no feedback. `player:GetTargetSpeedModifier(out)`: 3 walking, 7 jogging, 9 sprinting. Words `SettingsControl_MKB_ToggleWalkJog` ("Walk"), `TUT_jog` ("Jog"), `Sprint`.
- Sprinting is refused while Disillusioned unless the talent bool `Talent_Swift` is set (`StartSprint`). A blind player hears no difference: one short word would do.
- `AnimInstance.BlockedByWallState` (hpp 24778): 1 both hands, 2 right, 3 left. Tells on which side the wall is; better than a plain bump sound. `player:IsBlockedByWall()` is the simple form.
- Stairs: `AmIGoingUpStairs()`, `AmIGoingDownStairs()`, event `StairsStateHasChanged(last, new)`: "stairs up", "stairs down" for orientation.
- `player.LastNearDoor` (hpp 9367): the last door near the player.
- Dodging, jumping, being hit and casting all have their own sounds; no speech needed.
- Reactions in water are cut after 3 s (`MaxTimeReactingInWater`).
- `BTT_AutoNavigateToLocation` walks the player to stations by itself (up to 5 s): the player loses control for a moment on purpose. Suppress the wall sound then.
- `BP_FaceTarget`, `UI_BP_WandLink_Debug`: developer tools, not useful.
- `C/Data/AimEyes`, most of `C/Animation` (lip-sync and prop animation) and `C/Data/InteractionArchitect` (421 reaction assets, no logic) hold nothing the player needs told.

## 15. Not knowable without the game

- Whether the enum getters fill Lua tables here; whether `CalculateClimbingLedgeState` is free of side effects.
- When `EdgeState` changes during a run, and how far the character slides on after letting go.
- Exact leaf tags for ladder and teetering.
- Which fights use the wand duel, and whether its variant 2 is ever used.
- Whether hints for mount errors really pass through the hooked function (called from native code).
