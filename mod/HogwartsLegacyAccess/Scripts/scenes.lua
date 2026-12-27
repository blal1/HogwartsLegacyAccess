-- Keys the game asks for all of a sudden: scenes with a movement, breaking free, wand duels, skipping a scene.
-- The mod says the key and the movement; pressing stays with the player.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local Config = require("config")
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

  local demo = 0
  Game.hook("/Game/UI/MediaPlayer/UI_BP_MediaWidget.UI_BP_MediaWidget_C:SetMediaSource", function(_, source)
    demo = demo + 1
    if not Config.read_demos then return end
    -- After the text of the page, and only when the player stays on it.
    Game.later(1500, "demo", function(s, n)
      if n == demo and Game.valid(s) then Speech.output(M.demo(Game.try(function() return s:GetFullName() end) or ""), false, false) end
    end, val(source), demo)
  end)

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

-- Films (Bink 2). Each one was watched frame by frame; the descriptions tell what is seen and nothing more.
-- { seconds, text }: the times fall in the silences between the lines, taken from the game's subtitle tables (DT_CIN_*-subtitles).
M.FILMS = {
  CIN_SF = { { 0, "FILM_SF" } }, CIN_FW = { { 0, "FILM_FW" } }, CIN_WS = { { 0, "FILM_WS" } }, CIN_TL = { { 0, "FILM_TL" } },
  CIN_HM = { { 0, "FILM_HM" } }, CIN_SUN = { { 0, "FILM_SUN" } }, CIN_HL = { { 0, "FILM_HL" } }, CIN_EU = { { 0, "FILM_EU" } },
  ATL_DailyProphet = { { 0, "FILM_PROPHET" } },  -- newspaper in the hands of a traveller, opening scene
  CIN_HW = { { 3, "FILM_HW_1" }, { 17, "FILM_HW_2" } },
  CIN_OWL = { { 1, "FILM_OWL_1" }, { 21, "FILM_OWL_2" }, { 44, "FILM_OWL_3" }, { 60, "FILM_OWL_4" } },
  CIN_P0 = { { 1.5, "FILM_P0_1" }, { 14, "FILM_P0_2" }, { 63.4, "FILM_P0_3" } },
  CIN_P1A = { { 2, "FILM_P1A_1" }, { 21.5, "FILM_P1A_2" }, { 36, "FILM_P1A_3" }, { 48, "FILM_P1A_4" }, { 59.5, "FILM_P1A_5" },
    { 70, "FILM_P1A_6" }, { 101, "FILM_P1A_7" }, { 226, "FILM_P1A_8" } },
  CIN_P1B = { { 1, "FILM_P1B_1" }, { 17.1, "FILM_P1B_2" }, { 93.2, "FILM_P1B_3" }, { 102, "FILM_P1B_4" } },
  CIN_P2 = { { 7.9, "FILM_P2_1" }, { 34.3, "FILM_P2_2" }, { 53, "FILM_P2_3" }, { 65.5, "FILM_P2_4" }, { 83.2, "FILM_P2_5" }, { 109.9, "FILM_P2_6" } },
  CIN_P3 = { { 58.5, "FILM_P3_1" }, { 65.4, "FILM_P3_2" }, { 95, "FILM_P3_3" } },
  CIN_P4 = { { 2, "FILM_P4_1" }, { 19, "FILM_P4_2" }, { 74.4, "FILM_P4_3" }, { 87.5, "FILM_P4_4" }, { 105.5, "FILM_P4_5" },
    { 114.8, "FILM_P4_6" }, { 135.2, "FILM_P4_7" }, { 174.3, "FILM_P4_8" } },
  CIN_P5 = { { 0.5, "FILM_P5_1" }, { 11, "FILM_P5_2" }, { 32, "FILM_P5_3" }, { 40, "FILM_P5_4" }, { 83, "FILM_P5_5" }, { 104.5, "FILM_P5_6" },
    { 177, "FILM_P5_7" }, { 188, "FILM_P5_8" }, { 199.5, "FILM_P5_9" }, { 214.5, "FILM_P5_10" }, { 233.5, "FILM_P5_11" } },
}
-- Little films without sound beside a spell, a talent or a lesson. Two folders have a film of the same name: those carry the folder.
M.DEMOS = {
  ["AMFinisher"] = "FINISH", ["AM_Finisher"] = "FINISH", ["Accio"] = "ACCIO", ["Alohomora"] = "ALOHOMORA", ["Alteration"] = "ALTER",
  ["SpellPreviews/ArrestoMomentum"] = "ARRESTO", ["Tutorials/ArrestoMomentum"] = "ARRESTOBALL", ["AvadaKedavra"] = "AVADA", ["BasicShot"] = "BASIC",
  ["BeastTool_Bag"] = "BAG", ["BeastTool_Brush"] = "BRUSH", ["BeastTool_Food"] = "FOOD", ["Bombarda"] = "BOMBARDA", ["Confringo"] = "CONFRINGO",
  ["Conjuration"] = "CONJURE", ["Crucio"] = "CRUCIO", ["Depulso"] = "DEPULSO", ["Descendo"] = "DESCENDO", ["Diffindo"] = "DIFFINDO",
  ["Disillusionment"] = "DISILL", ["Evanesco"] = "EVANESCO", ["Expelliarmus"] = "EXPELL", ["Flipendo"] = "FLIPENDO", ["Glacius"] = "GLACIUS",
  ["Imperio"] = "IMPERIO", ["Incendio"] = "INCENDIO", ["Levioso"] = "LEVIOSO", ["Lumos"] = "LUMOS", ["Oppugno"] = "OPPUGNO",
  ["PetrificusTotalus"] = "PETRI", ["PatrificusTotalus_1"] = "PETRI", ["Protego"] = "PROTEGO", ["Reparo"] = "REPARO", ["Reparo_1"] = "REPARO",
  ["Revelio"] = "REVELIO", ["SpellPreviews/Stupefy"] = "STUPEFY", ["Tutorials/Stupefy"] = "STUPEFYKNIGHTS", ["Transformation"] = "TRANSFORM",
  ["WingardiumLeviosa"] = "WINGARDIUM", ["Wingarium"] = "WINGARDIUM", ["Talent_Core_DodgeAM"] = "DODGEAM", ["Talent_Core_DodgeFast"] = "DODGEFAST",
  ["Talent_Core_JinxAM"] = "JINXAM", ["Talent_Core_JinxCooldown"] = "JINXCOOL", ["Talent_Core_OppugnoQuick"] = "OPPUGNOQUICK",
  ["Talent_Core_ProtegoAM"] = "PROTEGOAM", ["Talent_Core_ProtegoBlast"] = "PROTEGOBLAST", ["Talent_Core_ProtegoReflect"] = "PROTEGOREFLECT",
  ["Talent_Core_RevelioUpgrade"] = "REVELIOUP", ["Talent_Core_SpellSet1"] = "SPELLSET", ["Talent_Core_SpellSet2"] = "SPELLSET",
  ["Talent_Core_SpellSet3"] = "SPELLSET", ["Talent_Core_StupefyAOE"] = "STUPEFYAOE", ["Talent_Core_StupefyStun"] = "STUPEFYSTUN",
  ["Talent_Core_Wiggenweld1"] = "WIGGEN1", ["Talent_Core_Wiggenweld2"] = "WIGGEN2", ["Talent_Curse_AvadaKedavra"] = "TAVADA",
  ["Talent_Curse_Crucio"] = "TCRUCIO", ["Talent_Curse_CurseHealth"] = "CURSEHEALTH", ["Talent_Curse_CurseLong2"] = "CURSELONG",
  ["Talent_Curse_CurseReflect"] = "CURSEREFLECT", ["Talent_Curse_CurseStupefy"] = "CURSESTUPEFY", ["Talent_Curse_Imperio"] = "TIMPERIO",
  ["Talent_Infil_Evasion1"] = "EVASION", ["Talent_Infil_Evasion2"] = "EVASION", ["Talent_Infil_PetrificusTotalus"] = "TPETRI",
  ["Talent_Infil_StealthRun"] = "STEALTHRUN", ["Talent_Sanc_AMPotion"] = "AMPOTION", ["Talent_Sanc_AutoDamagePotion"] = "THUNDER",
  ["Talent_Sanc_Cabbage"] = "CABBAGE", ["Talent_Sanc_EdurusPotion"] = "EDURUS", ["Talent_Sanc_InvisibilityPotion"] = "INVIS",
  ["Talent_Sanc_Mandrake"] = "MANDRAKE", ["Talent_Sanc_MaximaPotion"] = "MAXIMA", ["Talent_Sanc_Venomous"] = "VENOM",
  ["Talent_Spell_Accio"] = "TACCIO", ["Talent_Spell_Arresto"] = "TCURSE", ["Talent_Spell_Expelliarmus"] = "TCURSE",
  ["Talent_Spell_Flippendo"] = "TCURSE", ["Talent_Spell_Bombarda"] = "TBOMBARDA", ["Talent_Spell_Confringo"] = "TCONFRINGO",
  ["Talent_Spell_Depulso"] = "TDEPULSO", ["Talent_Spell_Descendo"] = "TDESCENDO", ["Talent_Spell_Diffindo"] = "TDIFFINDO",
  ["Talent_Spell_Glacius"] = "TGLACIUS", ["Talent_Spell_Incendio"] = "TINCENDIO", ["Talent_Spell_Levioso"] = "TLEVIOSO",
  ["Talent_Spell_Transformation"] = "TTRANSFORM", ["AMPickUps_ComboMeter"] = "PICKUP", ["Aim_Mode_1"] = "AIM", ["AutoTargeting"] = "AUTOTARGET",
  ["AutoTargeting_Movement"] = "AUTOMOVE", ["ControlSpells_YellowShieldBreak"] = "SHIELDYELLOW", ["CrossedWands"] = "CROSSEDWANDS",
  ["DamageSpells-RedShields"] = "SHIELDRED", ["ForceSpells-BlueShield"] = "SHIELDPURPLE", ["Graphorn_1"] = "GRAPHORN",
  ["PerceptionStates"] = "PERCEPTION", ["RevelioInStealth"] = "REVELIOSTEALTH",
}
function M.demo(path)
  local folder, name = tostring(path):match("(%w+)/FMV_([%w_%-]+)")
  local key = name and (M.DEMOS[folder .. "/" .. name] or M.DEMOS[name])
  return key and Loc.get("PICTURE_SHOWS", Loc.get("DEMO_" .. key)) or ""
