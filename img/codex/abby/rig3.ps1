# Abby (concept 3) 8 frames from the approved still abby3_final.png: 1-4 idle (upper body 1px bob), 5-8 shield bash (shield slides, body fixed).
Add-Type -AssemblyName System.Drawing
$d=$PSScriptRoot
function Load($p){ $t=[Drawing.Bitmap]::new($p); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
$p=Load "$d\abby3_final.png"
function Bob($b){ $o=[Drawing.Bitmap]::new($b); for($y=1;$y -le 55;$y++){ for($x=0;$x -lt 64;$x++){ $o.SetPixel($x,$y,$b.GetPixel($x,$y-1)) } }; ,$o }
function Bash([int]$dx){ $o=[Drawing.Bitmap]::new($p)
  foreach($y in 42..61){ foreach($x in 37..63){ $o.SetPixel($x,$y,[Drawing.Color]::FromArgb(0,0,0,0)) } }
  foreach($y in 42..61){ foreach($x in 37..($p.Width-1)){ $nx=$x+$dx; $c=$p.GetPixel($x,$y); if($c.A -and $nx -ge 0 -and $nx -lt 64){ $o.SetPixel($nx,$y,$c) } } }
  if($dx -gt 0){ $navy=$p.GetPixel(40,48); foreach($y in 46..57){ foreach($x in 37..(36+$dx)){ $o.SetPixel($x,$y,$navy) } } }
  ,$o }
$fr=@($p,(Bob $p),(Bob $p),$p,(Bash -1),(Bash 2),(Bash 3),(Bash 1))
$sheet=[Drawing.Bitmap]::new(512,64)
for($f=0;$f -lt 8;$f++){ for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$fr[$f].GetPixel($x,$y); if($c.A){ $sheet.SetPixel($f*64+$x,$y,$c) } } } }
$sheet.Save("$d\abby3_anim.png")
$v=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($v); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($row in 0,1){ $g.DrawImage($sheet,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
$v.Save("$d\abby3_frames.png")
