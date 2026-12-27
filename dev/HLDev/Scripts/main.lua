-- Development only, never shipped. Runs dev/repl.lua in the game thread each time its first line ("-- run N") changes.
local FILE = "D:/moding/HogwartsLegacyAccess/dev/repl.lua"
function log(s) print("[HLDev] " .. tostring(s) .. "\n") end
function try(n, f) local ok, e = pcall(f); if not ok then log(n .. " ERR " .. tostring(e)) end end
function str(v)
  if type(v) == "string" then return v end
  local ok, s = pcall(function() return v:ToString() end); if ok then return s end
  ok, s = pcall(function() local g = v:get(); return type(g) == "string" and g or g:ToString() end)
  return ok and s or ("<" .. tostring(s) .. ">")
end
OnRead = nil
try("hook", function()
  RegisterHook("/Script/Phoenix.PhoenixUserWidget:ReadMenu", function(ctx, depth, itype)
    if OnRead then try("OnRead", function() OnRead(ctx:get(), depth:get(), itype:get()) end) end
  end)
end)
local last = nil
LoopInGameThreadWithDelay(400, function()
  local f = io.open(FILE, "r"); if not f then return end
  local src = f:read("a"); f:close()
  local tag = src:match("^%-%- run [^\r\n]+")
  if not tag or tag == last then return end
  last = tag; log("== " .. tag)
  local fn, e = load(src, "repl"); if not fn then log("SYNTAX " .. tostring(e)) return end
  try("repl", fn); log("== end")
end)
log("ready")
