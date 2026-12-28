-- Localization: KEY<TAB>TEXT<TAB>COMMENT files, the game's language, English fallback.
local Text = require("text")
local M = { lang = "en", tables = {} }

-- Set by main.lua: returns the game's own text for a key, or nil. The game names every key in every language.
M.gameText = function() end

local function read(path)
  local t, f = {}, io.open(path, "r")
  if not f then return t end
  for line in f:lines() do
    local k, v = line:gsub("\r$", ""):match("^([%w_]+)\t([^\t]+)")
    if k then t[k] = v end
  end
  f:close()
  return t
end

-- Language file for a culture name of the game, such as fr-FR, es-MX or zh-TW.
function M.file(culture)
  local c = culture:lower()
  if c:match("^zh") then return (c:match("tw") or c:match("hant") or c:match("hk")) and "zh-tw" or "zh-cn" end
  return c:match("^%a%a") or "en"
end

function M.load(root, lang)
  M.tables.en = read(root .. "/Localization/en/Mod.txt")
  M.lang = lang
  M.tables[lang] = M.tables[lang] or read(root .. "/Localization/" .. lang .. "/Mod.txt")
end

function M.has(key) return ((M.tables[M.lang] or {})[key] or (M.tables.en or {})[key]) ~= nil end
local function raw(key) return (M.tables[M.lang] or {})[key] or (M.tables.en or {})[key] end

-- With a controller in hand (M.pad): KEY_PAD if there is one, else the F keys in the text become buttons.
M.pad = false
local BUTTONS = { ["F5"] = "Win_buttonX", ["F6"] = "Win_buttonA", ["F7"] = "Win_Dpad_Up", ["F8"] = "Win_Dpad_Down", ["F9"] = "Win_buttonStart" }
function M.get(key, ...)
  local s = raw(key) or key
  if M.pad then
    local p = raw(key .. "_PAD")
    s = p or s:gsub("F[5-9]", function(f) return Text.format(raw("PAD_WITH") or f, M.keyName(BUTTONS[f])) end)
  end
  return Text.format(s, ...)
end

local MOUSE = { Mouse_LeftClick = "MOUSE_LEFT", Mouse_RightClick = "MOUSE_RIGHT", Keyboard_Mouse = "MOUSE_MOVE" }
M.mouseKeys = false  -- set by app.lua
function M.keyName(id)
  if M.mouseKeys and MOUSE[id] then return raw(MOUSE[id]) or id end
  -- Keys: cbi_Keyboard_Space. Buttons of a controller: Win_buttonA, P5_button_Cross; the stick pushed aside has no text for one kind.
  local s = M.gameText("cbi_" .. id .. "_Pronunciation") or M.gameText(id .. "_Pronunciation") or M.gameText((id:gsub("^X1_([LR]Stick_)", "Win_%1")) .. "_Pronunciation")
  if s then return s end
  return (id:gsub("^Keyboard_", ""):gsub("^Mouse_", ""):gsub("_", " "))
end

return M
