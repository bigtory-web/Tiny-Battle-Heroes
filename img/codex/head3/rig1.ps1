# Ember (forest ranger) 8 frames from the approved still r1_face.png; ASCII only
Add-Type -AssemblyName System.Drawing
$d='img/codex/head3'
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
$ink=C '461205'; $clear=[Drawing.Color]::FromArgb(0,0,0,0)
function Put($b,[int]$x,[int]$y,$c){ if($x -ge 0 -and $x -lt 64 -and $y -ge 0 -and $y -lt 64){ $b.SetPixel($x,$y,$c) } }
function Bob($b){ $o=[Drawing.Bitmap]::new($b); for($y=1;$y -le 55;$y++){ for($x=0;$x -lt 64;$x++){ $o.SetPixel($x,$y,$b.GetPixel($x,$y-1)) } }; ,$o }
function Line($b,[int]$x0,[int]$y0,[int]$x1,[int]$y1,$c){ $n=[Math]::Max([Math]::Abs($x1-$x0),[Math]::Abs($y1-$y0)); for($i=0;$i -le $n;$i++){ Put $b ([int][Math]::Round($x0+($x1-$x0)*$i/[double]$n)) ([int][Math]::Round($y0+($y1-$y0)*$i/[double]$n)) $c } }
function Blob($b,[int]$x,[int]$y,[string[]]$rows,$map){ for($j=0;$j -lt $rows.Count;$j++){ for($i=0;$i -lt $rows[$j].Length;$i++){ $ch=[string]$rows[$j][$i]; if($ch -ne '.'){ Put $b ($x+$i) ($y+$j) $map[$ch] } } } }

$still="$d/r1_face.png"
$p=Load $still
$fire=@{ o=$ink; r=(C 'd8381c'); y=(C 'ffa82c'); w=(C 'ffe680') }
function Flame($b,[int]$x){ Blob $b $x 46 @('..oo...','.orroo.','orryyro','orywwyo','.orryo.','..ooo..') $fire }
function Shaft($b,[int]$a,[int]$z){ for($x=$a;$x -le $z;$x++){ Put $b $x 48 $ink; Put $b $x 49 (C 'f0d8a0'); Put $b $x 50 $ink } }
function Draw([int]$tail,[int]$tip){ $o=Load $still
  foreach($y in @(43..48)+@(51..58)){ foreach($x in 38,39){ $c=$o.GetPixel($x,$y); if($c.A -and $c.R -gt 220 -and $c.G -gt 180 -and $c.B -lt 200){ $o.SetPixel($x,$y,$clear) } } }
  foreach($y in 45,46){ $o.SetPixel(38,$y,$clear) }
  Line $o 41 39 $tail 49 (C 'fce8c0'); Line $o $tail 49 40 59 (C 'fce8c0')
  Shaft $o $tail $tip
  foreach($q in @(@(0,-1),@(1,-1),@(0,1),@(1,1))){ Put $o ($tail+$q[0]) (49+$q[1]) (C '56686c') }
  Flame $o $tip
  for($y=48;$y -le 51;$y++){ for($x=40;$x -le 42;$x++){ $c=$p.GetPixel($x,$y); if($c.A){ $o.SetPixel($x,$y,$c) } } }
  Blob $o ($tail-2) 47 @('.ooo.','ossso','ossdo','.ooo.') @{ o=$ink; s=(C 'fdd2a6'); d=(C 'eaa578') }
  ,$o }
$f7=Load $still; Shaft $f7 49 55; Flame $f7 56
$fr=@($p,(Bob $p),(Bob $p),$p,(Draw 35 49),(Draw 30 45),$f7,(Bob $p))
$sheet=[Drawing.Bitmap]::new(512,64)
for($f=0;$f -lt 8;$f++){ for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$fr[$f].GetPixel($x,$y); if($c.A){ $sheet.SetPixel($f*64+$x,$y,$c) } } } }
$sheet.Save((Join-Path (Get-Location) "$d/pup_anim.png"))
$fr[5].Save((Join-Path (Get-Location) "$d/pup_atk.png"))
$v=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($v); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($row in 0,1){ $g.DrawImage($sheet,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
$v.Save((Join-Path (Get-Location) "$d/pup_frames.png"))
