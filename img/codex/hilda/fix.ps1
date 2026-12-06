# Hilda (minotaur): hair -> 3 tones, iris from hair tones, pure white eye whites, right eye 1 row up (mirror of left), jaw 1-2-3. Face + hair only; design unchanged.
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "$PSScriptRoot\..\..\p\minotaur.png").Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$ink=$b.GetPixel(30,35); $skin=$b.GetPixel(31,38); $white=[Drawing.Color]::FromArgb(255,253,253,252); $lid=[Drawing.Color]::FromArgb(255,232,228,228)
function Lum($c){ 0.3*$c.R+0.59*$c.G+0.11*$c.B }
# hair pixels of the head (brown-orange, not outline/skin/horn/iris)
$pts=@(); foreach($y in 20..41){ foreach($x in 12..46){ $c=$b.GetPixel($x,$y); if($c.A -gt 200 -and $c.R -ge 120 -and $c.R -le 215 -and $c.G -ge 35 -and $c.G -le 100 -and $c.B -ge 20 -and $c.B -le 70 -and ($c.R-$c.G) -ge 55){ $pts+=,@($x,$y,(Lum $c)) } } }
$ls=$pts|%{$_[2]}|sort; $cen=@($ls[0],$ls[[int]($ls.Count/2)],$ls[$ls.Count-1])
foreach($it in 1..30){ $s=@(0,0,0);$n=@(0,0,0); foreach($p in $pts){ $k=0;$d=1e9; foreach($j in 0..2){ $dd=[Math]::Abs($p[2]-$cen[$j]); if($dd -lt $d){$d=$dd;$k=$j} }; $s[$k]+=$p[2];$n[$k]++ }; foreach($j in 0..2){ if($n[$j]){$cen[$j]=$s[$j]/$n[$j]} } }
$acc=@(@(0,0,0,0),@(0,0,0,0),@(0,0,0,0)); $cls=@{}
foreach($p in $pts){ $k=0;$d=1e9; foreach($j in 0..2){ $dd=[Math]::Abs($p[2]-$cen[$j]); if($dd -lt $d){$d=$dd;$k=$j} }; $cls["$($p[0]),$($p[1])"]=$k; $c=$b.GetPixel($p[0],$p[1]); $acc[$k][0]+=$c.R;$acc[$k][1]+=$c.G;$acc[$k][2]+=$c.B;$acc[$k][3]++ }
$pal=@(); foreach($j in 0..2){ $a=$acc[$j]; $pal+=[Drawing.Color]::FromArgb(255,[int]($a[0]/$a[3]),[int]($a[1]/$a[3]),[int]($a[2]/$a[3])) }
foreach($key in $cls.Keys){ $xy=$key -split ','; $b.SetPixel([int]$xy[0],[int]$xy[1],$pal[$cls[$key]]) }
Write-Output ("hair tones: " + (($pal|%{ '{0:x2}{1:x2}{2:x2}' -f $_.R,$_.G,$_.B }) -join ' ') + "  counts " + (($acc|%{$_[3]}) -join ','))
# iris = 3 clearly different tones of the hair hue: lid ink, mid, light
$mid=[Drawing.Color]::FromArgb(255,196,85,34); $lt=[Drawing.Color]::FromArgb(255,242,168,106)
# left eye x27-29 rows 36-38
$b.SetPixel(27,36,$lid); foreach($x in 28,29){ $b.SetPixel($x,36,$ink); $b.SetPixel($x,37,$mid); $b.SetPixel($x,38,$lt) }
$b.SetPixel(27,37,$white); $b.SetPixel(27,38,$white)
# right eye x34-36 rows 35-37 (mirror, 1 row higher); brow row 34 x34-37
foreach($x in 34,35){ $b.SetPixel($x,35,$ink); $b.SetPixel($x,36,$mid); $b.SetPixel($x,37,$lt); $b.SetPixel($x,38,$skin) }
$b.SetPixel(36,35,$lid); $b.SetPixel(36,36,$white); $b.SetPixel(36,37,$white); $b.SetPixel(36,38,$skin)
foreach($x in 34..37){ $b.SetPixel($x,34,$ink) }
# jaw 1-2-3 under the right eye (outer white column x36: rows 38 only), chin row 41
$b.SetPixel(36,39,$ink); $b.SetPixel(35,40,$ink); foreach($x in 29..34){ $b.SetPixel($x,41,$ink) }
$b.Save("$PSScriptRoot\hilda_face.png"); $b.Dispose()
