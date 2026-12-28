# Audit of all levels (2026-12-28, for 0.6.5)

Read from the files only. Nothing here was seen in the running game.

## Method
- All 6830 level files were read (none failed): every placed actor with class, place and changed properties.
- 7239 classes are placed. 788 of them carry a CognitionStimuliSourceComponent: the game lets the player notice them.
- The naming code of the mod was run over all of these classes with the French texts of the game.

## Result
- Before: 249 of the 788 had no name in the list (Floo Flames plaques, pouches, coin piles, herbs, bodies, breakable walls, mine carts...).
- After: all have one except BP_AestheticClothing2 and BP_PotionIngredient_FlobberwormMucus, which are only in menu levels. BP_InventoryObject gets its name from its item id at run time.
- Seats and work places of pupils ("Station") are placed by the thousand and are never for the player: left out by the game's own answer.
- 279 quest steps have no marker in the game either: NO_MARKER says so.
- 65 failures "too far from the quest" have a warning text of the game, with radii from 13 to 180 metres; some steps of 10 to 15 metres have no text. The mod warns at 12 metres from a followed person and points the way back.
- Without the component, but useful, so added to parts.lua: moonstones, wall buttons for Depulso, breakable pillars and carts, a pressure plate, footprints, the objects of the Summoner's Court.
- Left out on purpose: markers of the niffler trail (invisible help of the developers; the coins of the trail are listed), dens (only markers of the region map), docks and stairs that need no action.

## Not covered
- Whether each thing can be reached: that needs the game.
- Things created while the game runs, which are in no level file.
