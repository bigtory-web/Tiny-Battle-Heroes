param([string]$Ids)
Add-Type -AssemblyName System.Drawing
foreach($n in ($Ids -split ',')){ foreach($s in '','_atk'){
 $f=(Join-Path (Get-Location) "img\p\$n$s.png"); if(-not (Test-Path $f)){continue}
 $t=[Drawing.Bitmap]::new($f); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
 if($b.Width -eq 64 -and $b.Height -eq 64){$b.Dispose();continue}
 $W=$b.Width;$H=$b.Height
 $top=999;$bot=-1;$l=999;$r=-1
 for($y=0;$y -lt $H;$y++){for($x=0;$x -lt $W;$x++){ if($b.GetPixel($x,$y).A -gt 0){ if($y -lt $top){$top=$y}; $bot=$y; if($x -lt $l){$l=$x}; if($x -gt $r){$r=$x} }}}
 # horizontal: keep canvas centre; vertical: bottom of art on row 63
 $ox=[int][Math]::Floor((64-$W)/2); $oy=63-$bot
 if($l+$ox -lt 0){$ox=-$l}; if($r+$ox -gt 63){$ox=63-$r}
 if($top+$oy -lt 0){ "SKIP $n$s : too tall ($($bot-$top+1))"; $b.Dispose(); continue }
 $o=[Drawing.Bitmap]::new(64,64,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 for($y=$top;$y -le $bot;$y++){for($x=$l;$x -le $r;$x++){ $o.SetPixel($x+$ox,$y+$oy,$b.GetPixel($x,$y)) }}
 $b.Dispose(); $o.Save($f,[Drawing.Imaging.ImageFormat]::Png); $o.Dispose()
 "$n$s ${W}x${H} -> 64x64 (dx=$ox dy=$oy)" }}
