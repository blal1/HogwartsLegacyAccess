-- Things that happen during play: quests, places, items, progress, hints, subtitles, targets, health.
local Loc, Speech, Game, Config = require("loc"), require("speech"), require("game"), require("config")
local Text, Combat = require("text"), require("combat")
local M = { objective = "", mission = "", description = "" }
local HUD = "/Game/UI/HUD/UI_BP_PhoenixHUDWidget.UI_BP_PhoenixHUDWidget_C:"
local BANNER = "/Game/UI/HUD/Mission/UI_BP_MissionBanner_New.UI_BP_MissionBanner_New_C:"
local SUBTITLE = "/Game/UI/HUD/Subtitles/UI_BP_Subtitle.UI_BP_Subtitle_C:"
local ZONE = "/Game/UI/HUD/HudZoneNotification/UI_BP_HUD_ZoneNotification.UI_BP_HUD_ZoneNotification_C:"
local ERRORS = "/Game/UI/HUD/Notifications/UI_BP_ErrorMessage.UI_BP_ErrorMessage_C:"
local MINIMAP = "/Game/UI/HUD/MiniMap/UI_BP_MiniMap.UI_BP_MiniMap_C:"
local OWL = "/Game/UI/HUD/Notifications/UI_BP_OwlMailNotification.UI_BP_OwlMailNotification_C:"
local PICKUP = "/Game/UI/HUD/Notifications/UI_BP_NotificationItem.UI_BP_NotificationItem_C:"
local CLUB = "/Game/UI/HUD/FightClub/UI_BP_FightClub.UI_BP_FightClub_C:"
local MOUNT = "/Game/UI/HUD/Nurture/UI_BP_MountHUD.UI_BP_MountHUD_C:"
local PSO = "/Game/UI/Menus/FrontendFlow/UI_BP_PSO_FS.UI_BP_PSO_FS_C:"
local VASES = "/Game/UI/HUD/Challenges/UI_BP_VaseCounter.UI_BP_VaseCounter_C:"
local WAVES = "/Game/UI/HUD/Challenges/UI_BP_ChallengeHud.UI_BP_ChallengeHud_C:"

local function val(p) return p and p:get() end
local function text(key) return Speech.clean(Game.withKeys(Game.translate(key))) end
local function translated(p) return text(val(p)) end

