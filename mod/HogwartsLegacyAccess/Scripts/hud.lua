-- Things that happen during play: objectives, places, items, hints, subtitles, targets, parry cues, health.
local Loc, Speech, Game, Config = require("loc"), require("speech"), require("game"), require("config")
local Text, Combat = require("text"), require("combat")
local M = { objective = "", mission = "" }
local HUD = "/Game/UI/HUD/UI_BP_PhoenixHUDWidget.UI_BP_PhoenixHUDWidget_C:"
local BANNER = "/Game/UI/HUD/Mission/UI_BP_MissionBanner_New.UI_BP_MissionBanner_New_C:"
local SUBTITLE = "/Game/UI/HUD/Subtitles/UI_BP_Subtitle.UI_BP_Subtitle_C:"
local PARRY = "/Game/UI/HUD/CombatParry/UI_BP_CombatParry_ButtonCallout.UI_BP_CombatParry_ButtonCallout_C:"
local ZONE = "/Game/UI/HUD/HudZoneNotification/UI_BP_HUD_ZoneNotification.UI_BP_HUD_ZoneNotification_C:"
local BLIP = "/Game/UI/Actor/UI_BP_InteractBlip.UI_BP_InteractBlip_C:"
local DODGE = 1

local function val(p) return p and p:get() end
local function translated(p) return Speech.clean(Game.translate(val(p))) end

local function steps(array)
  local out = {}
  for _, k in ipairs(Game.strings(val(array))) do out[#out + 1] = Speech.clean(Game.translate(k)) end
  return Text.join(out)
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

local function nameOfTarget(actor)
  for _, w in ipairs(FindAllOf("UI_BP_EnemyCallout_C") or {}) do
    if Game.valid(w) and Game.address(w.NPC_Character) == Game.address(actor) then
      return Speech.clean(Game.widgetText(w.TargetName_Label))
    end
  end
  return ""
end

function M.init()
  local function banner(_, _, title, text1, text2, _, objectives)
    local mission = translated(title)
    local list = steps(objectives)
    if list ~= "" then M.objective = list end
    if mission ~= "" then M.mission = mission end
    Speech.notify(Text.join({ mission, translated(text1), translated(text2), list }))
  end
  Game.hook(BANNER .. "ShowBPMissionBanner", banner)
  Game.hook(BANNER .. "ShowBPStepBanner", banner)
  Game.hook(BANNER .. "ShowBPCelebrationBanner", banner)
  Game.hook(BANNER .. "UpdateExistingStepBanner", function(_, objectives)
    local list = steps(objectives)
    if list ~= "" and list ~= M.objective then M.objective = list Speech.notify(list) end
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
  Game.hook(HUD .. "OnMailRecieved", function() Speech.notify(Loc.get("MAIL")) end)
  Game.hook(HUD .. "ShowOutOfAreaAlert", function(_, message) Speech.output(translated(message), true) end)
  Game.hook(HUD .. "SetAndShowHintMessage", function(_, key) Speech.notify(translated(key)) end)

  local lastTarget
  Game.hook(HUD .. "SetCurrentTargetActor", function(_, target)
    if not Config.read_targets then return end
    local actor = val(target)
    local id = Game.valid(actor) and Game.address(actor) or nil
    if id == lastTarget then return end
    lastTarget = id
    if not id then return end
    local name = nameOfTarget(actor)
    if name ~= "" then
      local hp = Combat.healthOf(actor)
      Speech.output(Text.join({ Loc.get("TARGET", name), hp and Loc.get("HEALTH_LOW", hp) or "" }), true, false)
    end
  end)

  -- Things that can be used. The game shows the prompt and its key on the "interact blip" when the player is close enough.
  local shown = {}
  Game.hook(BLIP .. "ShowButtonInfo", function(ctx, condition)
    local w = ctx:get()
    local id = Game.address(w)
    if not val(condition) then shown[id] = nil return end
    if not Config.read_prompts then return end
    local s = Text.join({ Speech.clean(Game.widgetText(w.descriptionText)), Speech.clean(Game.widgetText(w.ActionText)),
                          Speech.clean(Game.widgetText(w.ButtonCallout)) })
    if s == "" or shown[id] == s then return end
    shown[id] = s
    Speech.sound("interact", 0, 0.6)
    Speech.output(s, false)
  end)

  local function subtitle(text)
    if Config.read_subtitles then Speech.notify(Game.str(val(text))) end
  end
  Game.hook(SUBTITLE .. "BPAddSubtitleEvent", function(_, _, text) subtitle(text) end)
  Game.hook(SUBTITLE .. "BPAddStandaloneSubtitle", function(_, text) subtitle(text) end)

  Game.hook(PARRY .. "BlueprintSetParryType", function(_, kind)
    if not Config.parry_tones then return end
    if val(kind) == DODGE then
      Speech.sound("dodge")
    else
      Speech.sound("parry")
    end
  end)
end

return M