end
local PLAYERS = { "/Game/Cinematics/SceneActions/PlayBinkMedia/MP_PlayBinkMedia.MP_PlayBinkMedia",
  "/Game/RiggedObjects/Props/Newspapers/IntroDailyProphet/Textures/T_NewspaperMediaPlayer_D.T_NewspaperMediaPlayer_D" }
local film, played, said, last = nil, 0, 0, nil
-- Twice a second. The clock runs only while the film does, so a pause keeps its place.
function M.film(now)
  now = now or os.clock()
  local p = StaticFindObject(PLAYERS[1])
  if not Game.valid(p) or Game.call(p, "IsPlaying") ~= true and Game.call(p, "IsPaused") ~= true then
    local other = StaticFindObject(PLAYERS[2])
    if Game.valid(other) and Game.call(other, "IsPlaying") == true then p = other end
  end
  if not Game.valid(p) or Game.call(p, "IsPlaying") ~= true then
    last = nil
    if film and not (Game.valid(p) and Game.call(p, "IsPaused") == true) then film = nil end
    return
  end
  local id = Game.str(Game.call(p, "GetUrl")):match("(%u%u%u_%w+)[%w_]*%.%w+$") or ""
  if id ~= film then film, played, said, last = id, 0, 0, now end
  played = played + now - (last or now)
  last = now
  local due
  for i, line in ipairs(M.FILMS[id] or {}) do if i > said and line[1] <= played then due = i end end
  if due then said = due Speech.notify(Loc.get(M.FILMS[id][due][2])) end
end

return M
