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
  { key = "PAGE_UP",     action = "previousNear" },
  { key = "PAGE_DOWN",   action = "nextNear" },
  { key = "PAGE_UP",     action = "historyBack",    alt = true },
  { key = "PAGE_DOWN",   action = "historyForward", alt = true },
}
