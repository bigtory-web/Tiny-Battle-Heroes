Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2_face.png").Path); $b=[Drawing.Bitmap]::new($t)
foreach($y in 41..58){ $d=0; foreach($x in 0..63){ $p=$b.GetPixel($x,$y);$q=$b.GetPixel($x,$y+1); if($p.ToArgb() -ne $q.ToArgb()){$d++} }; "y=$y vs y+1: diff $d" }
