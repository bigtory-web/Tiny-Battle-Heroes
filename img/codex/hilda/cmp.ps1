Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1040,512); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::White)
$i=0; foreach($n in 'now_x8','new_x8'){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,[Drawing.Rectangle]::new($i*528,0,512,512)); $a.Dispose(); $i++ }
$c.Save("$PSScriptRoot\hilda_cmp.png")
