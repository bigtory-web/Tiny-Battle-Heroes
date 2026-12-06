# hair (all teal-family pixels) -> exactly 3 tones by 1-D k-means on brightness; iris = hair mid (top row) / hair light (bottom row)
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new("$PSScriptRoot\abby3_face.png"); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
function Lum($c){ 0.3*$c.R + 0.59*$c.G + 0.11*$c.B }
$pts=@(); foreach($y in 0..63){ foreach($x in 0..63){ $c=$b.GetPixel($x,$y); if($c.A -gt 200 -and $c.G -gt $c.R+8 -and $c.G -gt 45){ $pts+=,@($x,$y,(Lum $c)) } } }
$ls=$pts | ForEach-Object { $_[2] } | Sort-Object; $cen=@($ls[0], $ls[[int]($ls.Count/2)], $ls[$ls.Count-1])
foreach($it in 1..30){ $sum=@(0,0,0); $n=@(0,0,0); foreach($p in $pts){ $k=0; $d=1e9; foreach($j in 0..2){ $dd=[Math]::Abs($p[2]-$cen[$j]); if($dd -lt $d){$d=$dd;$k=$j} }; $sum[$k]+=$p[2]; $n[$k]++ }; foreach($j in 0..2){ if($n[$j]){ $cen[$j]=$sum[$j]/$n[$j] } } }
$pal=@(); $acc=@(@(0,0,0,0),@(0,0,0,0),@(0,0,0,0)); $cls=@{}
foreach($p in $pts){ $k=0; $d=1e9; foreach($j in 0..2){ $dd=[Math]::Abs($p[2]-$cen[$j]); if($dd -lt $d){$d=$dd;$k=$j} }; $cls["$($p[0]),$($p[1])"]=$k; $c=$b.GetPixel($p[0],$p[1]); $acc[$k][0]+=$c.R; $acc[$k][1]+=$c.G; $acc[$k][2]+=$c.B; $acc[$k][3]++ }
foreach($j in 0..2){ $a=$acc[$j]; $pal+=[Drawing.Color]::FromArgb(255,[int]($a[0]/$a[3]),[int]($a[1]/$a[3]),[int]($a[2]/$a[3])) }
foreach($key in $cls.Keys){ $xy=$key -split ','; $b.SetPixel([int]$xy[0],[int]$xy[1],$pal[$cls[$key]]) }
# iris: top row mid, bottom row light (left eye rows 38/39 x32-33, right eye rows 37/38 x37-38)
foreach($x in 32,33){ $b.SetPixel($x,38,$pal[1]); $b.SetPixel($x,39,$pal[2]) }
foreach($x in 37,38){ $b.SetPixel($x,37,$pal[1]); $b.SetPixel($x,38,$pal[2]) }
$b.Save("$PSScriptRoot\abby3_h3.png"); $b.Dispose()
"palette: " + (($pal | ForEach-Object { '{0:x2}{1:x2}{2:x2}' -f $_.R,$_.G,$_.B }) -join ' ') + " counts " + ($acc | ForEach-Object { $_[3] }) -join ','
