# Dev helper: restarts the game (only for test sessions, unsaved progress is lost) and waits for the mods.
param([string]$Until='\] (\[Lua\] )?\[HLDev\] ready')
$l='D:\SteamLibrary\steamapps\common\Hogwarts Legacy\Phoenix\Binaries\Win64\ue4ss\UE4SS.log'
Get-Process HogwartsLegacy -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 9
$t=Get-Date; Start-Process 'steam://rungameid/990080'
while(((Get-Date)-$t).TotalSeconds -lt 60){Start-Sleep 1; if((Get-Item $l).LastWriteTime -gt $t -and (Select-String $l -Pattern $Until -Quiet)){break}}
"{0:n0}s" -f ((Get-Date)-$t).TotalSeconds; Get-Content $l -Encoding UTF8 -Tail 3

