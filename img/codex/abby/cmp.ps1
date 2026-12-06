Add-Type -AssemblyName System.Drawing
$c=[Drawing.Bitmap]::new(1560,512); $g=[Drawing.Graphics]::FromImage($c); $g.Clear([Drawing.Color]::White)
1..3 | %{ $a=[Drawing.Image]::FromFile("$PSScriptRoot\abby$($_)_x8.png"); $g.DrawImage($a,[Drawing.Rectangle]::new(($_-1)*524,0,512,512)); $a.Dispose() }
$c.Save("$PSScriptRoot\abby_concepts.png")
