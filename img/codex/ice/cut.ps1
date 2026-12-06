param([string]$CutS="42,46,49,52,55"); $Cut=@($CutS -split "," | % {[int]$_})
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2_face.png").Path); $b=[Drawing.Bitmap]::new($t)
$o=[Drawing.Bitmap]::new(64,64); $ny=63
for($y=63;$y -ge 0;$y--){ if($Cut -contains $y){continue}; foreach($x in 0..63){ $o.SetPixel($x,$ny,$b.GetPixel($x,$y)) }; $ny-- }
$o.Save((Join-Path (Get-Location) "img\codex\ice\ice2_cut.png"))
