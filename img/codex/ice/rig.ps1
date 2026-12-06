# Crystal 8 frames from ice2_cut.png: 1-4 idle (upper body bob), 5-8 attack (snowflake wand thrust).
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2_cut.png").Path); $base=[Drawing.Bitmap]::new($t); $t.Dispose()
function IsCyan($c){ $c.A -gt 100 -and $c.B -gt $c.R+40 -and $c.G -gt $c.R+40 }
# snowflake mask: cyan pixels in x>=39,y 38..53 plus the dark outline touching them
$mask=@{}; foreach($y in 38..53){foreach($x in 39..56){ if(IsCyan $base.GetPixel($x,$y)){ $mask["$x,$y"]=1 }}}
foreach($k in @($mask.Keys)){ $p=$k -split ','; $x=[int]$p[0];$y=[int]$p[1]; foreach($dy in -1..1){foreach($dx in -1..1){ $nx=$x+$dx;$ny=$y+$dy; if($nx -ge 39 -and $ny -ge 38 -and $ny -le 53){ $c=$base.GetPixel($nx,$ny); if($c.A -gt 100 -and $c.R -lt 110 -and $c.G -lt 80 -and $c.B -lt 80 -and -not $mask["$nx,$ny"]){ $mask["$nx,$ny"]=2 } }}} }
"snowflake px: $($mask.Count)"
$out=[Drawing.Bitmap]::new(512,64)
function Frame($f,$bx,$by,$sx,$sy){
  $o=[Drawing.Bitmap]::new(64,64)
  foreach($y in 0..63){foreach($x in 0..63){ $c=$base.GetPixel($x,$y); if($mask["$x,$y"]){ continue }; if($y -ge 56){ $o.SetPixel($x,$y,$c) } }}
  foreach($y in 0..55){foreach($x in 0..63){ $c=$base.GetPixel($x,$y); if($c.A -lt 100 -or $mask["$x,$y"]){continue}; $nx=$x+$bx;$ny=$y+$by; if($nx -ge 0 -and $nx -lt 64 -and $ny -ge 0 -and $ny -lt 64){ $o.SetPixel($nx,$ny,$c) } }}
  foreach($k in $mask.Keys){ $p=$k -split ','; $x=[int]$p[0];$y=[int]$p[1]; $nx=$x+$sx;$ny=$y+$sy; if($nx -ge 0 -and $nx -lt 64 -and $ny -ge 0 -and $ny -lt 64){ $o.SetPixel($nx,$ny,$base.GetPixel($x,$y)) } }
  foreach($y in 0..63){foreach($x in 0..63){ $out.SetPixel($f*64+$x,$y,$o.GetPixel($x,$y)) }}
}
$spec=@( @(0,0,0,0), @(0,1,0,1), @(0,1,0,1), @(0,0,0,0), @(-1,0,-1,-2), @(1,0,3,-1), @(1,0,6,0), @(0,0,2,0) )
for($f=0;$f -lt 8;$f++){ Frame $f $spec[$f][0] $spec[$f][1] $spec[$f][2] $spec[$f][3] }
$out.Save((Join-Path (Get-Location) "img\codex\ice\ice_anim.png"))
$c=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($f in 0..7){ $g.DrawImage($out,[Drawing.Rectangle]::new(($f%4)*384,[int][Math]::Floor($f/4)*384,384,384),[Drawing.Rectangle]::new($f*64,0,64,64),'Pixel') }
$c.Save((Join-Path (Get-Location) "img\codex\ice\ice_frames.png"))
