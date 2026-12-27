# Project Status: Hogwarts Legacy Access 0.4.0

## Verified in the game
- UE4SS loads, all hooks install, NVDA speaks, language detected (fr).
- The user passed the accessibility options and the licence with the keyboard, physical keys, game focused.
- Root cause of the block on "Link accounts": UI_BP_RewardNotification_C is added to the viewport but is not a Screen. Confirmed by clicking its ClaimRewardButton from the console: 21 rewards, then the flow went on.

## Written, tested offline only (9453 checks, plus Tests/chaos.lua: the whole mod against a game that answers nonsense), never seen in the game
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

- 0.4.0 (2026-12-27): answers to the 168 findings of the code review of the whole game.
  - Menus: hold to confirm, talents, shops, mods menu, saves, dialogue, tool wheel, spell menu (spellmenu.lua: Enter takes a spell, arrows choose the key, Enter puts it).
  - Map: left and right change between Floo Flames, quests and places (places.lua). Alt+F5 where am I, Alt+F6 quest description.
  - World: world.lua, parts.lua, things.lua (about 90 kinds of puzzle parts, ladders, doors, locks), interact.lua (prompts), scenes.lua (breakouts, wand links), rooms.lua (hidden paths, light walls, vault kinds, archways, haunted shop), care.lua (beasts, placement, stations).
  - Fights: enemy names, shields, vulnerable, phases, ground blasts, duel techniques, cooldowns. Walking: drops, climbing, water, being moved.
  - Puzzles: lock, flying key, telescope, snake door, pendulum, drawing of spells, bells, Merlin progress.

## Known gaps
- Pictures nobody has described: 31 papers with a picture, silent films, arithmancy pictures, symbols of the viaduct, two treasure maps.
- World events and collections per region are not announced. Tiles that break in the chess room get no warning.
- Points only the running game can answer: docs/research/coverage.md, "To ask the running game".
- Translations other than French and English were not reviewed by native speakers.

## Risk outside the mod
- Drive D: (external USB, JMicron) reports bad blocks (Windows System log, disk, event 7: 1046 events up to 2026-12-27). It holds the game and this project.
- pakchunk0-WindowsNoEditor.pak is unreadable near offset 1804860285: enemies_inferi_akb.bnk. The game crashed when it was read (PanicSyncRead), so expect a crash when Inferi load.

## Dev console rule
- 17:09 crash: a console script (dev/repl.lua) probably called a method on a null InputText (fault inside UE4SS.dll; pcall does not catch it). Always check IsValid() before any call, and do not run the console while the user plays.

## Next
1. Start 0.4.0: loading message, no "BROKEN" message, then the log (UE4SS.log: "ERROR" lines).
2. Start flow (Sorting Hat with Enter), prologue: prompts, nearby things, guide, first fight, first drop warning (are there false ones?).
3. First lock, first spell lesson, first use of the spell menu (key T): these three can stop the story.
4. Tests: `build/lua.exe Tests/run.lua`, `build/lua.exe Tests/chaos.lua [seed] [rounds] [coverage file]`, `python scripts/check_names.py CODE`, `python scripts/field_types.py CODE` after new game fields are used.

## Removing the mod
- Delete `dwmapi.dll` and the `ue4ss` folder in Phoenix\Binaries\Win64.
