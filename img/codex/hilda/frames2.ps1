Add-Type -AssemblyName System.Drawing
$a=[Drawing.Image]::FromFile((Resolve-Path "img\codex\hilda\hilda_anim_h3.png").Path); $c=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($f in 0..7){ $g.DrawImage($a,[Drawing.Rectangle]::new(($f%4)*384,[int][Math]::Floor($f/4)*384,384,384),[Drawing.Rectangle]::new($f*64,0,64,64),'Pixel') }
$c.Save((Join-Path (Get-Location) "img\codex\hilda\frames_h3.png"))
