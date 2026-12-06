Add-Type -AssemblyName System.Drawing
$files='img/p/knight.png','img/p/willow.png','img/p/pup.png','img/p/kraken.png','img/codex/abby/abby3_face.png','img/codex/abby/abby1_face.png'
$c=[Drawing.Bitmap]::new(6*320,320); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$i=0; foreach($f in $files){ if(Test-Path $f){ $a=[Drawing.Image]::FromFile((Resolve-Path $f).Path); $s=[Math]::Min(5,[int][Math]::Floor(320/[Math]::Max($a.Width,$a.Height))); $w=$a.Width*$s; $h=$a.Height*$s; $g.DrawImage($a,[Drawing.Rectangle]::new($i*320+(320-$w)/2,320-$h,$w,$h),[Drawing.Rectangle]::new(0,0,$a.Width,$a.Height),'Pixel'); $a.Dispose() }; $i++ }
$c.Save((Join-Path (Get-Location) 'img/codex/abby/lineup.png'))
