# Game API (verified on game version 2206568)

## Menu text
- `/Script/Phoenix.PhoenixUserWidget:ReadMenu(DepthLevel, InterruptType, InterruptOwnerFilter)` is called on hover and on screen opening, even when the built-in menu reader is off.
- `GatherMenuReaderStrings(DepthLevel)` returns localized strings; key images are `<img src="cbi_Keyboard_Space"/>`. About 150 widgets implement it.
- InterruptType: 0 all, 1 self, 2 owner, 3 none (queue).

## Menu control
- Menus follow the mouse; arrows did nothing on the first accessibility screen.
- Broadcasting `Button.OnHovered` / `OnClicked` runs the game's own handlers, also in the background.
- Sliders: `StepUp` / `StepDown` on the owner widget. Dialogue choices: `UI_BP_OptionPanel_C` (the game confirms with Enter).
- `GetCachedGeometry` is unusable from Lua: the struct has no reflected fields.

## Other sources
- `UIManager`: PhoenixTranslate (unknown key gives `[frFR:KEY]`), IsInFrontendLevel, GetPlayerPawn.
- `PathNavigationManager`: HasDestinationLocation, GetPathDestinationLocation, GetGuidePath, GetPath. NOT YET TESTED in play.
- Hooks in hud.lua: names verified and installed; behaviour NOT YET TESTED in play.

## Localization
- `KismetInternationalizationLibrary:GetCurrentLanguage` gives `fr-FR`.

## Game Key Bindings (from Input.ini, QWERTY positions)
- Letters, digits 1 to 8, Space, Tab, Shift, Ctrl, Caps Lock: used.
- F1 to F4: spell sets. F10: settings. Home: HUD. End: close screen. Insert and most numpad keys: debug bindings.
- Arrows: UMGUINavigate actions in menus; during play they also turn the camera. Enter: dialogue confirm, key rebinding, save start.
- Page Up and Page Down: UpdateAbleDebugTarget (debug binding).

## Safe Mod Keys
- F5, F6, F7, F8, F9, Delete. Avoid F11 (Unreal full screen), F12 (Steam screenshot), Insert (NVDA).

## Windows that are not screens
- Some windows are PhoenixUserWidget in the viewport, not Screen. UI_BP_RewardNotification_C: button `ClaimRewardButton.TheButton`, closing calls OnRewardNotificationClosed on UI_BP_WbGamesSignin_C, which shows the next reward.
- FindAllOf("PhoenixUserWidget") plus IsInViewport on about 1600 widgets: 21 ms. Only on key presses.

## Loading classes for inspection
- AssetRegistryHelpers:GetAsset loads an unloaded Blueprint class. Skip test assets: they pull in whole levels of enemies.

## Fast travel, spells, fights
- FastTravelManager:Get(), GetAvailableFloos(out TravelLocation{LocationID,bIsFloo,...}), IsFastTravelUnlockedForLocation(id), StartFastTravelToNamedLocation({Name}, EFT_FromType 1 = map, EFT_TravelType 0). LocationID is a text key.
- SpellManagerBPInterface (static): GetCurrentSpellLoadout(out names), GetCurrentSpellLoadoutIndex(). Name key: "Spell_" + id, then id.
- Biped_Player: InCombatMode, IsFinisherAvailable, GetFocusPercent. EnemyAIComponent:IsAttacking. ObjectStateInfo:GetHealthPercentage.

## Puzzles
- Class and field names are in Scripts/puzzles.lua (PARTS, TRIALS, MINIGAMES).

## Character creator
- UI_BP_AvatarCreator_C: PageIndex, CustomizationPagesTitleKey (text keys of the six tabs, same order as the UI_BP_FG_CategoryBarButton_C buttons; currentlyActive = open tab).
- Picture buttons (UI_BP_Creator_Presets_C, UI_BP_CharCreatorButton_C): `local out = {} b:I_GetIconName(out)` gives out.IconName, e.g. BodyFemale001. The game has no text for these pictures: Scripts/looks.lua (mod) describes them.
- UI_BP_GenderTextButton_C: IsActive = chosen (voice, dormitory, difficulty).
- UI_BP_InputButton_C: InputText is an EditableTextBox, null on widget templates; IsPassword.
- Icons can be seen by drawing them: CreateRenderTarget2D, BeginDrawCanvasToRenderTarget, K2_DrawTexture, ExportRenderTarget (linear colours, no blue channel in the export).

