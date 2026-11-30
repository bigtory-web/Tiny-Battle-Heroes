Add-Type -AssemblyName System.Drawing
$d='img/codex/head3'
$z=[Drawing.Bitmap]::new(1600,860); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',20,[Drawing.FontStyle]::Bold); $row=0
foreach($r in @(@('worldtree','t'),@('pup','p'))){
  $k=0; foreach($it in @(@('now',"img/p/$($r[0]).png"),@("$($r[1])1","$d/$($r[1])1.png"),@("$($r[1])2","$d/$($r[1])2.png"),@("$($r[1])3","$d/$($r[1])3.png"))){ $b=[Drawing.Bitmap]::new((Resolve-Path $it[1]).Path); $g.DrawImage($b,$k*400+8,$row*430+30,384,384); $g.DrawImage($b,$k*400+320,$row*430+10,64,64); $g.DrawString($it[0].ToUpper(),$f,[Drawing.Brushes]::White,$k*400+10,$row*430+8); $b.Dispose(); $k++ }
  $row++ }
$z.Save((Join-Path (Get-Location) "$d/concepts.png"))
