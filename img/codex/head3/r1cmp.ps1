Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1040,512); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::White)
$i=0; foreach($n in 'r1_prev_x8','r1_face_x8'){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,$i*528,0,512,512); $a.Dispose(); $i++ }
$c.Save("$PSScriptRoot\r1_face_cmp.png")
