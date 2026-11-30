# skin cells under the right eye, outermost column first
Add-Type -AssemblyName System.Drawing
$b=[Drawing.Bitmap]::new((Resolve-Path 'img/codex/head3/p3_wide.png').Path)
($(foreach($x in 37,36,35,34){ $n=0; for($y=35;$y -le 39;$y++){ $c=$b.GetPixel($x,$y); if($c.R -gt 220 -and $c.G -gt 150){$n++}else{break} }; $n }) -join '-')
