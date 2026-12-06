# Hilda 8 frames: apply the same face/hair/eye edits as fix.ps1 to every frame of the current minotaur_anim.png (frame position found by matching the old eye block).
Add-Type -AssemblyName System.Drawing
$root=(Resolve-Path "$PSScriptRoot\..\..\..").Path
function Load($p){ $t=[Drawing.Bitmap]::new($p); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
$old=Load "$root\img\p\minotaur.png"; $new=Load "$PSScriptRoot\hilda_face.png"; $anim=Load "$root\img\p\minotaur_anim.png"
$ink=$old.GetPixel(30,35); $skin=$old.GetPixel(31,38); $white=$new.GetPixel(27,37); $lid=$new.GetPixel(27,36); $mid=$new.GetPixel(28,37); $lt=$new.GetPixel(28,38)
$pal=@($new.GetPixel(31,32)); # placeholder, hair tones taken from fix.ps1 output below
$hair=@([Drawing.Color]::FromArgb(255,126,48,27),[Drawing.Color]::FromArgb(255,166,67,38),[Drawing.Color]::FromArgb(255,181,96,61))
function Near($c){ $bi=0;$bd=1e9; foreach($i in 0..2){ $d=[Math]::Abs($c.R-$hair[$i].R)+[Math]::Abs($c.G-$hair[$i].G)+[Math]::Abs($c.B-$hair[$i].B); if($d -lt $bd){$bd=$d;$bi=$i} }; $hair[$bi] }
function Match($fb,$ox){ $best=-1;$bo=@(0,0)
  foreach($dy in -6..8){ foreach($dx in -8..8){ $s=0; foreach($y in 33..41){ foreach($x in 26..37){ $c=$old.GetPixel($x,$y); $px=$ox+$x+$dx; $py=$y+$dy; if($px -lt 0 -or $px -ge 512 -or $py -lt 0 -or $py -ge 64){continue}; $a=$fb.GetPixel($px,$py); if([Math]::Abs($a.R-$c.R)+[Math]::Abs($a.G-$c.G)+[Math]::Abs($a.B-$c.B) -lt 24){ $s++ } } }
    if($s -gt $best){ $best=$s; $bo=@($dx,$dy) } } }
  ,@($bo[0],$bo[1],$best) }
function Face($b,$ox,$oy,$fx){ # $fx = frame x origin (0, 64, ...); offsets relative to the still
  function P($x,$y,$c){ $b.SetPixel($fx+$x+$ox,$y+$oy,$c) }
  # hair of the head -> 3 tones
  foreach($y in 18..41){ foreach($x in 8..46){ $px=$fx+$x+$ox; $py=$y+$oy; if($px -lt 0 -or $px -ge 512 -or $py -lt 0 -or $py -ge 64){continue}; $c=$b.GetPixel($px,$py); if($c.A -gt 200 -and $c.R -ge 120 -and $c.R -le 215 -and $c.G -ge 35 -and $c.G -le 100 -and $c.B -ge 20 -and $c.B -le 70 -and ($c.R-$c.G) -ge 55){ $b.SetPixel($px,$py,(Near $c)) } } }
  P 27 36 $lid; foreach($x in 28,29){ P $x 36 $ink; P $x 37 $mid; P $x 38 $lt }; P 27 37 $white; P 27 38 $white
  foreach($x in 34,35){ P $x 35 $ink; P $x 36 $mid; P $x 37 $lt; P $x 38 $skin }
  P 36 35 $lid; P 36 36 $white; P 36 37 $white; P 36 38 $skin
  foreach($x in 34..37){ P $x 34 $ink }
  P 36 39 $ink; P 35 40 $ink; foreach($x in 29..34){ P $x 41 $ink } }
$rep=@()
foreach($f in 0..7){ $m=Match $anim ($f*64); $rep+="frame $($f+1): offset $($m[0]),$($m[1]) match $($m[2])/108"
  if($m[2] -lt 70){ $rep[-1]+=" LOW - skipped"; continue }
  Face $anim $m[0] $m[1] ($f*64) }
$anim.Save("$PSScriptRoot\hilda_anim_new.png"); $rep
$sheet=$anim; $v=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($v); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($row in 0,1){ $g.DrawImage($sheet,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
$v.Save("$PSScriptRoot\hilda_frames.png")
