-- Beasts and the Room of Requirement: rescuing with the nab-sack, putting objects down, potions and plants that are ready.
local Text, Loc, Speech, Game = require("text"), require("loc"), require("speech"), require("game")
local Parts = require("parts")
local M = {}
local RESCUE = "/Game/UI/Nurturing/Creatures/UI_BP_CapturingWidget.UI_BP_CapturingWidget_C:"
local SACK = "/Game/Gameplay/Nurturing/Creatures/Blueprints/CreatureCapture/CaptureDevice/BP_Capture_Device_New.BP_Capture_Device_New_C:"
local FOLLOW = "/Game/UI/Nurturing/Creatures/UI_BP_CreatureFollowScreen.UI_BP_CreatureFollowScreen_C:"
local SUCCEEDED, CANCELLED, INTERRUPTED, FAILING = 4, 6, 7, 8  -- ECaptureState
local LOADING = 8  -- seconds after a new room in which nothing counts as news

local function val(p) return p and p:get() end
local function word(key) return Game.gameText(key) or "" end
local function device(w) return Game.field(w, "CaptureDevice") end

local rescue, explained, warnAt = nil, false, -10
local enteredAt = nil

-- Four times a second. While a beast is being rescued: where it is, and a warning when it is nearly out of reach.
local function beast()
  local d = rescue
  if not d then return end
  if not Game.valid(d) then rescue = nil return end
  local far, max = Game.field(d, "CurrentDistance"), Game.call(d, "GetMaxCapturingDistance")
  if type(far) ~= "number" or type(max) ~= "number" or max <= 0 or far < max * 0.8 then return end
  local now = os.clock()
  if now - warnAt < 0.8 then return end
  warnAt = now
  local pos, yaw = Game.where()
  local at = Game.position(Game.call(d, "GetTargetActor"))
  Speech.sound("alert", pos and at and Text.relativeAngle(pos, at, yaw) or 0, 0.8)
end

-- Conjuring and changing objects: can it stand here, and why not. ETransfigurationPlacementError.
local WHY = { "PLACE_SURFACE", "PLACE_OUTSIDE", "PLACE_OCCUPIED" }
local place = {}
local function placement()
  local hud = Game.first("UI_BP_ConjurationHUD_C")
  if not hud or Game.call(hud, "IsInViewport") ~= true then place = {} return end
  local tool = Game.field(hud, "SpellTool")
  local preview = Game.call(tool, "GetPreviewActor")
  if not Game.valid(preview) then place = {} return end
  local can = Game.call(tool, "CanPlaceItem") == true
  local why = can and 0 or Game.call(tool, "GetPlacementError")
  if can and place.can == false or can and place.can == nil then Speech.sound("right", 0, 0.7)
  elseif not can and WHY[why] and why ~= place.why then Speech.output(Loc.get(WHY[why]), false, false) end
  place.can, place.why = can, why
  local yaw = Game.try(function() return preview:K2_GetActorRotation().Yaw end)
  local used = Game.field(Game.field(Game.field(hud, "conjurationBudget"), "ProgressBar_CurrentlyUsed"), "Percent")
  if type(used) == "number" then
    local step = math.floor(used * 10 + 0.05) * 10
    if step ~= place.used then Speech.output(Loc.get("BUDGET", step), false, false) end
    place.used = step
  end
  if type(yaw) == "number" then
    yaw = math.floor(yaw / 15 + 0.5) * 15 % 360
    if place.yaw and yaw ~= place.yaw then Speech.output(Loc.get("DEGREES", yaw), true, false) end
    place.yaw = yaw
  end
end

-- Wingardium Leviosa: the object floats in front of the player. Its sound, and how far and how high it is when that changes.
local held, floating = nil, {}
local function float()
  if not held then return end
  local thing = Game.valid(held) and Game.field(held, "Target")
  local pos, yaw = Game.where()
  local at = pos and Game.position(thing)
  if not at then return end
  local now = os.clock()
  if not floating.told then
    floating.told = true
    local part = Parts.partOf(thing)
    Speech.output(Loc.get("WING_HELD", part and Parts.name(part) or Loc.get("N_THING"), Game.keyOf("WingardiumNearer", "V"), Game.keyOf("WingardiumFurther", "F")), false)
  end
  if now - (floating.at or 0) < 0.5 then return end
  floating.at = now
  Speech.sound("place", Text.relativeAngle(pos, at, yaw), 0.35)
  local d = math.floor(math.sqrt((at.X - pos.X) ^ 2 + (at.Y - pos.Y) ^ 2) / 100 + 0.5)
  local h = math.floor((at.Z - pos.Z) / 100 + 0.5)
  if d ~= floating.d or h ~= floating.h then Speech.output(Loc.get("WING_AT", d, h), false, false) end
  floating.d, floating.h = d, h
end

function M.holding() return held ~= nil and Game.valid(held) end

function M.poll()
  if not Game.player() then enteredAt, rescue, place = nil, nil, {} return end
  enteredAt = enteredAt or os.clock()
  beast()
  placement()
  float()
end

local function settled() return enteredAt ~= nil and os.clock() - enteredAt > LOADING end

