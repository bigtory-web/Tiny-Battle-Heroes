Add-Type -AssemblyName System.Drawing
$d='img/codex/head3'
$z=[Drawing.Bitmap]::new(1500,540); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',22,[Drawing.FontStyle]::Bold); $pen=[Drawing.Pen]::new([Drawing.Color]::FromArgb(80,0,0,0)); $k=0
foreach($it in @(@('1-2-3','p3_123'),@('2-2-3','p3_223'),@('1-2-2-3','p3_1223'))){ $i=[Drawing.Bitmap]::new((Resolve-Path "$d/$($it[1]).png").Path)
  $g.DrawImage($i,[Drawing.Rectangle]::new($k*500+10,60,480,440),27,28,12,11,'Pixel')
  for($n=0;$n -le 12;$n++){ $g.DrawLine($pen,$k*500+10+$n*40,60,$k*500+10+$n*40,500) }; for($n=0;$n -le 11;$n++){ $g.DrawLine($pen,$k*500+10,60+$n*40,$k*500+490,60+$n*40) }
  $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$k*500+10,12); $k++ }
$z.Save((Join-Path (Get-Location) "$d/jaw_zoom.png"))
