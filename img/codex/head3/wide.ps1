# left face edge one cell further out: 2 skin cells left of the brow end (cheek rounds into the chin below)
Add-Type -AssemblyName System.Drawing
$d='img/codex/head3'
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
$ink=C '461205'; $skin=C 'fdd2a6'; $shade=C 'eaa578'
$o=Load "$d/p3_223.png"
foreach($y in 31..36){ $o.SetPixel(25,$y,$ink); $o.SetPixel(26,$y,$skin) }
foreach($y in 35..36){ $o.SetPixel(27,$y,$skin) }
foreach($p in @(@(27,37),@(28,37),@(29,37),@(28,36))){ $o.SetPixel($p[0],$p[1],$skin) }
$o.SetPixel(26,37,$ink); $o.SetPixel(27,38,$ink); $o.SetPixel(28,38,$ink); $o.SetPixel(27,37,$shade)
# right side under the eye, outside in: 1-2-2-3 (the user's pick, not 2-2-3)
$o.SetPixel(37,36,$ink); $o.SetPixel(35,37,$ink)
$o.Save((Join-Path (Get-Location) "$d/p3_wide.png"))
$z=[Drawing.Bitmap]::new(1500,960); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',22,[Drawing.FontStyle]::Bold); $k=0
foreach($it in @(@('before (1 cell)','p3_223'),@('B cheek','p3_cheekB'),@('new: 2 cells + 1-2-2-3','p3_wide'))){ $i=Load "$d/$($it[1]).png"
  $g.DrawImage($i,[Drawing.Rectangle]::new($k*500+10,50,480,420),23,29,16,14,'Pixel'); $g.DrawImage($i,$k*500+58,490,384,384); $g.DrawImage($i,$k*500+220,885,64,64); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$k*500+10,10); $k++ }
$z.Save((Join-Path (Get-Location) "$d/wide_zoom.png"))
