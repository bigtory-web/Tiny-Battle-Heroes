Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1040,512); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::White)
$i=0; foreach($n in 'abby3_face_x8','abby3_h3_x8'){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,[Drawing.Rectangle]::new($i*528,0,512,512)); $a.Dispose(); $i++ }
$c.Save("$PSScriptRoot\abby3_hair3.png")
