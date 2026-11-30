# fuller left cheek for P3 (on the 2-2-3 right side)
Add-Type -AssemblyName System.Drawing
$d='img/codex/head3'
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
$ink=C '461205'; $skin=C 'fdd2a6'; $shade=C 'eaa578'
function Make($out,$line,$fill,$soft){ $o=Load "$d/p3_223.png"
  foreach($p in $fill){ $o.SetPixel($p[0],$p[1],$skin) }
  foreach($p in $soft){ $o.SetPixel($p[0],$p[1],$shade) }
  foreach($p in $line){ $o.SetPixel($p[0],$p[1],$ink) }
  $o.Save((Join-Path (Get-Location) "$d/$out.png")) }
# A: the edge goes straight one row longer, then rounds into the chin
Make 'p3_cheekA' @(@(26,35),@(26,36),@(27,37),@(28,38)) @(@(27,35),@(28,35),@(28,36),@(28,37),@(29,37)) (,@(27,36))
# B: the cheek also swells one cell out to the left
Make 'p3_cheekB' @(@(26,33),@(25,34),@(25,35),@(25,36),@(26,37),@(27,38),@(28,38)) @(@(26,34),@(26,35),@(27,35),@(28,35),@(27,36),@(28,36),@(28,37),@(29,37)) @(@(26,36),@(27,37))
$z=[Drawing.Bitmap]::new(1500,960); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',22,[Drawing.FontStyle]::Bold); $k=0
foreach($it in @(@('now','p3_223'),@('A  fuller','p3_cheekA'),@('B  round, out 1','p3_cheekB'))){ $i=Load "$d/$($it[1]).png"
  $g.DrawImage($i,[Drawing.Rectangle]::new($k*500+10,50,480,420),23,29,16,14,'Pixel'); $g.DrawImage($i,$k*500+58,490,384,384); $g.DrawImage($i,$k*500+220,885,64,64); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$k*500+10,10); $k++ }
$z.Save((Join-Path (Get-Location) "$d/cheek_zoom.png"))
