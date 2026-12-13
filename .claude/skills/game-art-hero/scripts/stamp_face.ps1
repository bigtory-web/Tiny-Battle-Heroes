# Stamp the approved face (eyes, brows, jaw line) onto a 64x64 hero.  Run from the project root.
#   stamp_face.ps1 -Target a.png -Out b.png -LeftEye '31,39' [-Iris '#591e0d,#964c11,#d38721'] [-Frame 0]
# -LeftEye: where the top white pixel of the left-of-picture eye must land.  -Iris: dark,mid,light eye colours (top to bottom row).
# -Frame: frame number (0..7) when Target is a 512x64 animation strip.
# -Style: basic (default), sleepy, sparkle, lashes, brave  (references/face/styles.png shows them left to right).
param([Parameter(Mandatory)][string]$Target, [Parameter(Mandatory)][string]$Out, [Parameter(Mandatory)][string]$LeftEye, [string]$Iris = '', [int]$Frame = 0, [ValidateSet('basic','sleepy','sparkle','lashes','brave')][string]$Style = 'basic')
Add-Type -AssemblyName System.Drawing
$file = if ($Style -eq 'basic') { 'face.png' } else { "face_$Style.png" }
$face = New-Object System.Drawing.Bitmap (Join-Path $PSScriptRoot "..\references\face\$file")
$src = New-Object System.Drawing.Bitmap ([IO.Path]::GetFullPath($Target)); $b = New-Object System.Drawing.Bitmap $src; $src.Dispose()
$lx, $ly = [int[]]($LeftEye -split ',')
$dark = [System.Drawing.ColorTranslator]::FromHtml('#591e0d'); $mid = [System.Drawing.ColorTranslator]::FromHtml('#964c11'); $light = [System.Drawing.ColorTranslator]::FromHtml('#d38721')
$new = if ($Iris) { $Iris -split ',' | ForEach-Object { [System.Drawing.ColorTranslator]::FromHtml($_) } }
function Near($a, $c) { [math]::Abs($a.R - $c.R) + [math]::Abs($a.G - $c.G) + [math]::Abs($a.B - $c.B) -le 6 }
for ($y = 0; $y -lt $face.Height; $y++) { for ($x = 0; $x -lt $face.Width; $x++) {
  $c = $face.GetPixel($x, $y); if (-not $c.A) { continue }
  if ($new) { if (Near $c $dark) { $c = $new[0] } elseif (Near $c $mid) { $c = $new[1] } elseif (Near $c $light) { $c = $new[2] } }
  $b.SetPixel($Frame * 64 + $lx - 2 + $x, $ly - 2 - ($face.Height - 8) + $y, $c) } }   # the left eye's top white is at (2,2) of the bottom 8 rows (brave has one extra row above)
$b.Save([IO.Path]::GetFullPath($Out))
