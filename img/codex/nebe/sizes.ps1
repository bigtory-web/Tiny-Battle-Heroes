Add-Type -AssemblyName System.Drawing
$ids = Get-ChildItem img\p -Filter '*_anim.png' | ForEach-Object { $_.BaseName -replace '_anim$','' }
$rows=@()
foreach($n in $ids){
 $f="img\p\$n.png"; if(-not (Test-Path $f)){continue}
 $t=[Drawing.Bitmap]::new((Resolve-Path $f).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
 $top=999;$bot=-1;$l=999;$r=-1
 for($y=0;$y -lt $b.Height;$y++){for($x=0;$x -lt $b.Width;$x++){ if($b.GetPixel($x,$y).A -gt 100){ if($y -lt $top){$top=$y}; $bot=$y; if($x -lt $l){$l=$x}; if($x -gt $r){$r=$x} }}}
 $ey=-1
 for($y=$top;$y -lt [Math]::Min($b.Height,$top+40) -and $ey -lt 0;$y++){for($x=0;$x -lt $b.Width;$x++){$c=$b.GetPixel($x,$y)
  if($c.A -gt 200 -and $c.R -ge 236 -and $c.G -ge 236 -and $c.B -ge 232 -and $y -gt $top+8){ $ey=$y; break }}}
 "{0,-12} {1}x{2} h={3} w={4} feet={5} eyeAboveFeet={6}" -f $n,$b.Width,$b.Height,($bot-$top+1),($r-$l+1),($b.Height-1-$bot),$(if($ey -ge 0){$bot-$ey}else{'?'})
 $b.Dispose()}