-- Objectives of a quest step as the game shows them: numbers filled in, those finished earlier left out, new ones marked as done.
local function steps(texts, checked, changed, first, second)
  local out = {}
  checked, changed = Game.values(val(checked)), Game.values(val(changed))
  first, second = Game.values(val(first)), Game.values(val(second))
  for i, k in ipairs(Game.strings(val(texts))) do
    local s = Speech.clean(Text.format(Game.withKeys(Game.translate(k)), first[i] or 0, second[i] or 0))
    if checked[i] ~= true then out[#out + 1] = s
    elseif changed[i] == true then out[#out + 1] = Text.join({ s, Loc.get("DONE") }) end
  end
  return out
end

-- The finished texts of the quest banner; they stay there while it is hidden, also after loading a game.
function M.readBanner()
  local hud = Game.first("UI_BP_PhoenixHUDWidget_C")
  local w = Game.field(hud, "UI_BP_MissionBanner_New")
  if not Game.valid(w) then return "" end
  local parts = { Speech.clean(Game.widgetText(Game.field(w, "StepTitleText"))) }
  local list = Game.field(w, "ObjectiveList")
  for i = 0, (Game.call(list, "GetChildrenCount") or 0) - 1 do
    parts[#parts + 1] = Speech.clean(Game.widgetText(Game.field(Game.call(list, "GetChildAt", i), "CheckboxText")))
  end
  local d = Speech.clean(Game.widgetText(Game.field(w, "MissionDesc_Text")))
  if d ~= "" then M.description = d end
  return Text.join(parts)
end

function M.quest()
  local now = M.readBanner()
  return now ~= "" and now or Text.join({ M.mission, M.objective })
end

function M.health()
  local p = Game.player()
  local info = p and Game.try(function() return p:GetObjectStateInfo() end)
  if not Game.valid(info) then return nil end
  local h, max = Game.try(function() return info:GetHealth() end), Game.try(function() return info:GetMaxHealth() end)
  if type(h) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
  return h, max
end

-- extra: more texts, for example height or stealth.
function M.readStatus(...)
  local h, max = M.health()
  if not h then Speech.output(Loc.get("NOT_IN_GAME"), true, false) return end
  Speech.output(Text.join({ Loc.get("HEALTH", math.floor(h + 0.5), math.floor(max + 0.5)), Text.join({ ... }), Combat.status() }), true, false)
end

local lastBand = 0
function M.pollHealth()
  if not Config.health_alerts then return end
  local h, max = M.health()
  if not h then lastBand = 0 return end
  local r = h / max
  local band = r <= 0.10 and 3 or r <= 0.25 and 2 or r <= 0.50 and 1 or 0
  if band > lastBand then
    Speech.sound("health", 0, 0.6 + band * 0.13)
    Speech.output(Loc.get("HEALTH_LOW", math.floor(r * 100 + 0.5)), true)
  end
  lastBand = band
end

-- Seconds left in the air of a place where flying is not allowed: only a clock on the screen shows them.
local LEFT = { [10] = true, [5] = true, [4] = true, [3] = true, [2] = true, [1] = true }
local clock
function M.pollNoFly()
  if not M.noFly then return end
  local n = tonumber((Game.widgetText(Game.field(Game.first("UI_BP_NoFlyHud_C"), "TimeText")):match("%d+")))
  if n and clock and n < clock and LEFT[n] then Speech.output(tostring(n), true, false) end
  clock = n or clock
end

-- Options of the game that hide what the mod reads: said once per start.
local checked = false
function M.checkSettings()
  if checked or not Game.player() then return end
  checked = true
  local s = Game.call(Game.default("PhoenixGameSettings"), "GetPhoenixGameSettings")
  if Game.valid(s) and Game.call(s, "GetShowTutorialElements") == false then Speech.output(Loc.get("TUTORIALS_OFF"), false, false) end
end

function M.init()
  Game.hook(BANNER .. "ShowBPMissionBanner", function(_, _, header, title, _, _, a, b, c, d, e)
    local mission, list = translated(title), Text.join(steps(a, b, c, d, e))
    if mission ~= "" then M.mission = mission end
    if list ~= "" then M.objective = list end
    Speech.notify(Text.join({ translated(header), mission, list }))
  end)
  -- Here the title is the step; the header and the quest id are not shown by the game.
  Game.hook(BANNER .. "ShowBPStepBanner", function(_, _, _, title, _, _, a, b, c, d, e, description)
    local list = Text.join(steps(a, b, c, d, e))
    if list ~= "" then M.objective = list end
    local more = Game.str(val(description))
    if more ~= "" and more ~= "BroomRace_Desc" then M.description = text(more) end
    Speech.notify(Text.join({ translated(title), list }))
  end)
  Game.hook(BANNER .. "ShowBPCelebrationBanner", function(_, _, header, title) Speech.notify(Text.join({ translated(header), translated(title) })) end)
  local before = {}
  Game.hook(BANNER .. "UpdateExistingStepBanner", function(_, a, b, c, d, e)
    local list, now, new = steps(a, b, c, d, e), {}, {}
    for _, s in ipairs(list) do
      now[s] = true
      if not before[s] and not M.objective:find(s, 1, true) then new[#new + 1] = s end
    end
    before = now
    if #list > 0 then M.objective = Text.join(list) end
    Speech.notify(Text.join(new))
  end)
  Game.hook(ZONE .. "DisplayNotificationBP", function(ctx)
    local w = ctx:get()
    Speech.notify(Text.join({ Speech.clean(Game.widgetText(w.ZoneNotification_Header)),
                              Speech.clean(Game.widgetText(w.ZoneNotification_Label)) }))
  end)

  local function item(_, name, _, count)
    if not Config.read_pickups then return end
    local n = val(count) or 1
    Speech.notify(n > 1 and translated(name) .. ", " .. n or translated(name))
  end
  Game.hook(HUD .. "OnAddPickupNotification", item)
  Game.hook(HUD .. "OnAddSpecialItemNotification", item)
  Game.hook(HUD .. "OnAddTextTickerNotification", function(_, t) Speech.notify(translated(t)) end)
  Game.hook(HUD .. "OnAddFastTravelUnlockedNotification", function(_, name)
    Speech.notify(Loc.get("FAST_TRAVEL", translated(name)))
  end)
  -- The letter can be opened with one key for a few seconds.
  Game.hook(HUD .. "OnMailRecieved", function(_, entry)
    local sender = Game.str(Game.try(function() return val(entry).m_sender end))
    sender = sender ~= "None" and sender ~= "" and Game.gameText(sender) or ""
    Speech.notify(Text.join({ Loc.get("MAIL"), Speech.clean(sender) }))
  end)
  Game.hook(OWL .. "ShowMailNotification", function(ctx)
    Game.later(1500, "mail", function(w)
      if Game.valid(w) and Game.field(w, "AwaitingInput") == true then
        Speech.notify(Text.join({ Game.gameText("Action_ReadMail") or "", Speech.clean(Game.widgetText(Game.field(Game.field(w, "ReadLegend"), "ButtonText"))) }))
      end
    end, ctx:get())
  end)
  Game.hook(HUD .. "ShowNoFlyHUD", function() M.noFly, clock = true, nil end)
  Game.hook(HUD .. "HideNoFlyHUD", function() M.noFly = false end)

  -- What the notice of a found thing shows by colour: no room, better or worse than what is worn.
  local fullAt = -10
  Game.hook(PICKUP .. "SetIsInventoryFullNotification", function(_, full)
    if val(full) ~= true or os.clock() - fullAt < 3 then return end
    fullAt = os.clock()
    Speech.sound("wrong", 0, 0.7)
    Speech.notify(Game.gameText("InventoryFull_ActorBackPack") or "")
  end)
  Game.hook(PICKUP .. "Compare Gear Stats", function(ctx)
    if not Config.read_pickups then return end
    local arrow = Game.field(ctx:get(), "compareArrow")
    if Game.call(arrow, "IsVisible") ~= true then return end
    local up = Game.try(function() return arrow.RenderTransform.Scale.Y end)
    if type(up) == "number" then Speech.notify(Loc.get(up > 0 and "GEAR_BETTER" or "GEAR_WORSE")) end
  end)

  local ROUNDS = { [0] = "FightClub_InitiateMatch", "FightClub_AdeptMatch", "FightClub_ChampionsMatch" }
  Game.hook(CLUB .. "Show Intro", function(_, kind) Speech.notify(Game.gameText(ROUNDS[val(kind)] or "") or "") end)
  Game.hook(CLUB .. "ShowResults", function(_, kind) Speech.notify(Game.gameText(val(kind) == 0 and "FightClub_Win" or "FightClub_Lose") or "") end)

  -- The beast one rides: its health, and when it can charge again.
  local band
  Game.hook(HUD .. "ShowMountHUD", function() band = nil end)
  Game.hook(MOUNT .. "HealthAmountUpdate", function(_, target)
    local hp = Game.valid(val(target)) and Combat.healthOf(val(target))
    local now = hp and math.ceil(hp / 25)
    if now and band and now < band then
      Speech.sound("health", 0, 0.7)
      Speech.output(Text.join({ Combat.nameOf(val(target)), Loc.get("HEALTH_LOW", hp) }), true)
    end
    band = now or band
  end)
  local canCharge
  Game.hook(MOUNT .. "ChargeAmountUpdate", function(_, _, on)
    on = val(on) == true
    if on and canCharge == false then Speech.sound("tick", 0, 0.7, 1.4) end
    canCharge = on
  end)

  -- Preparing shaders at the first start: minutes with nothing but a bar.
  local step = 0
  Game.hook(PSO .. "PSOUpdate", function(_, progress)
    local n = val(progress)
    n = type(n) == "number" and math.floor((n <= 1 and n * 100 or n) / 10) * 10 or 0
    if n < step then step = 0 end
    if n > step then step = n Speech.output(Loc.get("PERCENT", n), false, false) end
  end)

  Game.hook("/Game/UI/HUD/Autosave/UI_BP_SavingIcon.UI_BP_SavingIcon_C:ShowSave", function() Speech.sound("tick", 0, 0.5, 0.7) end)

  Game.hook("/Game/UI/Credits/UI_BP_Credits.UI_BP_Credits_C:Construct", function() Speech.notify(Loc.get("FILM_CREDITS")) end)
  -- Credits: only the headings, the names run on for a quarter of an hour.
  Game.hook("/Game/UI/Credits/UI_BP_CreditEntry_Header1.UI_BP_CreditEntry_Header1_C:SetCreditEntryInfo", function(ctx)
    Speech.output(Speech.clean(Game.widgetText(Game.field(ctx:get(), "LineText"))), false, false)
  end)
  Game.hook(HUD .. "SetAndShowHintMessage", function(_, key) Speech.notify(translated(key)) end)
  local function challenge(id, n, all) return Text.format(translated(id), val(all) or "") .. (n and ", " .. Loc.get("POSITION", n, val(all)) or "") end
  Game.hook(HUD .. "OnAddChallengeUnlockedNotification", function(_, id, _, all)
    Speech.notify(Text.join({ Game.gameText("MENU_CHALLENGEUNLOCKED") or "", challenge(id, nil, all) }))
  end)
  Game.hook(HUD .. "OnAddCollectionKnownNotification", function(_, id)
    Speech.notify(Text.join({ Game.gameText("Menu_CollectionKnown") or "", translated(id) }))
  end)
  Game.hook(HUD .. "OnAddChallengeUpdatedNotification", function(_, id, _, n, all) Speech.notify(challenge(id, val(n), all)) end)
  Game.hook(HUD .. "OnAddChallengeCompleteNotification", function(_, id, _, _, _, all)
    Speech.notify(Text.join({ challenge(id, nil, all), Game.gameText("Complete") or "" }))
  end)
  Game.hook(HUD .. "OnAddCollectionObtainedNotification", function(_, id) Speech.notify(Text.join({ translated(id), Loc.get("COLLECTED") })) end)
  Game.hook(HUD .. "OnAddCompanionLevelUpNotification", function(_, name)
    Speech.notify(Text.join({ translated(name), Game.gameText("Menu_LevelUp") or "" }))
  end)
  Game.hook(HUD .. "ExperienceChangedBP", function(_, data)
    local gain = Game.try(function() local d = data:get() return d.ExperiencePoints - d.PreviousExperiencePoints end)
    if type(gain) == "number" and gain > 0 and Config.read_pickups then
      Speech.notify(Text.format(Game.gameText("Menu_ExperienceGain") or "+{0} XP", math.floor(gain)))
    end
    if Game.try(function() return data:get().ExperienceLevelChanged end) == true then
      Speech.sound("arrived")
      Speech.notify(Game.gameText("Menu_LevelUp") or "")
    end
  end)

  -- The place the quest does not allow to leave.
  local left
  Game.hook(HUD .. "ShowOutOfAreaAlert", function(_, message, time)
    left = nil
    local s = val(time)
    Speech.output(Text.join({ translated(message), type(s) == "number" and s > 0 and Loc.get("SECONDS", math.floor(s + 0.5)) or "", M.wayBack and M.wayBack() or "" }), true)
  end)
  local SAY = { [10] = true, [5] = true, [3] = true, [2] = true, [1] = true }
  Game.hook(HUD .. "UpdateOutOfAreaAlertTimer", function(_, time)
    local s = val(time)
    s = type(s) == "number" and math.ceil(s)
    if s and s ~= left and SAY[s] then Speech.output(tostring(s), true, false) end
    left = s or left
  end)
  Game.hook(HUD .. "HideOutOfAreaAlert", function() 
    if M.returned then M.returned() end
    if left then left = nil Speech.notify(Loc.get("AREA_BACK")) end
  end)

  local said, at = "", -10
  local function failed(key)
    local s, now = text(key), os.clock()
    if s == said and now - at < 2 then return end
    said, at = s, now
    Speech.notify(s)
  end
  Game.hook(ERRORS .. "DisplayErrorMessage", function(_, key) failed(val(key)) end)
  Game.hook(ERRORS .. "HermesDisplayErrorMessage", function(_, _, key) failed(val(key)) end)

  Game.hook(MINIMAP .. "SetIntrusionAlertOnBP", function(_, on)
    on = val(on) == true
    if on ~= (M.intruder == true) then M.intruder = on Speech.notify(Loc.get(on and "FORBIDDEN_IN" or "FORBIDDEN_OUT")) end
  end)
  Game.hook(VASES .. "VaseBroken", function(_, _, n, all) Speech.notify(Loc.get("POSITION", val(n), val(all))) end)
  Game.hook(WAVES .. "ShowWave", function(_, n) Speech.notify(Loc.get("WAVE", val(n))) end)
  Game.hook(WAVES .. "ShowVictory", function() Speech.sound("arrived") Speech.notify(Loc.get("COMBAT_END")) end)

  local function subtitle(t)
    if Config.read_subtitles then Speech.notify(Game.str(val(t))) end
  end
  Game.hook(SUBTITLE .. "BPAddSubtitleEvent", function(_, _, t) subtitle(t) end)
  Game.hook(SUBTITLE .. "BPAddStandaloneSubtitle", function(_, t) subtitle(t) end)
  Game.hook(SUBTITLE .. "BPUpdateStandaloneSubtitle", function(_, t) subtitle(t) end)
end

return M
