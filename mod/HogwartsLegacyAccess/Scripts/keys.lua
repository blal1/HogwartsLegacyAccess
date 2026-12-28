-- Every key of the mod, declared once. None of them is bound by the game during play (docs/game-api.md).
return {
  { key = "UP_ARROW",    action = "up",        menu = true },
  { key = "DOWN_ARROW",  action = "down",      menu = true },
  { key = "LEFT_ARROW",  action = "left",      menu = true },
  { key = "RIGHT_ARROW", action = "right",     menu = true },
  { key = "RETURN",      action = "click",     menu = true },
  { key = "F5",          action = "status" },
  { key = "F6",          action = "objective" },
  { key = "F7",          action = "guide" },
  { key = "F8",          action = "face" },
  { key = "F9",          action = "help" },
  { key = "DEL",         action = "repeatLast" },
  { key = "F5",          action = "whereAmI",       alt = true },
  { key = "F6",          action = "description",    alt = true },
  { key = "PAGE_UP",     action = "previousNear" },
  { key = "PAGE_DOWN",   action = "nextNear" },
  { key = "PAGE_UP",     action = "historyBack",    alt = true },
  { key = "PAGE_DOWN",   action = "historyForward", alt = true },
  -- Controller: held together with View, the map button. pad: number of the button (native/pad.h).
  { pad = 0,  action = "guide" },           -- up
  { pad = 1,  action = "face" },            -- down
  { pad = 2,  action = "previousNear" },    -- left
  { pad = 3,  action = "nextNear" },        -- right
  { pad = 4,  action = "help" },            -- Menu
  { pad = 6,  action = "repeatLast" },      -- left stick press
  { pad = 8,  action = "historyBack" },     -- left bumper
  { pad = 9,  action = "historyForward" },  -- right bumper
  { pad = 12, action = "objective" },       -- A
  { pad = 13, action = "whereAmI" },        -- B
  { pad = 14, action = "status" },          -- X
  { pad = 15, action = "description" },     -- Y
}
