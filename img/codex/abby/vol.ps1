Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\p\kraken.png").Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$hair=@('629581','2f493c','a4cdb8')
function IsH($x,$y){ $c=$b.GetPixel($x,$y); if($c.A -lt 100){return $false}; $k='{0:x2}{1:x2}{2:x2}' -f $c.R,$c.G,$c.B; $hair -contains $k }
$minx=99;$maxx=-1;$miny=99; for($y=10;$y -lt 50;$y++){for($x=0;$x -lt 64;$x++){ if(IsH $x $y){ if($x -lt $minx){$minx=$x}; if($x -gt $maxx){$maxx=$x}; if($y -lt $miny){$miny=$y} }}}
"hair x $minx..$maxx top y $miny"
foreach($y in $miny..44){ $xs=@(); foreach($x in 0..63){ if(IsH $x $y){$xs+=$x} }; if($xs.Count){ "y=$y n=$($xs.Count) x=$($xs[0])..$($xs[-1])" } }
