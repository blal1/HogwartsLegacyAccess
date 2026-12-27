-- The thing that can be used now: name, state, action and key, also when the game changes from one thing to the next without a new prompt.
local Text, Loc, Speech, Game, Config = require("text"), require("loc"), require("speech"), require("game"), require("config")
local Things = require("things")
local M = {}
local BLIP = "/Game/UI/Actor/UI_BP_InteractBlip.UI_BP_InteractBlip_C:"
local AGAIN = 3          -- seconds: the same text is not repeated within this time
local spoken, lastText, lastAt, key = nil, "", -10, ""

local function target()
  local t = Game.field(Game.controller(), "CurrentInteractTarget")
  return Game.valid(t) and t or nil
end

local function describe(actor)
  local c = Things.component(actor)
  if not c then return "", nil end
  return (Things.describe(c, actor, Things.kindOf(actor), true)), c
end

local function say(actor, text, component)
  local hold = component and Things.mustHold(component)
  local k = key ~= "" and (hold and Loc.get("HOLD") .. " " .. key or key) or ""
  text = Text.join({ text, k })
  local now = os.clock()
  spoken = Game.address(actor)
  if text == "" or (text == lastText and now - lastAt < AGAIN) then return end
  lastText, lastAt = text, now
  Speech.sound("interact", 0, 0.6)
  Speech.output(text, false)
end

-- Four times a second: the game's own choice of the thing in front of the player.
function M.poll()
  if not Config.read_prompts then return end
  local t = target()
  if not t then spoken = nil return end
  if Game.address(t) == spoken then return end
  local text, c = describe(t)
  if text ~= "" then say(t, text, c) end
end

-- Why the chosen thing cannot be used yet; "" when it can.
function M.reason(actor, at, pos, yaw)
  if not Game.valid(actor) or not Things.component(actor) then return "" end
  local t = target()
  if t and Game.address(t) == Game.address(actor) then return "" end
  if Game.call(Game.player(), "InCombatMode") == true then return Loc.get("NOT_IN_FIGHT") end
  local dz = (at.Z - pos.Z) / 100
  if math.abs(dz) > 2.5 then return Loc.get(dz > 0 and "ABOVE" or "BELOW", math.floor(math.abs(dz) + 0.5)) end
  if math.abs(Text.relativeAngle(pos, at, yaw)) > 30 then return Loc.get("TURN_TO_IT") end
  return Text.distance(pos, at) > 2 and Loc.get("COME_CLOSER") or ""
end

function M.init()
  Game.hook(BLIP .. "ShowButtonInfo", function(ctx, condition)
    local w = ctx:get()
    local actor = Game.field(w, "ParentActor")
    actor = Game.valid(actor) and actor or nil
    if not (condition and condition:get()) then
      if actor and Game.address(actor) == spoken then spoken = nil end
      return
    end
    local k = Speech.clean(Game.widgetText(w.ButtonCallout))
    if k ~= "" then key = k end
    if not Config.read_prompts then return end
    local text, c = "", nil
    if actor then text, c = describe(actor) end
    if text == "" then
      local kind = Game.field(c, "CalloutType")
      text = Text.join({ kind == 2 and Speech.clean(Game.widgetText(w.DescriptionText)) or "", Speech.clean(Game.widgetText(w.ActionText)) })
      text = (text:gsub("%[Description%]", ""))
    end
    if actor and Game.address(actor) == spoken then return end
    say(actor, text, c)
  end)
end

return M
