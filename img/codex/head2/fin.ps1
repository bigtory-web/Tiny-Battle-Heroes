# face cells copied back from the base (exact head stamp), iris in the hair colour, then verify and compare
Add-Type -AssemblyName System.Drawing
$d='img/codex/head2'
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
function Fin($n,[int]$dx,[int]$dy,$col){
  $b=Load "$d/${n}_base.png"; $o=Load "$d/${n}_wig.png"; $fix=0
  for($y=37+$dy;$y -le 44+$dy;$y++){ for($x=30+$dx;$x -le 40+$dx;$x++){ $c=$b.GetPixel($x,$y); if($c.A){ $p=$o.GetPixel($x,$y); if([Math]::Abs($p.R-$c.R)+[Math]::Abs($p.G-$c.G)+[Math]::Abs($p.B-$c.B) -gt 40){$fix++}; $o.SetPixel($x,$y,$c) } } }
  foreach($e in @(@(33,39),@(38,38))){ $k=0; foreach($h in $col){ foreach($i in 0,1){ $x=$e[0]+$i+$dx; $y=$e[1]+$k+$dy; $c=$o.GetPixel($x,$y); if(-not ($c.R -gt 215 -and $c.G -gt 200)){ $o.SetPixel($x,$y,(C $h)) } }; $k++ } }
  "$n face cells that differed from the head stamp: $fix"
  $o.Save((Join-Path (Get-Location) "$d/${n}_v2.png")) }
Fin 'tree' 2 -1 @('1e2606','4a6410','a8c830')
Fin 'pup' -1 -2 @('2e0e06','8a2410','ee7a20')
# old dog-ear scrap left above the bow
$t=Load "$d/pup_v2.png"; for($y=36;$y -le 38;$y++){ for($x=42;$x -le 47;$x++){ $t.SetPixel($x,$y,[Drawing.Color]::FromArgb(0,0,0,0)) } }; for($x=43;$x -le 45;$x++){ if($t.GetPixel($x,39).A){ $t.SetPixel($x,39,(C "461205")) } }; $t.Save((Join-Path (Get-Location) "$d/pup_v2.png"))
$z=[Drawing.Bitmap]::new(1600,820); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',18,[Drawing.FontStyle]::Bold); $i=0
foreach($it in @(@('worldtree: head stamp',"$d/tree_base.png"),@('worldtree: final',"$d/tree_v2.png"),@('ember: head stamp',"$d/pup_base.png"),@('ember: final',"$d/pup_v2.png"))){ $b=Load $it[1]
  $g.DrawImage($b,$i*400+8,40,384,384); $g.DrawImage($b,[Drawing.Rectangle]::new($i*400+30,440,340,306),24,26,20,18,'Pixel'); $g.DrawImage($b,$i*400+170,752,64,64); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$i*400+10,8); $i++ }
$z.Save((Join-Path (Get-Location) "$d/compare_v2.png"))
