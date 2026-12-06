# concept 2: left eye 3x3, right eye mirrored 1 row higher at the outline, jaw 1-2-3, chin row = right-eye bottom + 4
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new("$PSScriptRoot\abby2.png"); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$ink=$b.GetPixel(30,31); $skin=$b.GetPixel(32,35); $white=[Drawing.Color]::FromArgb(255,253,253,252); $lid=[Drawing.Color]::FromArgb(255,232,228,228)
$dk=$b.GetPixel(33,33); function Lt($c){ [Drawing.Color]::FromArgb(255,[Math]::Min(255,$c.R+45),[Math]::Min(255,$c.G+45),[Math]::Min(255,$c.B+45)) }; $lt=Lt $dk
# left eye x32-34 rows 32-34
foreach($y in 32,33){ $b.SetPixel(31,$y,$skin) }
$b.SetPixel(32,32,$lid); $b.SetPixel(33,32,$ink); $b.SetPixel(34,32,$ink)
foreach($y in 33,34){ $b.SetPixel(32,$y,$white) }
foreach($x in 33,34){ $b.SetPixel($x,33,$dk); $b.SetPixel($x,34,$lt) }
# right eye x37-39 rows 31-33 (mirror, 1 row higher) + brow row 30 x36-39
foreach($x in 37,38,39){ $b.SetPixel($x,30,$ink) }
$b.SetPixel(37,31,$ink); $b.SetPixel(38,31,$ink); $b.SetPixel(39,31,$lid)
foreach($x in 37,38){ $b.SetPixel($x,32,$dk); $b.SetPixel($x,33,$lt) }
$b.SetPixel(39,32,$white); $b.SetPixel(39,33,$white)
$b.SetPixel(40,33,$ink)
# jaw 1-2-3: x39 row34 only, x38 rows 34-35, x37 rows 34-36, chin line row 37
foreach($p in @(@(40,34),@(40,35),@(39,35),@(38,36),@(35,37),@(36,37))){ $b.SetPixel($p[0],$p[1],$ink) }
foreach($p in @(@(37,34),@(38,34),@(39,34),@(37,35),@(38,35),@(37,36))){ $b.SetPixel($p[0],$p[1],$skin) }
# left outline 1 cell (x30), no stray skin outside it; right outline 1 cell (x40), thick dark band turned into hair
$hair=$b.GetPixel(28,33); $hair2=$b.GetPixel(43,31)
foreach($y in 32,33){ $b.SetPixel(29,$y,$hair) }
foreach($y in 33,34,35){ $b.SetPixel(30,$y,$ink) }
foreach($y in 31..35){ foreach($x in 41,42){ $b.SetPixel($x,$y,$hair2) } }
$b.Save("$PSScriptRoot\abby2_face.png"); $b.Dispose()
