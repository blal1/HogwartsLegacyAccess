-- Player settings. Edit, save, restart the game. Values: true, false or a number.
return {
  read_subtitles = false,      -- speak subtitles (dialogue is already voiced)
  read_pickups = true,         -- items, money, collections
  read_targets = true,         -- name of the targeted enemy
  read_prompts = true,         -- "Open, F" when something can be used
  read_legend = true,          -- keys available when a new screen opens
  move_cursor = true,          -- Room of Requirement: put the mouse cursor on the chosen button, some game keys need it
  parry_tones = true,          -- bell: Protego possible; low double note: dodge
  combat_info = true,          -- start and end of a fight, enemies left, ancient magic ready
  attack_sounds = true,        -- growl from the direction of an enemy that attacks
  health_alerts = true,        -- warning at 50, 25 and 10 percent health
  wall_sound = true,           -- stone sound when walking against an obstacle
  flight_info = true,          -- on a mount: start, end, height, hovering or forward flight
  flight_obstacles = true,     -- stone sound when flying towards something solid
  race_sound = true,           -- broom race: sound from the next ring
  flight_scan_range = 300,     -- metres, for Page Up and Page Down in the air
  stealth_info = true,         -- Disillusionment on and off, who becomes suspicious and where
  stealth_sounds = true,       -- while sneaking: ticks from those near; high: looks at you, low: back turned
  puzzle_help = true,          -- explanation and progress near a puzzle
  scan_range = 40,             -- metres, for Page Up and Page Down
  sound_volume = 0.5,          -- 0 to 1, all sounds of the mod
  guide_interval_ms = 450,     -- time between two guide sounds
  debug = true,                -- write everything that is spoken to UE4SS.log
}
