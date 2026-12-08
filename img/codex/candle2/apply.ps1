# Copy the approved face (diff old still -> candle_c_final) onto the still and every attack still.
param([switch]$Write)
Add-Type -AssemblyName System.Drawing
function Open-Bmp($p){$t=[Drawing.Bitmap]::FromFile($p);$b=New-Object Drawing.Bitmap $t;$t.Dispose();,$b}
$p="$PSScriptRoot\..\..\p"
$old=Open-Bmp "$p\candle.png"; $new=Open-Bmp "$PSScriptRoot\candle_c_final.png"
$diff=@(); foreach($y in 0..63){foreach($x in 0..63){ if($old.GetPixel($x,$y).ToArgb() -ne $new.GetPixel($x,$y).ToArgb()){$diff+=,@($x,$y)} }}
"diff $($diff.Count)  x $(($diff|%{$_[0]}|measure -min -max|%{"$($_.Minimum)..$($_.Maximum)"}))  y $(($diff|%{$_[1]}|measure -min -max|%{"$($_.Minimum)..$($_.Maximum)"}))"
foreach($name in 'candle_atk.png'){  # candle_anim is an older, different drawing: face cannot be copied
  $s=Open-Bmp "$p\$name"; "$name $($s.Width)x$($s.Height)"
  foreach($i in 0..([int]($s.Width/64)-1)){
    $best=9999; foreach($oy in -8..8){foreach($ox in -8..8){ $n=0
      foreach($q in $diff){ if($s.GetPixel($i*64+$q[0]+$ox,$q[1]+$oy).ToArgb() -ne $old.GetPixel($q[0],$q[1]).ToArgb()){$n++; if($n -ge $best){break}} }
      if($n -lt $best){$best=$n;$bx=$ox;$by=$oy} }}
    "  frame $i  offset $bx,$by  mismatch $best"
    if($Write){ foreach($q in $diff){$s.SetPixel($i*64+$q[0]+$bx,$q[1]+$by,$new.GetPixel($q[0],$q[1]))} }
  }
  if($Write){$s.Save("$p\$name")}
}
if($Write){$new.Save("$p\candle.png")}