## Flight
- Broom: FlyingBroom (a Pawn). MountedCharacter = rider. IsInHoverMode, IsInBoost, IsInTurbo, GetBoostMeterAmount / GetMaxBoostMeter.
- Creature: Creature_MountComponent on the creature: IsFlying, GetFlyingDistanceAboveGround(out), RiderCharacter. Player: Biped_Player:GetIsOnAMountOrInTransition.
- UI_BP_BroomRaceHUD: OnHitGate gives the index of the ring from 0. Results: PlayerTimeResult and BestTimeResults, or BestTimeAmount for a record.
- Race: RaceManager:Get():GetActiveRace() -> Race.SpawnedGates (RaceGate:IsGateActive), GetTimeElapsed. Events on UI_BP_BroomRaceHUD_C: OnHitGate, OnMissedGatePenalty, OnRaceCountdownUpdate, OnRaceFinished.
- Forbidden zone: UI_BP_PhoenixHUDWidget_C:ShowNoFlyHUD(ErrorMessageKey).
- Height and obstacles: KismetSystemLibrary:LineTraceSingle, channel 0.

## Stealth
- CallOutComponent.CurrentAwareStateInfo { AwareState, AlertPercent }. ENPC_TargetAwareState: 0 none, 1 unaware, 2 aware, 3 alert, 4 attack. NPC_Character:GetShowPerceptionIndicator = the game shows the eye.
- Player: ObjectStateInfo:IsDisillusioned. Biped_Player.InStealthMode: in this mode the game marks unaware people too.
- UI_BP_TargetBlip:AwareStateChange: states 0 and 1 hide the meter, 2 grey, 3 orange, 4 red.

## Blueprint code
- decompiled/blueprints, made by scripts/bpdump (see its README).
- Player from anywhere: Biped_Player:GetTheBipedPlayer (static).

## Added in 0.4.0 (from the decompiled game, not confirmed while it runs)
- Spell menu: UI_BP_ActionSelection_MKB_C.commonActionsPC.loadout1..4 (UI_BP_SpellSelectionGroup_C): HandleSpellDrop(SpellName, index 0 to 3) is what a mouse drop calls. Read back with SpellManagerBPInterface:GetSpellsByGroup(set, out).
- Quests: MissionManager:GetMissionLogDataBP, GetMissionBeaconWorldLocationBP, IsFocusMissionBP, SetMissionLogFocusMissionBP. Places: lists of MapSubSystem (Overland...LocationList), BeaconState 1, 2, 11, 14 are not drawn.
- Route to any point: PathNavigationManager:FindPath.
- Merlin trials: field State, 34 solved, 4 and 33 running.
- Beasts: UI_BP_CapturingWidget_C, BP_Capture_Device_New_C:OnCaptureStateChanged (4 done, 6 to 8 lost).
- Enemy parts: EnemyAIComponent.ProtegoDefenseLevel (shield colour), CharacterStateInfo IsVulnerable, IsInvincible, GetBossState.
- Actors: world.lua makes one FindAllOf("Actor") at most every 6 s and sorts it in small steps.
- More by subject: docs/research/. Uncovered areas and open questions: docs/research/coverage.md.

