# 8 frames from the approved stills only (1-4 idle, 5-8 attack): body and face are never redrawn.
Add-Type -AssemblyName System.Drawing
$d='img/codex/bald'
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
$ink=C '461205'; $clear=[Drawing.Color]::FromArgb(0,0,0,0)
function Put($b,[int]$x,[int]$y,$c){ if($x -ge 0 -and $x -lt 64 -and $y -ge 0 -and $y -lt 64){ $b.SetPixel($x,$y,$c) } }
function Bob($b){ $o=[Drawing.Bitmap]::new($b); for($y=1;$y -le 55;$y++){ for($x=0;$x -lt 64;$x++){ $o.SetPixel($x,$y,$b.GetPixel($x,$y-1)) } }; ,$o }   # upper body sinks 1px, feet stay
function Line($b,[int]$x0,[int]$y0,[int]$x1,[int]$y1,$c){ $n=[Math]::Max([Math]::Abs($x1-$x0),[Math]::Abs($y1-$y0)); for($i=0;$i -le $n;$i++){ Put $b ([int][Math]::Round($x0+($x1-$x0)*$i/[double]$n)) ([int][Math]::Round($y0+($y1-$y0)*$i/[double]$n)) $c } }

# --- Bolan: nock, full draw, release, rest ---
$r=Load "$d/bolan_final.png"
$string=@(@(45,39),@(45,40),@(44,41),@(44,42),@(43,43),@(43,44))
function Arrow($o,[int]$tail,[int]$tip){
  $wood=C 'd8923c'
  for($x=$tail;$x -le $tip;$x++){ Put $o $x 47 $ink; Put $o $x 48 $wood; Put $o $x 49 $ink }
  foreach($p in @(@(1,-2),@(1,2),@(2,-1),@(2,1),@(1,-1),@(1,1))){ Put $o ($tip+$p[0]-1) (48+$p[1]) $ink }
  Put $o $tip 47 (C 'fcdc7a'); Put $o $tip 48 (C 'fcdc7a'); Put $o ($tip+1) 48 (C 'fcdc7a'); Put $o $tip 49 (C 'e09024'); Put $o ($tip+2) 48 $ink
  foreach($p in @(@(0,-1),@(1,-1),@(0,1),@(1,1))){ Put $o ($tail+$p[0]) (48+$p[1]) (C 'ee5a20') } }
function Hand($o,[int]$x){ # drawing hand on the nock
  $rows=@('.ooo.','ossso','ossso','.ooo.'); for($j=0;$j -lt 4;$j++){ for($i=0;$i -lt 5;$i++){ $ch=$rows[$j][$i]; if($ch -eq '.'){continue}; Put $o ($x+$i-2) (47+$j) $(if($ch -eq 's'){C $(if($j -eq 2){'eaa578'}else{'f9c99d'})}else{$ink}) } } }
function Draw([int]$tail,[int]$tip){ $o=Load "$d/bolan_final.png"
  foreach($p in $string){ $o.SetPixel($p[0],$p[1],$clear) }
  Line $o 46 37 $tail 48 $ink; Line $o $tail 48 43 55 $ink
  Arrow $o $tail $tip
  # front hand stays over the shaft
  for($y=49;$y -le 51;$y++){ for($x=45;$x -le 49;$x++){ $o.SetPixel($x,$y,$r.GetPixel($x,$y)) } }
  Hand $o $tail
  ,$o }
$f5=Draw 40 57; $f6=Draw 35 53
$f7=Load "$d/bolan_final.png"; foreach($x in 53..59){ Put $f7 $x 47 $ink; Put $f7 $x 48 (C 'd8923c'); Put $f7 $x 49 $ink }; Put $f7 60 48 (C 'fcdc7a'); Put $f7 61 48 (C 'fcdc7a'); Put $f7 62 48 $ink
$bolan=@($r,(Bob $r),(Bob $r),$r,$f5,$f6,$f7,(Bob $r))

# --- Willow: raise the staff, then swing the flower forward ---
$w=Load "$d/willow_final.png"
function Staff([int]$dx,[int]$dy){ $o=Load "$d/willow_final.png"
  for($y=32;$y -le 44;$y++){ for($x=43;$x -le 52;$x++){ $o.SetPixel($x,$y,$clear) } }
  for($y=45;$y -le 47;$y++){ for($x=43;$x -le 47;$x++){ $o.SetPixel($x,$y,$clear) } }
  # one straight 2px shaft with outline, from the hand to the moved flower
  $bx=45+$dx; $by=42+$dy; $n=[Math]::Max([Math]::Abs($bx-42),[Math]::Abs($by-47))
  $core=@(); for($i=0;$i -le $n;$i++){ $x=[int][Math]::Round(42+($bx-42)*$i/[double]$n); $y=[int][Math]::Round(47+($by-47)*$i/[double]$n); $core+=,@($x,$y); $core+=,@($x,($y+1)) }
  foreach($p in $core){ foreach($q in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){ $x=$p[0]+$q[0]; $y=$p[1]+$q[1]; if($x -ge 43 -and -not $o.GetPixel($x,$y).A){ Put $o $x $y $ink } } }
  foreach($p in $core){ Put $o $p[0] $p[1] (C 'c85a20') }
  for($y=32;$y -le 43;$y++){ for($x=43;$x -le 52;$x++){ $c=$w.GetPixel($x,$y); if($c.A){ Put $o ($x+$dx) ($y+$dy) $c } } }
  for($y=48;$y -le 50;$y++){ for($x=40;$x -le 44;$x++){ $o.SetPixel($x,$y,$w.GetPixel($x,$y)) } }
  ,$o }
$willow=@($w,(Bob $w),(Bob $w),$w,(Staff -1 -2),(Staff 5 4),(Staff 9 8),(Staff 3 2))

foreach($it in @(@('bolan',$bolan),@('willow',$willow))){
  $sheet=[Drawing.Bitmap]::new(512,64)
  for($f=0;$f -lt 8;$f++){ for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$it[1][$f].GetPixel($x,$y); if($c.A){ $sheet.SetPixel($f*64+$x,$y,$c) } } } }
  $sheet.Save((Join-Path (Get-Location) "$d/$($it[0])_anim.png"))
  $p=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($p); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
  foreach($row in 0,1){ $g.DrawImage($sheet,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
  $p.Save((Join-Path (Get-Location) "$d/$($it[0])_frames.png")) }
