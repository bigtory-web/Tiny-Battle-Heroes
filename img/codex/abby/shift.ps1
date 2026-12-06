# shield bash as a whole-body lunge: no part of the shield is cut off. Frames 5-8 shift the whole figure by -1, +2, +3, +1 px.
Add-Type -AssemblyName System.Drawing
$d=$PSScriptRoot
$t=[Drawing.Bitmap]::new("$d\abby3_final.png"); $p=[Drawing.Bitmap]::new($t); $t.Dispose()
function Bob($b){ $o=[Drawing.Bitmap]::new($b); for($y=1;$y -le 55;$y++){ for($x=0;$x -lt 64;$x++){ $o.SetPixel($x,$y,$b.GetPixel($x,$y-1)) } }; ,$o }
function Lunge([int]$dx,[int]$dy){ $o=[Drawing.Bitmap]::new(64,64)
  for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$p.GetPixel($x,$y); $nx=$x+$dx; $ny=$y+$dy; if($c.A -and $nx -ge 0 -and $nx -lt 64 -and $ny -ge 0 -and $ny -lt 64){ $o.SetPixel($nx,$ny,$c) } } }
  ,$o }
$fr=@($p,(Bob $p),(Bob $p),$p,(Lunge -1 0),(Lunge 2 0),(Lunge 3 0),(Lunge 1 0))
$sheet=[Drawing.Bitmap]::new(512,64)
for($f=0;$f -lt 8;$f++){ for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$fr[$f].GetPixel($x,$y); if($c.A){ $sheet.SetPixel($f*64+$x,$y,$c) } } } }
$sheet.Save("$d\abby3_anim.png")
$v=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($v); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($row in 0,1){ $g.DrawImage($sheet,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
$v.Save("$d\abby3_frames.png")
