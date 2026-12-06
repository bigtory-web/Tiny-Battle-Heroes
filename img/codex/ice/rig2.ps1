# Crystal 8 frames from ice2_cut3.png: 1-4 idle (upper body bob), 5-8 cast (lean, flake glows, ice shards fly out). Nothing is cut out of the still; shards are added on top.
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2_cut3.png").Path); $base=[Drawing.Bitmap]::new($t); $t.Dispose()
$out=[Drawing.Bitmap]::new(512,64)
function Co($r,$g,$b){[Drawing.Color]::FromArgb(255,$r,$g,$b)}
$ink=Co 40 78 120; $cy=Co 130 228 250; $wh=Co 236 252 255
function Shard($o,$cx,$cy_){ foreach($d in @(@(-1,0),@(1,0),@(0,-1),@(0,1),@(-2,0),@(2,0),@(0,-2),@(0,2),@(-1,-1),@(1,-1),@(-1,1),@(1,1))){ $x=$cx+$d[0];$y=$cy_+$d[1]; if($x -ge 0 -and $x -lt 64 -and $y -ge 0 -and $y -lt 64 -and $o.GetPixel($x,$y).A -lt 100){ $o.SetPixel($x,$y,$ink) } }
  foreach($d in @(@(-1,0),@(1,0),@(0,-1),@(0,1))){ $o.SetPixel($cx+$d[0],$cy_+$d[1],$cy) }; $o.SetPixel($cx,$cy_,$wh) }
function Frame($f,$bx,$by,$glow,$shards){
  $o=[Drawing.Bitmap]::new(64,64)
  foreach($y in 56..63){foreach($x in 0..63){ $o.SetPixel($x,$y,$base.GetPixel($x,$y)) }}
  foreach($y in 0..55){foreach($x in 0..63){ $c=$base.GetPixel($x,$y); if($c.A -lt 100){continue}; $nx=$x+$bx;$ny=$y+$by; if($nx -ge 0 -and $nx -lt 64 -and $ny -ge 0 -and $ny -lt 64){
     if($glow -and $x -ge 40 -and $y -ge 42 -and $y -le 51 -and $c.B -gt $c.R+40 -and $c.G -gt $c.R+40){ $c=$wh }
     $o.SetPixel($nx,$ny,$c) } }}
  foreach($s in $shards){ Shard $o $s[0] $s[1] }
  foreach($y in 0..63){foreach($x in 0..63){ $out.SetPixel($f*64+$x,$y,$o.GetPixel($x,$y)) }}
}
$spec=@( @(0,0,$false,@()), @(0,1,$false,@()), @(0,1,$false,@()), @(0,0,$false,@()),
  @(-1,0,$false,@()), @(1,0,$true,@()), @(1,0,$true,@(,@(55,47))), @(0,0,$false,@(@(57,44),@(58,51))) )
for($f=0;$f -lt 8;$f++){ Frame $f $spec[$f][0] $spec[$f][1] $spec[$f][2] $spec[$f][3] }
$out.Save((Join-Path (Get-Location) "img\codex\ice\ice_anim.png"))
$c=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($f in 0..7){ $g.DrawImage($out,[Drawing.Rectangle]::new(($f%4)*384,[int][Math]::Floor($f/4)*384,384,384),[Drawing.Rectangle]::new($f*64,0,64,64),'Pixel') }
$c.Save((Join-Path (Get-Location) "img\codex\ice\ice_frames.png"))
