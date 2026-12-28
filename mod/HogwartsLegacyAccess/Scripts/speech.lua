-- The only module that talks to the screen reader.
local Text, Loc, Config = require("text"), require("loc"), require("config")
local M = { count = 0, history = {}, cursor = 0 }
local bridge, recent = nil, {}
local REPEAT_WINDOW = 0.25  -- seconds: the game often sends the same text twice in one go

function M.log(s) print("[HLA] " .. tostring(s) .. "\n") end

function M.init()
  local ok, b = pcall(require, "hla_bridge")
  if ok and type(b) == "table" then bridge = b else M.log("ERROR speech bridge not loaded: " .. tostring(b)) end
  return bridge ~= nil
end

function M.status() return bridge and bridge.status() or "error: no bridge" end
-- Keys: watch(virtual key code), then key() gives the next press (plus 1000 with Alt) or nil. Only while the game has the focus.
function M.watch(code) if bridge and bridge.watch then bridge.watch(code) end end
function M.key()
  local code = bridge and bridge.key and bridge.key() or 0
  return code > 0 and code or nil
end
-- Controller: pad() -> state (2: in place), presses read. padKeep(bits): buttons of the mod in menus. padTap(bit): a press for the game.
function M.pad() if bridge and bridge.pad then return bridge.pad() end return 0, 0 end
local kept = 0
function M.padKeep(bits)
  if bits ~= kept and bridge and bridge.padkeep then kept = bits bridge.padkeep(bits) end
end
function M.padTap(bit) if bridge and bridge.padtap then bridge.padtap(bit) end end
-- Arrows held now: x to the right, y down. nudge moves the mouse while a spell is drawn.
function M.arrows() if bridge and bridge.arrows then return bridge.arrows() end return 0, 0 end
function M.nudge(x, y) if bridge and bridge.nudge then bridge.nudge(x, y) end end
-- Keys in place of the mouse: 1 Enter, 2 right Ctrl, 4 nudge allowed, 8 arrows raise and lower.
local mouse = 0
function M.mouse(bits)
  if bits ~= mouse and bridge and bridge.mouse then mouse = bits bridge.mouse(bits) end
end
function M.focused() return bridge ~= nil and bridge.focused() end
-- Plays Sounds/<name>.wav. angle: degrees from straight ahead, positive to the right. volume and pitch default to 1.
function M.sound(name, angle, volume, pitch)
  if bridge and M.focused() then bridge.play(name, angle or 0, (volume or 1) * Config.sound_volume, pitch or 1) end
end
-- Keeps the up and down arrows for the mod, so the game's menus do not move at the same time.
function M.blockArrows(on) if bridge and bridge.block then bridge.block(on == true) end end
function M.clean(s) return Text.clean(s, Loc.keyName) end

function M.output(text, interrupt, keep)
  text = M.clean(text)
  if text == "" then return end
  M.count = M.count + 1
  local now = os.clock()
  for t, at in pairs(recent) do if now - at > REPEAT_WINDOW then recent[t] = nil end end
  if recent[text] then return end
  recent[text] = now
  if keep ~= false then
    table.insert(M.history, text)
    if #M.history > 100 then table.remove(M.history, 1) end
    M.cursor = #M.history
  end
  if Config.debug then M.log("SAY " .. (interrupt and "! " or "") .. text) end
  if bridge then bridge.speak(text, interrupt == true) end
end

-- Events that matter wherever the player is: queued, so they never cut what is being read.
function M.notify(text) M.output(text, false) end

function M.browse(step)
  if #M.history == 0 then M.output(Loc.get("NO_HISTORY"), true, false) return end
  M.cursor = math.max(1, math.min(#M.history, M.cursor + step))
  recent = {}
  M.output(M.history[M.cursor], true, false)
end

return M
