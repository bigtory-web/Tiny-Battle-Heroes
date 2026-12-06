Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(740,280); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::White)
$i=0; foreach($n in 'big_old','big_new'){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,[Drawing.Rectangle]::new($i*372,0,360,280)); $a.Dispose(); $i++ }
$c.Save("$PSScriptRoot\hilda_face_cmp.png")
