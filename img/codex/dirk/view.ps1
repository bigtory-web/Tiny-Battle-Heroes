Add-Type -AssemblyName System.Drawing
$d='img/codex/dirk'
$o=[Drawing.Bitmap]::new(2000,500); $g=[Drawing.Graphics]::FromImage($o); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',18,[Drawing.FontStyle]::Bold); $i=0
foreach($it in @(@('knight','img/p/knight.png'),@('now','img/p/assassin.png'),@('A pickpocket',"$d/a.png"),@('B katars',"$d/b.png"),@('C phantom thief',"$d/c.png"))){ if(Test-Path $it[1]){ $s=[Drawing.Bitmap]::new((Resolve-Path $it[1]).Path); $g.DrawImage($s,[int]($i*400+200-$s.Width*3),[int](420-$s.Height*6),$s.Width*6,$s.Height*6); $g.DrawImage($s,$i*400+170,430,$s.Width,$s.Height) }; $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$i*400+10,8); $i++ }
$o.Save((Join-Path (Get-Location) "$d/compare.png"))
