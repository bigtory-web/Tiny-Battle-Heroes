Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1000,520); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$i=0; foreach($n in 'img\p\kraken.png','img\codex\abby\kraken_vol.png'){ $a=[Drawing.Image]::FromFile((Resolve-Path $n).Path); $g.DrawImage($a,[Drawing.Rectangle]::new($i*500,0,500,500),[Drawing.Rectangle]::new(0,8,64,64-8),'Pixel'); $a.Dispose(); $i++ }
$c.Save((Join-Path (Get-Location) "img\codex\abby\ba.png"))
