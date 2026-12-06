# widen the skin left of the left eye/brow from 1 cell to -K cells (2 or 3); K=1 is the current art
param([int]$K=2)
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new("$PSScriptRoot\abby3_h3.png"); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$skin=$b.GetPixel(35,38); $ink=$b.GetPixel(33,36)
$add=($K-1)
foreach($i in 1..$add){ $x=30-$i
  foreach($y in 35..39){ $b.SetPixel($x,$y,$skin) }          # forehead/brow/eye rows
  foreach($y in 40,41){ $b.SetPixel($x,$y,$skin) } }          # cheek / jaw
$b.SetPixel(30-$K,35,$ink)                                    # forehead contour
$b.Save("$PSScriptRoot\abby3_l$K.png"); $b.Dispose()
