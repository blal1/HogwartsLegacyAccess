# Project Status: Hogwarts Legacy Access 0.6.6

## Verified in the game
- UE4SS loads, all hooks install, NVDA speaks, language detected (fr).
- The user passed the accessibility options and the licence with the keyboard, physical keys, game focused.
- Root cause of the block on "Link accounts": UI_BP_RewardNotification_C is added to the viewport but is not a Screen. Confirmed by clicking its ClaimRewardButton from the console: 21 rewards, then the flow went on.

## Written, tested offline only (24014 checks, plus Tests/chaos.lua: the whole mod against a game that answers nonsense), never seen in the game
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

- 0.5.0 (2026-12-27):
  - Pictures described: papers (screens.lua, PICTURES), arithmancy dice and doors, viaduct bowls, the two treasure puzzles with a map (parts.lua). Films: timed descriptions (scenes.lua, FILMS) for all 15 story films, seven of them Pensieve memories.
  - Chess room: cracking under the player, a break beside them (rooms.lua). World events and the hedge maze (events.lua). Collections per region: read on the overland map, repeated by Alt+F5.
  - Sounds: the user liked neither set made with soundgen (Sounds/, sounds/batch.json) and chose those of Manamon. scripts/manamon_sounds.py makes sounds-local/ from the user's own extracted copy; deploy.py puts it over Sounds/. These sounds belong to VGStorm: not in git, never in a release.

- 0.6.0 (2026-12-27): second reading of the game files, then its corrections were checked by a separate agent.
  - Films: 94 silent demonstration films of spells, talents and lessons (scenes.lua, DEMOS; config read_demos), the Daily Prophet of the opening scene, one sentence for the credits.
  - World: about 55 more parts (things to mend or break, one-way doors with a beam), Merlin cubes with drawings, star gate, constellations, more names of stations.
  - Fights: dragon rings, allies left out of the enemy list, Dugbog on its back, combo count, objects to throw.
  - HUD and menus: owl letters, no-fly countdown, full bag, better or worse gear, fight club, mount, saving, sliders, favourites.
  - Room of Requirement: conjuration budget. Wingardium: sound, distance and height of the held object.
  - NOT confirmed in the running game.

- 0.6.1 (2026-12-28): character creator. Reported by the user: Enter on the tab "Finalise" did nothing (log: tab spoken again, never "selected", still 36 items). Buttons.openTab now tells the bar (OnClick) when the click left the tab closed. Choosing a preset says "selected". To confirm in game.

- 0.6.2 (2026-12-28): crashes. Six reports read (Saved/Crashes).
  - Two (2026-12-27 16:33, 2026-12-28 09:22): bad sector of drive D in pakchunk0-WindowsNoEditor.pak at 1804860285, read when a new game starts. Not the mod; the file must be written anew elsewhere on the disk.
  - One (17:09): our own console script. Three (20:33, 20:40, 23:03): memory of Lua destroyed inside UE4SS.dll while the menu was read. Most likely cause: RegisterKeyBind and ExecuteWithDelay ran Lua in a second thread. Now all Lua runs in the game's thread; hla_bridge.dll watches the keys (watch/key). The dumps fit this but do not prove it.
  - No more "you fell" while a scene loads; the arrows of sliders are no buttons of their own; sliders say how far along they are.
  - Confirmed in game: the character creator works to the end (0.6.1).

- 0.6.3 (2026-12-28): following people. From the log of 10:07-10:17 (first quest, cliff):
  - The player stood on top of a ledge (about 5600, -5525, 9290); Fig waited 28 metres on and 8 metres below. The guide pointed straight at him, through the cliff.
  - Guide: the person the quest points at (beacon of the mission) is known by name; their steps are recorded and followed. Else the route of the quest, FindPath, the navigation mesh, a straight line. "route: ..." in the log says which.
  - The guide starts by itself when that person walks (follow_auto), names ledges to climb or go down, warns beyond 20 metres.
  - F8 never turned the camera on foot (log: same direction before and after). Now CameraStackStatics:ForceSetPlayerCameraArmRotation, as the game's scenes do; the log says "camera turned, off by N".
  - List: the goal first, then the companion; pots, jugs and crates named, one of each sort. Classes without a name are logged ("no name: ...").
  - Pause menu: tabs without a text get their name from CategoryID.
  - Not yet seen in the game: all of this.

