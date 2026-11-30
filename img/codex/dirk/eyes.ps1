# C1 with other eye styles
Add-Type -AssemblyName System.Drawing
$d='img/codex/dirk'
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
foreach($st in 'sleepy','sparkle','lashes','brave'){
  & .claude/skills/game-art-hero/scripts/stamp_face.ps1 -Target "$d/c1.png" -Out "$d/tmp.png" -LeftEye '32,37' -Style $st
  $t=[Drawing.Bitmap]::new((Resolve-Path "$d/tmp.png").Path); $o=[Drawing.Bitmap]::new($t); $t.Dispose()
  for($y=36;$y -le 41;$y++){ $o.SetPixel(28,$y,(C '65281d')); $o.SetPixel(29,$y,(C '3d0802')) }
  $o.Save((Join-Path (Get-Location) "$d/c_$st.png")) }
Remove-Item "$d/tmp.png"
$z=[Drawing.Bitmap]::new(2000,780); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',18,[Drawing.FontStyle]::Bold); $i=0
foreach($it in @(@('basic (before)','c3'),@('1 sleepy','c_sleepy'),@('2 sparkle','c_sparkle'),@('3 lashes','c_lashes'),@('4 brave','c_brave'))){ $b=[Drawing.Bitmap]::new((Resolve-Path "$d/$($it[1]).png").Path); $g.DrawImage($b,[int]($i*400+200-$b.Width*3),[int](400-$b.Height*6),$b.Width*6,$b.Height*6); $g.DrawImage($b,$i*400+170,410,$b.Width,$b.Height); $g.DrawImage($b,[Drawing.Rectangle]::new($i*400+40,490,320,280),26,30,20,18,'Pixel'); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$i*400+10,8); $i++ }
$z.Save((Join-Path (Get-Location) "$d/compare_eyes.png"))
