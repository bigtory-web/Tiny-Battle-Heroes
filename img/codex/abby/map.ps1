param($In,[int]$X0,[int]$X1,[int]$Y0,[int]$Y1,[int]$Off=0)
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path $In).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
"    " + ((($X0..$X1)|%{ '{0,-2}' -f ($_ % 100) }) -join '')
foreach($y in $Y0..$Y1){ $s=''; foreach($x in $X0..$X1){ $c=$b.GetPixel($Off+$x,$y); $k='{0:x2}{1:x2}{2:x2}' -f $c.R,$c.G,$c.B
 $ch='?'; if($c.A -lt 100){$ch='.'} elseif($k -eq 'a4cdb8'){$ch='L'} elseif($k -eq '629581'){$ch='M'} elseif($k -eq '2f493c'){$ch='K'} elseif($c.R -gt 240 -and $c.G -gt 240 -and $c.B -gt 235){$ch='W'} elseif($c.R -gt 225 -and $c.G -gt 170 -and $c.B -gt 120 -and $c.B -lt 215){$ch='S'} elseif($c.R -lt 90 -and $c.G -lt 60 -and $c.B -lt 50){$ch='D'} elseif($c.R -gt 200 -and $c.G -gt 120 -and $c.B -lt 110){$ch='o'}
 $s+="$ch "}; "{0,3} $s" -f $y }