## Added in 0.5.0 (from the decompiled game, not confirmed while it runs)
- Chess tiles: BP_ChessTileWhite_C (Black derives from it): Risk grows from 0 to 1 while somebody stands on it, Broken once it fell.
- World events: BP_WE_* actors, list in events.lua. Hedge maze: BP_WE_WNAT_MazeLayout_C.bMazeRaised.
- Region box of the maps: UI_BP_RegionInfo_C:SetDataBP fills it, GatherMenuReaderStrings gives its text. The overland map does not read it by itself.
- Films: media player /Game/Cinematics/SceneActions/PlayBinkMedia/MP_PlayBinkMedia: IsPlaying, IsPaused, GetUrl. Lines and times of the spoken films: /Game/Movies/FMV/*/DT_CIN_P*-subtitles (Key, StartTime, EndTime); texts in SUB-<lang>.
- Eight braziers: BP_COM_28_BrazierPuzzle_C.BrazierArray. Treasure tiles: BP_TV_FlipendoPuzzle_C.Tile1..Tile8 (child actors).

## Added in 0.6.0 (from the decompiled game, not confirmed while it runs)

- Demonstration films: UI_BP_MediaWidget_C:SetMediaSource(NewSource). GetFullName gives folder and name; ArrestoMomentum and Stupefy exist in two folders with different films.
- Opening newspaper: own BinkMediaPlayer T_NewspaperMediaPlayer_D, film ATL_DailyProphet.
- Moving portraits: AmbientPaintingActor (VFX_BP_AmbientPainting_Frame_C; in the Room of Requirement BP_Sanc_AmbientPainting_Frame_C as child actor of BP_Sanc_AmbientPainting_NN_C). PaintingHandle.RowName names the picture (DT_ATL_*), AtlasHandle.RowName the film. The picture looks along +Y of the actor. Capitals of a name can differ from the table (FName).
- Broken state: ObjectStateManager (class default) GetObjectStateInfo(actor):IsBroken().
- One-way door: beam = BP_CampB_2m_PostA.ChildActor; it breaks when dot(beam right vector, beam - instigator) > 0. OpenAmount is a target angle, not a state.
- Manhole: RelatedLadder.bPlayerClimbingEnabled; bIsCoverOff is never set.
- Saving icon: UI_BP_SavingIcon_C:ShowSave. Favourite button lives in /ModSupport/, not /Game/.
- Allies: CharacterStateInfo (class default) AreAllies(a, b).
- Dugbog: HasTaskTag NPC.Reaction.HangingByTongue / NPC.Reaction.StuckOnBack.
- Wingardium: BP_WingardiumSpell_C OnStart / OnStop, field Target.
- Conjuration budget: hud.conjurationBudget.ProgressBar_CurrentlyUsed.Percent (0 to 1).

## Following, routes, camera (2026-12-28)

- Marker of the quest: PathNavigationManager.MissionBeaconHandle -> BeaconManager:GetBeaconByHandleBP -> BeaconInfo.DynamicBeaconObject (the person).
- Navigation mesh: /Script/NavigationSystem.Default__NavigationSystemV1:FindPathToLocationSynchronously -> NavigationPath.PathPoints. Ledges are LinkStripActor (BP_NavLink_Climb_Biped_C).
- Camera on foot: /Script/CameraStack.Default__CameraStackStatics:ForceSetPlayerCameraArmRotation(player, 0, rotation). SetControlRotation has no effect there.
- First quest INT_01: fails when more than 65 metres from Fig in part 1, 15 metres in part 3.
- Threads: no Lua outside the game thread; never RegisterKeyBind, ExecuteWithDelay, ExecuteAsync, LoopAsync.

## Added in 0.6.5 (from the decompiled game, not confirmed while it runs)

- FindAllOf looks through all objects each time. Game.recent(class, seconds) keeps the answer; use it for everything that is polled. Menus.isOpen alone asked about 20 times a second before.
- Game.guard writes "slow: <place> <ms>" to the log for calls over 30 ms, once a minute for each place.
- Item ids: ObjectStateManager:GetObjectStateInfo(actor):GetDbId() is the ObjectToSpawn of the Blueprint and a text key.
- Used up or not for the player: CognitionStimuliSourceComponent:IsRegisteredForSense(AISense_CogGroup_*) false for all four senses.
- Field guide: UI_BP_FieldGuide_C.LockedToPage (row of tabs hidden, tabs refused). DoesTutorialPreventExitingPauseMenu / BackingOut: tutorials Gear, HogsmeadeMap, FastTravel, FastTravelHW 1 to 3, Overland. Box on the screen: UIManager.TutorialSystem.CurrentTutorialScreen.
- Summoner's Court: BP_CrokinoleMangager_C, boxes "PointBox 10/20/30/50" (names with a space), edge 1766 cm from the start line. Ball: Active (the player's turn and not played), ActiveOpponentBall, isred, Fell, BonusPoints (100). Accio pulls while held; a released ball rolls on (linear damping 0.9).

## Controller (0.6.6, from the files)

- The game imports XINPUT1_3.dll by number: 2 XInputGetState, 3 XInputSetState. Every button has an action in DefaultInput.ini, so there is no free one.
- Texts: Gamepad_FaceButton_Bottom gives <img src="Win_buttonA"/>; spoken name in Win_buttonA_Pronunciation (also X1_, P4_, P5_ names).
- UIManager:GetLastUsedInputDevice(): EInputDeviceUsed, 1 keyboard and mouse, 2 controller.
- Spell places 1 to 4 are Y, B, A, X (AM_SpellButton1 to 4). Drawing spells: left stick. Lock: left stick outer ring, right stick inner ring, both held for 2 s.
- FindAllOf (UE4SS) never returns classes, only instances: FindAllOf("BlueprintGeneratedClass") is empty. StaticFindObject costs about 10 ms when nothing is found.
- AIPerformTaskWaitForPlayer: a person in a "follow" quest waits until the player is within ProximityRadius (500 or 1000 = 5 or 10 metres).
- Mouse only: basic cast, aim, WingardiumUpDown (MouseY), drawing in UI_BP_SpellMiniGame (pointer compared with the spark). The camera also turns with the arrows (CameraMove_X/Y); loadouts have F1 to F4.
