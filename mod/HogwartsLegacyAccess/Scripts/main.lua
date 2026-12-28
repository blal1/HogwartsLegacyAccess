-- Hogwarts Legacy Access: entry point. The mod itself is app.lua; all of it runs in the game's thread.
ExecuteInGameThread(function()
  local ok, err = pcall(require, "app")
  if not ok then print("[HLA] ERROR start: " .. tostring(err) .. "\n") end
end)
