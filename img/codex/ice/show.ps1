Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$s=[Drawing.Image]::FromFile((Resolve-Path "img\p\icefairy.png").Path); $g.DrawImage($s,[Drawing.Rectangle]::new(0,0,$s.Width*6,$s.Height*6),0,0,$s.Width,$s.Height,'Pixel')
$a=[Drawing.Image]::FromFile((Resolve-Path "img\p\icefairy_anim.png").Path)
foreach($f in 0,4,5,6){ $g.DrawImage($a,[Drawing.Rectangle]::new(400+($f%4)*0+[Array]::IndexOf(@(0,4,5,6),$f)*280,0,256,256),[Drawing.Rectangle]::new($f*64,0,64,64),'Pixel') }
$f2=[Drawing.Image]::FromFile((Resolve-Path "img\p\flame.png").Path); $g.DrawImage($f2,[Drawing.Rectangle]::new(400,300,256,256),0,0,64,64,'Pixel')
$c.Save((Join-Path (Get-Location) "img\codex\ice\now.png"))
