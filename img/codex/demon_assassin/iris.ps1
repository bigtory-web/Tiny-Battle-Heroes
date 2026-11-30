# the two extra iris shades of the face template (-Iris does not remap them) -> violet
Add-Type -AssemblyName System.Drawing
$d='img/codex/demon_assassin'
foreach($k in 'c3','e3'){ $s=[Drawing.Bitmap]::new((Resolve-Path "$d/$k.png").Path); $o=[Drawing.Bitmap]::new($s)
  for($y=36;$y -le 43;$y++){ for($x=30;$x -le 45;$x++){ $c=$s.GetPixel($x,$y); if($c.A -and $c.B -lt 30 -and $c.R -gt 100 -and $c.G -gt 40 -and $c.G -lt 150){ $o.SetPixel($x,$y,[Drawing.ColorTranslator]::FromHtml($(if($c.R -lt 160){'#5c2088'}else{'#7a2cac'}))) } } }
  $s.Dispose(); $o.Save((Join-Path (Get-Location) "$d/$k.png")) }
