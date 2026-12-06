# Abby hair volume: (4) skin dots inside hair -> hair tone, (3) raise center dome 3 rows. Offsets so frames can reuse it.
param($In,$Out,[int]$Off=0,[int]$OX=0,[int]$OY=0)
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path $In).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$Lc=[Drawing.Color]::FromArgb(255,164,205,184); $Mc=[Drawing.Color]::FromArgb(255,98,149,129); $Kc=[Drawing.Color]::FromArgb(255,47,73,60); $Dc=$b.GetPixel($Off+14+$OX,24+$OY)
function P($x,$y,$c){ $b.SetPixel($Off+$x+$OX,$y+$OY,$c) }
function G($x,$y){ $b.GetPixel($Off+$x+$OX,$y+$OY) }
$stray=@(@(42,28),@(43,28),@(17,31),@(18,31),@(43,31),@(44,31),@(17,33),@(17,34),@(44,33),@(45,33),@(46,34),@(47,34),@(15,35),@(15,36))
foreach($s in $stray){ $n=@{L=0;M=0;K=0}
 foreach($dy in -1..1){foreach($dx in -1..1){ if($dx -or $dy){ $c=G ($s[0]+$dx) ($s[1]+$dy); $k='{0:x2}{1:x2}{2:x2}' -f $c.R,$c.G,$c.B; if($k -eq 'a4cdb8'){$n.L++}elseif($k -eq '629581'){$n.M++}elseif($k -eq '2f493c'){$n.K++}}}}
 $pick= if($n.L -gt $n.M -and $n.L -gt $n.K){$Lc}elseif($n.K -gt $n.M){$Kc}else{$Mc}; P $s[0] $s[1] $pick }
foreach($x in 27..32){ P $x 22 $Dc }
foreach($x in 27..32){ P $x 23 $(if($x -le 29){$Lc}else{$Mc}) }; P 26 23 $Dc; P 33 23 $Dc
foreach($x in 26..33){ P $x 24 $(if($x -le 29){$Lc}elseif($x -eq 33){$Kc}else{$Mc}) }
foreach($x in 26..33){ P $x 25 $(if($x -le 28){$Lc}elseif($x -eq 33){$Kc}else{$Mc}) }
$b.Save((Join-Path (Get-Location) $Out))
