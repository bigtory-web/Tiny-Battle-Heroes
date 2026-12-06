# feet-to-eye height and eye gap, for comparing heroes (skill checklist item 2 and 5)
param([string[]]$Files)
Add-Type -AssemblyName System.Drawing
foreach($f in ($Files -split ',')){
  $t=[Drawing.Bitmap]::new((Resolve-Path $f).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
  $feet=0; $top=99; for($y=0;$y -lt $b.Height;$y++){ for($x=0;$x -lt $b.Width;$x++){ if($b.GetPixel($x,$y).A){ if($y -gt $feet){$feet=$y}; if($y -lt $top){$top=$y} } } }
  $ws=@(); foreach($y in 12..$([Math]::Min(52,$b.Height-1))){ foreach($x in 0..($b.Width-1)){ $c=$b.GetPixel($x,$y); if($c.A -gt 200 -and $c.R -ge 232 -and $c.G -ge 226 -and $c.B -ge 215 -and [Math]::Abs($c.R-$c.B) -le 30){ $ws+=,@($x,$y) } } }
  "{0}: {1}x{2} feet y={3} head top y={4}  (head-top to feet {5})" -f (Split-Path $f -Leaf),$b.Width,$b.Height,$feet,$top,($feet-$top+1)
}
