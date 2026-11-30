# approved face (eyes + jaw) on c1; c4 = same plus a thin domino mask around the eyes
Add-Type -AssemblyName System.Drawing
$d='img/codex/dirk'
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
& .claude/skills/game-art-hero/scripts/stamp_face.ps1 -Target "$d/c1.png" -Out "$d/c3.png" -LeftEye '32,37'
$t=[Drawing.Bitmap]::new((Resolve-Path "$d/c3.png").Path); $s=[Drawing.Bitmap]::new($t); $t.Dispose()
$skin=$s.GetPixel(35,40)
$o=[Drawing.Bitmap]::new($s)
# face left of the template: hair/ear stays; remove leftover eye whites/iris just outside the stamped block
# leftovers of the old wide eye left of the face: hair, then the face outline
for($y=36;$y -le 41;$y++){ $o.SetPixel(28,$y,(C '65281d')); $o.SetPixel(29,$y,(C '3d0802')) }
$o.Save((Join-Path (Get-Location) "$d/c3.png"))
$m=[Drawing.Bitmap]::new($o); $dk=C '4a1458'; $gd=C 'f2b020'
# domino: only on skin pixels around the eyes (never on iris, white, brow or jaw)
function Skin($c){ $c.R -gt 230 -and $c.G -gt 180 -and $c.G -lt 225 -and $c.B -lt 190 }
for($y=35;$y -le 40;$y++){ for($x=30;$x -le 41;$x++){ $top= if($x -ge 37){35}else{36}; $bot= if($x -ge 37){39}else{40}
  if($y -ge $top -and $y -le $bot -and (Skin $o.GetPixel($x,$y))){ $m.SetPixel($x,$y,$dk) } } }
foreach($p in @(@(30,36),@(41,35))){ $m.SetPixel($p[0],$p[1],$gd) }
$m.Save((Join-Path (Get-Location) "$d/c4.png"))
$z=[Drawing.Bitmap]::new(1600,860); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',18,[Drawing.FontStyle]::Bold); $i=0
foreach($it in @(@('knight','img/p/knight.png'),@('C before',"$d/c.png"),@('C1 mask on head',"$d/c3.png"),@('C2 thin eye mask',"$d/c4.png"))){ $b=[Drawing.Bitmap]::new((Resolve-Path $it[1]).Path); $g.DrawImage($b,[int]($i*400+200-$b.Width*3),[int](420-$b.Height*6),$b.Width*6,$b.Height*6); $g.DrawImage($b,$i*400+170,430,$b.Width,$b.Height); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$i*400+10,8); if($i){ $g.DrawImage($b,[Drawing.Rectangle]::new($i*400+40,520,320,280),24,28,20,18,'Pixel') }; $i++ }
$z.Save((Join-Path (Get-Location) "$d/compare_face.png"))
