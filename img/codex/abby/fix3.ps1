# concept 3: right eye 1 row higher + mirrored, jaw 1-2-3 under right eye, 2-tone iris
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new("$PSScriptRoot\abby3.png"); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$ink=$b.GetPixel(33,36); $skin=$b.GetPixel(35,38); $white=$b.GetPixel(31,38); $lid=$b.GetPixel(31,37)
$dk=$b.GetPixel(32,38); function Lt($c){ [Drawing.Color]::FromArgb(255,[Math]::Min(255,$c.R+45),[Math]::Min(255,$c.G+45),[Math]::Min(255,$c.B+45)) }; $lt=Lt $dk
# left eye: iris rows 38 dark, 39 light
foreach($x in 32,33){ $b.SetPixel($x,38,$dk); $b.SetPixel($x,39,$lt) }
# right eye rows 36-38 at x37-39, mirror of left
$b.SetPixel(37,35,$ink)
$b.SetPixel(37,36,$ink); $b.SetPixel(38,36,$ink); $b.SetPixel(39,36,$lid)
foreach($x in 37,38){ $b.SetPixel($x,37,$dk); $b.SetPixel($x,38,$lt) }
$b.SetPixel(39,37,$white); $b.SetPixel(39,38,$white)
foreach($x in 37,38,39){ $b.SetPixel($x,39,$skin) }
# jaw: x39 1, x38 2, x37 3 skin cells under the eye
$b.SetPixel(39,40,$ink); $b.SetPixel(38,41,$ink); $b.SetPixel(37,42,$ink)
foreach($x in 32..36){ $b.SetPixel($x,42,$ink) }
$b.Save("$PSScriptRoot\abby3_face.png"); $b.Dispose()
