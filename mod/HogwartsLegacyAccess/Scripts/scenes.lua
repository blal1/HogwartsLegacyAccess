-- Keys the game asks for all of a sudden: scenes with a movement, breaking free, wand duels, skipping a scene.
-- The mod says the key and the movement; pressing stays with the player.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local M = {}
local INPUT = "/Game/UI/Vignette/SceneRigUI/UI_BP_SceneRigGeneralInput.UI_BP_SceneRigGeneralInput_C:"
local BREAKOUT = "/Game/UI/HUD/CombatParry/UI_BP_CombatBreakout.UI_BP_CombatBreakout_C:"
local HUD = "/Game/UI/HUD/UI_BP_PhoenixHUDWidget.UI_BP_PhoenixHUDWidget_C:"
local LINK = "/Game/Pawn/Player/WandLink/BP_WandLink_Object.BP_WandLink_Object_C:"
local LINK_UI = "/Game/Pawn/Player/WandLink/UI_BP_WandLink_Indicator.UI_BP_WandLink_Indicator_C:"
local SKIP = "/Game/Cinematics/UI/UI_BP_Skip.UI_BP_Skip_C:"

local function val(p) return p and p:get() end
local function text(key) return Speech.clean(Game.withKeys(Game.translate(key))) end

-- The game fills the prompt piece by piece: wait for the last one, then say one sentence.
local MOVES = { [1] = "MOVE_CLOCKWISE", [2] = "MOVE_COUNTER", [3] = "MOVE_BACK_FORTH" }  -- EFeedbackAnim
local prompt, waiting, last = {}, false, ""
local function piece(name, value)
  prompt[name] = value
  if waiting then return end
  waiting = true
  Game.later(120, "scene prompt", function()
    waiting = false
    local s = Text.join({ prompt.text or "", prompt.hold and Loc.get("HOLD_SECONDS", prompt.hold) or "", prompt.modifier or "", prompt.key or "",
      MOVES[prompt.move] and Loc.get(MOVES[prompt.move]) or "" })
    if s ~= "" and s ~= last then last = s Speech.sound("interact") Speech.output(s, true) end
  end)
end

-- Four directions: one key each, and it must be quick.
local SIDES = { Top = { "W", 0, 1.5 }, Right = { "D", 80, 1 }, Bottom = { "S", 0, 0.7 }, Left = { "A", -80, 1 } }
local sideAt, sideLast = -10, nil
local function breakout(side)
  local s = SIDES[side]
  local now = os.clock()
  if not s or (side == sideLast and now - sideAt < 1) then return end
  sideLast, sideAt = side, now
  Speech.sound("parry", s[2], 1, s[3])
  Speech.output(Game.keyOf("Breakout_" .. side, s[1]), true, false)
end

function M.init()
  Game.hook(INPUT .. "SetTextKey", function(_, k) piece("text", text(val(k))) end)
  Game.hook(INPUT .. "SetButtonCallout", function(_, k) piece("key", text(val(k))) end)
  Game.hook(INPUT .. "SetModifierButtonCallout", function(_, k) piece("modifier", text(val(k))) end)
  Game.hook(INPUT .. "SetFeedbackAnimation", function(_, n) piece("move", val(n)) end)
  Game.hook(INPUT .. "SetPressAndHold", function(_, on, time)
    local t = val(time)
    piece("hold", val(on) == true and (type(t) == "number" and math.ceil(t) or 1) or nil)
  end)
  Game.hook(INPUT .. "OnCorrectInput", function() Speech.sound("tick") end)
  Game.hook(INPUT .. "OnEndInteraction", function(_, ok) prompt, last = {}, "" Speech.sound(val(ok) == true and "right" or "wrong") end)

  Game.hook(BREAKOUT .. "Breakout State Change", function(ctx, changed, button)
    if val(changed) ~= true then return end
    local side = Game.str(val(button)):match("Breakout_(%a+)")
    -- When the widget draws the key by itself, the four events of the HUD below tell which one.
    if side and Game.field(ctx:get(), "RandomBreakout") ~= true then breakout(side) end
  end)
  local function asked(side) return function(_, on) if val(on) == true then breakout(side) end end end
  Game.hook(HUD .. "GameLogicElementEvt_BreakoutTop_K2Node_GameLogicBoolResultEvent_0", asked("Top"))
  Game.hook(HUD .. "GameLogicElementEvt_BreakoutRight_K2Node_GameLogicBoolResultEvent_1", asked("Right"))
  Game.hook(HUD .. "GameLogicElementEvt_BreakoutLeft_K2Node_GameLogicBoolResultEvent_2", asked("Left"))
  Game.hook(HUD .. "GameLogicElementEvt_BreakoutBottom_K2Node_GameLogicBoolResultEvent_3", asked("Bottom"))
  Game.hook(BREAKOUT .. "Breakout_Success", function() Speech.sound("right") end)
  Game.hook(BREAKOUT .. "Breakout_Failure", function() Speech.sound("wrong", 0, 1) end)

  local linked, step = false, -1
  Game.hook(LINK .. "WandLinkStarted", function()
    linked, step = true, -1
    Speech.output(Loc.get("WAND_LINK", Game.keyOf("MKB_WandLinkMash", "Space")), true)
  end)
  Game.hook(LINK .. "WandLinkEnded", function() linked = false end)
  Game.hook(LINK_UI .. "SetProgressPercent", function(_, p)
    p = val(p)
    if not linked or type(p) ~= "number" then return end
    local n = math.floor(p * 10)
    if n ~= step then step = n Speech.sound("tick", 0, 0.7, 0.6 + math.max(0, math.min(1, p)) * 1.2) end
  end)
  Game.hook(LINK_UI .. "SuccessMeterFilled", function() Speech.sound("right") end)

  local shownAt = -100
  Game.hook(SKIP .. "Show", function()
    local now = os.clock()
    if now - shownAt < 60 then return end
    shownAt = now
    Speech.output(Text.join({ Game.gameText("Menu_Skip") or "", Loc.get("HOLD_SECONDS", 2),
      Game.keyOf("UMGSkipCinematicOrConversation", "") }), false, false)
  end)
end

-- Films. Some have no words at all: the player learns what the film is about, from its place in the story.
-- The pictures themselves could not be examined (Bink 2), so nothing more is claimed.
local FILMS = { CIN_SF = "FILM_SF", CIN_FW = "FILM_FW", CIN_WS = "FILM_WS", CIN_OWL = "FILM_OWL", CIN_TL = "FILM_TL", CIN_HW = "FILM_HW", CIN_HM = "FILM_HM" }
local PLAYER = "/Game/Cinematics/SceneActions/PlayBinkMedia/MP_PlayBinkMedia.MP_PlayBinkMedia"
local film
-- Once a second.
function M.film()
  local p = StaticFindObject(PLAYER)
  if not Game.valid(p) or Game.call(p, "IsPlaying") ~= true then film = nil return end
  local id = Game.str(Game.call(p, "GetUrl")):match("(CIN_%w+)%.%w+$") or ""
  if id == film then return end
  film = id
  if FILMS[id] then Speech.notify(Loc.get(FILMS[id])) end
end

return M
