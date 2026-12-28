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
  play = function(n) played[#played + 1] = n return true end, status = function() return "ok" end, focused = function() return true end, block = function(on) blocked = on return true end } end

local Text, Loc = require("text"), require("loc")
Loc.load("mod/HogwartsLegacyAccess", "fr")
Loc.gameText = function(k) return k == "cbi_Keyboard_Space_Pronunciation" and "Espace" or nil end
eq("key image", Text.clean('Appuyez sur <img src="cbi_Keyboard_Space"/> pour l\'activer.', Loc.keyName), "Appuyez sur Espace pour l'activer.")
eq("letter key", Text.clean('<img src="cbi_Keyboard_F"/>', Loc.keyName), "F")
eq("mouse key", Loc.keyName("Mouse_LeftClick"), "LeftClick")
Loc.mouseKeys = true eq("key for the mouse", Loc.keyName("Mouse_LeftClick"):match("%((.*)%)"), "clic gauche") Loc.mouseKeys = false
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
for _, m in ipairs({ "main", "menus", "hud", "guide", "speech", "scan", "puzzles", "combat", "travel", "looks", "flight", "stealth", "buttons", "wheel", "screens",
  "world", "parts", "things", "interact", "scenes", "places", "walk", "spellmenu", "care", "rooms", "shapes", "events", "portraits" }) do
  local f = io.open("mod/HogwartsLegacyAccess/Scripts/" .. m .. ".lua"); local src = f:read("a"); f:close()
  for k in src:gmatch('"([A-Z][A-Z_]*[A-Z])"') do
    if k:match("^[NPSV]_") or k:match("^DIR_") or k:match("^LIST_") or k:match("^MOVE_") or k:match("^PLACE_") or src:find('Loc%.get%([^\n]*"' .. k .. '"') then eq(m .. " uses " .. k, Loc.tables.en[k] ~= nil, true) end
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
  function w:GetClass() return { IsValid = function() return true end, GetFName = function() return { ToString = function() return class end } end } end
  function w:GetChildrenCount() return #(self.children or {}) end
  function w:GetChildAt(i) return self.children[i + 1] end
  function w:GetIsEnabled() return self.enabled ~= false end
  function w:IsInViewport() return true end
  return w
end
StaticFindObject = function(p) return p:match("%.([%w_]+)$") end
-- Searches are kept, missing ones not repeated at once; hooks only for classes that are new.
do
  local Game = require("game")
  local save, clock, reg = { StaticFindObject, FindAllOf, os.clock, RegisterHook, Game.hooks }, 100, {}
  local n, there = 0, {}
  os.clock = function() return clock end
  StaticFindObject = function(p) n = n + 1 return there[p] end
  eq("missing", Game.find("/Game/X.X"), nil) Game.find("/Game/X.X") eq("not again at once", n, 1)
  there["/Game/X.X"] = W("X") clock = 104 eq("found later", Game.find("/Game/X.X"), there["/Game/X.X"]) Game.find("/Game/X.X") eq("kept", n, 2)
  Game.hooks = {}
  for _, p in ipairs({ "/Script/Phoenix.A:F", "/Game/UI/B.B_C:F", "/Game/UI/B.B_C:G", "/Game/UI/D.D_C:F" }) do Game.hook(p, function() end) end
  RegisterHook = function(p) reg[#reg + 1] = p end
  local classes, b, sub = {}, W("Class"), W("Class")
  function b:GetFName() return { ToString = function() return "b_C" end } end  -- capitals differ in the game
  function sub:GetFName() return { ToString = function() return "Sub_C" end } end
  function sub:GetSuperStruct() return b end
  FindAllOf = function(c) return c == "UserWidget" and classes or nil end  -- classes themselves are never found
  local one = { GetClass = function() return sub end }
  there["/Script/Phoenix.A:F"] = W("F")
  Game.refreshHooks() eq("native at once", table.concat(reg, " "), "/Script/Phoenix.A:F")
  n = 0 Game.refreshHooks() eq("no search in between", n, 0)
  classes = { one } there["/Game/UI/B.B_C:F"], there["/Game/UI/B.B_C:G"] = W("F"), W("G")
  Game.refreshHooks(true) eq("both of the parent class at once", #reg, 3)
  for _ = 1, 40 do Game.refreshHooks(true) end eq("only once", #reg, 3)
  b.addr = b.addr + 5000 sub.addr = sub.addr + 5000 there["/Game/UI/B.B_C:F"] = W("F")
  Game.refreshHooks(true) eq("loaded again", #reg, 4)
  there["/Game/UI/D.D_C"], there["/Game/UI/D.D_C:F"] = W("Class"), W("F")
  there["/Game/UI/D.D_C"].GetFName = function() return { ToString = function() return "D_C" end } end
  for _ = 1, 3 do Game.refreshHooks(true) end eq("found by its name", #reg, 5)
  StaticFindObject, FindAllOf, os.clock, RegisterHook, Game.hooks = table.unpack(save)
  Game.find = function(p) return StaticFindObject(p) end  -- the tests below change what exists all the time
end
local clicked = 0
local function button(label, opt)
  opt = opt or {}
  local b = W("Button", { enabled = opt.enabled })
  local u = W("UserWidget", { vis = opt.vis, WidgetTree = W("Tree", { RootWidget = b }) })
  function u:GatherMenuReaderStrings() return { label } end
  b.OnHovered = { Broadcast = function() end }; b.OnUnhovered = b.OnHovered
  b.OnPressed, b.OnReleased = b.OnHovered, b.OnHovered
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
ExecuteInGameThreadWithDelay = function(_, f) f() end; ExecuteInGameThread = function(f) f() end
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
  local mapOpen = Travel.mapOpen; Travel.mapOpen = function() return true end
  Menus.poll(); take()
  Menus.move(1); eq("floo", take(), "!Tour d'astronomie / 1 sur 1")
  Menus.click(); eq("travel", went, true); take()
  local Places = require("places")
  Menus.adjust(1); eq("map lists", take(), "!" .. Loc.get("LIST_QUESTS") .. ", " .. Loc.get("COUNT", 0) .. "") Places.change(-1) take()
  Travel.entries, Travel.mapOpen, open = entries, mapOpen, {}
  -- spell menu: take a spell, choose its key, hear what the game kept
  do
    local first, default = Game.first, Game.default
    local kept = { [0] = { "Accio", "None", "None", "None" }, { "None", "None", "None", "None" } }
    local function set(i) local g = W("UI_BP_SpellSelectionGroup_C", { locked1 = W("Image", { vis = i > 1 and 0 or 1 }) })
      function g:HandleSpellDrop(id, key) kept[i][key + 1] = id end return g end
    local mkb = W("UI_BP_ActionSelection_MKB_C", { commonActionsPC = W("Common", { loadout1 = set(0), loadout2 = set(1), loadout3 = set(2), loadout4 = set(3) }) })
    Game.first = function(c) return c == "UI_BP_ActionSelection_MKB_C" and mkb or nil end
    local lib = W("Lib"); function lib:GetSpellsByGroup(i, out) for k, v in ipairs(kept[i] or {}) do out[k] = v end end
    Game.default = function() return lib end
    local spell = button("Incendio"); spell.GetClass = W("UI_BP_SpellIconButton_C").GetClass
    spell.IconName, spell.IsDraggable, spell.spellIsUnlocked = "Incendio", true, true
    open = { screen({ spell }) }; open[1].GetClass = W("UI_BP_ActionSelection_PC_C").GetClass
    Menus.poll(); Menus.move(1); take()
    Menus.click(); eq("spell taken", take(), "!" .. Loc.get("SPELL_PLACE", "Incendio"))
    Menus.move("first"); eq("first key", take(), "!" .. Loc.get("SPELL_AT", 1, 1, "Accio") .. " / 1 sur 9")
    Menus.move(1); take(); Menus.click(); eq("spell placed", take(), "!" .. Loc.get("SPELL_AT", 1, 2, "Incendio")); eq("the game has it", kept[0][2], "Incendio")
    eq("nothing held", require("spellmenu").holding, nil)
    spell.IsDraggable = false; Menus.move("first"); take(); Menus.click(); eq("spell not free", take(), "!" .. Loc.get("DISABLED"))
    Game.first, Game.default, open = first, default, {}
  end
  -- vendor: press, hold, release; talent: a second Enter; what a colour shows
  local log = {}
  local function real(class, props)
    local u = button(class); local b = u.WidgetTree.RootWidget
    u.GetClass = W(class).GetClass
    for k, v in pairs(props or {}) do u[k] = v end
    for _, e in ipairs({ "OnPressed", "OnReleased", "OnClicked" }) do b[e] = { Broadcast = function() log[#log + 1] = e end } end
    return u
  end
  local function within(class, u) open = { screen({ u }) } open[1].GetClass = W(class).GetClass Menus.poll() Menus.move(1) take() log = {} end
  within("UI_BP_Vendor_C", real("UI_BP_InventoryIconButton_C")); Menus.click(); eq("shop hold", table.concat(log, " "), "OnPressed OnReleased"); take()
  within("UI_BP_Inventory_C", real("UI_BP_InventoryIconButton_C")); Menus.click(); eq("plain click", table.concat(log, " "), "OnPressed OnReleased OnClicked"); take()
  local talent = real("UI_BP_FG_TalentButton_C", { TalentState = 2 })
  within("UI_BP_Talents_C", talent); Menus.click(); eq("asks first", #log, 0); eq("confirm", take(), "!" .. Loc.get("CONFIRM"))
  Menus.click(); eq("then does it", table.concat(log, " "), "OnPressed OnReleased"); take()
  talent.TalentState = 0; within("UI_BP_Talents_C", talent); Menus.click(); eq("locked talent", #log, 0); take()
  local asked = real("UI_BP_InteractButton_C", { isOptionAvailable = true, OptionColor = { R = 0.35 } })
  within("Dialog_C", asked); Menus.move(1); eq("already asked", take():find(Loc.get("ASKED"), 1, true) ~= nil, true)
  local Screens = require("screens")
  eq("no picture", Screens.paper("Quest_Letter"), ""); eq("blank parchment", Screens.paper("Quest_FFT_TreasureMap"), "")
  eq("picture unknown", Screens.paper("Quest_TV_03_ThirdMysteriousMap"), Loc.get("PICTURE_ONLY"))
  for id, key in pairs(Screens.PICTURES) do if type(key) == "string" and key ~= "" then local s = Screens.paper(id)
    eq("picture " .. id, #s > 20 and s ~= Loc.get("PICTURE_ONLY") and not s:find("{%d}"), true) end end
  open = { W("UI_BP_FG_SettingsScreen_C", { InAcceptGraphicsChangeMode = true, AcceptTimeRemaining = 14.2 }) }
  local settings = { widget = open[1], name = "UI_BP_FG_SettingsScreen_C" }
  Screens.countdown(settings); eq("countdown", take(), Loc.get("REVERT_IN", 15)); Screens.countdown(settings); eq("once", take(), "")
  open[1].AcceptTimeRemaining = 4.5; Screens.countdown(settings); eq("last seconds", take(), Loc.get("REVERT_IN", 5))
  open = {}; Menus.poll(); eq("arrows back to the game", blocked, false)
  Game.gameText = realText
  -- attack from the right
  local Combat = require("combat")
  local find, where, player = FindAllOf, Game.where, Game.player
  local foe = W("Enemy_Character"); function foe:K2_GetActorLocation() return { X = 0, Y = 500, Z = 0 } end; function foe:IsDead() return false end; function foe:IsCompanion() return false end
  local ai = W("EnemyAIComponent"); function ai:GetOwner() return foe end; function ai:IsAttacking() return self.hit end
  function foe:GetComponentByClass(c) return c == "EnemyAIComponent" and ai or nil end
  local realValid = Game.valid; Game.valid = function(o) return type(o) == "string" or realValid(o) end
  local me = W("Player"); function me:InCombatMode() return self.fight end; function me:IsFinisherAvailable() return false end
  FindAllOf = function(c) return c == "Enemy_Character" and { foe } or c == "EnemyAIComponent" and { ai } or nil end
  Game.where = function() return { X = 0, Y = 0, Z = 0 }, 0 end; Game.player = function() return me end
  me.fight = true; Combat.poll(); eq("fight", take(), "Combat, ennemis : 1")
  played = {}; Combat.tick(); ai.hit = true; Combat.tick(); Combat.tick(); eq("one growl", table.concat(played, " "), "enemy")
  me.fight = false; Combat.poll(); eq("fight over", take(), "Combat terminé.")
  Game.valid = realValid
  FindAllOf, Game.where, Game.player, Loc.gameText = find, where, player, real
  os.clock = clock
end

-- Flight, race and stealth against a fake world.
do
  local Game, Flight, Stealth, Guide = require("game"), require("flight"), require("stealth"), require("guide")
  local save = { StaticFindObject, FindAllOf, FindFirstOf, Game.gameText, os.clock }
  local now = 100; os.clock = function() now = now + 1 return now end
  Game.gameText = function(k) return ({ TUT_display_BroomFlight_title1 = "Vol stationnaire", TUT_display_BroomFlight_title4 = "Vol en avant",
    Spell_Disillusionment = "Désillusion", TUT_display_BroomFlight_desc1 = "Avancer : Z", TUT_display_BroomFlight_desc2 = "{MountVertical}" })[k] end
  local at, pitch, yaw = { X = 0, Y = 0, Z = 10000 }, nil, 0
  local rider, broom = W("Biped_Player"), W("FlyingBroom", { hover = true })
  function rider:K2_GetActorLocation() return at end
  function rider:GetObjectStateInfo() return self.info end
  function rider:InCombatMode() return false end
  function rider:GetIsOnAMountOrInTransition() return broom.MountedCharacter ~= nil end
  rider.info = W("Info"); function rider.info:IsDisillusioned() return self.on == true end
  function broom:IsInHoverMode() return self.hover end
  function broom:GetBoostMeterAmount() return 1 end
  function broom:GetMaxBoostMeter() return 2 end
  local pawn = rider
  local ui = W("UIManager"); function ui:IsInFrontendLevel() return false end; function ui:GetPlayerPawn() return pawn end
  ui.GamePlayerController = W("PC", { PlayerCameraManager = { IsValid = function() return true end, GetCameraRotation = function() return { Yaw = yaw } end } })
  function ui.GamePlayerController:SetControlRotation(r) pitch = r.Pitch yaw = r.Yaw end
  FindFirstOf = function(c) return c == "UIManager" and ui or nil end
  -- the ground is at height 0, a cliff stands at X = 5000
  local lib = W("Lib"); function lib:LineTraceSingle(_, a, b, _, _, _, _, out)
    if b.Z <= 0 then out.Distance = a.Z return true end
    if a.X < 5000 and b.X >= 5000 then out.Distance = 5000 - a.X return true end
    return false
  end
  local gates = {}
  local track = W("Race", { SpawnedGates = { ForEach = function(_, f) for i, g in ipairs(gates) do f(i, { get = function() return g end }) end end } })
  function track:GetTimeElapsed() return 83.4 end
  local racing
  local manager = W("RaceManager"); function manager:Get() return self end; function manager:GetActiveRace() return racing end
  local types = {}
  StaticFindObject = function(p)
    if p:find("Default__KismetSystemLibrary") then return lib elseif p:find("Default__RaceManager") then return manager end
    local n = p:match("%.([%w_]+)$"); types[n] = types[n] or n; return n
  end
  local realValid = Game.valid; Game.valid = function(o) return type(o) == "string" or realValid(o) end
  local broomsLoaded = {}
  FindAllOf = function(c) return c == "FlyingBroom" and broomsLoaded or nil end

  eq("on foot", Game.mount(), nil); Flight.poll(); eq("walking", Flight.on, false); eq("no help on foot", Flight.help(), false)
  broom.MountedCharacter = rider; broomsLoaded = { broom }
  eq("mount, rider controlled", Game.mount(), broom)
  pawn = broom
  eq("mount, broom controlled", Game.mount(), broom); eq("player is the rider", Game.player(), rider)
  take(); Flight.poll(); eq("take off", take(), Loc.get("FLIGHT_ON"))
  Flight.poll(); take(); at = { X = 0, Y = 0, Z = 2000 }
  Flight.poll(); eq("height must last", take(), ""); Flight.poll(); eq("new height", take(), "20 mètres au-dessus du sol")
  broom.hover = false; Flight.poll(); eq("forward flight", take(), "Vol en avant")
  eq("status", Flight.status():find("50 %%") ~= nil, true)
  Flight.help(); eq("help skips unfilled keys", take():find("MountVertical"), nil)
  played = {}; Flight.tick(); at = { X = 2000, Y = 0, Z = 2000 }; Flight.tick(); eq("far cliff", table.concat(played, " "), "wall")
  played = {}; at = { X = -50000, Y = 0, Z = 2000 }; Flight.tick(); eq("teleport is no flight", #played, 0)
  -- a ring, higher and to the right
  local function gate(x, y, z, active) local g = W("RaceGate"); function g:K2_GetActorLocation() return { X = x, Y = y, Z = z } end; function g:IsGateActive() return active end; return g end
  gates = { gate(1, 1, 1, false), gate(-50000, 10000, 12000, true) }; racing = track
  take(); eq("ring said", Flight.sayRing(true), true); eq("ring text", take(), "!Anneau 2 sur 2, à 3 heures, 141 mètres, 100 mètres plus haut")
  eq("elevation", math.floor(Flight.elevation(o, { X = 100, Y = 0, Z = 100 }) + 0.5), 45)
  played = {}; for _ = 1, 4 do Flight.tick() end; eq("ring pulse", table.concat(played, " "), "ring ring")
  Guide.face(); eq("camera on the ring", math.floor(pitch + 0.5) .. " " .. math.floor(yaw + 0.5), "45 90"); take()
  at = { X = -50000, Y = 0, Z = 12000 }; Flight.tick(); Flight.tick()  -- climbed to its height
  played = {}; for _ = 1, 4 do Flight.tick() end; eq("faster when lined up", #played >= 3, true)
  Guide.on = true; played = {}; Guide.tick(false); eq("one beacon at a time", #played, 0); Guide.on = false
  eq("race time", Flight.status():find("1:23") ~= nil, true)
  racing = nil; broom.MountedCharacter = nil; broomsLoaded = {}; pawn = rider
  Flight.poll(); eq("landed", take(), Loc.get("FLIGHT_OFF")); eq("no ring on foot", Flight.ring(), nil)

  -- stealth: a guard on the right, back turned, then suspicious, then calm
  at, yaw = { X = 0, Y = 0, Z = 0 }, 0
  local guard, eye, look = W("Enemy_Character"), W("CallOutComponent", { CurrentAwareStateInfo = { AwareState = 1, AlertPercent = 0 } }), 90
  function guard:K2_GetActorLocation() return { X = 0, Y = 1000, Z = 0 } end
  function guard:K2_GetActorRotation() return { Yaw = look } end
  function guard:IsDead() return false end; function guard:IsCompanion() return false end
  function eye:GetOwner() return guard end
  local pupil, eye2 = W("NPC_Character"), W("CallOutComponent", { CurrentAwareStateInfo = { AwareState = 2, AlertPercent = 50 } })
  function pupil:K2_GetActorLocation() return { X = 100, Y = 0, Z = 0 } end; function pupil:GetShowPerceptionIndicator() return false end
  function eye2:GetOwner() return pupil end
  FindAllOf = function(c) return c == "CallOutComponent" and { eye, eye2 } or nil end
  eq("pupils do not count", #Stealth.watchers(at), 1)
  rider.info.on = true; Stealth.tick(); eq("invisible", take(), "Désillusion : actif")
  eq("back turned", Stealth.status(), "Désillusion : actif, Personnes pouvant vous remarquer : 1, à 3 heures, 10 mètres, de dos")
  look = -90; eq("facing", Stealth.facing(guard, guard:K2_GetActorLocation(), at), "front")
  played = {}; Stealth.tick(); eq("sentry", table.concat(played, " "), "sentry")
  eye.CurrentAwareStateInfo = { AwareState = 2, AlertPercent = 0.4 }; Stealth.tick(); eq("suspicious", take(), "Quelqu'un se méfie, à 3 heures, 10 mètres")
  Stealth.tick(); eq("said once", take(), "")
  eye.CurrentAwareStateInfo = { AwareState = 4, AlertPercent = 1 }; Stealth.tick(); eq("spotted", take(), "!Vous êtes repéré, à 3 heures, 10 mètres")
  eye.CurrentAwareStateInfo = { AwareState = 1, AlertPercent = 0 }; Stealth.tick(); eq("calm", take(), Loc.get("WATCH_CALM"))
  rider.info.on = false; Stealth.tick(); eq("visible", take(), "Désillusion : terminé")
  eq("nothing when standing", Stealth.status(), "")
  rider.InStealthMode = true; Stealth.tick(); take(); eq("stealth mode without the spell", Stealth.status(), "Personnes pouvant vous remarquer : 1, à 3 heures, 10 mètres, tourné vers vous")
  rider.InStealthMode = nil; Stealth.tick(); take()
  -- the game controls something else: ask the game who the player is
  local find = StaticFindObject
  local default = W("Default"); function default:GetTheBipedPlayer() return rider end
  StaticFindObject = function(q) return q:find("Default__Biped_Player") and default or find(q) end
  pawn = W("SomethingElse"); eq("player behind another pawn", Game.player(), rider)
  pawn = rider; StaticFindObject = find
  Game.valid = realValid
  StaticFindObject, FindAllOf, FindFirstOf, Game.gameText, os.clock = table.unpack(save)
end

-- Every sound named in the code has its file, mono 44100 Hz 16 bit.
for _, m in ipairs({ "menus", "hud", "guide", "scan", "puzzles", "walk", "combat", "flight", "stealth",
  "parts", "interact", "scenes", "places", "walk", "spellmenu", "care", "rooms", "events", "portraits" }) do
  local f = io.open("mod/HogwartsLegacyAccess/Scripts/" .. m .. ".lua"); local src = f:read("a"); f:close()
  for name in src:gmatch('Speech%.sound%("(%w+)"') do
    local w = io.open("mod/HogwartsLegacyAccess/Sounds/" .. name .. ".wav", "rb")
    local h = w and w:read(36) or ""; if w then w:close() end
    eq("sound " .. name, #h == 36 and string.unpack("<I2I2I4", h, 21) == 1 and select(2, string.unpack("<I2I2I4", h, 21)) == 1 and select(3, string.unpack("<I2I2I4", h, 21)) == 44100, true)
  end
end
for _, k in ipairs({ "chest", "door", "enemy", "plant", "person", "item", "place", "puzzle", "tick", "ring", "guide", "boost", "beast", "ladder", "edge", "climb" }) do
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

-- Parts, list of things, quests and places, hidden path, drawing of spells, falling back: against a small world of actors.
do
  local Game, World, Guide = require("game"), require("world"), require("guide")
  local Parts, Scan, Places, Rooms, P = require("parts"), require("scan"), require("places"), require("rooms"), require("puzzles")
  local save = { Game.where, Game.player, Game.manager, Game.first, Game.gameText, Game.default, World.of, World.now, FName, os.clock, FindAllOf, Game.valid, StaticFindObject, Game.hook }
  local now = 5000; os.clock = function() now = now + 0.5 return now end
  FName = function(s) return s end
  local pos = { X = 0, Y = 0, Z = 0 }
  local me = W("Player"); function me:InCombatMode() return false end
  Game.where = function() return pos, 0 end; Game.player = function() return me end
  Game.gameText = function(k) return ({ Map_TreasureVault = "Caveau", Spell_Revelio = "Revelio", Door = "Porte" })[k] end
  FindAllOf = function() return nil end; StaticFindObject = function() return nil end
  local actors = {}
  World.now = function() end; World.of = function(c) return actors[c] or {} end
  local function put(class, x, y, props)
    local a = W(class, props); a.x, a.y = x, y
    function a:K2_GetActorLocation() return { X = self.x, Y = self.y, Z = self.z or 0 } end
    actors[class] = actors[class] or {}; table.insert(actors[class], a); return a
  end
  local function list(t)
    local l = { table.unpack(t) }
    function l:ForEach(f) for i, v in ipairs(t) do f(i, { get = function() return v end }) end end
    return l
  end
  -- a ladder ahead, a cube base that is solved while the player is near
  -- portraits: read when the player stops in front, once; not from behind, not beside; last in the list, first sentence only
  do
    local Portraits, yaw, old = require("portraits"), 0, Game.where
    Game.where = function() return pos, yaw end
    local function wall(x, y, name, out)
      local a = put("AmbientPaintingActor", x, y, { PaintingHandle = { RowName = name } })
      function a:GetActorRightVector() return { X = out, Y = 0, Z = 0 } end
      return a
    end
    wall(300, 0, "cat04", -1); wall(200, 0, "Cat01", 1)
    pos = { X = -100, Y = 0, Z = 0 }; Portraits.poll(); pos = { X = 0, Y = 0, Z = 0 }; Portraits.poll(); eq("walking past a portrait", take(), "")
    yaw = 90; Portraits.poll(); eq("portrait beside", take(), "")
    yaw = 0; Portraits.poll(); eq("portrait read", take(), Loc.get("PORTRAIT_SAY", Loc.get("PORTRAIT_CAT04")))
    now = now + 60; Portraits.poll(); eq("portrait once", take(), "")
    wall(400, 0, "Cat04", -1); wall(500, 0, "NewOne", -1)
    local items = Scan.build(pos)
    eq("portraits in the list", #items, 2)
    eq("short name", items[1].name, "Portrait : Un chat roux assis sur une coiffeuse, devant un grand miroir ovale au cadre doré")
    eq("unknown portrait", items[2] and items[2].name, Loc.get("PORTRAIT"))
    put("Ladder", 900, 0); eq("portraits last", Scan.build(pos)[1].kind, "ladder"); actors.Ladder = nil
    local n = 0
    for k, v in pairs(Loc.tables.en) do
      if k:match("^PORTRAIT_") and k ~= "PORTRAIT_SAY" then n = n + 1 eq("two sentences " .. k, v:find(". ", 1, true) ~= nil, true) end
    end
    eq("all portraits", n, 136)
    actors.AmbientPaintingActor = nil; Game.where = old; take()
  end
  local ladder = put("Ladder", 500, 0); function ladder:GetLadderBottomZ() return 0 end; function ladder:GetLadderTopZ() return 400 end
  local base = put("BP_StackLock_C", 300, 0, { On = false })
  Parts.poll(); take(); played = {}
  Scan.move(1); eq("cube base first", take(), "!socle du cube, à 12 heures, 3 mètres, 1 sur 2"); eq("chosen for the guide", Guide.chosen.name, "socle du cube")
  Scan.move(1); eq("ladder", take(), "!échelle, monte de 4 mètres, à 12 heures, 5 mètres, 2 sur 2"); eq("ladder sound", played[2], "ladder")
  base.On = true; Parts.poll(); eq("part solved", take(), "socle du cube, " .. Loc.get("DONE"))
  -- hidden path: nothing before Revelio, then sounds, then a warning beside it
  local hooks = {}; Game.hook = function(p, f) hooks[p:match("[^:]*$")] = f end; Rooms.init()
  local spots = {}; for i = 0, 10 do spots[i + 1] = { Translation = { X = i * 100, Y = 0, Z = 0 } } end
  local way = put("BP_PathPuzzle_C", 0, 0, { active = true, Locations = list(spots) })
  played = {}; Rooms.poll(); eq("path is a secret", #played, 0)
  hooks.OnBeginRevealFade({ get = function() return way end }); eq("path told", take(), Loc.get("PATH_SHOWN"))
  Rooms.poll(); eq("on the path", played[1], "guide"); pos = { X = 300, Y = 250, Z = 0 }; Rooms.poll(); eq("off the path", played[2], "alert")
  way.active = false; played = {}; Rooms.poll(); eq("path over", #played, 0); pos = { X = 0, Y = 0, Z = 0 }
  -- arithmancy: faces of the die, drawing on the door only once it was touched; bowls of the viaduct; ring of braziers; tiles of a treasure puzzle
  local function part(class) for _, p in ipairs(Parts.list) do if p.class == class then return p end end end
  local function named(w, name) function w:GetFName() return { ToString = function() return name end } end return w end
  local function says(class, w, text, place) return Parts.describe(part(class), w, place):find(text, 1, true) ~= nil end
  local die = W("BP_ArithmancyDice_C", { Even = true, AnimBP = W("ABP", { DiceValue = 1 }) })
  eq("even die", says("BP_ArithmancyDice_C", die, Loc.get("BEAST_0")), true); die.Even = false; eq("odd die", says("BP_ArithmancyDice_C", die, Loc.get("BEAST_1")), true)
  die.AnimBP.DiceValue = 0; eq("question mark", says("BP_ArithmancyDice_C", die, Loc.get("QMARK_2")), true)
  local sum = W("BP_Arithmancy_Door_C", { PuzzleNumber = 1, firstTime = true })
  local drawing = Loc.get("DIE_BOARD", Loc.get("BEAST_3"), 2, 9, 0, 1, 4)
  eq("board not drawn yet", says("BP_Arithmancy_Door_C", sum, drawing), false); sum.firstTime = false; eq("board", says("BP_Arithmancy_Door_C", sum, drawing), true)
  local bowl = named(W("BP_ViaductBridge_Torch_C", { ABP = W("ABP", { CurrentNumber = 3.0 }) }), "BP_ViaductBridge_Torch3")
  eq("bowl", says("BP_ViaductBridge_Torch_C", bowl, Loc.get("BOWL_AT", Loc.get("SYM_RAYS"), 3)), true)
  local fires = {}; for i = 1, 8 do fires[i] = W("BP_Torch_C", { bIsLit = i == 1 }) end
  local ring8 = put("BP_COM_28_BrazierPuzzle_C", 0, 0, { BrazierArray = list(fires) })
  local tile = W("Tile"); local flip = put("BP_TV_FlipendoPuzzle_C", 0, 0, { Tile3 = W("Child", { ChildActor = tile }) })
  local seen8 = {}; for _, t in ipairs(Parts.all()) do if t.place then seen8[t.place] = t.actor end end
  eq("top brazier", seen8[2], fires[1]); eq("top left brazier", seen8[1], fires[8]); eq("bottom right brazier", seen8[8], fires[4])
  actors.BP_COM_28_BrazierPuzzle_C, actors.BP_TV_FlipendoPuzzle_C = nil, nil
  -- broken things: listed while broken, then once more as done; whole ones never. Breakable ones leave the list
  do
    local whole = {}
    local lib = W("OSM"); function lib:GetObjectStateInfo(a) local i = W("Info"); function i:IsBroken() return whole[a] == false end return i end
    local default = Game.default; Game.default = function(n) return n == "ObjectStateManager" and lib or default(n) end
    local function has(actor) for _, t in ipairs(Parts.all()) do if t.actor == actor then return true end end return false end
    local bin = put("BP_HM_Honeydukes_Candy_Bin_C", 400, 0)
    eq("whole bin is no part", has(bin), false)
    whole[bin] = false; eq("broken bin", has(bin), true); eq("says broken", says("BP_HM_Honeydukes_Candy_Bin_C", bin, Loc.get("S_BROKEN")), true)
    whole[bin] = true; eq("mended bin stays", has(bin), true); eq("says done", says("BP_HM_Honeydukes_Candy_Bin_C", bin, Loc.get("DONE")), true)
    local rocks = put("BP_BreakableRockPileA_C", 600, 0); eq("rocks in the way", has(rocks), true); whole[rocks] = false; eq("rocks gone", has(rocks), false)
    -- door with a beam: only the side on which the beam lies (behind its right vector)
    local beam = W("BP_OneWayDoorBeam_C"); function beam:K2_GetActorLocation() return { X = 0, Y = 0, Z = 0 } end; function beam:GetActorRightVector() return { X = 0, Y = 1, Z = 0 } end
    local gate = W("BP_OneWayDoor_C", { NoBeam = false, OpenAmount = 90, BP_CampB_2m_PostA = W("Child", { ChildActor = beam }) })
    pos = { X = 0, Y = -200, Z = 0 }; eq("beam side", says("BP_OneWayDoor_C", gate, Loc.get("S_BEAMHERE")), true)
    pos = { X = 0, Y = 200, Z = 0 }; eq("other side", says("BP_OneWayDoor_C", gate, Loc.get("S_BEAMOTHER")), true)
    whole[beam] = false; eq("beam broken", says("BP_OneWayDoor_C", gate, Loc.get("S_CANOPEN")), true); pos = { X = 0, Y = 0, Z = 0 }
    actors.BP_HM_Honeydukes_Candy_Bin_C, actors.BP_BreakableRockPileA_C = nil, nil
    -- cube with six drawings: the side that faces the player, the base below it, the top
    local function decal(x, y, z) local d = W("Decal"); function d:K2_GetComponentLocation() return { X = x, Y = y, Z = z } end return d end
    local function symbols(t) local l = {}; for i, n in ipairs(t) do l[i] = { Symbol_7_E82F39E44DF1C262AF76C8A067566256 = n } end return list(l) end
    local foot = W("BP_Sphinx_Puzzle_K_Base_C", { NewSymbols = symbols({ 1, 2, 3, 4 }), ["1_FrontDecal"] = decal(450, 0, 0), ["2_RightDecal"] = decal(500, 50, 0), ["3_BackDecal"] = decal(550, 0, 0), ["4_LeftDecal"] = decal(500, -50, 0) })
    local cube = W("BP_Sphinx_Puzzle_K_Block_C", { Base = foot, NewSymbols = symbols({ 6, 7, 8, 9, 11, 10 }), ["1_FrontDecal"] = decal(550, 0, 50), ["2_RightDecal"] = decal(500, 50, 50),
      ["3_BackDecal"] = decal(450, 0, 50), ["4_LeftDecal"] = decal(500, -50, 50), ["5_TopDecal"] = decal(500, 0, 100), ["6_BottomDecal"] = decal(500, 0, 0) })
    eq("cube", Parts.look(part("BP_Sphinx_Puzzle_K_Block_C"), cube), Loc.get("CUBE_SIDES", Loc.get("MERLIN_8"), Loc.get("MERLIN_1"), Loc.get("MERLIN_11")))
    Game.default = default
  end
  -- no part of the mod may run Lua outside the game's thread: that crashed the game
  for _, m in ipairs({ "main", "app", "game", "menus", "hud", "guide", "speech", "scan", "puzzles", "combat", "travel", "looks", "flight", "stealth", "buttons", "wheel", "screens",
    "world", "parts", "things", "interact", "scenes", "places", "walk", "spellmenu", "care", "rooms", "shapes", "events", "portraits" }) do
    local f = assert(io.open("mod/HogwartsLegacyAccess/Scripts/" .. m .. ".lua")); local code = f:read("a"):gsub("%-%-[^\n]*", ""); f:close()
    for _, bad in ipairs({ "RegisterKeyBind", "ExecuteWithDelay", "ExecuteAsync", "LoopAsync" }) do eq(m .. " without " .. bad, code:find(bad, 1, true), nil) end
  end
  -- a tab whose button ignores the click: its bar opens it, an open tab is left alone
  do
    local B, opened = require("buttons"), nil
    local tab, row = W("UI_BP_FG_CategoryBarButton_C", { currentlyActive = false }), W("HorizontalBox")
    function tab:GetParent() return row end; function row:GetChildIndex(o) return o == tab and 5 or -1 end
    local bar, other = W("UI_BP_FG_CategoryNavBarHorizontal_C", { CategoryListH = row }), W("UI_BP_FG_CategoryNavBarHorizontal_C", { CategoryListH = W("HorizontalBox") })
    function bar:OnClick(i) opened = i end; function other:OnClick() opened = "wrong bar" end
    local all = Game.all; Game.all = function(c) return c == "CategoryNavBarWidget" and { other, bar } or all(c) end
    B.openTab(tab); eq("tab opened", opened, 5)
    opened = nil; tab.currentlyActive = true; B.openTab(tab); eq("open tab left alone", opened, nil)
    Game.all = all
  end
  -- small films of the menus: every one has a text, two of the same name differ by their folder
  do
    local Scenes = require("scenes"); local n = 0
    for name in pairs(Scenes.DEMOS) do n = n + 1
      local file = name:find("/") and name:gsub("/", "/FMV_") or "Talents/FMV_" .. name
      eq("film " .. name, #Scenes.demo("FileMediaSource /Game/Movies/" .. file .. "." .. file:match("FMV_.*")) > 30, true) end
    eq("films", n, 99); eq("unknown film", Scenes.demo("X /Game/Movies/Talents/FMV_Nothing.FMV_Nothing"), "")
    eq("same name", Scenes.demo("X /Game/Movies/Tutorials/FMV_Stupefy.FMV_Stupefy") ~= Scenes.demo("X /Game/Movies/SpellPreviews/FMV_Stupefy.FMV_Stupefy"), true)
  end
  -- chess room: warned once, cracks under the player, a neighbour that breaks
  local under = put("BP_ChessTileWhite_C", 0, 0, { Risk = 0, Broken = false }); under.z = -108
  local beside = put("BP_ChessTileWhite_C", 220, 0, { Risk = 0.0, Broken = false }); beside.z = -108
  played = {}; Rooms.poll(); eq("tiles told", take(), "!" .. Loc.get("TILES")); eq("quiet tile", #played, 0)
  under.Risk = 0.5; Rooms.poll(); eq("tile cracks", played[1], "crack"); eq("told once", take(), "")
  under.Risk = 0; beside.Broken = true; played = {}; Rooms.poll(); eq("neighbour breaks", table.concat(played, " "), "broken"); played = {}; Rooms.poll(); eq("breaks once", #played, 0)
  actors.BP_ChessTileWhite_C = nil; Rooms.poll()
  do  -- a trail of footprints: one at a time, the next after the player has come by
    local one, two = put("BP_GhostFootPrint_C", 100, 0), put("BP_GhostFootPrint_C", 600, 0)
    one.bHidden, two.bHidden = false, false
    local all = {}; for _, t in ipairs(Parts.all()) do if t.part.name == "N_PRINTS" then all[#all + 1] = t.actor end end
    eq("one print", #all, 1); eq("the next print", all[1], two)
    actors.BP_GhostFootPrint_C = nil
  end
  -- Summoner's Court: nothing before the ball rolls, then the fields in order, and where it stopped
  do
    local Court = require("court")
    local m = put("BP_CrokinoleMangager_C", 0, 0); function m:GetActorRightVector() return { X = 0, Y = 1, Z = 0 } end
    local mine = put("BP_CrokinoleBall_C", 0, 0, { Active = true, isred = false, ActiveOpponentBall = false, Fell = false })
    local red = put("BP_CrokinoleBall_C", 100, 0, { Active = false, isred = true, ActiveOpponentBall = false, Fell = false })
    played = {}; take(); Court.tick(); Court.tick(); eq("ball at rest", #played, 0)
    mine.y = 300; Court.tick(); Court.tick(); eq("ten", take(), "!10"); eq("rolls", played[1], "tick")
    mine.y = 1200; Court.tick(); eq("thirty", take(), "!30")
    mine.y = 1550; Court.tick(); eq("fifty", take(), "!50")
    mine.Active = false; Court.tick(); eq("stopped", take(), Loc.get("BALL_DONE", 50))
    mine.Active = true; Court.tick(); Court.tick(); eq("played ball stays quiet", take(), "")
    red.ActiveOpponentBall = true; red.y = 1300; Court.tick(); Court.tick(); eq("theirs", take(), "!30")
    red.Fell = true; Court.tick(); eq("theirs fell", take(), Loc.get("BALL_THEIRS_FELL"))
    actors.BP_CrokinoleMangager_C, actors.BP_CrokinoleBall_C = nil, nil; Court.tick()
  end
  -- Field guide held by a tutorial: said when a tab does nothing, silent when the page did change
  do
    local Tutorial = require("tutorial")
    local first, later = Game.first, Game.later
    local tut = W("Box", { TutorialName = "Challenges", TutorialStep = 3 }); function tut:IsInViewport() return true end
    function tut:GatherMenuReaderStrings() return { "Choisissez Défis" } end
    local system = W("System", { CurrentTutorialScreen = tut }); function system:IsTutorialActiveOrAboutToBe() return false end
    Game.first = function() return W("UIManager", { TutorialSystem = system }) end
    local guide = W("Guide", { LockedToPage = true, CurrentTabIndex = 0 }); function guide:IsInViewport() return true end
    local run; Game.later = function(_, _, f) run = f end
    Tutorial.tried(guide, 58); run(); eq("page held", take(), "!" .. Loc.get("PAGE_LOCKED") .. ", Choisissez Défis")
    Tutorial.tried(guide, 58); guide.CurrentTabIndex = 1; run(); eq("page changed", take(), "")
    guide.LockedToPage = false; Tutorial.tried(guide, 1); run(); eq("free", take(), "")
    run = nil; Tutorial.tried(guide, 5); eq("another key", run, nil)
    Game.first, Game.later = first, later
  end
  -- events of the world: named once, again after going away; the maze
  local Events, Config = require("events"), require("config"); Events.describe = Guide.describe
  local moths = { W("B", { bHidden = true }), W("B") }
  for i, b in ipairs(moths) do function b:K2_GetActorLocation() return { X = 0, Y = i * 1000, Z = 0 } end end
  local party = put("BP_WE_DeathdayParty_C", 2000, 0); local help = put("BP_WE_CharitableContribution_C", 1000, 0, { EventFinished = true })
  played = {}; Events.poll(); eq("event", take(), Loc.get("W_PARTY") .. ", à 12 heures, 20 mètres"); eq("event sound", played[1], "place"); Events.poll(); eq("event once", take(), "")
  party.x = 20000; Events.poll(); eq("far event", take(), ""); party.x = 2000; Events.poll(); eq("event again", take():find(Loc.get("W_PARTY"), 1, true) ~= nil, true)
  party.bHidden = true; put("BP_WE_FollowButterfliesNative_C", 90000, 0, { Butterflies = list(moths) })
  eq("butterflies move", Events.all()[1].position().Y, 2000); Events.poll(); take()
  local hedge, turned = put("BP_WE_WNAT_MazeLayout_C", 500, 0, { bMazeRaised = false }), 0; Events.rerouted = function() turned = turned + 1 end
  Events.poll(); eq("maze asleep", take(), ""); hedge.bMazeRaised = true; Events.poll(); eq("maze", take(), Loc.get("MAZE_UP")); eq("new way", turned, 1)
  hedge.bMazeRaised = false; Events.poll(); eq("maze over", take(), Loc.get("MAZE_DOWN"))
  for _, c in ipairs({ "BP_WE_DeathdayParty_C", "BP_WE_CharitableContribution_C", "BP_WE_FollowButterfliesNative_C", "BP_WE_WNAT_MazeLayout_C" }) do actors[c] = nil end
  -- what the map counts in a region
  local shown, later = {}, Game.later; Game.later = function(_, _, f, ...) f(...) end; Game.hook = function(_, f) shown.f = f end; Events.init()
  local text = Game.widgetText; Game.widgetText = function(w) return w or "" end
  local info = W("UI_BP_RegionInfo_C", { HeaderText = "Nord de la forêt" }); function info:GatherMenuReaderStrings() return { "Nord de la forêt", "Pages, 3 / 12" } end
  local land = W("UI_BP_OverlandMapScreen_C", { RegionInfoPopup = info }); Game.first = function(c) return c == "UI_BP_OverlandMapScreen_C" and land or nil end
  shown.f({ get = function() return info end }); eq("region", take(), "Nord de la forêt, Pages, 3 / 12"); shown.f({ get = function() return info end }); eq("region once", take(), "")
  eq("where am I", Events.region("Nord de la forêt"), Loc.get("REGION_SEEN", "Pages, 3 / 12")); eq("region not opened", Events.region("Sud"), "")
  Game.later, Game.widgetText = later, text
  -- silent films
  local reel = W("Bink", { url = "Movies/CIN_OWL.bk2", on = true }); function reel:IsPlaying() return self.on end; function reel:GetUrl() return self.url end
  StaticFindObject = function() return reel end; local Scenes = require("scenes")
  function reel:IsPaused() return self.paused end
  Scenes.film(100); eq("film starts", take(), ""); Scenes.film(101.5); eq("film", take(), Loc.get("FILM_OWL_1")); Scenes.film(102); eq("film once", take(), "")
  reel.on, reel.paused = false, true; Scenes.film(103); reel.on = true; Scenes.film(200); eq("pause keeps the place", take(), ""); Scenes.film(220); eq("film goes on", take(), Loc.get("FILM_OWL_2"))
  reel.on, reel.paused = false, false; Scenes.film(221); reel.on = true; Scenes.film(300); Scenes.film(301); eq("seen again", take(), Loc.get("FILM_OWL_1"))
  for id, lines in pairs(Scenes.FILMS) do
    local before = -1
    for _, l in ipairs(lines) do eq(id .. " in order", l[1] > before, true); before = l[1]; eq(l[2], Loc.get(l[2]) ~= l[2], true) end
  end
  reel.url = "Movies/CIN_CREDITS.bk2"; Scenes.film(400); eq("film with words", take(), ""); StaticFindObject = function() return nil end
  -- quests and places
  local focus
  local quest = { MissionID = "M1", MissionTitle = "Chez Ollivander", IsComplete = false }
  local missions = W("MissionManager"); function missions:GetMissionLogDataBP() return list({ quest, { MissionID = "M2", MissionTitle = "Finie", IsComplete = true } }) end
  function missions:GetMissionBeaconWorldLocationBP(_, out) out.WorldLocation = { X = 0, Y = 1000, Z = 0 } return true end
  function missions:IsFocusMissionBP(id) return focus == id end; function missions:SetMissionLogFocusMissionBP(id) focus = id end
  Game.manager = function(c) return c == "MissionManager" and missions or nil end
  local q = Places.quests(); eq("quests", #q, 1); eq("quest", q[1].label, "Chez Ollivander, à 3 heures, 10 mètres")
  q[1].run(); eq("tracked", focus, "M1"); take(); eq("says tracked", Places.quests()[1].label:find(Loc.get("TRACKED"), 1, true) ~= nil, true)
  local beacon = W("Beacon", { BeaconState = 0, BeaconLocName = "Nord", BeaconWorldPosition = { X = 2000, Y = 0, Z = 0 } })
  local fog = W("Beacon", { BeaconState = 1, BeaconLocName = "Secret", BeaconWorldPosition = { X = 100, Y = 0, Z = 0 } })
  local maps = W("MapSubSystem", { OverlandTreasureVaultLocationList = list({ beacon, fog }) })
  Game.first = function(c) return c == "MapSubSystem" and maps or nil end
  local places = Places.places(); eq("hidden places stay hidden", #places, 1); eq("place", places[1].label, "Caveau, Nord, à 12 heures, 20 mètres")
  places[1].run(); eq("place chosen", Guide.chosen.name, "Caveau, Nord"); take()
  -- drops, walls, water, being moved
  local Walk, Flight = require("walk"), require("flight")
  local trace, ground, wallAt = Flight.trace, function() return 0 end, nil
  Flight.trace = function(_, a, b)
    if a.X == b.X then local g = ground(a.X); return g > b.Z and (a.Z - g) / 100 or nil end
    return wallAt and b.X >= wallAt and a.Z < wallAt * 100 and 0.5 or nil
  end
  local push, speed = { X = 1, Y = 0, Z = 0 }, { X = 300, Y = 0, Z = 0 }
  function me:GetLastMovementInputVector() return push end; function me:GetVelocity() return speed end
  pos = { X = 0, Y = 0, Z = 88 }; actors = {}
  -- a long fall is not "put back"; coming back up is
  local falls = true; local move = me.CharacterMovement; me.CharacterMovement = W("Movement"); function me.CharacterMovement:IsFalling() return falls end
  Walk.tick(); take(); for i = 1, 4 do pos = { X = 0, Y = 0, Z = 88 - i * 900 } Walk.tick() end; eq("falling is silent", take():find(Loc.get("FELL_BACK"), 1, true), nil)
  pos = { X = 0, Y = 0, Z = 88 }; falls = false; Walk.tick(); eq("put back", take():find(Loc.get("FELL_BACK"), 1, true) ~= nil, true); me.CharacterMovement = move
  Walk.tick(); played = {}; Walk.tick(); eq("flat ground", #played, 0); eq("nothing said", take(), "")
  ground = function(x) return x > 50 and -900 or 0 end; Walk.tick(); eq("drop sound", played[1], "edge"); eq("drop", take(), "!" .. Loc.get("DROP", 9))
  ground = function(x) return x > 50 and -9000 or 0 end; Walk.tick(); Walk.tick(); now = now + 10; Walk.tick(); take()
  ground = function() return -99999 end; played = {}; Walk.tick(); eq("no measure, no warning", #played, 0)
  ground = function() return 0 end; speed = { X = 0, Y = 0, Z = 0 }; wallAt = 30; played = {}; Walk.tick(); Walk.tick(); eq("wall", played[1], "wall"); wallAt = nil; take()
  me.BehaviorComp_Primary = W("Comp", { LeafNodeTag = { TagName = "Biped.Swim.Swimming" } }); Walk.tick(); eq("water", take(), Loc.get("SWIMMING")); eq("state", Walk.state(), Loc.get("SWIMMING"))
  me.BehaviorComp_Primary = nil; Walk.tick(); take()
  pos = { X = 5000, Y = 0, Z = 88 }; Walk.tick(); eq("moved", take(), Loc.get("MOVED"))
  Flight.trace = trace
  -- the guide: arrives at a thing, stays with somebody who walks
  local goal = { X = 6000, Y = 0, Z = 88 }
  Guide.choose({ kind = "item", name = "Coffre", position = function() return goal end })
  Guide.on = true; played = {}; Guide.tick(false); eq("guide sounds", played[1], "guide"); pos = { X = 5950, Y = 0, Z = 88 }; Guide.tick(false); eq("arrived", Guide.on, false); take()
  Guide.on = true; pos = { X = 0, Y = 0, Z = 88 }; for i = 1, 6 do goal = { X = 6000 + i * 50, Y = 0, Z = 88 } Guide.tick(false) end
  pos = goal; Guide.tick(false); eq("stays with a walker", Guide.on, true); eq("says it once", take(), Loc.get("GUIDE_FOLLOW")); Guide.tick(false); eq("then silent", take(), ""); Guide.on, Guide.chosen = false, nil
  -- "Follow Professor Fig" over a ledge: starts by itself, follows his steps, names the ledge, stays on, warns
  do
    local fm, fg, ff, fi, ft = Game.manager, Game.first, Game.gameText, Game.isA, Game.default
    pos = { X = 0, Y = 0, Z = 88 }; actors = {}
    local fig = put("NPC_Character", 200, 0); fig.z = 88
    local nav = W("Nav", { MissionBeaconHandle = 7 })
    function nav:HasDestinationLocation() return true end; function nav:GetPathDestinationLocation() return fig:K2_GetActorLocation() end
    local mark = W("Beacon", { BeaconName = "EleazarFig", DynamicBeaconObject = { Get = function() return fig end } })
    local bm = W("BM"); function bm:GetBeaconByHandleBP(h) return h == 7 and mark or nil end
    Game.manager = function(c) return c == "BeaconManager" and bm or nil end; Game.first = function(c) return c == "PathNavigationManager" and nav or nil end
    Game.isA = function(o, c) return o == fig and c:find("NPC_Character", 1, true) ~= nil end
    Game.gameText = function(k) return k == "EleazarFig" and "Professeur Fig" or ff(k) end
    Guide.on, Guide.declined = false, nil; Guide.choose(nil); Guide.poll(); take(); eq("waits until he walks", Guide.on, false)
    for x = 300, 600, 100 do fig.x = x Guide.poll() end
    eq("starts by itself", Guide.on, true); eq("says whom", take(), Loc.get("FOLLOW_START", "Professeur Fig"))
    fig.x, fig.z = 650, -112; Guide.poll()
    for y = 100, 3000, 100 do fig.y = y Guide.poll() end
    eq("warns when far", take():find(Loc.get("FOLLOW_FAR", "Professeur Fig", 12), 1, true) ~= nil, true)
    pos = { X = 400, Y = 0, Z = 88 }; played = {}; Guide.tick(false)
    eq("ledge", take(), Loc.get("ROUTE_LEDGE", 2, 2)); eq("sound of the way", played[1], "guide")
    local item = Scan.build(pos)[1]; eq("quest first", item.name, Loc.get("GOAL", "Professeur Fig")); Guide.choose(item); eq("the quest itself", Guide.chosen, nil)
    -- he is beside the ledge to the left (Y), but the way goes on ahead
    local turned; local lib = W("Cam"); function lib:ForceSetPlayerCameraArmRotation(_, n, r) turned = r.Yaw end
    Game.default = function(c, m) return c == "CameraStackStatics" and m == "CameraStack" and lib or nil end
    local fw = Game.where; Game.where = function() return pos, 0, { SetControlRotation = function() end } end
    Guide.face(); eq("turns to his steps, not through the wall", turned and turned < 60, true); take(); Game.where = fw
    pos = { X = 650, Y = 2900, Z = -112 }; Guide.tick(false); eq("stays on beside him", Guide.on, true); take()
    Guide.toggle(); eq("off", Guide.on, false); take(); fig.y = 4000; Guide.poll(); fig.y = 4200; Guide.poll(); eq("stays off when switched off", Guide.on, false); take()
    -- no trail: the way over the ground
    local ways = W("NavSys"); function ways:FindPathToLocationSynchronously(_, f, t) return W("Way", { PathPoints = list({ f, { X = 0, Y = -900, Z = 8 }, { X = 900, Y = -900, Z = 8 }, t }) }) end
    Game.default = function(c, m) return m == "NavigationSystem" and ways or nil end; pos = { X = 0, Y = 0, Z = 88 }; now = now + 100
    Guide.choose({ kind = "item", name = "Coffre", position = function() return { X = 3000, Y = 0, Z = 88 } end }); Guide.on = true; Guide.tick(false)
    eq("way over the ground", Guide.path and #Guide.path, 4); eq("at body height", Guide.path and Guide.path[2].Z, 88); Guide.on = false; Guide.choose(nil); take()
    Guide.toggle(); Guide.toggle(); take()
    Game.manager, Game.first, Game.gameText, Game.isA, Game.default = fm, fg, ff, fi, ft; actors = {}; Guide.poll(); Guide.on, Guide.declined = false, nil; take()
    -- outside the area of the quest: back to where the player came from; a step without a marker
    local Hud, quest = require("hud"), nil; quest = Hud.quest
    Guide.last = nil
    for x = 0, 1500, 300 do pos = { X = x, Y = 0, Z = 88 } Guide.poll() end
    take(); eq("way back", Hud.wayBack():find("6 heures", 1, true) ~= nil, true); played = {}; Guide.tick(false); eq("sound back", played[1], "guide"); eq("on", Guide.on, true)
    Hud.returned(); eq("off again", Guide.on, false); eq("no way back left", Guide.back, nil)
    Hud.quest = function() return "Trouver le nid" end; Guide.toggle(); eq("no marker", take(), "!" .. Loc.get("NO_MARKER")); Guide.readObjective(); eq("objective without marker", take(), "!Trouver le nid, " .. Loc.get("NO_MARKER"))
    -- a trace of magic is the goal: no marker of the game, an old one far away
    local World, gt, of = require("world"), Game.gameText, nil; of = World.of
    local spot = W("BP_AncientMagicHotSpot_C", { x = 2500, y = 0, z = 0 }); local at = Game.position
    Game.position = function(a) if a == spot then return { X = 2500, Y = 0, Z = 0 } end return at(a) end
    World.of = function(n) return n == "BP_AncientMagicHotSpot_C" and { spot } or of(n) end
    Game.gameText = function(k) return k == "INT_01_CP3_Intro_Task11" and "Interagir avec la magie" or gt(k) end
    pos = { X = 0, Y = 0, Z = 88 }; eq("no trace for other steps", Guide.objective(pos), nil)
    Hud.quest = function() return "La route vers Poudlard, Interagir avec la magie" end
    local goal = Guide.objective(pos); eq("trace of magic", goal and math.floor(goal.distance), 25); eq("no person", goal and goal.kind, "place")
    Guide.toggle(); eq("leads to the trace", Guide.on, true); Guide.toggle(); take()
    -- first quest: a marker kilometres away is an old one
    local first, far = Game.first, 323100; local nav = W("PathNavigationManager")
    function nav:HasDestinationLocation() return true end; function nav:GetPathDestinationLocation() return { X = far, Y = 0, Z = 0 } end
    Game.first = function(n) return n == "PathNavigationManager" and nav or first(n) end
    Hud.quest = function() return "La route vers Poudlard, Lancer Revelio" end
    Game.gameText = function(k) return k == "INTRO_ThePathtoHogwarts_QuestTitle" and "La route vers Poudlard" or gt(k) end
    eq("old marker", Guide.objective(pos), nil); far = 5000; eq("near marker", Guide.objective(pos) ~= nil, true); Game.first = first
    -- the countdown leads back to the person of the step before
    Guide.last = { actor = spot, name = "Professeur Fig", at = os.clock() }
    eq("back to the person", Hud.wayBack():find("Professeur Fig", 1, true) ~= nil, true); eq("goes there", Guide.back.X, 2500); Hud.returned(); eq("then off", Guide.on, false); Guide.last = nil
    World.of, Game.gameText, Game.position = of, gt, at; take()
    Hud.quest = quest; pos = { X = 0, Y = 0, Z = 88 }
    local Things = require("things")
    eq("pot", Things.decor(W("BP_Int_BCProps_Pot_001_W_C")), "T_POT"); eq("cairn is no decor", Things.decor(W("BP_Int_Cairn_Vessel_C")), nil); eq("chest is no decor", Things.decor(W("BP_Chest_C")), nil)
  end
  -- drawing a spell: shape, each direction, the key, the end
  local drawn = {}; Game.hook = function(p, f) drawn[p:match("[^:]*$")] = f end; P.init()
  local spark = W("Spark", { NormalizedPerformanceSpeed = 1, IsRunning = true, at = 0 }); function spark:GetTotalDistanceAsPercent() return self.at end
  local board = W("UI_BP_SpellMiniGame_C", { SpellName = "Lumos", PlayerSparkBP = spark, live = false }); function board:GetIsMiniGameActive() return self.live end
  function board:GetIsInInputWindow() return self.window == true end
  local ctx = { get = function() return board end }
  drawn.AddInputButton(ctx, { get = function() return "F" end }); drawn.OnMinigameFullyLoaded(ctx); eq("shape told", take():find(Loc.get("P_SPELL"), 1, true) ~= nil, true)
  local steps = P.shape("Lumos"); board.live = true; P.tick(); eq("first direction", take(), "!" .. steps[1].words)
  if steps[2] then spark.at = steps[2].start; P.tick(); eq("second direction", take(), "!" .. steps[2].words) end
  board.window = true; played = {}; P.tick(); eq("bell", played[1], "parry"); eq("key", take(), "!InputAction_F"); drawn.OnMinigameSuccess(ctx); eq("drawing over", P.active, nil)
  -- the screen was there before the hooks: the first message of the game starts it all; arrows lead the pointer ahead of the spark
  board.addr = board.addr + 7000; board.live = false; board.Buttons = { W("Button", { ButtonKey = W("T") }), W("Button", { ButtonKey = W("T") }) }
  drawn.OnPreDrawComplete(ctx); eq("late start", P.drawing(), true); eq("shape told late", take():find(steps[1].words, 1, true) ~= nil, true)
  local arrows, nudge, sent, cone = Speech.arrows, Speech.nudge, nil, nil
  spark["Update Cone"] = function(_, v) cone = v end
  board.live, board.PlayerSparkScreenPosition, board.MousePosition = true, { X = 100, Y = 500 }, { X = 100, Y = 500 }
  Speech.arrows = function() return 0, -1 end; Speech.nudge = function(x, y) sent = { x, y } end
  P.steer(); eq("mouse up", sent[1] == 0 and sent[2] < 0, true); eq("cone up", cone.X == 0 and cone.Y == -1, true)
  Speech.arrows = function() return 0, 0 end; sent = nil; P.steer(); eq("direction stays", sent[2] < 0, true)
  board.live = false; sent = nil; P.steer(); eq("a new try starts without", sent, nil)
  Speech.arrows, Speech.nudge = arrows, nudge; drawn.OnMinigameSuccess(ctx)
  -- rescuing a beast: ready, gate, too far, done
  local rescue = {}; Game.hook = function(p, f) rescue[p:match("[^:]*$")] = f end; local Care = require("care"); Care.init()
  local sack = W("CaptureDevice", { CurrentDistance = 500 }); function sack:GetNumGatesPassed() return 1 end; function sack:GetTotalNumGates() return 3 end
  function sack:GetMaxCapturingDistance() return 1000 end; function sack:GetTargetActor() return nil end
  local ring = { get = function() return W("UI_BP_CapturingWidget_C", { CaptureDevice = sack }) end }
  played = {}; rescue.OnButtonPressBecomeAvailable(ring); eq("press now", played[1], "parry"); eq("key told once", take(), "!F")
  rescue.OnCompleteIntermediateGate(ring); eq("gate", take(), "1 sur 3"); sack.CurrentDistance = 950; played = {}; Care.poll(); eq("nearly lost", played[1], "alert")
  rescue.OnCaptureStateChanged(ring, nil, { get = function() return 4 end }); played = {}; Care.poll(); eq("rescued", #played, 0); take()
  -- every spell of the drawing game
  local shapes = require("shapes"); local n = 0
  for name in pairs(shapes) do n = n + 1; local s = P.shape(name); eq("shape " .. name, #s > 0 and s[1].start < 0.05, true)
    for _, part in ipairs(s) do eq(name .. " words", part.words ~= "", true) end end
  eq("spells to draw", n, 29)
  Game.where, Game.player, Game.manager, Game.first, Game.gameText, Game.default, World.of, World.now, FName, os.clock, FindAllOf, Game.valid, StaticFindObject, Game.hook = table.unpack(save, 1, 14)
end

-- Controller: names of buttons, and texts for the hand that is used.
do
  local old = Loc.gameText
  Loc.gameText = function(k) return ({ Win_buttonA_Pronunciation = "A", Win_Dpad_Up_Pronunciation = "BMD haut", Win_LStick_Up_Pronunciation = "Stick gauche haut" })[k] end
  eq("pad image", Text.clean('Maintenez <img src="Win_buttonA"/>', Loc.keyName), "Maintenez A")
  eq("pad stick", Loc.keyName("X1_LStick_Up"), "Stick gauche haut")
  eq("keyboard text", Loc.get("FOLLOW_START", "Fig"):find("F7", 1, true) ~= nil, true)
  Loc.pad = true
  local s = Loc.get("FOLLOW_START", "Fig")
  eq("pad text", s:find("F7", 1, true) == nil and s:find("BMD haut", 1, true) ~= nil and s:find("Fig", 1, true) ~= nil, true)
  eq("own pad text", Loc.get("CONFIRM"), Loc.get("CONFIRM_PAD"))
  Loc.pad = false; Loc.gameText = old
  -- No text for a controller may name a key of the keyboard.
  for l, t in pairs(Loc.tables) do for k, v in pairs(t) do if k:find("_PAD$") then eq(l .. " " .. k, v:find("F%d") == nil and v:find("Enter") == nil and v:find("Page") == nil, true) end end end
end

-- Keys: unique, known actions, none used by the game during play.
local seen, used = {}, { F1 = 1, F2 = 1, F3 = 1, F4 = 1, F10 = 1, F11 = 1, F12 = 1, HOME = 1, END = 1, INS = 1 }
for _, k in ipairs(require("keys")) do local id = k.pad and "pad " .. k.pad or (k.alt and "alt " or "") .. k.key eq("key " .. id, seen[id] == nil and used[k.key] == nil, true) seen[id] = true end
real_print(string.format("%d checks, %d failed", n, failed))
os.exit(failed == 0 and 0 or 1)
