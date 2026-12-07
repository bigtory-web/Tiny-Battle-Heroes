# one flat skin tone: flood the head skin from the face, stops at outlines.  flat.ps1 -In a.png -Out b.png
param([string]$In,[string]$Out)
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::FromFile((Resolve-Path $In).Path); $b=New-Object Drawing.Bitmap $t; $t.Dispose()
function Test-Skin($c){ $c.A -and $c.R -gt 200 -and $c.G -gt 130 -and $c.B -gt 80 -and ($c.G-$c.B) -ge 20 }
$tone=[Drawing.ColorTranslator]::FromHtml('#fdd2a6')
$seen=@{}; $q=New-Object System.Collections.Queue
foreach($s in @(@(35,41),@(30,32),@(34,34),@(35,43),@(30,40))){ if(Test-Skin $b.GetPixel($s[0],$s[1])){ $q.Enqueue($s); $seen["$($s[0]),$($s[1])"]=1 } }
$n=0
while($q.Count){ $p=$q.Dequeue(); $b.SetPixel($p[0],$p[1],$tone); $n++
  foreach($o in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){ $x=$p[0]+$o[0]; $y=$p[1]+$o[1]
    if($x -lt 20 -or $x -gt 45 -or $y -lt 24 -or $y -gt 44 -or $seen["$x,$y"]){continue}
    if(Test-Skin $b.GetPixel($x,$y)){ $seen["$x,$y"]=1; $q.Enqueue(@($x,$y)) } } }
$b.Save([IO.Path]::GetFullPath($Out)); "skin cells $n"
