param($In,[int]$Off=0)
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path $In).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
function IsS($x,$y){ $c=$b.GetPixel($Off+$x,$y); $c.A -gt 100 -and $c.R -gt 225 -and $c.G -gt 170 -and $c.B -gt 120 -and $c.B -lt 215 -and ($c.R-$c.B) -ge 35 }
$seen=@{}; foreach($y in 20..44){foreach($x in 8..52){ if($seen["$x,$y"] -or -not (IsS $x $y)){continue}
 $q=@(,@($x,$y)); $seen["$x,$y"]=1; $pts=@(); while($q.Count){ $p=$q[0]; $q=@($q|select -Skip 1); $pts+=,$p
  foreach($dy in -1..1){foreach($dx in -1..1){ $nx=$p[0]+$dx;$ny=$p[1]+$dy; if($ny -ge 20 -and $ny -le 44 -and $nx -ge 8 -and $nx -le 52 -and -not $seen["$nx,$ny"] -and (IsS $nx $ny)){ $seen["$nx,$ny"]=1; $q+=,@($nx,$ny)}}}}
 "comp n=$($pts.Count): " + (($pts|%{"($($_[0]),$($_[1]))"}) -join ' ') }}
