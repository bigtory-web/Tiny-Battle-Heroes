# lashes eyes: remove the two stray pixels between the brow area and the eye line
Add-Type -AssemblyName System.Drawing
$d='img/codex/dirk'
$s=[Drawing.Bitmap]::new((Resolve-Path "$d/c_lashes.png").Path); $o=[Drawing.Bitmap]::new($s); $skin=$s.GetPixel(35,36)
$o.SetPixel(31,36,$skin); $o.SetPixel(37,35,$skin)
$o.Save((Join-Path (Get-Location) "$d/c5.png"))
$z=[Drawing.Bitmap]::new(1000,430); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',18,[Drawing.FontStyle]::Bold)
$g.DrawImage($s,[Drawing.Rectangle]::new(0,40,400,280),28,31,20,14,'Pixel'); $g.DrawImage($o,[Drawing.Rectangle]::new(420,40,400,280),28,31,20,14,'Pixel')
$p=[Drawing.Pen]::new([Drawing.Color]::Lime,3); foreach($q in @(@(31,36),@(37,35))){ $g.DrawRectangle($p,($q[0]-28)*20,40+($q[1]-31)*20,20,20) }
$g.DrawImage($o,840,80,128,128)
$g.DrawString('before (marked)',$f,[Drawing.Brushes]::White,10,6); $g.DrawString('after',$f,[Drawing.Brushes]::White,430,6)
$z.Save((Join-Path (Get-Location) "$d/dot.png"))
