Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\p\minotaur_anim.png").Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
foreach($f in 0..7){ $bot=-1;$l=99;$r=-1; for($y=0;$y -lt 64;$y++){for($x=0;$x -lt 64;$x++){ if($b.GetPixel($f*64+$x,$y).A -gt 100){$bot=$y; if($x -lt $l){$l=$x}; if($x -gt $r){$r=$x}}}}; "frame $($f+1) feet=$bot x=$l..$r" }
