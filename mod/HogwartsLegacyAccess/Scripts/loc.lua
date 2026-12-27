-- Localization: KEY<TAB>TEXT<TAB>COMMENT files, the game's language, English fallback.
local Text = require("text")
local M = { lang = "en", tables = {} }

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

function M.load(root, lang)
  M.tables.en = read(root .. "/Localization/en/Mod.txt")
  M.lang = lang
  M.tables[lang] = M.tables[lang] or read(root .. "/Localization/" .. lang .. "/Mod.txt")
end

function M.has(key) return ((M.tables[M.lang] or {})[key] or (M.tables.en or {})[key]) ~= nil end
function M.get(key, ...)
  local s = (M.tables[M.lang] or {})[key] or (M.tables.en or {})[key] or key
  return Text.format(s, ...)
end

function M.keyName(id)
  if M.has("KEY_" .. id) then return M.get("KEY_" .. id) end
  return (id:gsub("^Keyboard_", ""):gsub("_", " "))
end

return M
