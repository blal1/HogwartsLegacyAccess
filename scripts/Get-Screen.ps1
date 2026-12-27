# Dev helper: saves a half-size screenshot for checking what the mod should have said.
param([string]$Out)
Add-Type -AssemblyName System.Drawing
$i=New-Object System.Drawing.Bitmap 1920,1080; [System.Drawing.Graphics]::FromImage($i).CopyFromScreen(0,0,0,0,$i.Size)
(New-Object System.Drawing.Bitmap $i,960,540).Save($Out)
