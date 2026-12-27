# Hogwarts Legacy Access

User: blind, NVDA, French. User directs, Claude codes. Output: no tables, lists only. Speak French.
Never take window focus or send keys without the user's agreement: they work in other windows. Test in the background with dev/repl.lua.

- Start by reading `project_status.md`, then `docs/game-api.md`.
- Game: D:\SteamLibrary\steamapps\common\Hogwarts Legacy (UE 4.27, 64-bit, Steam build 26707981, game version 2206568)
- Loader: UE4SS 4.0.0 (EngineVersionOverride 4.27, hot reload off: it hangs). Mod language: Lua 5.4 plus native/bridge.cpp.
- Build: `python scripts/build.py`. Test and deploy: `python scripts/deploy.py` (`--dev` adds the REPL). The game must be closed if DLLs changed.
- Tests: `build/lua.exe Tests/run.lua`, after every change.
- Never guess names: `scripts/find_func.py decompiled/UE4SS_ObjectDump.txt REGEX`, `scripts/show_class.py decompiled/CXXHeaderDump UClass`.
- Speech only through speech.lua. Game calls only inside Game.guard / Game.try. Hooks only through Game.hook. Keys only in keys.lua.
- Every spoken text is a key in Localization/en and fr; the game's own text first.
- Never bypass game logic; no cheats without asking. Never publish `decompiled/`.
- The template (D:\moding\Accessibility-Mod-Template) is Unity/C#; docs 00, 02 to 05 and appendix D give the principles used here.
