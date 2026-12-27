-- The only module that talks to the screen reader.
local Text, Loc, Config = require("text"), require("loc"), require("config")
local M = { count = 0, history = {}, cursor = 0 }
local bridge, lastText, lastTime = nil, nil, 0

function M.log(s) print("[HLA] " .. tostring(s) .. "\n") end

function M.init()
  local ok, b = pcall(require, "hla_bridge")
  if ok and type(b) == "table" then bridge = b else M.log("ERROR speech bridge not loaded: " .. tostring(b)) end
  return bridge ~= nil
end

function M.status() return bridge and bridge.status() or "error: no bridge" end
function M.focused() return bridge ~= nil and bridge.focused() end
function M.tone(freq, ms, pan, volume) if bridge then bridge.tone(freq, ms, pan, volume) end end
function M.clean(s) return Text.clean(s, Loc.keyName) end

function M.output(text, interrupt, keep)
  text = M.clean(text)
  if text == "" then return end
  M.count = M.count + 1
  local now = os.clock()
  if text == lastText and now - lastTime < 0.25 then return end
  lastText, lastTime = text, now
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
  lastText = nil
  M.output(M.history[M.cursor], true, false)
end

return M
