param($In,[int]$X0,[int]$X1,[int]$Y0,[int]$Y1)
Add-Type -AssemblyName System.Drawing
$b=[Drawing.Bitmap]::new((Resolve-Path $In).Path)
"    " + ((($X0..$X1)|%{ '{0,-2}' -f ($_ % 100) }) -join '')
foreach($y in $Y0..$Y1){ $s=''; foreach($x in $X0..$X1){ $c=$b.GetPixel($x,$y); $ch='h'
  if(-not $c.A){$ch='.'} elseif($c.R -gt 240 -and $c.G -gt 240 -and $c.B -gt 235){$ch='W'} elseif($c.R -gt 225 -and $c.G -gt 170 -and $c.B -gt 120 -and $c.B -lt 200){$ch='S'} elseif($c.R -lt 100 -and $c.G -lt 70 -and $c.B -lt 60){$ch='D'} elseif($c.G -gt $c.R){$ch='g'} 
  $s+="$ch "}; "{0,3} $s" -f $y }
$b.Dispose()
