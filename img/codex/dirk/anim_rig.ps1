# shorten the sword by 6 px (so the body can sit centred), then 8 frames: body unchanged, sword hand moves.
Add-Type -AssemblyName System.Drawing
$d='img/codex/dirk'
$src=[Drawing.Bitmap]::new((Resolve-Path "$d/c5.png").Path); $clear=[Drawing.Color]::FromArgb(0,0,0,0)
$short=[Drawing.Bitmap]::new($src)
for($y=42;$y -le 49;$y++){ for($x=52;$x -lt 64;$x++){ $short.SetPixel($x,$y,$clear) } }
for($y=42;$y -le 48;$y++){ for($x=58;$x -lt 64;$x++){ $c=$src.GetPixel($x,$y); if($c.A){ $short.SetPixel($x-6,$y+1,$c) } } }
$still=[Drawing.Bitmap]::new(64,64)   # centre: +6
for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 58;$x++){ $c=$short.GetPixel($x,$y); if($c.A){ $still.SetPixel($x+6,$y,$c) } } }
$still.Save((Join-Path (Get-Location) "$d/still.png"))
$body=[Drawing.Bitmap]::new($still); $layer=[Drawing.Bitmap]::new(64,64)
for($y=43;$y -le 51;$y++){ for($x=48;$x -lt 64;$x++){ $c=$still.GetPixel($x,$y); if($c.A){ $layer.SetPixel($x,$y,$c); $body.SetPixel($x,$y,$clear) } } }
$sleeve=[Drawing.ColorTranslator]::FromHtml('#3a0a40'); $ink=[Drawing.ColorTranslator]::FromHtml('#3d0802')
function Bob($b,[int]$dy,[int]$dx){ $o=[Drawing.Bitmap]::new($b)
  for($y=0;$y -le 54;$y++){ for($x=0;$x -lt 64;$x++){ $sx=$x-$dx; $sy=$y+$dy; $o.SetPixel($x,$y,$(if($sx -ge 0 -and $sx -lt 64 -and $sy -ge 0){$b.GetPixel($sx,$sy)}else{$clear})) } }
  return ,$o }
function Frame([int]$lx,[int]$ly,[int]$by,[int]$bx){ $o= if($by -or $bx){ Bob $body $by $bx } else { [Drawing.Bitmap]::new($body) }
  for($i=0;$i -le 3;$i++){ $ax=[int](46+$bx+($lx+3-$bx)*$i/3); $ay=[int](47-$by+($ly+$by)*$i/3); if([math]::Abs($lx) -ge 2 -or [math]::Abs($ly) -ge 2){ $o.SetPixel($ax,$ay-1,$ink); $o.SetPixel($ax,$ay,$sleeve); $o.SetPixel($ax,$ay+1,$sleeve); $o.SetPixel($ax,$ay+2,$ink) } }
  for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$layer.GetPixel($x,$y); if($c.A){ $tx=$x+$lx; $ty=$y+$ly; if($tx -ge 0 -and $tx -lt 64 -and $ty -ge 0 -and $ty -lt 64){ $o.SetPixel($tx,$ty,$c) } } } }
  return ,$o }
$frames=@( $still, (Frame 0 -1 1 0), (Frame 0 -1 1 0), $still,
  (Frame -5 -1 1 -1),   # draw back
  (Frame 1 0 0 1),      # thrust
  (Frame 1 -3 0 1),     # flick up
  (Frame 0 0 0 0) )     # recover
$sheet=[Drawing.Bitmap]::new(512,64)
for($f=0;$f -lt 8;$f++){ for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$frames[$f].GetPixel($x,$y); if($c.A){ $sheet.SetPixel($f*64+$x,$y,$c) } } } }
$sheet.Save((Join-Path (Get-Location) "$d/anim.png"))
$p=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($p); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($row in 0,1){ $g.DrawImage($sheet,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
$p.Save((Join-Path (Get-Location) "$d/frames.png"))
