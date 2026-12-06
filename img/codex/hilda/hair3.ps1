# hair re-shade: exact 3 tones by position (light upper-left, dark lower-right) on every anim frame; still = frame 1
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\hilda\hilda_anim_new.png").Path); $src=[Drawing.Bitmap]::new($t); $t.Dispose()
$out=[Drawing.Bitmap]::new($src)
$H=@(@(126,48,27),@(166,67,38),@(181,96,61))
$L=[Drawing.Color]::FromArgb(255,206,112,76); $M=[Drawing.Color]::FromArgb(255,166,67,38); $D=[Drawing.Color]::FromArgb(255,122,44,26)
function IsHair($c){ if($c.A -lt 200){return $false}; foreach($h in $H){ if($c.R -eq $h[0] -and $c.G -eq $h[1] -and $c.B -eq $h[2]){return $true} }; $false }
foreach($f in 0..7){
 $pts=@(); for($y=14;$y -le 46;$y++){for($x=4;$x -le 52;$x++){ if(IsHair $src.GetPixel($f*64+$x,$y)){ $pts+=,@($x,$y) }}}
 $mnx=($pts|%{$_[0]}|measure -Min).Minimum; $mxx=($pts|%{$_[0]}|measure -Max).Maximum; $mny=($pts|%{$_[1]}|measure -Min).Minimum; $mxy=($pts|%{$_[1]}|measure -Max).Maximum
 $sc=$pts|%{ (($_[0]-$mnx)/($mxx-$mnx+1))*0.5 + (($_[1]-$mny)/($mxy-$mny+1))*0.9 + ((($_[0]*7+$_[1]*3)%5)-2)*0.01 }
 $sorted=@($sc|sort); $p1=$sorted[[int]($sorted.Count*0.28)]; $p2=$sorted[[int]($sorted.Count*0.72)]
 for($i=0;$i -lt $pts.Count;$i++){ $c= if($sc[$i] -lt $p1){$L}elseif($sc[$i] -gt $p2){$D}else{$M}; $out.SetPixel($f*64+$pts[$i][0],$pts[$i][1],$c) }
 "frame $($f+1): hair px $($pts.Count)"
}
$out.Save((Join-Path (Get-Location) "img\codex\hilda\hilda_anim_h3.png"))
$still=$out.Clone([Drawing.Rectangle]::new(0,0,64,64),$out.PixelFormat); $still.Save((Join-Path (Get-Location) "img\codex\hilda\hilda_still_h3.png"))
