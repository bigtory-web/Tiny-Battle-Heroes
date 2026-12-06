# Crystal: left skin 1 cell, rounded jaw, tapered side lock (head was a rectangle).
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2_cut.png").Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
function C($r,$g,$bl){[Drawing.Color]::FromArgb(255,$r,$g,$bl)}
$ink=$b.GetPixel(28,45); $HL=C 238 233 249; $HM=C 190 178 222; $HK=C 130 112 172
function P($x,$y,$c){ $b.SetPixel($x,$y,$c) }
foreach($y in 39..44){ P 28 $y $HM }
foreach($y in 39..43){ P 29 $y $ink }
P 30 44 $ink; P 29 44 $HM; foreach($x in 28..30){ P $x 45 $HM }
P 26 39 $HL; P 27 39 $HL; P 26 40 $HL; P 27 40 $HL; P 26 41 $HM; P 27 41 $HL; P 26 42 $HK; P 27 42 $HL; P 26 43 $HK; P 27 43 $HM; P 27 44 $HK
P 29 39 $HM; P 30 39 $HM; P 29 40 $HM
$b.Save((Join-Path (Get-Location) "img\codex\ice\ice2_cut2.png"))
