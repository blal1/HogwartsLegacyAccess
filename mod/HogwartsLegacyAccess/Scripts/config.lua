-- Player settings. Edit, save, restart the game. Values: true, false or a number.
return {
  read_subtitles = false,      -- speak subtitles (dialogue is already voiced)
  read_pickups = true,         -- items, money, collections
  read_targets = true,         -- name of the targeted enemy
  parry_tones = true,          -- high tone: Protego possible; two low tones: dodge
  health_alerts = true,        -- warning at 50, 25 and 10 percent health
  guide_volume = 0.35,         -- 0 to 1
  guide_interval_ms = 600,     -- time between two guide tones
  debug = true ,               -- write everything that is spoken to UE4SS.log
}
