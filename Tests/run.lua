-- Offline tests: lua.exe Tests/run.lua (from the project folder). No game needed.
package.path = "mod/HogwartsLegacyAccess/Scripts/?.lua;" .. package.path
local failed, n = 0, 0
local function eq(name, got, want)
  n = n + 1
  if got ~= want then failed = failed + 1 io.write("FAIL ", name, "\n  got  ", tostring(got), "\n  want ", tostring(want), "\n") end
end
local real_print = print
local said, tree = {}, nil
print = function() end
package.preload["hla_bridge"] = function() return { speak = function(t, i) said[#said + 1] = (i and "!" or "") .. t end,
  tone = function() end, status = function() return "ok" end, focused = function() return true end } end

local Text, Loc = require("text"), require("loc")
Loc.load("mod/HogwartsLegacyAccess", "fr")
eq("key image", Text.clean('Appuyez sur <img src="cbi_Keyboard_Space"/> pour l\'activer.', Loc.keyName), "Appuyez sur Espace pour l'activer.")
eq("letter key", Text.clean('<img src="cbi_Keyboard_F"/>', Loc.keyName), "F")
eq("tags", Text.clean("<Bold>Bonjour</>  toi\nici", Loc.keyName), "Bonjour toi ici")
eq("not a tag", Text.clean("3 < 5 et 6 > 2", Loc.keyName), "3 < 5 et 6 > 2")
eq("join", Text.join({ "Quête.", "Aller", "", "Aller", "Ici" }), "Quête. Aller, Ici")
eq("format", Loc.get("POSITION", 3, 12), "3 sur 12")
eq("clock ahead", Text.clock(0), 12); eq("clock right", Text.clock(90), 3); eq("clock left", Text.clock(-90), 9); eq("clock wrap", Text.clock(-10), 12)
local o = { X = 0, Y = 0, Z = 0 }
eq("angle right", Text.relativeAngle(o, { X = 0, Y = 100, Z = 0 }, 0), 90.0)
eq("angle wrap", Text.relativeAngle(o, { X = -100, Y = -1, Z = 0 }, 170) > 0, true)
eq("metres", Text.distance(o, { X = 300, Y = 400, Z = 0 }), 5.0)
local path = { { X = 0, Y = 0, Z = 0 }, { X = 200, Y = 0, Z = 0 }, { X = 900, Y = 0, Z = 0 }, { X = 2000, Y = 0, Z = 0 } }
eq("next point", Text.nextPoint(path, { X = 210, Y = 0, Z = 0 }, 4).X, 900)
eq("last point", Text.nextPoint(path, { X = 1990, Y = 0, Z = 0 }, 4).X, 2000)
eq("empty path", Text.nextPoint({}, o, 4), nil)

-- Localization: same keys and placeholders in every language, every key used in code exists.
local function holders(s) local t = {} for h in s:gmatch("{%d}") do t[#t + 1] = h end table.sort(t) return table.concat(t) end
for k, v in pairs(Loc.tables.en) do eq("fr has " .. k, Loc.tables.fr[k] ~= nil and holders(Loc.tables.fr[k]), holders(v)) end
for k in pairs(Loc.tables.fr) do eq("en has " .. k, Loc.tables.en[k] ~= nil, true) end
for _, m in ipairs({ "main", "menus", "hud", "guide", "speech" }) do
  local f = io.open("mod/HogwartsLegacyAccess/Scripts/" .. m .. ".lua"); local src = f:read("a"); f:close()
  for k in src:gmatch('"([A-Z][A-Z_]+)"') do
    if src:find('Loc%.get%([^\n]*"' .. k .. '"') then eq(m .. " uses " .. k, Loc.tables.en[k] ~= nil, true) end
  end
end

-- Menu navigation against a small fake widget tree.
local addr = 0
local function W(class, props)
  addr = addr + 1
  local w = props or {}; w.addr = addr; w.vis = w.vis or 0
  local kinds = { [class] = true }; for _, k in ipairs(w.kinds or {}) do kinds[k] = true end
  function w:IsValid() return true end
  function w:GetVisibility() return self.vis end
  function w:GetAddress() return self.addr end
  function w:IsA(c) return kinds[c] == true end
  function w:GetClass() return { GetFName = function() return { ToString = function() return class end } end } end
  function w:GetChildrenCount() return #(self.children or {}) end
  function w:GetChildAt(i) return self.children[i + 1] end
  function w:GetIsEnabled() return self.enabled ~= false end
  function w:IsInViewport() return true end
  return w
end
StaticFindObject = function(p) return p:match("%.([%w_]+)$") end
local clicked = 0
local function button(label, opt)
  opt = opt or {}
  local b = W("Button", { enabled = opt.enabled })
  local u = W("UserWidget", { vis = opt.vis, WidgetTree = W("Tree", { RootWidget = b }) })
  function u:GatherMenuReaderStrings() return { label } end
  b.OnHovered = { Broadcast = function() end }; b.OnUnhovered = b.OnHovered
  b.OnClicked = { Broadcast = function() clicked = clicked + 1 end }
  return u
end
local function screen(children, props)
  local s = W("UserWidget", props or {}); s.ScreenType = s.ScreenType or 0; s.FocusInputPriority = 100; s.bHasFocus = true
  s.WidgetTree = W("Tree", { RootWidget = W("PanelWidget", { children = children }) })
  function s:GatherMenuReaderStrings() return { "Titre" } end
  return s
end
local open = {}
FindAllOf = function(c) return c == "Screen" and open or nil end
FindFirstOf = function() return nil end
ExecuteWithDelay = function(_, f) f() end; ExecuteInGameThread = function(f) f() end
local Speech, Menus = require("speech"), require("menus")
Speech.init()
local function take() local s = table.concat(said, " / ") said = {} return s end
eq("no menu", Menus.move(1), false)
open = { screen({ button("Un"), button("Caché", { vis = 1 }), button("Deux", { enabled = false }) }) }
Menus.move(1); eq("first", take(), "!Un / 1 sur 2")
Menus.click(); eq("click", clicked, 1); take()
Menus.move(1); eq("second skips hidden", take(), "!Deux / indisponible / 2 sur 2")
Menus.click(); eq("disabled click", clicked, 1); take()
Menus.move("first"); take()
open[2] = screen({ button("Oui") }, { ScreenType = 3 })
Menus.move(1); eq("popup first", take(), "!Oui / 1 sur 1")

-- Keys: unique, known actions, none used by the game during play.
local seen, used = {}, { F1 = 1, F2 = 1, F3 = 1, F4 = 1, F10 = 1, F11 = 1, F12 = 1, HOME = 1, END = 1, INS = 1 }
for _, k in ipairs(require("keys")) do eq("key " .. k.key, seen[k.key] == nil and used[k.key] == nil, true) seen[k.key] = true end
real_print(string.format("%d checks, %d failed", n, failed))
os.exit(failed == 0 and 0 or 1)
