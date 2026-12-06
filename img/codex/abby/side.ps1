Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(800,360); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::White)
$i=0; foreach($n in 'big2_prev','big2_new'){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,$i*404,0,396,360); $a.Dispose(); $i++ }
$c.Save("$PSScriptRoot\big2_side.png")
