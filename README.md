# Hogwarts Legacy Access

[Français](README.fr.md)

An accessibility mod for **Hogwarts Legacy** (PC, Steam). It lets you play with a screen reader and by ear, without seeing the screen.

The mod tells you what a sighted player would see: menus, nearby things, the way to go, enemies, puzzles, portraits. **It informs you, it does not play for you**: it does not aim, solve puzzles or reveal what the game hides.

## Contents

1. Status
2. Requirements
3. Installation
4. First start
5. All the keys
6. Menus
7. Moving and finding your way
8. Fights
9. Stealth
10. Flying and races
11. Puzzles and minigames
12. Room of Requirement and beasts
13. Pictures, films and portraits
14. Sounds of the mod
15. Settings
16. Languages
17. Troubleshooting
18. Known limits
19. Uninstalling
20. For developers
21. Licences and rights

## 1. Status

The mod is in development. Current version: 0.6.10.

Seen working in the game:

- the mod loads and speaks through NVDA;
- the language of the game is detected;
- the accessibility options and the licence can be passed with the keyboard;
- character creation works to the end;
- the Revelio lesson can be completed with the arrow keys.

The rest was written from the game's files and checked by automated tests. Much of it **has not been confirmed by playing yet**, notably fights, flying, puzzles and following characters. Your reports and the game log are therefore valuable (see part 17).

## 2. Requirements

- Windows and the Steam version of Hogwarts Legacy.
- **UE4SS**, the tool that loads mods in this kind of game. Version used here: 4.0.0.
- A screen reader. NVDA is the one that was tested. The mod speaks through the Prism library, which picks the best speech output available.
- A keyboard, or a controller (see part 5). The mouse is not needed while playing.
- Headphones: many sounds give a direction.

## 3. Installation

Close the game before you start.

The "program folder" below is `Phoenix\Binaries\Win64` inside the game's folder, the one that contains `HogwartsLegacy.exe`.

1. Download `UE4SS_v4.0.0.zip` from the [UE4SS 4.0.0 page](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) and extract it into the program folder. You should then find the file `dwmapi.dll` and the folder `ue4ss` there.
2. Set up UE4SS the way this mod is tested, with a text editor such as Notepad:
   - in `ue4ss\UE4SS-settings.ini`, under `[EngineVersionOverride]`, write `MajorVersion = 4` and `MinorVersion = 27`;
   - in `ue4ss\Mods\mods.txt`, change every `1` at the end of a line to `0`. This turns off the mods that come with UE4SS, which this one does not need.
