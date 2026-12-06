Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1100,520); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$i=0; foreach($n in 'img\p\flame.png','img\codex\ice\ice2_cut.png','img\p\minotaur.png'){ $a=[Drawing.Image]::FromFile((Resolve-Path $n).Path); $g.DrawImage($a,[Drawing.Rectangle]::new($i*360,0,$a.Width*7,$a.Height*7),0,0,$a.Width,$a.Height,'Pixel'); $a.Dispose(); $i++ }
$c.Save((Join-Path (Get-Location) "img\codex\ice\cmp2.png"))
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2_cut.png").Path); $b=[Drawing.Bitmap]::new($t); $top=-1;$bot=-1;$l=99;$r=-1
for($y=0;$y -lt 64;$y++){for($x=0;$x -lt 64;$x++){ if($b.GetPixel($x,$y).A -gt 100){ if($top -lt 0){$top=$y}; $bot=$y; if($x -lt $l){$l=$x}; if($x -gt $r){$r=$x}}}}
"ice2 top=$top feet=$bot x=$l..$r eyeWhiteTop=34(right) eyeAboveFeet=$($bot-34)"
