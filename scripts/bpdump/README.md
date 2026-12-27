# bpdump
Turns the game's packages into readable text: classes, default values, widget trees, data assets, tables and Blueprint code. Uses CUE4Parse (Apache-2.0).

- Build: `dotnet build -c Release scripts/bpdump` (needs .NET 10). Program in `build/bpdump/bin/`.
- Run: `dotnet bpdump.dll "<game>/Phoenix/Content/Paks" "<regex on the package path>" decompiled/blueprints`. Add `--count` to only count.
- `filter.txt`: the filter for everything that holds logic or data (no textures, meshes, sounds, animations, levels). From Git Bash a filter must not start with `/`.
- Files already written are skipped, so a stopped run can go on. Failures: `failed.txt`.

Reading the code: the number is the position, `goto N` jumps to it, `push N` / `pop` = sequence. An event calls `ExecuteUbergraph_X(N)`: read the big function from N.
Native C++ functions (`Class:Function`) have no code here, only their declaration in `decompiled/CXXHeaderDump`.
The output is game data: local only, never published.
