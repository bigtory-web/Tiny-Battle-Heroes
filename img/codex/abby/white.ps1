# eye white width variants on abby3_h3.png. -W 2 or 3 (columns of white per eye). Left eye rows 37-39, right eye mirrored 1 row higher.
param([int]$W=2,[int]$IrisW=2)
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new("$PSScriptRoot\abby3_h3.png"); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$ink=$b.GetPixel(33,36); $skin=$b.GetPixel(35,38); $lid=$b.GetPixel(31,37); $white=$b.GetPixel(31,38); $mid=$b.GetPixel(32,38); $lt=$b.GetPixel(32,39)
$n=$W+$IrisW
# clear old eyes to skin
foreach($y in 37..39){ foreach($x in 30..35){ $b.SetPixel($x,$y,$skin) } }
foreach($y in 36..39){ foreach($x in 35..39){ if($y -ge 37 -or $x -le 36){ $b.SetPixel($x,$y,$skin) } } }
foreach($y in 36,37,38){ foreach($x in 36..39){ $b.SetPixel($x,$y,$skin) } }
function Eye($x0,$y0,$mirror){ # $y0 = lid row; columns x0..x0+n-1; white on the outer side
  for($i=0;$i -lt $n;$i++){ $col = if($mirror){ $x0+$n-1-$i } else { $x0+$i }
    if($i -lt $W){ $b.SetPixel($col,$y0,$(if($i -eq 0){$lid}else{$ink})); $b.SetPixel($col,$y0+1,$white); $b.SetPixel($col,$y0+2,$white) }
    else { $b.SetPixel($col,$y0,$ink); $b.SetPixel($col,$y0+1,$mid); $b.SetPixel($col,$y0+2,$lt) } } }
Eye 30 37 $false
Eye (39-$n+1) 36 $true
$b.Save("$PSScriptRoot\abby3_w$W.png"); $b.Dispose()
