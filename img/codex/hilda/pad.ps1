# check helper: 61x61 -> 64x64 canvas (offset 1,3) so the face check can read it
param($In,$Out)
Add-Type -AssemblyName System.Drawing
$a=[Drawing.Bitmap]::new((Resolve-Path $In).Path); $c=[Drawing.Bitmap]::new(64,64)
for($y=0;$y -lt $a.Height;$y++){ for($x=0;$x -lt $a.Width;$x++){ $c.SetPixel($x+1,$y+3,$a.GetPixel($x,$y)) } }
$c.Save((Join-Path (Get-Location) $Out))
