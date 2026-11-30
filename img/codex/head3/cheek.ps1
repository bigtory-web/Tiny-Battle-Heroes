# left cheek: the shade block stuck out into the hair -> one diagonal jaw line, hair behind it. Then P3 jaw variants.
Add-Type -AssemblyName System.Drawing
$d='img/codex/head3'
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
$ink=C '461205'; $skin=C 'fdd2a6'; $shade=C 'eaa578'
function Cheek($n,[int]$ox,[int]$oy,$hair){ $o=Load "$d/${n}_face.png"
  # P3 coordinates; ox,oy shift for the other hero
  foreach($p in @(@(26,35),@(27,36),@(28,37))){ for($x=26;$x -lt $p[0];$x++){ $o.SetPixel($x+$ox,$p[1]+$oy,(C $hair)) }; $o.SetPixel($p[0]+$ox,$p[1]+$oy,$ink) }
  $o.SetPixel(27+$ox,35+$oy,$shade); $o.SetPixel(28+$ox,36+$oy,$shade)
  ,$o }
$p3=Cheek 'p3' 0 0 '9a2a1c'; $t2=Cheek 't2' 4 1 '5a7450'
$p3.Save((Join-Path (Get-Location) "$d/p3_123.png")); $t2.Save((Join-Path (Get-Location) "$d/t2_cheek.png"))
$b=[Drawing.Bitmap]::new($p3); $b.SetPixel(37,36,$skin); $b.Save((Join-Path (Get-Location) "$d/p3_223.png"))
$b=[Drawing.Bitmap]::new($p3); $b.SetPixel(35,37,$ink); $b.Save((Join-Path (Get-Location) "$d/p3_1223.png"))
$z=[Drawing.Bitmap]::new(1600,860); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',20,[Drawing.FontStyle]::Bold); $k=0
foreach($it in @(@('P3  1-2-3',"$d/p3_123.png",22,24),@('P3  2-2-3',"$d/p3_223.png",22,24),@('P3  1-2-2-3',"$d/p3_1223.png",22,24),@('T2 cheek fixed',"$d/t2_cheek.png",26,25))){ $i=Load $it[1]
  $g.DrawImage($i,$k*400+8,30,384,384); $g.DrawImage($i,[Drawing.Rectangle]::new($k*400+8,440,384,336),[int]$it[2],[int]$it[3],18,16,'Pixel'); $g.DrawImage($i,$k*400+170,785,64,64); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$k*400+10,8); $k++ }
$z.Save((Join-Path (Get-Location) "$d/jaw_compare.png"))
