# Project Status: Hogwarts Legacy Access 0.1.0

## Verified in the game
- UE4SS loads, all hooks install, NVDA speaks, language detected (fr).
- Menu reading, arrow navigation, sliders, checkboxes, screen reading (F9), tested on the first accessibility screen only.

## Pending tests (need a game in progress)
- Physical keys while the game has focus.
- First start screens, main menu, character creator, field guide, map, dialogue choices.
- F5 health, F6 objective, F7 guide, F8 camera, pickups, zones, targets, parry tones.

## Known limits
- Not covered yet: free exploration (nearby objects, walls), interaction prompts, combat positions, map cursor, lock and spell minigames.

## Next
1. User goes through the first start screens and the main menu, reports what is silent.
2. Check F5 to F8 in the prologue, then interaction prompts and nearby objects.

## Removing the mod
- Delete `dwmapi.dll` and the `ue4ss` folder in Phoenix\Binaries\Win64.
