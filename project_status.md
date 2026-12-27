# Project Status: Hogwarts Legacy Access 0.3.0

## Verified in the game
- UE4SS loads, all hooks install, NVDA speaks, language detected (fr).
- The user passed the accessibility options and the licence with the keyboard, physical keys, game focused.
- Root cause of the block on "Link accounts": UI_BP_RewardNotification_C is added to the viewport but is not a Screen. Confirmed by clicking its ClaimRewardButton from the console: 21 rewards, then the flow went on.

## Written, tested offline only (1983 checks), never seen in the game
- Reward windows and other windows that are not screens (Menus.windows). First thing to confirm at the next start.
- Picture-only buttons, state (selected, locked, new, empty), texts that change on hover, screens the game does not read, key legend.
- Map: unlocked Floo Flames as a list, Enter travels.
- Fights: start, end, enemies left, attack sound from the enemy, ancient magic, spell sets, potions, target health.
- Interaction prompts, nearby things (Page Up / Page Down), guide to a chosen thing, wall sound.
- Puzzles: Alohomora, flying key, telescope, nine Merlin trials, moths. 13 language files (14 game languages).
- F5 to F8 of 0.1.0.

- Character creator (2026-12-27): 30 presets, faces, 52 hairstyles, eyebrows, marks, glasses, tab names, first/last name entry (looks.lua). Names were checked on the live widgets; navigation, tabs, name entry and sliders are NOT confirmed in game.

- Flight (flight.lua): start and end, hovering or forward, height, boost, obstacle ahead, forbidden zone, race countdown, next ring by sound, missed ring, result. Broom and flying creatures.
- Stealth (stealth.lua): Disillusionment on and off, who is suspicious and where, spotted, calm again, ticks from watchers (pitch = facing), facing of enemies in Page Up / Page Down.
- To confirm first in game: UIManager:GetPlayerPawn while mounted (rider or mount), LineTraceSingle results (height, obstacles), CallOutComponent.CurrentAwareStateInfo values, that the race HUD events fire.

## Known gaps
- Mods menu (UI_BP_Mod*): classes could not be loaded, not analysed.
- Map: only fast travel; no missions, regions, or way marks. Spell learning minigame: sounds only, no path.
- Not covered: spell cooldowns (meaning of GetCooldownPercent unknown), balloon sets and landing platforms from the air (MapSubSystem.OverlandBroomBalloonLocationList not read yet), wizard chess style fights, Arithmancy doors, Parseltongue, conjuration placement, photo mode, creature capture.
- Translations other than French and English were not reviewed by native speakers.

## Risk outside the mod
- Drive D: (external USB, JMicron) reports bad blocks (Windows System log, disk, event 7: 1046 events up to 2026-12-27). It holds the game and this project.
- pakchunk0-WindowsNoEditor.pak is unreadable near offset 1804860285: enemies_inferi_akb.bnk. The game crashed when it was read (PanicSyncRead), so expect a crash when Inferi load.

## Dev console rule
- 17:09 crash: a console script (dev/repl.lua) probably called a method on a null InputText (fault inside UE4SS.dll; pcall does not catch it). Always check IsValid() before any call, and do not run the console while the user plays.

## Next
1. Restart with 0.2.0, confirm the first start flow and the main menu, then character creator.
2. In the prologue: prompts, nearby things, F5 to F8, first fight. Fix from the log.
3. Then the gaps above. Interface inventory: scripts/ui_classes.py, decompiled/ui_classes.txt (512 classes).

## Removing the mod
- Delete `dwmapi.dll` and the `ue4ss` folder in Phoenix\Binaries\Win64.
