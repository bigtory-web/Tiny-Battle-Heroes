Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1000,520); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(90,100,130))
$g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$i=0; foreach($n in 'flame','minotaur','knight'){ $a=[Drawing.Image]::FromFile("img\p\$n.png"); $g.DrawImage($a,[Drawing.Rectangle]::new($i*330,0,$a.Width*8,$a.Height*8),0,0,$a.Width,$a.Height,'Pixel'); $a.Dispose(); $i++ }
$c.Save("img\codex\hilda\vs.png")
