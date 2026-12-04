# 1번 시안 얼굴: 오른눈 3x3(지금 엠버 눈 모양), 볼 1-2-3 -> r1_face.png (설치 안 함)
Add-Type -AssemblyName System.Drawing
function Load($p){ $t=[Drawing.Bitmap]::new($p); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); $b }
$b=Load "$PSScriptRoot\r1.png"; $p=Load (Resolve-Path "$PSScriptRoot\..\..\p\pup.png").Path
$line=$b.GetPixel(33,42); $scarf=$b.GetPixel(35,43)
foreach($y in 31..34){ foreach($x in 34..37){ $b.SetPixel($x,$y+3,$p.GetPixel($x,$y)) } }
$b.SetPixel(37,39,$line); $b.SetPixel(36,40,$line)
foreach($x in 29..35){ $b.SetPixel($x,41,$line) }
foreach($x in 30..35){ $b.SetPixel($x,42,$scarf) }
$b.SetPixel(28,40,$line); $b.SetPixel(27,40,$b.GetPixel(26,39))
$b.SetPixel(33,43,$scarf)
# mirror left eye, 1 row higher
foreach($y in 35..37){ foreach($i in 0..2){ $b.SetPixel(35+$i,$y,$b.GetPixel(31-$i,$y+1)) } }
$b.Save("$PSScriptRoot\r1_face.png"); $b.Dispose(); $p.Dispose()