function M.init()
  Game.hook(RESCUE .. "OnButtonPressBecomeAvailable", function(ctx)
    rescue = device(ctx:get())
    Speech.sound("parry")
    if not explained then
      explained = true
      Speech.output(Game.keyOf("CaptureDevice_ConfirmCapture", "F"), true, false)
    end
  end)
  Game.hook(RESCUE .. "OnCompleteIntermediateGate", function(ctx)
    local d = device(ctx:get())
    local n, all = Game.call(d, "GetNumGatesPassed"), Game.call(d, "GetTotalNumGates")
    Speech.sound("right")
    if type(n) == "number" and type(all) == "number" then Speech.output(Loc.get("POSITION", n, all), false, false) end
  end)
  Game.hook(RESCUE .. "Show", function(ctx) rescue = device(ctx:get()) end)
  Game.hook(RESCUE .. "OnCapturingPaused", function(ctx)
    local d = device(ctx:get())
    local far, max = Game.field(d, "CurrentDistance"), Game.call(d, "GetMaxCapturingDistance")
    local out = type(far) == "number" and type(max) == "number" and far > max
    Speech.output(out and word("Error_CaptureDevice_OutOfRange") or word("Error_CaptureDevice_LOSBlocked"), true)
  end)
  Game.hook(SACK .. "OnCaptureStateChanged", function(_, _, state)
    state = val(state)
    if state == SUCCEEDED then rescue = nil Speech.sound("arrived") Speech.output(word("Menu_BeastCaptured"), true)
    elseif state == CANCELLED or state == INTERRUPTED or state == FAILING then
      if rescue then Speech.sound("wrong", 0, 0.8) end
      rescue = nil
    end
  end)

  local WING = "/Game/Gameplay/ToolSet/Spells/Wingardium/BP_WingardiumSpell.BP_WingardiumSpell_C:"
  Game.hook(WING .. "OnStart", function(ctx) held, floating = ctx:get(), {} end)
  Game.hook(WING .. "OnStop", function() held = nil end)
  Game.hook("/Game/UI/HUD/ConjurationHUD/UI_BP_ConjurationHUD.UI_BP_ConjurationHUD_C:DisplayErrorMessage", function(_, key)
    local s = Game.str(val(key))
    -- The three reasons about the place are said by placement(), as soon as they change.
    if s ~= "" and not (place.why and place.why > 0) then Speech.notify(Speech.clean(Game.translate(s))) end
  end)

  Game.hook("/Game/Gameplay/Nurturing/Brewing/BP_BrewingSite.BP_BrewingSite_C:BP_NotifyBrewingStateChange", function(ctx, state, initial)
    if val(state) ~= 2 or val(initial) == true or not settled() then return end
    local s = Game.call(ctx:get(), "GetBrewingSiteState")
    Speech.notify(Text.join({ Speech.clean(Game.translate(Game.call(s, "GetPotionID"))), word("Complete") }))
  end)
  Game.hook("/Game/Gameplay/Nurturing/Herbology/Pots/Blueprints/BP_PlotStandard.BP_PlotStandard_C:NotifyCompleteGrowth", function(ctx)
    if not settled() then return end
    local s = Game.call(ctx:get(), "GetPlotState")
    Speech.notify(Text.join({ Speech.clean(Game.translate(Game.call(s, "GetPlantID"))), word("Complete") }))
  end)
  Game.hook("/Game/Gameplay/Sanctuary/Blueprints/Props/BP_SanctuaryItemGenerator.BP_SanctuaryItemGenerator_C:BP_NotifyItemHeldUpdated", function(_, item, initial)
    local id = Game.str(val(item))
    if val(initial) == true or id == "" or id == "None" or not settled() then return end
    Speech.notify(Text.join({ Speech.clean(Game.translate(id)), word("Complete") }))
  end)

  -- Looking after one beast: the next and the one before are shown without being read.
  local shown
  local function other(ctx)
    local w = ctx:get()
    local id = Game.address(Game.field(w, "CreatureState"))
    if id == shown then return end
    shown = id
    local parts = {}
    for _, s in ipairs(Game.strings(Game.try(function() return w:GatherMenuReaderStrings(0) end))) do parts[#parts + 1] = Speech.clean(s) end
    Speech.output(Text.join(parts), true)
  end
  Game.hook(FOLLOW .. "SwitchToNextCreature", other)
  Game.hook(FOLLOW .. "SwitchToPreviousCreature", other)
  Game.hook("/Game/UI/Nurturing/Creatures/UI_BP_CreatureManagementScreen.UI_BP_CreatureManagementScreen_C:DisplayErrorMessage", function(_, key)
    Speech.output(Speech.clean(Game.translate(val(key))), true)
  end)
  Game.hook("/Game/UI/Nurturing/Herbology/UI_BP_HerbologyMenu.UI_BP_HerbologyMenu_C:BlueprintOnUMGInputAction", function(ctx, action, event)
    if val(action) ~= 40 or val(event) ~= 0 then return end  -- collect, pressed
    Game.later(300, "harvest", function(w)
      if not Game.valid(w) then return end
      local t = Game.field(w, "ErrorMessageText_1")
      local vis = Game.call(t, "GetVisibility")
      if vis ~= 1 and vis ~= 2 then Speech.output(Speech.clean(Game.widgetText(t)), false) end
    end, ctx:get())
  end)
end

return M
