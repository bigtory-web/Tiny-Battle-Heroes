Add-Type -AssemblyName System.Drawing
foreach($n in 'flame','minotaur','knight','pup','kraken'){
 $t=[Drawing.Bitmap]::new((Resolve-Path "img\p\$n.png").Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
 $top=-1;$bot=-1;$ey=-1
 for($y=0;$y -lt $b.Height;$y++){for($x=0;$x -lt $b.Width;$x++){$c=$b.GetPixel($x,$y)
  if($c.A -gt 100){ if($top -lt 0){$top=$y}; $bot=$y
   if($ey -lt 0 -and $c.R -ge 236 -and $c.G -ge 236 -and $c.B -ge 232 -and $y -gt 20 -and $y -lt 45 -and $x -gt 22 -and $x -lt 42){$ey=$y} }}}
 "$n w=$($b.Width) top=$top feet=$bot eyeWhiteTop=$ey eyeAboveFeet=$($bot-$ey)"
 $b.Dispose()}
