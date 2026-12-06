Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1200,360); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::White); $f=[Drawing.Font]::new('Arial',16)
$i=0; foreach($n in 'big3_l1','big3_l2','big3_l3'){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,[Drawing.Rectangle]::new($i*400,0,396,352)); $g.DrawString("left skin $($i+1)",$f,[Drawing.Brushes]::Black,$i*400+6,2); $a.Dispose(); $i++ }
$c.Save("$PSScriptRoot\abby3_left_faces.png")
$d=[Drawing.Bitmap]::new(1560,512); $g=[Drawing.Graphics]::FromImage($d); $g.Clear([Drawing.Color]::White)
$i=0; foreach($n in 'abby3_h3_x8','abby3_l2_x8','abby3_l3_x8'){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,[Drawing.Rectangle]::new($i*524,0,512,512)); $a.Dispose(); $i++ }
$d.Save("$PSScriptRoot\abby3_left_full.png")