- 0.6.4 (2026-12-28): moving portraits (portraits.lua). All 136 pictures of the 8 Bink atlases were converted at 2048 pixels and watched; one description each, 13 languages.
  - Read once when the player stops in front (4 metres, 30 degrees, right side of the wall; again after 5 minutes). Option read_portraits. Not in fights.
  - Page Up / Page Down: within 15 metres, after everything else, first sentence only, one of each.
  - Not yet seen in the game: that the picture looks along the Y axis of the frame (from the place of its sound source).

## Known gaps
- Three papers (Quest_NSL_BiomeDecoration, second and third Mysterious Map) have no picture in the game files; no data table gives them to the player either, so they look like cut content.
- Films were converted with RAD Video Tools and watched at 1 or 2 frames a second. Not yet heard in the running game: timing against the voices is computed from the subtitle tables.
- In-engine cutscenes (level sequences under Cinematics) have NO audio description: they are not video files, so they cannot be watched outside the game. This is the main gap for the story. Subtitles are the game's own.
- In-engine cutscenes: filming them during play was proposed; the user decided against it (2026-12-28).
- Second reading of the game files: 1052 of 1300 files opened, 248 judged by their name pattern.
- Only the running game can confirm: which of the new classes are really placed, the side of the beam door, the arrow of better/worse gear, AreAllies on thrown plants, the 0.45 s lead of the dragon ring, the order of the star gate.
- The choice of sounds rests on names and measurements, nobody has heard them in the game yet.
- Points only the running game can answer: docs/research/coverage.md, "To ask the running game".
- Translations other than French and English were not reviewed by native speakers.

## Risk outside the mod
- Drive D: (external USB, JMicron) reports bad blocks (Windows System log, disk, event 7: 1046 events up to 2026-12-27). It holds the game and this project.
- pakchunk0-WindowsNoEditor.pak is unreadable near offset 1804860285: enemies_inferi_akb.bnk. The game crashed when it was read (PanicSyncRead), so expect a crash when Inferi load.

## Dev console rule
- 17:09 crash: a console script (dev/repl.lua) probably called a method on a null InputText (fault inside UE4SS.dll; pcall does not catch it). Always check IsValid() before any call, and do not run the console while the user plays.

## Next
1. Start 0.6.4: loading message, no "BROKEN" message, then the log (UE4SS.log: "ERROR" lines).
2. Start flow (Sorting Hat with Enter), prologue: prompts, nearby things, guide, first fight, first drop warning (are there false ones?).
3. First lock, first spell lesson, first use of the spell menu (key T): these three can stop the story.
4. Tests: `build/lua.exe Tests/run.lua`, `build/lua.exe Tests/chaos.lua [seed] [rounds] [coverage file]`, `python scripts/check_names.py CODE`, `python scripts/field_types.py CODE` after new game fields are used.

## Removing the mod
- Delete `dwmapi.dll` and the `ue4ss` folder in Phoenix\Binaries\Win64.

- 0.6.5 (2026-12-28): audit of all 6830 levels (docs/research/levels.md) and a list of problems players reported about another mod, checked in this one.
  - Names for about 250 more kinds of things; no more seats of pupils in the list; message when a step has no marker; way back when the player leaves the area of a quest; warning at 12 metres.
  - Speed: about 25 searches through all objects of the game per second became about 6 (Game.recent). Slow calls are logged ("slow: ...").
  - Sound: files read at the start, not at the first use; mixer thread with high priority, 4 buffers; many sounds at once are turned down together instead of distorted.
  - Field guide: says when a tutorial holds the page, with the text of the step (tutorial.lua).
  - Summoner's Court: place of the rolling ball by ear, fields, result, also of the opponent (court.lua).
  - F8 twice: straight at the chosen thing, also upwards (gobstones on ledges).
  - NOT confirmed in the running game.

