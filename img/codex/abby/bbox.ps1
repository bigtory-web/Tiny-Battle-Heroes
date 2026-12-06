param($In)
Add-Type -AssemblyName System.Drawing
$b=[Drawing.Bitmap]::new((Resolve-Path $In).Path); $x0=99;$x1=0;$y0=99;$y1=0
for($y=0;$y -lt 64;$y++){for($x=0;$x -lt 64;$x++){ if($b.GetPixel($x,$y).A){ if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y} } }}
"$In bbox x$x0..$x1 y$y0..$y1"
