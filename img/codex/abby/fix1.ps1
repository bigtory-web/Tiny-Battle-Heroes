# concept 1: right eye 3 rows (1 higher, mirrored), brow, jaw 1-2-3 under right eye, 2-tone iris
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new("$PSScriptRoot\abby1.png"); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$ink=$b.GetPixel(34,31); $lid=$b.GetPixel(33,32); $white=$b.GetPixel(33,33); $dk=$b.GetPixel(34,33)
function Lt($c){ [Drawing.Color]::FromArgb(255,[Math]::Min(255,$c.R+45),[Math]::Min(255,$c.G+45),[Math]::Min(255,$c.B+45)) }; $lt=Lt $dk
foreach($x in 34,35){ $b.SetPixel($x,33,$dk); $b.SetPixel($x,34,$lt) }
$b.SetPixel(41,31,$lid)
foreach($x in 39,40){ $b.SetPixel($x,32,$dk); $b.SetPixel($x,33,$lt) }
foreach($x in 38..41){ $b.SetPixel($x,30,$ink) }
$b.SetPixel(41,35,$ink); $b.SetPixel(40,36,$ink); $b.SetPixel(39,37,$ink)
foreach($x in 34..38){ $b.SetPixel($x,37,$ink) }
$b.Save("$PSScriptRoot\abby1_face.png"); $b.Dispose()
