-- Words for the pictures of the character creator and the hair salon. The game has no text for them, only icon names.
-- Written from the icons themselves (dev console, contact sheets). Colours are approximate. Left and right: the character's own.
local Loc, Game, Text = require("loc"), require("game"), require("text")
local M = {}

local BODY = {
  Female = { "LIGHT RED BUN", "LIGHT FAIR SHORT BACK", "LIGHT FAIR MID WAVY", "DARK BLACK COILY VOLUME", "DARK BLACK SHORT BACK",
    "DARK BLACK COILY HEADBAND", "LIGHT BROWN MID WAVY SIDEPART", "TAN BROWN BUN STRANDS", "LIGHT BROWN BUN WAVY", "TAN BLACK LONG WAVY",
    "LIGHT BLACK MID STRAIGHT", "LIGHT BLACK LONG STRAIGHT BACK", "TAN BROWN BUN CURLY", "TAN BLACK TOPBUN", "TAN BLACK SHORT SIDEPART" },
  Male = { "LIGHT BROWN SHORT STRAIGHT SIDEPART", "LIGHT FAIR SHORT STRAIGHT PART", "LIGHT BROWN SHORT CURLY FRECKLES", "DARK BLACK MID COILY",
    "BROWNSKIN BLACK SHORT CURLY SIDES", "BROWNSKIN BLACK VSHORT COILY SIDES", "TAN BLACK SHORT STRAIGHT FRINGE", "TAN BROWN MID WAVY",
    "TAN BLACK MID STRAIGHT BACK", "TAN BROWN SHORT MESSY FRINGE", "TAN BLACK SHORT BACK SIDES", "TAN BLACK SHORT STRAIGHT BACK",
    "BROWNSKIN BLACK MID CURLY", "TAN BROWN BUN STRANDS", "TAN BLACK SHORT WAVY" },
}
local HAIR = { "SHORT STRAIGHT SIDEPART", "SHORT STRAIGHT PART STRANDS", "SHORT WAVY SIDEPART", "MID COILY", "SHORT COILY SIDES",
  "VSHORT COILY SIDES", "SHORT STRAIGHT BACK", "MID CURLY SIDEPART", "MID STRAIGHT BACK", "SHORT MESSY FRINGE",
  "SHORT MESSY BACK SIDES", "SHORT WAVY BACK", "MID CURLY BACK", "SHORT STRAIGHT SIDEPART BACK", "SHORT WAVY MESSY",
  "BUN STRAIGHT SIDEPART STRANDS", "BUN STRAIGHT PART", "BUN WAVY PART", "LONG COILY VOLUME", "SHORT COILY",
  "COILY HEADBAND", "LONG CURLY PART", "BUN WAVY SIDEPART STRANDS", "SHORT CURLY BACK", "LONG STRAIGHT PART",
  "BUN WAVY BACK VOLUME", "MID STRAIGHT PART", "TAIL WAVY SIDEPART", "BUN STRAIGHT PART STRANDS", "BUN CURLY SIDEPART",
  "TAIL WAVY SIDEPART STRANDS", "MID STRAIGHT SIDEPART", "BUN WAVY FRINGE", "TOPBUN STRAIGHT FRINGE", "BUN STRAIGHT FRINGE",
  "TOPBUN STRAIGHT BACK", "LONG WAVY PART FRINGE", "LONG WAVY FRINGE", "MID WAVY FRINGE", "MID WAVY SIDEPART",
  "VSHORT STRAIGHT SIDES", "VSHORT COILY", "SHORT CURLY VOLUME", "SHORT STRAIGHT MESSY FRINGE", "SHORT CURLY FRINGE",
  "SHORT COILY SIDES VOLUME", "BRAIDS SHORT", "BRAIDS TAIL", "BRAIDS BUN", "LOCS MID", "TAIL STRAIGHT PART STRANDS", "SHAVED" }
local BROWS = { "THIN ARCHED", "ARCHED", "THICK ARCHED", "THIN ANGLED", "ANGLED", "ARCHED ANGLED", "THICK ANGLED", "THIN ANGLED",
  "ARCHED FLAT", "FLAT", "THICK FLAT", "THIN FLAT", "THIN ARCHED", "ARCHED", "THICK ARCHED", "THIN ARCHED", "THIN SLIT",
  "ARCHED SLIT", "MONOBROW", "NOBROW" }
local MARKS = { a = "NOMARK", b = "SWIRL CHEEK_L", c = "SCAR NOSE", d = "CLAWS FOREHEAD", e = "CLAWS JAW_R", f = "SWIRL CHEEK_R",
  g = "BRANCH CHEEK_L", h = "CLAWS NOSE", i = "CLAWS CHEEK_R", j = "SCAR CHEEK_R", k = "BRANCH FOREHEAD", l = "SCAR EYE_R", m = "SCAR EYE_L" }

local function words(list, first)
  local out = { first }
  for w in list:gmatch("%S+") do out[#out + 1] = Loc.get("A_" .. w) end
  return Text.join(out)
end

-- Description for an icon name such as BodyFemale001, HairMale023 or MarkingMale002c; "" when unknown.
function M.describe(icon)
  local kind, sex, n, letter = icon:match("^(%a-)(Female)(%d+)(%a?)$")
  if not kind then kind, sex, n, letter = icon:match("^(%a-)(Male)(%d+)(%a?)$") end
  n = tonumber(n)
  if kind == "Body" and BODY[sex][n] then return words(BODY[sex][n], Loc.get(sex == "Female" and "A_FEMALE" or "A_MALE")) end
  if kind == "Hair" and HAIR[n] then return words(HAIR[n]) end
  if kind == "Eyebrow" and BROWS[n] then return words(BROWS[n], (Game.gameText("Menu_Eyebrows") or "") .. " " .. n) end
  if kind == "Face" then return Loc.get("A_FACE", n) end
  if kind == "Marking" and MARKS[letter] then return words(MARKS[letter]) end
  local glasses = icon:match("^GA_Face_0*(%d+)")
  if glasses then return (Game.gameText("Menu_Glasses") or "") .. " " .. glasses end
  return Game.gameText(icon) or ""
end

-- Icon name of a picture button, or "".
function M.iconOf(owner)
  local out = {}
  Game.try(function() owner:I_GetIconName(out) end)
  return out.IconName and Game.str(out.IconName) or ""
end

M.lists = { HAIR = HAIR, Female = BODY.Female, Male = BODY.Male, MARKS = MARKS, BROWS = BROWS }
return M
