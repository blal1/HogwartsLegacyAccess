# Dev helper: sends scan-code keys to the game, only while its window is in the foreground. Prints new mod log lines.
param([string[]]$Keys, [int]$WaitMs = 1500, [string]$Pattern = 'HLDev|HLA|rror', [int]$HoldMs = 80)
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class GK {
 [StructLayout(LayoutKind.Sequential)] struct KI { public ushort vk, scan; public uint flags, time; public IntPtr extra; }
 [StructLayout(LayoutKind.Explicit, Size=40)] struct IN { [FieldOffset(0)] public uint type; [FieldOffset(8)] public KI ki; }
 [DllImport("user32.dll")] static extern uint SendInput(uint n, IN[] i, int s);
 [DllImport("user32.dll")] static extern uint MapVirtualKey(uint c, uint t);
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
 public static void Key(ushort vk, bool up) { bool ext = vk>=0x21 && vk<=0x2E;
  var i=new IN[1]; i[0].type=1; i[0].ki.vk=vk; i[0].ki.scan=(ushort)MapVirtualKey(vk,0); i[0].ki.flags=(uint)((ext?1:0)|(up?2:0)); SendInput(1,i,Marshal.SizeOf(typeof(IN))); }
}
"@
$log='D:\SteamLibrary\steamapps\common\Hogwarts Legacy\Phoenix\Binaries\Win64\ue4ss\UE4SS.log'
$g=Get-Process HogwartsLegacy -ErrorAction SilentlyContinue | Where-Object {$_.MainWindowHandle -ne 0} | Select-Object -First 1
if(-not $g){'game not running'; exit 1}
$Keys=@($Keys | ForEach-Object { $_ -split "," })
$before=@(Get-Content $log).Count
if([GK]::GetForegroundWindow() -ne $g.MainWindowHandle){ "game not in foreground: bring it there first"; exit 1 }
foreach($k in $Keys){
  if([GK]::GetForegroundWindow() -ne $g.MainWindowHandle){"game not in foreground, stopped before $k"; break}
  $parts=$k.Split('+') | ForEach-Object { [uint16][System.Windows.Forms.Keys]$_ }
  foreach($p in $parts){[GK]::Key($p,$false)}; Start-Sleep -Milliseconds $HoldMs
  foreach($p in $parts){[GK]::Key($p,$true)}; "--- sent $k"; Start-Sleep -Milliseconds $WaitMs
}
Get-Content $log -Encoding UTF8 | Select-Object -Skip $before | Where-Object {$_ -match $Pattern} | ForEach-Object { $_ -replace '^\[\S+ (\S+?)\.\d+\] \[Lua\] ','$1 ' }