3. Download `HogwartsLegacyAccess-VERSION.zip` from the [latest release](https://github.com/blal1/HogwartsLegacyAccess/releases/latest) and extract it into `ue4ss\Mods`.
4. Check that `ue4ss\Mods\HogwartsLegacyAccess` contains:
   - the folders `Scripts`, `Localization` and `Sounds`;
   - the empty file `enabled.txt`, which turns the mod on;
   - in `Scripts`, the files `hla_bridge.dll` and `prism.dll`.
5. Start your screen reader, then the game.

To update, close the game and extract the new version over the old one. If you changed `Scripts\config.lua`, keep a copy, because it will be replaced.

To build the mod yourself, see part 20.

## 4. First start

- The mod says its name, its version, that it is loaded, and that F9 gives help.
- If it also says that some functions are broken, a game update has probably changed something.
- **F9 is the key to remember**: the help depends on where you are (menu, map, flight, puzzle, normal play).

The game has its own menu reader and accessibility options. The mod adds to them. If you hear every text twice, turn off the game's menu narration and keep your screen reader.

## 5. All the keys

The mod only uses keys that the game leaves free during play.

### While playing

- **Page Down**: next nearby thing.
- **Page Up**: previous nearby thing.
- **F5**: health, ancient magic, spells, stealth, height when flying.
- **Alt + F5**: place, time, collections of the region.
- **F6**: quest objective, direction and distance.
- **Alt + F6**: full description of the quest.
- **F7**: turn the sound guide on or off.
- **F8**: turn towards the chosen thing or the objective.
- **F9**: help.
- **Delete**: repeat the last message.
- **Alt + Page Up** and **Alt + Page Down**: go through past messages.

### Without a mouse

- **Arrow keys**: turn the camera. This is a key of the game, the mod lets it through.
- **Enter**: left click, so basic cast. Hold it for a held click.
- **Right Ctrl**, held: right click, so aim. It also works in menus when a hint asks for a right click.
- **F1 to F4**: change spell set, instead of the wheel. These are keys of the game.
- While learning a spell, the **arrow keys** draw the shape.
- With Wingardium Leviosa, **up and down arrows** raise and lower the object.

### In menus

- **Up and down arrows**: move.
- **Left and right arrows**: move a slider or change a value.
- **Enter**: confirm.
- **Page Up** and **Page Down**: go through past messages.
- **Delete**: repeat.
- **F9**: read the whole screen, then the useful keys.

### With a controller

The game already uses every button, so the mod uses the **map button**, the small one left of the centre (View). Pressed alone, it still opens the map, when you release it. **Held with another button**, it gives the keys of the mod:

- **D-pad left and right**: previous or next nearby thing; in a menu, past messages.
- **D-pad up**: turn the sound guide on or off.
- **D-pad down**: turn towards the chosen thing or the objective. Twice: look straight at it.
- **A**: objective, direction and distance.
- **Y**: full description of the quest.
- **X**: health, ancient magic, spells.
- **B**: place, time, collections.
- **Left stick click**: repeat.
- **LB and RB**: go through past messages.
- **Menu** (Start): help.

The game does not receive these combinations. Sticks and triggers stay with the game, so you can walk at the same time.

In menus, without the map button:

- **D-pad**: move, change a slider.
- **A**: confirm what you chose with the D-pad. If you chose nothing, A stays with the game.
- **B**: back, as usual in the game.

The mod's hints mention the controller or the keyboard, depending on what you used last.

On a PlayStation controller, A is Cross, B is Circle, X is Square and Y is Triangle. Turn on **Steam Input** for it in the game's properties on Steam, otherwise the mod may not see it.

If the mod says that a controller is connected, the keys are ready. If not, it does not see the controller and the game keeps all its buttons. To turn all this off, set `gamepad = false` in `config.lua`.

The game's normal keys always work. When an action is possible, the mod announces the game key to use.

## 6. Menus

- The arrow keys go through the visible buttons in reading order.
- The mod also says what the screen shows without words: selected, locked, new, empty.
- Enter handles buttons that must be held, and confirmations.

### Character creation

Faces, hairstyles, eyebrows, marks, eyes and glasses have a description. The colours given are approximate. First and last name are typed on the keyboard.

### Field guide during a tutorial

The game sometimes locks the page: the tabs and the exit key do nothing until a step is done. The mod says so and reads the step again. Choose the button it names with the arrows, then press Enter.

### Map

- **Left and right**: change list, between Floo Flames, quests and places.
- **Up and down**: choose.
- **Enter**: travel, follow the quest, or guide to the place.

Only Floo Flames that you have unlocked let you travel.

### Spell menu

The game normally asks you to drag spells with the mouse. With the mod:

1. Enter on a spell takes it.
2. Up and down choose its key.
3. Enter puts it there.

### Tool wheel

The arrow keys go round the eight places: potions, plants, mounts.

## 7. Moving and finding your way

### Knowing what is around you

Page Down goes through the list of what is near. Each announcement gives the name, state, possible action, direction, distance and place in the list.

- The quest objective comes first, if the game marks it.
- Then come the other things, from nearest to farthest.
- Things without a name come later, and portraits last.
- The range is 40 metres on foot and 300 metres in flight.
- Pots, crates and baskets are grouped: only the nearest of each kind is listed.

If you wait more than six seconds, the list is made again.

### The sound guide

1. Choose a thing with Page Down. If you choose nothing, the target is the quest objective.
2. Press F7.
3. Turn until you hear the sound right in the centre.

How to read this sound:

- it comes from the side you have to go to;
- high: you are facing the right way;
- normal: the way is ahead of you, to the side;
- low: you have to turn around.

The guide follows the steps of the person to reach, or the game's own route. If there is none, it looks for a way on the ground, then falls back to the straight line, and says so. In that last case there may be a wall or a cliff in between.

F8 turns the camera towards the next part of the way. Press it again within five seconds to look straight at the chosen thing, even if it is high up. This helps before casting Accio at an object on a ledge.

### Following a character

When a quest asks you to follow someone, the guide starts by itself as soon as that person walks.

- It follows their steps, even around an obstacle.
- It announces ledges to climb or go down.
- It warns you when the person is more than 12 metres away, because some quests fail if you go too far.
- F7 stops it.

### Leaving the area of a quest

The game then starts a countdown. The mod says the time left and guides you to where you came from, or to the person to follow.

### A step without a marker

Some steps have no marker, even for a sighted player: you have to search. The mod says so. Use Page Down to find out what is around.

### Dangers and obstacles on foot

- Stone sound: you are walking into an obstacle.
- Falling sound: there is a drop of more than two metres ahead. The lower the sound, the more dangerous the fall.
- A separate sound marks what can be climbed.
- The mod also announces water, ladders, and moments when the game moves you.

## 8. Fights

- Start and end of the fight, number of enemies left, name of the targeted enemy.
- A growl comes from the direction of the attacking enemy.
- **Ringing metal**: the attack can be blocked with Protego.
- **Rush of air**: you have to dodge.
- **Short high tick**: this is the perfect moment.
- Colour or type of an enemy's shield, vulnerable enemies, phases of bosses.
- A tick when a spell is ready again, higher from key 1 to key 4.
- Health alerts at 50, 25 and 10 percent.
- Ancient magic ready, objects to throw, ground attacks.

## 9. Stealth

- Says when the Disillusionment charm starts and ends.
- Says who becomes suspicious, and in which direction.
- Ticks mark nearby guards: **high, they are looking towards you; low, their back is turned**.
- In the list of nearby things, each enemy is given with the way they face.
- Entering and leaving forbidden areas.

## 10. Flying and races

- Start and end of flight, hovering or moving forward, height, boost left.
- Stone sound for an obstacle straight ahead.
- No-fly zones, with their countdown.

In a race, the next ring is heard in its direction:

- high: it is above you;
- low: it is below you;
- twice as fast: it is straight ahead.

The mod never steers for you.

## 11. Puzzles and minigames

Near a puzzle, F9 explains the rule, the keys and the sounds. Common rule: **the higher the sound, the closer you are to the right position**.

### Locks (Alohomora)

- The outer ring is heard on the left, the inner ring on the right.
- Turn them with short presses.
- When both are in place, let go of everything and wait two seconds.
- In Story difficulty, the game can open the lock automatically with F.

### Flying keys

The sound follows the key. Press Space at the double note.

### Snake door

The top dial is heard on the left, the bottom one on the right. Time is limited.

### Telescope

Do not move the mouse. Zoom is heard in the centre, rotation on the side you have to turn to.

### Learning spells

The mod announces the shape, then each direction. Press the arrow of the direction it says, or two arrows together for a diagonal. The direction stays until the next arrow. At the bell, press the key it announces.

### Summoner's Court

Accio pulls the ball while the spell is held. A released ball still rolls a little.

- A tick follows the ball. The higher and faster it is, the closer the ball is to the edge.
- The mod says which zone the ball reaches: 10, 20, 30 or 50 points.
- The alert sound marks the last centimetres before the fall.
- When the ball stops, the mod gives its points, for you and for your opponent.

The mod does not say when to let go: that is the game.

### Others

- Merlin Trials: rule and progress of all nine kinds.
- Arithmancy doors: the pictures on the dice and doors are described.
- Bells, pendulum doors, cubes with symbols, moths, platforms, statues and bridges to repair.
- Treasure vaults, hidden passages, walls of light, the chess room and slabs that break.

## 12. Room of Requirement and beasts

- Placing objects, and the budget available.
- Content and time left of cauldrons and pots.
- State of beasts: male or female, hunger, brushing, product to collect.
- Help while catching a beast.

## 13. Pictures, films and portraits

- **Story films**: fifteen have a timed description.
- **Silent demonstrations** of spells, talents and lessons: 94 descriptions.
- **Illustrated papers and treasure maps**: described when you open them.
- **Moving portraits**: all 136 are described.

For a portrait, stop in front of it, less than four metres away. The description is read once, then again after five minutes at the earliest. Portraits within fifteen metres are also at the end of the list of nearby things.

## 14. Sounds of the mod

The sounds are WAV files in `HogwartsLegacyAccess\Sounds`. You can replace one with another WAV of the same name. To learn them before playing, open them from that folder.

### Finding your way

- `guide`: direction to follow.
- `arrived`: arrival, success.
- `wall`: obstacle.
- `edge`: drop ahead.
- `climb`: can be climbed.
- `ladder`: ladder.
- `ring`: ring of a race.

### Nearby things

- `person`, `beast`, `enemy`: person, beast, enemy.
- `chest`, `door`, `item`, `plant`: chest, door, item, plant.
- `place`, `puzzle`: place or other, part of a puzzle.
- `interact`: an action is possible.

### Fights and stealth

- `parry`: block.
- `dodge`: dodge.
- `alert`: danger or suspicion.
- `sentry`: guard nearby.
- `health`: low health.
- `boost`: enemy vulnerable, boost full.

### Puzzles

- `right` and `wrong`: right, wrong.
- `tick`: moment or step.
- `crack` and `broken`: slab cracking, slab broken.

## 15. Settings

Open `HogwartsLegacyAccess\Scripts\config.lua` with a text editor such as Notepad. Change the value after the equals sign, save, then restart the game. Keep the comma at the end of the line. `true` means on, `false` means off. The default is given after each setting.

### Reading

- `read_subtitles`: read subtitles. Off, because dialogue is voiced.
- `read_pickups`: items, money, collections. On.
- `read_targets`: name of the targeted enemy. On.
- `read_demos`: describe silent demonstrations. On.
- `read_portraits`: describe a portrait when you stop in front of it. On.
- `read_prompts`: say the possible action and its key. On.
- `read_legend`: say the keys of a new screen. On.
- `gamepad`: keys of the mod on the controller. On.
- `mouse_keys`: Enter, Right Ctrl and arrows instead of the mouse. On.
- `move_cursor`: put the mouse pointer on the chosen button in the Room of Requirement. On.

### Fights

- `parry_tones`: sounds for blocking and dodging. On.
- `cooldown_sound`: tick when a spell is ready. On.
- `combat_info`: start, end, enemies left, ancient magic. On.
- `attack_sounds`: growl of the attacking enemy. On.
- `health_alerts`: health alerts. On.

### Moving

- `wall_sound`: sound against an obstacle. On.
- `edge_warning`: sound before a drop. On.
- `follow_auto`: automatic guide to follow someone. On.
- `scan_range`: range of the list on foot, in metres. 40.
- `guide_interval_ms`: time between two guide sounds, in milliseconds. 450. The minimum is 200.

### Flying

- `flight_info`: flight announcements. On.
- `flight_obstacles`: sound before an obstacle. On.
- `race_sound`: sound of the next ring. On.
- `flight_scan_range`: range of the list in flight, in metres. 300.

### Stealth, puzzles and world

- `stealth_info`: stealth announcements. On.
- `stealth_sounds`: ticks of guards. On.
- `puzzle_help`: explanations and progress of puzzles. On.
- `world_events`: ghosts, moths, fireworks and other events. On.

### General

- `sound_volume`: volume of the mod's sounds, from 0 to 1. 0.5.
- `debug`: write everything that is said to the log. On.

## 16. Languages

The mod follows the language of the game: Arabic, English, French, German, Italian, Japanese, Korean, Polish, Portuguese, Russian, Simplified Chinese, Spanish and Traditional Chinese. English is the fallback.

Whenever possible, the mod uses the game's own text. The mod's own texts are in `Localization`, one folder per language. Apart from French and English, the translations have not been reviewed by native speakers. Corrections are welcome.

## 17. Troubleshooting

### The mod does not speak

1. Check that the screen reader was started before the game.
2. Check that `dwmapi.dll`, the `ue4ss` folder and `enabled.txt` are there.
3. Check that `hla_bridge.dll` and `prism.dll` are in `Scripts`. An antivirus may have removed them.

### A key does not respond

- The game window must be active.
- On some laptops, you have to hold Fn for F5 to F9.

### A menu is stuck or a thing has no name

Press F9, listen to the screen, then note where you are and what you did. The log contains the rest. You can then [open an issue](https://github.com/blal1/HogwartsLegacyAccess/issues).

### The log

The file is `ue4ss\UE4SS.log`, in the program folder. It is overwritten at every start: **copy it before starting the game again**.

- `[HLA] SAY`: what the mod said.
- `ERROR`: an error of the mod.
- `no name:`: a thing without a known name.
- `route:`: the way chosen by the guide.
- `slow:`: something in the mod took more than 30 milliseconds. Useful if the game slows down.

Before you send it to anyone, be aware that it may contain your user name and your character's name.

### The game closes by itself

First let Steam verify the game's files. Then try without the mod by renaming `enabled.txt`. If the game still closes, the mod is not the cause.

## 18. Known limits

- **Cutscenes played by the game engine** have no audio description. Their dialogue is voiced.
- Three papers have no picture in the game's files, so they have no description.
- The timing of the film descriptions was computed from the subtitles and has not been checked by ear yet.
- Colours in character creation are approximate.
- A game update may break part of the mod.
- The controller has not been tried in the game yet. Only controllers that Windows sees as Xbox controllers work with the mod.

## 19. Uninstalling

- **Remove only this mod**: delete `ue4ss\Mods\HogwartsLegacyAccess`.
- **Remove UE4SS too**: delete `dwmapi.dll` and the `ue4ss` folder. This removes every mod that uses it.

The mod does not replace any file of the game.

## 20. For developers

### How it works

- UE4SS loads `Scripts/main.lua`, which starts `app.lua` in the game's thread.
- The Lua modules read the state of the game and react to its functions.
- `hla_bridge.dll`, written in C++, watches the keyboard, plays the sounds and passes speech to `prism.dll`.

**Essential rule**: all Lua runs in the game's thread. `RegisterKeyBind`, `ExecuteWithDelay`, `ExecuteAsync` and `LoopAsync` are forbidden, because they most likely caused crashes. A test checks this.

### Folders

- `mod/HogwartsLegacyAccess`: the mod (scripts, languages, sounds).
- `native`: the C++ code of the bridge.
- `lib/prism`: the speech output library.
- `third_party/lua`: Lua, for the bridge and the tests.
- `scripts`: build, deployment and analysis tools.
- `Tests`: tests that run outside the game.
- `docs`: technical notes, including `docs/game-api.md`.
- `project_status.md`: what is done, verified and still to do.

### Main modules

- Speech and texts: `speech`, `loc`, `text`.
- Protected access to the game: `game`, `world`.
- Menus: `menus`, `buttons`, `screens`, `looks`, `spellmenu`, `wheel`, `travel`, `places`.
- Orientation: `scan`, `things`, `parts`, `guide`, `walk`, `portraits`, `events`.
- Action: `hud`, `interact`, `combat`, `stealth`, `flight`, `puzzles`, `shapes`, `rooms`, `care`, `scenes`.
- Settings and keys: `config`, `keys`.

### Build, test, install

You need Python 3 and GCC (`gcc` and `g++`) in the PATH.

```
python scripts/build.py
build/lua.exe Tests/run.lua
build/lua.exe Tests/chaos.lua
python scripts/deploy.py
```

- `build.py` builds `hla_bridge.dll` and `lua.exe`.
- `run.lua` contains the tests. `chaos.lua` runs the whole mod against a game that answers nonsense.
- `deploy.py` runs the tests again, then copies the mod into the game, which must be closed. The path of the game is at the top of the script: change it to yours.
- `package.py` builds, tests and makes the zip of a release in `build`.

### Adding a text

Each `Localization/<language>/Mod.txt` has one line per text: key, tab, text, tab, comment. All thirteen languages must have the same keys and the same placeholders `{0}`, `{1}`. `scripts/addloc.py` adds a text to all languages at once, and the tests check the whole set.

### Never publish

- The `decompiled` folder, or pictures and films extracted from the game.
- `sounds-local`, which contains sounds from another game.
- `recon-records`.

These folders are ignored by git and are not part of this repository.

## 21. Licences and rights

- This is a fan project, not affiliated with Warner Bros. Games, Portkey Games or Avalanche Software.
- **Prism** is under the MPL 2.0 licence. Its licence and notices are in `lib/prism` and are copied with the mod.
- **Lua** and **UE4SS** each keep their own licence.
- The mod itself is under the [MIT licence](LICENSE).