- 0.6.6 (2026-12-28): game controller.
  - View (map button) held with another button gives the keys of the mod; the game does not see them. View alone opens the map on release. In menus the D-pad moves through the list and A presses the chosen thing; unused presses go back to the game.
  - native/pad.h (rules), PadHook in bridge.cpp (XInputGetState in the import table of the game, only once a controller is connected). Config gamepad.
  - Texts KEY_PAD for the help and the puzzles; names of buttons come from the game (they were not read before).
  - Tests: python scripts/test_pad.py (filter, and the real DLL against a false XInput).
  - NOT confirmed in the running game or with a real controller.

- 0.6.7 (2026-12-28): from the log of 11:16-11:43 (0.6.5, first quest).
  - The game froze about 1.8 seconds every few seconds ("slow: tick 1800 ms"): refreshHooks looked for 180 functions one by one with StaticFindObject, which goes through all objects. Now one search for Blueprint classes, and functions only for new ones. Game.find keeps what StaticFindObject found (films: 35 ms twice a second before).
  - Fig stood still for 11 minutes, about 21 metres from the ice wall and 8 above it: that fits the end of SplineFollowerForAI_Fig_Follow_02a, before he goes down to the wall. Cause not known (freezes, or the player in his way). New message FOLLOW_STILL after 40 seconds; the log notes both positions.
  - Basic cast in the list of spells was read as "Spell_Stupefy".
  - To check in the next log: as many "hook ..." lines as before (122 in this session), "slow: tick" gone.

- 0.6.8 (2026-12-28): from the log of 12:03-12:13 (0.6.7). The barrier of the first quest was destroyed: 0.6.7 is past the first block.
  - Fig then stood 5 metres away: BP_PT_Fig_Follow_04 ends with AIPerformTaskWaitForPlayer, radius 500. The guide was silent from 5 metres on. Now it leads up to 3 metres when the person stands, FOLLOW_WAITS after 12 seconds, FOLLOW_STILL only when right beside. Likely cause, not proven: no positions in the log (the line for it failed, "%d" with fractions).
  - 0.6.7 hooked Blueprint functions one by one, 8.5 seconds each: FindAllOf never returns classes. Now classes are read from living widgets and actors (Game.sawClass).
  - Keys for the mouse (native/mouse.h, config mouse_keys): Enter left click, right Ctrl right click, arrows draw spells and raise Wingardium objects. SendInput, only while the game has the focus and the pointer is above it. Not tried in the game yet.
  - To check in the next log: "hook /Game..." lines close together, no "slow: hooks" above 60 ms.

- 0.6.9 (2026-12-28): from the log of 12:49-12:52 (0.6.8). Fig walked on; the player reached the ruins and the drawing of Revelio, and failed eight times.
  - Cause: the screen opened just before its hooks were installed, so no shape, no directions, no arrows. Now any first message of the screen starts the help.
  - Arrows steer in a closed loop: PlayerSparkScreenPosition and MousePosition are read, nudge() moves the mouse ahead of the spark; also "Update Cone", as the stick does. Not tried in the game yet.
  - UI_DT_SpellMiniGameData: StoryDelay -1, EasyDelay 3, NormalDelay 1.5, HardDelay 0.75 seconds before the chasing spark. -1 very likely means none in the Story difficulty.

- 0.6.10 (2026-12-28): from the log of 13:07-13:25 (0.6.9). Revelio was learnt with the arrows after several tries. Blocked in the vault at "Interact with magic" (M_INT_01_CP3), quest failed twice: too far from Fig.
  - Cause: no marker for this step; the route manager still gave an old place 3231 metres away and F8 turned the player there.
  - The goal of such steps is now the nearest BP_AncientMagicHotSpot_C within 60 metres (guide.lua, TRACES); here at -5773 -65165 -13531, about 28 metres from where Fig waits.
  - First quest: markers more than 1000 metres away are ignored. Warning "do not go too far from Professor Fig": the guide leads back to the person of the step before.
  - Open: two buttons without a name in the "additional content" screen.
