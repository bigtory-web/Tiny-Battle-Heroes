# 8 frames for the convenience-store staff sheet: 0-3 walk (body bob, boots step in turn), 4-7 work (broom swings from the hand, body fixed)
Add-Type -AssemblyName System.Drawing
$s=New-Object System.Drawing.Bitmap ([IO.Path]::GetFullPath('img\codex\cstore\cleaner.png'))
$px=@{}; for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$s.GetPixel($x,$y); if($c.A -gt 0){ $px["$x,$y"]=$c } } }
function IsBroom([int]$x,[int]$y){ ($y -ge 23 -and $y -le 48 -and $x -ge 46) -or ($y -ge 49 -and $x -ge 43) }
function IsBootB([int]$x,[int]$y){ $y -ge 56 -and $x -le 31 -and -not (IsBroom $x $y) }
function IsBootF([int]$x,[int]$y){ $y -ge 56 -and $x -ge 32 -and -not (IsBroom $x $y) }
$o=New-Object System.Drawing.Bitmap 512,64
function Put($f,[int]$x,[int]$y,$c){ if($x -ge 0 -and $x -lt 64 -and $y -ge 0 -and $y -lt 64){ $o.SetPixel($f*64+$x,$y,$c) } }
# walk
for($f=0;$f -lt 4;$f++){
  $bd = if($f % 2 -eq 1){-1}else{0}; $fd = if($f -eq 1){-2}else{0}; $bk = if($f -eq 3){-2}else{0}
  foreach($k in $px.Keys){ $p=$k.Split(','); $x=[int]$p[0]; $y=[int]$p[1]
    if(IsBootB $x $y){ Put $f $x ($y+$bk) $px[$k] } elseif(IsBootF $x $y){ Put $f $x ($y+$fd) $px[$k] } }
  foreach($k in $px.Keys){ $p=$k.Split(','); $x=[int]$p[0]; $y=[int]$p[1]
    if(-not (IsBootB $x $y) -and -not (IsBootF $x $y)){ Put $f $x ($y+$bd) $px[$k]; if($bd -ne 0 -and $y -eq 55){ Put $f $x 55 $px[$k] } } } }
# work: rotate broom about the hand
$hx=47.5; $hy=41.5
$angles=@(0,12,0,-8)
for($i=0;$i -lt 4;$i++){ $f=4+$i; $a=[double]$angles[$i]*[math]::PI/180; $ca=[math]::Cos($a); $sa=[math]::Sin($a)
  foreach($k in $px.Keys){ $p=$k.Split(','); $x=[int]$p[0]; $y=[int]$p[1]; if(-not (IsBroom $x $y)){ Put $f $x $y $px[$k] } }
  for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){
    # inverse map: positive angle swings the bristles forward (to the right)
    $dx=$x+0.5-$hx; $dy=$y+0.5-$hy; $sx=[int][math]::Floor($hx + $dx*$ca + $dy*$sa); $sy=[int][math]::Floor($hy - $dx*$sa + $dy*$ca)
    if($px.ContainsKey("$sx,$sy") -and (IsBroom $sx $sy)){ Put $f $x $y $px["$sx,$sy"] } } }
  # outline repair: an empty pixel touching a non-outline broom pixel becomes outline (rotation leaves gaps)
  if($angles[$i] -ne 0){ $ol=[System.Drawing.ColorTranslator]::FromHtml('#3a1206'); $add=@()
    for($y=20;$y -lt 64;$y++){ for($x=38;$x -lt 64;$x++){ if($o.GetPixel($f*64+$x,$y).A -ne 0){continue}
      foreach($d in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){ $nx=$x+$d[0]; $ny=$y+$d[1]; if($nx -lt 0 -or $nx -ge 64 -or $ny -lt 0 -or $ny -ge 64){continue}
        $c=$o.GetPixel($f*64+$nx,$ny); if($c.A -ne 0 -and ($c.R -gt 90 -or $c.G -gt 60)){ $add+=,@($x,$y); break } } } }
    foreach($p in $add){ Put $f $p[0] $p[1] $ol } } }
$o.Save([IO.Path]::GetFullPath('img\codex\cstore\npc_cleaner.png'))
$pv=New-Object System.Drawing.Bitmap (512*3),(64*3); $g=[System.Drawing.Graphics]::FromImage($pv); $g.Clear([System.Drawing.ColorTranslator]::FromHtml('#6b5a48')); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$g.DrawImage($o,0,0,512*3,64*3); $pv.Save([IO.Path]::GetFullPath('img\codex\cstore\npc_cleaner_preview.png'))


