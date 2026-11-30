# the approved bald head (pixels unchanged) placed on each hero's body; only hair goes on top afterwards
Add-Type -AssemblyName System.Drawing
$d='img/codex/head2'
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
$clear=[Drawing.Color]::FromArgb(0,0,0,0)
# head stamp: w_face3 rows 26..44, eyes and brows from the final Willow
$h=Load 'img/codex/bald/w_face3.png'; $w=Load 'img/codex/bald/willow_final.png'
$head=[Drawing.Bitmap]::new(64,64)
for($y=26;$y -le 44;$y++){ for($x=19;$x -le 41;$x++){ $head.SetPixel($x,$y,$h.GetPixel($x,$y)) } }
for($y=37;$y -le 41;$y++){ foreach($x in @(31..34+37..40)){ $head.SetPixel($x,$y,$w.GetPixel($x,$y)) } }
$head.Save((Join-Path (Get-Location) "$d/head_f.png"))
function Comp($hero,$dx,$dy,[bool]$noEar,$out){
  $s=Load $hero; $o=[Drawing.Bitmap]::new($s); $neck=44+$dy
  for($y=0;$y -le $neck;$y++){ for($x=0;$x -lt 64;$x++){ if($y -ge 38+$dy -and $x -ge 43+$dx){continue}; $o.SetPixel($x,$y,$clear) } }
  for($y=26;$y -le 44;$y++){ for($x=19;$x -le 41;$x++){ $c=$head.GetPixel($x,$y); if(-not $c.A){continue}
    if($noEar -and $x -lt 25){continue}
    if($noEar -and $x -eq 25 -and $y -ge 34 -and $y -le 42){ $c=C '461205' }
    $o.SetPixel($x+$dx,$y+$dy,$c) } }
  $o.Save((Join-Path (Get-Location) $out)) }
Comp "$d/tree_final.png" 2 -1 $false "$d/tree_base.png"
Comp "$d/pup_final.png" -1 -2 $true "$d/pup_base.png"
$z=[Drawing.Bitmap]::new(800,400); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$g.DrawImage((Load "$d/tree_base.png"),0,0,384,384); $g.DrawImage((Load "$d/pup_base.png"),400,0,384,384); $z.Save((Join-Path (Get-Location) "$d/base_view.png"))
