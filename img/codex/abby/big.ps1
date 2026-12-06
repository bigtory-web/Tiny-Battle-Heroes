param($In,$Out,[int]$X0,[int]$Y0,[int]$W,[int]$H,[int]$K=36)
Add-Type -AssemblyName System.Drawing
$a=[Drawing.Image]::FromFile((Resolve-Path $In).Path); $c=[Drawing.Bitmap]::new($W*$K,$H*$K); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$g.DrawImage($a,[Drawing.Rectangle]::new(0,0,$W*$K,$H*$K),[Drawing.Rectangle]::new($X0,$Y0,$W,$H),'Pixel'); $c.Save((Join-Path (Get-Location) $Out))
