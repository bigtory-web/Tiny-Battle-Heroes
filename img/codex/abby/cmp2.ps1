Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1560,512); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::White)
$i=0; foreach($n in 'abby1_face_x8','abby2_face_x8','abby3_face_x8'){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,[Drawing.Rectangle]::new($i*524,0,512,512)); $a.Dispose(); $i++ }
$c.Save("$PSScriptRoot\abby_face_fixed.png")
# face zoom: before/after for 1 and 3
$z=[Drawing.Bitmap]::new(1600,1200); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::Gray); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$r=0; foreach($pair in @(@('abby1','abby1_face',24,24),@('abby2','abby2_face',24,22),@('abby3','abby3_face',24,28))){ $c0=0; foreach($n in $pair[0],$pair[1]){ $a=[Drawing.Image]::FromFile("$PSScriptRoot\$n.png"); $g.DrawImage($a,[Drawing.Rectangle]::new($c0*400,$r*400,396,396),[Drawing.Rectangle]::new($pair[2]+4,$pair[3],22,22),'Pixel'); $a.Dispose(); $c0++ }; $r++ }
$z.Save("$PSScriptRoot\abby_face_zoom.png")
