Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1536,560); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$i=0; foreach($n in 'ice1','ice2','ice3'){ $a=[Drawing.Image]::FromFile((Resolve-Path "img\codex\ice\$n.png").Path); $g.DrawImage($a,[Drawing.Rectangle]::new($i*512,0,512,512),0,0,$a.Width,$a.Height,'Pixel'); $a.Dispose(); $i++ }
$c.Save((Join-Path (Get-Location) "img\codex\ice\concepts.png"))
