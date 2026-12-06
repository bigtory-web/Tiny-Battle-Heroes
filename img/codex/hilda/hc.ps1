Add-Type -AssemblyName System.Drawing
foreach($n in 'minotaur','pup','kraken'){
$t=[Drawing.Bitmap]::new((Resolve-Path "img\p\$n.png").Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$h=@{}; for($y=18;$y -lt 36;$y++){for($x=10;$x -lt 54;$x++){$c=$b.GetPixel($x,$y); if($c.A -gt 100){$k='{0:x2}{1:x2}{2:x2}' -f $c.R,$c.G,$c.B; $h[$k]++}}}
"$n : " + (($h.GetEnumerator()|sort Value -desc|%{"$($_.Key)=$($_.Value)"}) -join ' ')
}
