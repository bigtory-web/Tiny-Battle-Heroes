# stamp the approved face (brows, eyes, jaw, face width) from head_f onto the picked concepts
Add-Type -AssemblyName System.Drawing
$d='img/codex/head3'
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
$h=Load 'img/codex/head2/head_f.png'
function Stamp($n,[int]$lx,[int]$ly,$col){
  $o=Load "$d/$n.png"; $dx=$lx-32; $dy=$ly-39
  for($y=37;$y -le 44;$y++){ for($x=29;$x -le 41;$x++){ if($y -eq 44 -and ($x -lt 31 -or $x -gt 40)){continue}; $c=$h.GetPixel($x,$y); if($c.A){ $o.SetPixel($x+$dx,$y+$dy,$c) } } }
  foreach($e in @(@(33,39),@(38,38))){ $k=0; foreach($hx in $col){ foreach($i in 0,1){ $x=$e[0]+$i+$dx; $y=$e[1]+$k+$dy; $c=$o.GetPixel($x,$y); if(-not ($c.R -gt 215 -and $c.G -gt 200)){ $o.SetPixel($x,$y,(C $hx)) } }; $k++ } }
  $o.Save((Join-Path (Get-Location) "$d/${n}_face.png")) }
Stamp 'p3' 29 33 @('2e0e06','8a2410','ee7a20')
Stamp 't2' 33 34 @('1e2606','4a6410','a8c830')
$z=[Drawing.Bitmap]::new(1600,860); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',20,[Drawing.FontStyle]::Bold); $k=0
foreach($it in @(@('T2 before',"$d/t2.png",24,24),@('T2 face stamped',"$d/t2_face.png",24,24),@('P3 before',"$d/p3.png",20,23),@('P3 face stamped',"$d/p3_face.png",20,23))){ $b=Load $it[1]
  $g.DrawImage($b,$k*400+8,30,384,384); $g.DrawImage($b,[Drawing.Rectangle]::new($k*400+10,440,380,342),[int]$it[2],[int]$it[3],20,18,'Pixel'); $g.DrawImage($b,$k*400+170,790,64,64); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$k*400+10,8); $k++ }
$z.Save((Join-Path (Get-Location) "$d/face_compare.png"))
