-- Offline tests: lua.exe Tests/run.lua (from the project folder). No game needed.
package.path = "mod/HogwartsLegacyAccess/Scripts/?.lua;" .. package.path
local failed, n = 0, 0
local function eq(name, got, want)
  n = n + 1
  if got ~= want then failed = failed + 1 io.write("FAIL ", name, "\n  got  ", tostring(got), "\n  want ", tostring(want), "\n") end
end
local real_print = print
local said, played = {}, {}
print = function() end
package.preload["hla_bridge"] = function() return { speak = function(t, i) said[#said + 1] = (i and "!" or "") .. t end,
  play = function(n) played[#played + 1] = n return true end, status = function() return "ok" end, focused = function() return true end } end

local Text, Loc = require("text"), require("loc")
Loc.load("mod/HogwartsLegacyAccess", "fr")
Loc.gameText = function(k) return k == "cbi_Keyboard_Space_Pronunciation" and "Espace" or nil end
eq("key image", Text.clean('Appuyez sur <img src="cbi_Keyboard_Space"/> pour l\'activer.', Loc.keyName), "Appuyez sur Espace pour l'activer.")
eq("letter key", Text.clean('<img src="cbi_Keyboard_F"/>', Loc.keyName), "F")
eq("mouse key", Loc.keyName("Mouse_LeftClick"), "LeftClick")
for c, f in pairs({ ["fr-FR"] = "fr", ["es-MX"] = "es", ["pt-BR"] = "pt", ["zh-CN"] = "zh-cn", ["zh-Hans"] = "zh-cn", ["zh-TW"] = "zh-tw", ["zh-Hant-TW"] = "zh-tw", [""] = "en" }) do eq("culture " .. c, Loc.file(c), f) end
eq("on target", Text.closeness(0, 180), 1.0); eq("far", Text.closeness(-300, 180), 0)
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
for _, lang in ipairs({ "fr", "de", "es", "it", "pt", "pl", "ru", "ja", "ko", "zh-cn", "zh-tw", "ar" }) do
  Loc.load("mod/HogwartsLegacyAccess", lang)
  for k, v in pairs(Loc.tables.en) do eq(lang .. " has " .. k, Loc.tables[lang][k] ~= nil and holders(Loc.tables[lang][k]), holders(v)) end
  for k in pairs(Loc.tables[lang]) do eq("en has " .. k, Loc.tables.en[k] ~= nil, true) end
end
Loc.load("mod/HogwartsLegacyAccess", "fr")
for _, m in ipairs({ "main", "menus", "hud", "guide", "speech", "scan", "puzzles", "combat", "travel", "looks" }) do
  local f = io.open("mod/HogwartsLegacyAccess/Scripts/" .. m .. ".lua"); local src = f:read("a"); f:close()
  for k in src:gmatch('"([A-Z][A-Z_]*[A-Z])"') do
    if k:match("^[NP]_") or src:find('Loc%.get%([^\n]*"' .. k .. '"') then eq(m .. " uses " .. k, Loc.tables.en[k] ~= nil, true) end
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

open = { screen({ button("A"), button("B") }) }
open[1].WidgetTree.RootWidget.children[2].WidgetTree.RootWidget.IsHovered = function() return true end
Menus.poll(); take()
Menus.click(); eq("click under the mouse", clicked, 2); take()

-- Buttons with only a picture, texts that change, the map, an attack.
do
  local real, clock = Loc.gameText, os.clock
  local now = 0; os.clock = function() now = now + 1 return now end  -- no text counts as a repeat here
  local Game = require("game")
  local realText = Game.gameText
  Game.gameText = function(k) return ({ HatWizard = "Chapeau de sorcier", Action_Locked = "Verrouillé" })[k] end
  local tip = W("TextBlock", { text = "" }); function tip:GetText() return self.text end
  local hat, other = button(""), button("")
  hat.AppearanceName, hat.IsSelected, hat.IsLocked = "HatWizard", true, true
  hat.WidgetTree.RootWidget.OnHovered = { Broadcast = function() tip.text = "Prix 200" end }
  open = { screen({ hat, other, tip }) }
  Menus.poll(); take()
  Menus.move(1); eq("picture button", take(), "!Chapeau de sorcier / sélectionné, Verrouillé / 1 sur 2 / Prix 200")
  Menus.move(1); eq("unknown picture", take(), "!bouton sans nom / 2 sur 2")
  Menus.poll(); take()  -- the half second after the last key
  -- a screen the game does not read
  open = { screen({ tip }) }
  open[1].GatherMenuReaderStrings = function() return {} end
  Menus.poll(); eq("silent screen", take(), "Prix 200")
  Menus.poll(); eq("read once", take(), "")
  -- character creator: portraits, tabs, names
  local Looks = require("looks")
  local portrait = button(""); portrait.I_GetIconName = function(_, out) out.IconName = "BodyFemale001" end
  open = { screen({ portrait }) }
  Menus.move(1); eq("portrait", take(), "!modèle féminin, peau claire, cheveux roux, chignon bas / 1 sur 1")
  for name, list in pairs(Looks.lists) do
    local seen = {}
    for i, words in pairs(list) do
      for w in words:gmatch("%S+") do eq(name .. " word " .. w, Loc.tables.en["A_" .. w] ~= nil, true) end
      if name ~= "BROWS" then eq(name .. i .. " is unique", seen[words], nil) seen[words] = i end
    end
  end
  eq("hair count", #Looks.lists.HAIR, 52); eq("brow count", #Looks.lists.BROWS, 20)
  eq("unknown icon", Looks.describe("Nothing"), "")
  local field = button("Prénom")
  field.InputText = W("EditableTextBox", { value = "" })
  function field.InputText:GetText() return self.value end
  function field.InputText:HasKeyboardFocus() return self.focus == true end
  function field.InputText:SetKeyboardFocus() self.focus = true end
  open = { screen({ field }) }; Menus.poll(); Menus.move(1); take()
  Menus.click(); eq("writing", take(), "!" .. Loc.get("TYPING")); eq("box has the keys", field.InputText.focus, true)
  field.InputText.value = "Zoé"; Menus.poll(); eq("echo", take(), "!Zoé")
  field.IsPassword = true; field.InputText.value = "secret"; Menus.poll(); eq("password stays silent", (take():find("secret")), nil)
  field.IsPassword = nil; field.InputText.value = "Zoé"; Menus.poll(); take()
  Menus.click(); eq("name read back", take(), "!Prénom, Zoé")
  -- a null text box must never be touched: UE4SS crashes the game on it
  local touched = false
  local null = setmetatable({ IsValid = function() return false end }, { __index = function() touched = true end })
  local broken = button("Nom"); broken.InputText = null
  open = { screen({ broken }) }; Menus.poll(); Menus.move(1); take(); Menus.click(); take()
  eq("null box untouched", touched, false)
  -- a reward window over a screen: it is no screen, and Enter must confirm it
  local under, claimed = clicked, false
  open = { screen({ button("Lier"), button("Ne pas lier") }) }
  Menus.move(1); take()
  local claim = button("Récupérer"); claim.WidgetTree.RootWidget.OnClicked = { Broadcast = function() claimed = true end }
  local window = W("UI_BP_RewardNotification_C", { kinds = { "UserWidget" }, WidgetTree = W("Tree", { RootWidget = W("PanelWidget", { children = { claim } }) }) })
  local before = FindAllOf
  FindAllOf = function(c) return c == "PhoenixUserWidget" and { window } or before(c) end
  Menus.click(); eq("reward confirmed", claimed, true); eq("not the button under it", clicked, under); take()
  Menus.move(1); eq("reward button read", take(), "!Récupérer / 1 sur 1")
  FindAllOf = before
  -- map
  local Travel = require("travel"); local went
  local entries = Travel.entries
  Travel.entries = function() return { { id = "floo x", label = "Tour d'astronomie", run = function() went = true end } } end
  open = { W("UI_BP_HogwartsMapScreen_C", { ScreenType = 0, FocusInputPriority = 1, bHasFocus = true, kinds = { "UserWidget" }, WidgetTree = W("Tree", { RootWidget = W("PanelWidget") }) }) }
  open[1].GatherMenuReaderStrings = function() return {} end
  Menus.poll(); take()
  Menus.move(1); eq("floo", take(), "!Tour d'astronomie / 1 sur 1")
  Menus.click(); eq("travel", went, true); take()
  Travel.entries, Game.gameText, open = entries, realText, {}
  -- attack from the right
  local Combat = require("combat")
  local find, where, player = FindAllOf, Game.where, Game.player
  local foe = W("Enemy_Character"); function foe:K2_GetActorLocation() return { X = 0, Y = 500, Z = 0 } end; function foe:IsDead() return false end; function foe:IsCompanion() return false end
  local ai = W("EnemyAIComponent"); function ai:GetOwner() return foe end; function ai:IsAttacking() return self.hit end
  local me = W("Player"); function me:InCombatMode() return self.fight end; function me:IsFinisherAvailable() return false end
  FindAllOf = function(c) return c == "Enemy_Character" and { foe } or c == "EnemyAIComponent" and { ai } or nil end
  Game.where = function() return { X = 0, Y = 0, Z = 0 }, 0 end; Game.player = function() return me end
  me.fight = true; Combat.poll(); eq("fight", take(), "Combat, ennemis : 1")
  played = {}; Combat.tick(); ai.hit = true; Combat.tick(); Combat.tick(); eq("one growl", table.concat(played, " "), "enemy")
  me.fight = false; Combat.poll(); eq("fight over", take(), "Combat terminé.")
  FindAllOf, Game.where, Game.player, Loc.gameText = find, where, player, real
  os.clock = clock
end

-- Every sound named in the code has its file, mono 44100 Hz 16 bit.
for _, m in ipairs({ "menus", "hud", "guide", "scan", "puzzles", "walk", "combat" }) do
  local f = io.open("mod/HogwartsLegacyAccess/Scripts/" .. m .. ".lua"); local src = f:read("a"); f:close()
  for name in src:gmatch('Speech%.sound%("(%w+)"') do
    local w = io.open("mod/HogwartsLegacyAccess/Sounds/" .. name .. ".wav", "rb")
    local h = w and w:read(36) or ""; if w then w:close() end
    eq("sound " .. name, #h == 36 and string.unpack("<I2I2I4", h, 21) == 1 and select(2, string.unpack("<I2I2I4", h, 21)) == 1 and select(3, string.unpack("<I2I2I4", h, 21)) == 44100, true)
  end
end
for _, k in ipairs({ "chest", "door", "enemy", "plant", "person", "item", "place", "puzzle", "tick" }) do
  local w = io.open("mod/HogwartsLegacyAccess/Sounds/" .. k .. ".wav", "rb"); eq("sound " .. k, w ~= nil, true); if w then w:close() end
end

-- Lock: the ring that turns sounds, and the player is told when a ring is right.
do
  local lock = { IsValid = function() return true end, CurrentOuterDegrees = 0, CurrentInnerDegrees = 0, DistanceToOuterWin = 90, DistanceToInnerWin = 90, MaxErrorToWin = 5 }
  Game = require("game"); local P = require("puzzles")
  local real = FindAllOf
  FindAllOf = function(c) return c == "BP_AlohomoraLock_C" and { lock } or nil end
  local player = Game.player; Game.player = function() return lock end
  P.poll(); eq("lock found", P.active ~= nil, true); take()
  lock.DistanceToOuterWin = -3; lock.CurrentOuterDegrees = 87
  P.tick(); eq("outer ring", take(), Loc.get("P_LOCK_OUTER"))
  P.tick(); eq("said once", take(), "")
  lock.PuzzleComplete = true; P.tick(); eq("lock closed", P.active, nil)
  FindAllOf, Game.player = real, player
end

-- Keys: unique, known actions, none used by the game during play.
local seen, used = {}, { F1 = 1, F2 = 1, F3 = 1, F4 = 1, F10 = 1, F11 = 1, F12 = 1, HOME = 1, END = 1, INS = 1 }
for _, k in ipairs(require("keys")) do local id = (k.alt and "alt " or "") .. k.key eq("key " .. id, seen[id] == nil and used[k.key] == nil, true) seen[id] = true end
real_print(string.format("%d checks, %d failed", n, failed))
os.exit(failed == 0 and 0 or 1)
