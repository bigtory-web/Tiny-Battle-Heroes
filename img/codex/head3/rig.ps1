# 8 frames from the approved stills only (1-4 idle, 5-8 attack): body and face are never redrawn.
Add-Type -AssemblyName System.Drawing
$d='img/codex/head3'
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
$ink=C '461205'; $clear=[Drawing.Color]::FromArgb(0,0,0,0)
function Put($b,[int]$x,[int]$y,$c){ if($x -ge 0 -and $x -lt 64 -and $y -ge 0 -and $y -lt 64){ $b.SetPixel($x,$y,$c) } }
function Bob($b){ $o=[Drawing.Bitmap]::new($b); for($y=1;$y -le 55;$y++){ for($x=0;$x -lt 64;$x++){ $o.SetPixel($x,$y,$b.GetPixel($x,$y-1)) } }; ,$o }
function Line($b,[int]$x0,[int]$y0,[int]$x1,[int]$y1,$c){ $n=[Math]::Max([Math]::Abs($x1-$x0),[Math]::Abs($y1-$y0)); for($i=0;$i -le $n;$i++){ Put $b ([int][Math]::Round($x0+($x1-$x0)*$i/[double]$n)) ([int][Math]::Round($y0+($y1-$y0)*$i/[double]$n)) $c } }
function Blob($b,[int]$x,[int]$y,[string[]]$rows,$map){ for($j=0;$j -lt $rows.Count;$j++){ for($i=0;$i -lt $rows[$j].Length;$i++){ $ch=[string]$rows[$j][$i]; if($ch -ne '.'){ Put $b ($x+$i) ($y+$j) $map[$ch] } } } }

# --- Ember: nock a fire arrow, full draw, release, rest ---
$p=Load "$d/p3_wide.png"
$fire=@{ o=$ink; r=(C 'd8381c'); y=(C 'ffa82c'); w=(C 'ffe680') }
function Flame($b,[int]$x){ Blob $b $x 45 @('..oo...','.orroo.','orryyro','orywwyo','.orryo.','..ooo..') $fire }
function Arrow($b,[int]$tail,[int]$tip){ for($x=$tail;$x -le $tip;$x++){ Put $b $x 46 $ink; Put $b $x 47 (C 'f0d8a0'); Put $b $x 48 $ink }
  foreach($q in @(@(0,-1),@(1,-1),@(0,1),@(1,1))){ Put $b ($tail+$q[0]) (47+$q[1]) (C '56686c') }; Flame $b $tip }
function Draw([int]$tail,[int]$tip){ $o=Load "$d/p3_wide.png"
  foreach($y in @(38..45)+@(50..56)){ foreach($x in 39..41){ $o.SetPixel($x,$y,$clear) } }
  Line $o 41 37 $tail 47 (C 'fce8c0'); Line $o $tail 47 41 57 (C 'fce8c0')
  Arrow $o $tail $tip
  for($y=46;$y -le 49;$y++){ for($x=41;$x -le 44;$x++){ $o.SetPixel($x,$y,$p.GetPixel($x,$y)) } }
  Blob $o ($tail-2) 45 @('.ooo.','ossso','ossdo','.ooo.') @{ o=$ink; s=(C 'fdd2a6'); d=(C 'eaa578') }
  ,$o }
$f7=Load "$d/p3_wide.png"; for($x=50;$x -le 55;$x++){ Put $f7 $x 46 $ink; Put $f7 $x 47 (C 'f0d8a0'); Put $f7 $x 48 $ink }; Flame $f7 56
$ember=@($p,(Bob $p),(Bob $p),$p,(Draw 36 50),(Draw 31 46),$f7,(Bob $p))

# --- Yggdra: hand sweeps across the harp strings, notes rise ---
$t=Load "$d/t2_cheek.png"
$hand=@(); for($y=48;$y -le 51;$y++){ for($x=34;$x -le 37;$x++){ $c=$t.GetPixel($x,$y); if($c.R -gt 220 -and $c.G -gt 150){ $hand+=,@($x,$y,$c) } } }
$note=@{ o=$ink; g=(C 'c8f060'); t=(C '9ffcee') }
function Note($b,[int]$x,[int]$y,[string]$k){ $core=@(@(3,0),@(3,1),@(3,2),@(3,3),@(4,0),@(4,1),@(5,1),@(5,2),@(1,3),@(2,3),@(1,4),@(2,4)); foreach($c in $core){ foreach($q in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){ Put $b ($x+$c[0]+$q[0]) ($y+$c[1]+$q[1]) $note['o'] } }; foreach($c in $core){ Put $b ($x+$c[0]) ($y+$c[1]) $note[$k] } }
function Pluck([int]$dx,[int]$dy,$notes){ $o=Load "$d/t2_cheek.png"
  foreach($h in $hand){ $o.SetPixel($h[0],$h[1],(C '8a3c14')) }
  # strings shimmer while ringing
  for($y=43;$y -le 50;$y++){ foreach($x in 38,40,42){ $c=$o.GetPixel($x,$y); if($c.R -gt 220 -and $c.G -gt 190){ $o.SetPixel($x,$y,(C 'ffffe0')) } } }
  foreach($h in $hand){ foreach($q in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){ Put $o ($h[0]+$dx+$q[0]) ($h[1]+$dy+$q[1]) $ink } }
  foreach($h in $hand){ Put $o ($h[0]+$dx) ($h[1]+$dy) $h[2] }
  foreach($n in $notes){ Note $o $n[0] $n[1] $n[2] }
  ,$o }
$tree=@($t,(Bob $t),(Bob $t),$t,(Pluck 2 -4 @()),(Pluck 5 -2 @(,@(51,36,'g'))),(Pluck 7 1 @(@(53,29,'g'),@(50,44,'t'))),(Pluck 3 0 @(,@(55,23,'t'))))

foreach($it in @(@('pup',$ember),@('worldtree',$tree))){
  $sheet=[Drawing.Bitmap]::new(512,64)
  for($f=0;$f -lt 8;$f++){ for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$it[1][$f].GetPixel($x,$y); if($c.A){ $sheet.SetPixel($f*64+$x,$y,$c) } } } }
  $sheet.Save((Join-Path (Get-Location) "$d/$($it[0])_anim.png"))
  if($it[0] -eq 'pup'){ $it[1][5].Save((Join-Path (Get-Location) "$d/pup_atk.png")) }
  $v=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($v); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
  foreach($row in 0,1){ $g.DrawImage($sheet,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
  $v.Save((Join-Path (Get-Location) "$d/$($it[0])_frames.png")) }
