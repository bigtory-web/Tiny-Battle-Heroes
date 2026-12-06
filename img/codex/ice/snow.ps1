Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2_cut.png").Path); $b=[Drawing.Bitmap]::new($t)
"    " + ((38..54|%{ '{0,-3}' -f $_ }) -join '')
foreach($y in 36..56){ $s=''; foreach($x in 38..54){ $c=$b.GetPixel($x,$y); $ch='?'
 if($c.A -lt 100){$ch='.'} elseif($c.B -gt $c.R+40 -and $c.G -gt $c.R+40){$ch='C'} elseif($c.R -lt 90 -and $c.G -lt 60 -and $c.B -lt 60){$ch='D'} elseif($c.B -gt $c.G+3 -and $c.R -ge $c.G-2){$ch='L'} elseif($c.B -gt $c.R+30){$ch='b'} elseif($c.R -gt 200 -and $c.G -gt 150){$ch='Y'} else {$ch='?'}
 $s+="$ch  "}; "{0,3} $s" -f $y }
