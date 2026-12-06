# Crystal (ice2): face to rules (right eye 1 higher, 1-2-3 jaw, left skin 2) + hair exactly 3 tones. Cells in sprite coords.
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2.png").Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
function C($r,$g,$bl){[Drawing.Color]::FromArgb(255,$r,$g,$bl)}
$skin=$b.GetPixel(36,37); $ink=C 58 24 20
$HL=C 238 233 249; $HM=C 190 178 222; $HK=C 130 112 172
# 1) hair 3 tones (lavender family, below the crown)
foreach($y in 25..62){foreach($x in 0..63){ $c=$b.GetPixel($x,$y); if($c.A -lt 100){continue}
 if($c.B -gt $c.G+3 -and $c.R -ge $c.G-2 -and $c.R -gt 100 -and $c.B -gt $c.R){ $lum=0.3*$c.R+0.59*$c.G+0.11*$c.B
  $n= if($lum -gt 222){$HL}elseif($lum -gt 168){$HM}else{$HK}; $b.SetPixel($x,$y,$n) }}}
function P($x,$y,$c){ $b.SetPixel($x,$y,$c) }
function Fx($x0,$x1,$y,$c){ foreach($x in $x0..$x1){ P $x $y $c } }
$eyeInk=C 52 30 72; $eyeMid=C 138 92 200; $eyeLt=C 212 178 244; $w=C 253 253 252; $lid=C 232 228 228
# 2) hair mid above the face, outline left
Fx 29 36 33 $HM; Fx 28 28 33 $ink
# 3) rows
Fx 28 28 34 $ink; Fx 29 30 34 $skin; Fx 31 34 34 $ink; Fx 35 37 34 $skin; Fx 38 39 34 $eyeInk; P 40 34 $lid; P 41 34 $ink
Fx 37 40 33 $ink
Fx 28 28 35 $ink; Fx 29 30 35 $skin; P 31 35 $lid; Fx 32 33 35 $eyeInk; Fx 34 37 35 $skin; Fx 38 39 35 $eyeMid; P 40 35 $w; P 41 35 $ink
Fx 28 28 36 $ink; Fx 29 30 36 $skin; P 31 36 $w; Fx 32 33 36 $eyeMid; Fx 34 37 36 $skin; Fx 38 39 36 $eyeLt; P 40 36 $w; P 41 36 $ink
Fx 28 28 37 $ink; Fx 29 30 37 $skin; P 31 37 $w; Fx 32 33 37 $eyeLt; Fx 34 40 37 $skin; P 41 37 $ink
Fx 28 28 38 $ink; Fx 29 39 38 $skin; P 40 38 $ink
Fx 28 28 39 $ink; Fx 29 38 39 $skin; P 39 39 $ink
Fx 28 38 40 $ink
# 4) the old outer band right of the face -> hair
foreach($y in 34..38){ foreach($x in 42..43){ $c=$b.GetPixel($x,$y); if($c.A -gt 100 -and $c.R -lt 120 -and $c.B -lt 90){ P $x $y $HM } } }
foreach($y in 34..37){ if($b.GetPixel(42,$y).R -gt 200 -or $true){ } }
$b.Save((Join-Path (Get-Location) "img\codex\ice\ice2_face.png"))
