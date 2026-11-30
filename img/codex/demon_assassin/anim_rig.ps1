# 8 frames from the approved still: body/face unchanged; the demon sword + hilt swing, upper body bobs.
Add-Type -AssemblyName System.Drawing
$d='img/codex/demon_assassin'
$still=[Drawing.Bitmap]::new((Resolve-Path "$d/still.png").Path); $clear=[Drawing.Color]::FromArgb(0,0,0,0)
$sleeve=[Drawing.ColorTranslator]::FromHtml('#4a1458'); $ink=[Drawing.ColorTranslator]::FromHtml('#461205')
$mx=@{36=51;37=51;38=51;39=50;40=48;41=48;42=49;43=48;44=45;45=45;46=43;47=42;48=41;49=41;50=41;51=41;52=41;53=41}
function MinX([int]$y){ if($y -ge 24 -and $y -le 35){52}elseif($mx.ContainsKey($y)){$mx[$y]}else{99} }
$body=[Drawing.Bitmap]::new($still); $layer=[Drawing.Bitmap]::new(64,64)
for($y=0;$y -lt 64;$y++){ for($x=(MinX $y);$x -lt 64;$x++){ $c=$still.GetPixel($x,$y); if($c.A){ $layer.SetPixel($x,$y,$c); $body.SetPixel($x,$y,$clear) } } }
# close the body outline where the sword was taken off
for($y=44;$y -le 55;$y++){ for($x=40;$x -le 45;$x++){ if(-not $body.GetPixel($x,$y).A){ $c=$body.GetPixel($x-1,$y); if($c.A -and ([int]$c.R+$c.G+$c.B) -gt 140){ $body.SetPixel($x,$y,$ink) } } } }
function Bob($b,[int]$dy,[int]$dx){ $o=[Drawing.Bitmap]::new($b)
  for($y=0;$y -le 54;$y++){ for($x=0;$x -lt 64;$x++){ $sx=$x-$dx; $sy=$y+$dy; $o.SetPixel($x,$y,$(if($sx -ge 0 -and $sx -lt 64 -and $sy -ge 0){$b.GetPixel($sx,$sy)}else{$clear})) } }
  return ,$o }
function Frame([int]$lx,[int]$ly,[int]$by,[int]$bx){ $o= if($by -or $bx){ Bob $body $by $bx } else { [Drawing.Bitmap]::new($body) }
  if([math]::Abs($ly) -ge 2 -or [math]::Abs($lx) -ge 3){ for($i=0;$i -le 6;$i++){ $ax=[int](40+$bx+($lx+3-$bx)*$i/6); $ay=[int](51-$by+($ly+$by)*$i/6); $o.SetPixel($ax,$ay-1,$ink); $o.SetPixel($ax,$ay,$sleeve); $o.SetPixel($ax,$ay+1,$sleeve); $o.SetPixel($ax,$ay+2,$ink) } }
  for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$layer.GetPixel($x,$y); if($c.A){ $tx=$x+$lx; $ty=$y+$ly; if($tx -ge 0 -and $tx -lt 64 -and $ty -ge 0 -and $ty -lt 64){ $o.SetPixel($tx,$ty,$c) } } } }
  return ,$o }
$frames=@( $still, (Frame 0 -1 1 0), (Frame 0 -1 1 0), $still,
  (Frame -1 -5 1 -1),   # wind up: blade raised
  (Frame 2 1 0 1),      # slash forward
  (Frame 0 5 1 2),      # cut down
  (Frame 0 2 0 1) )     # recover
$sheet=[Drawing.Bitmap]::new(512,64)
for($f=0;$f -lt 8;$f++){ for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$frames[$f].GetPixel($x,$y); if($c.A){ $sheet.SetPixel($f*64+$x,$y,$c) } } } }
$sheet.Save((Join-Path (Get-Location) "$d/anim.png"))
$p=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($p); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($row in 0,1){ $g.DrawImage($sheet,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
$p.Save((Join-Path (Get-Location) "$d/frames.png"))
