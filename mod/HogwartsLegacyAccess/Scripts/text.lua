-- Pure text helpers: no game access, so they run in the offline tests.
local M = {}

-- keyName: function(id) returning the spoken name of a key image such as "Keyboard_Space".
function M.clean(s, keyName)
  s = tostring(s or "")
  s = s:gsub('<img%s+[^>]-"([^"]*)"[^>]*>', function(src) return " " .. keyName((src:gsub("^cbi_", ""))) .. " " end)
  s = s:gsub("<[/%a][^<>]*>", ""):gsub("</>", "")
  s = s:gsub("[\r\n\t]+", " "):gsub("  +", " "):gsub(" ([.,])", "%1")
  return (s:gsub("^ +", ""):gsub(" +$", ""))
end

function M.join(parts)
  local out = {}
  for _, p in ipairs(parts) do
    if p ~= "" and p ~= out[#out] then out[#out + 1] = p end
  end
  local s = ""
  for i, p in ipairs(out) do
    if i > 1 then s = s .. (s:match("[%.!%?:,;…]$") and " " or ", ") end
    s = s .. p
  end
  return s
end

function M.format(template, ...)
  local args = { ... }
  return (template:gsub("{(%d+)}", function(i) return tostring(args[tonumber(i) + 1]) end))
end

-- Angle in degrees from where the camera looks to the target, -180 to 180, positive to the right.
function M.relativeAngle(from, to, yaw)
  local a = math.deg(math.atan(to.Y - from.Y, to.X - from.X)) - yaw
  return (a + 180) % 360 - 180
end

function M.clock(angle)
  local h = math.floor((angle % 360) / 30 + 0.5) % 12
  return h == 0 and 12 or h
end

function M.distance(a, b)
  return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2) / 100
end

-- First path point worth walking to: past the point nearest to the player and at least `ahead` metres away.
function M.nextPoint(path, pos, ahead)
  local best, bestD = nil, math.huge
  for i, p in ipairs(path) do
    local d = M.distance(p, pos)
    if d < bestD then best, bestD = i, d end
  end
  if not best then return nil end
  for i = best, #path do
    if M.distance(path[i], pos) >= ahead then return path[i] end
  end
  return path[#path]
end

-- 1 when on target, 0 when `worst` or more away. Pitch for a "warmer, colder" sound.
function M.closeness(distance, worst) return math.max(0, 1 - math.abs(distance) / worst) end

return M
