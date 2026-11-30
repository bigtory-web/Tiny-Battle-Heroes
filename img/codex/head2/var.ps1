# align each variant to the head stamp by its face pixels, paste the face back, recolour iris, show side by side
Add-Type -AssemblyName System.Drawing
$d='img/codex/head2'
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
function Fin($v,$n,[int]$dx,[int]$dy,$col){
  $b=Load "$d/${n}_base.png"; $s=Load "$d/v/$v.png"; $best=1e12; $bx=0; $by=0
  foreach($oy in -6..6){ foreach($ox in -6..6){ $sum=0; for($y=38+$dy;$y -le 43+$dy;$y+=1){ for($x=31+$dx;$x -le 40+$dx;$x++){ $c=$b.GetPixel($x,$y); $p=$s.GetPixel($x+$ox,$y+$oy); $sum+= $(if($p.A){[Math]::Abs($p.R-$c.R)+[Math]::Abs($p.G-$c.G)+[Math]::Abs($p.B-$c.B)}else{500}) } }; if($sum -lt $best){$best=$sum;$bx=$ox;$by=$oy} } }
  # keep the variant where it is (feet stay on the ground): stamp the face at its offset
  $o=[Drawing.Bitmap]::new($s); for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $c=$o.GetPixel($x,$y); if($c.A -and $c.R -gt 170 -and $c.B -gt 140 -and $c.G -lt 90){ $o.SetPixel($x,$y,(C "461205")) } } }
  for($y=37+$dy;$y -le 44+$dy;$y++){ for($x=30+$dx;$x -le 40+$dx;$x++){ $c=$b.GetPixel($x,$y); if($c.A){ $o.SetPixel($x+$bx,$y+$by,$c) } } }
  foreach($e in @(@(33,39),@(38,38))){ $k=0; foreach($h in $col){ foreach($i in 0,1){ $x=$e[0]+$i+$dx+$bx; $y=$e[1]+$k+$dy+$by; $c=$o.GetPixel($x,$y); if(-not ($c.R -gt 215 -and $c.G -gt 200)){ $o.SetPixel($x,$y,(C $h)) } }; $k++ } }
  "$v offset $bx,$by"
  $o.Save((Join-Path (Get-Location) "$d/v/${v}_fin.png")); ,$o }
$z=[Drawing.Bitmap]::new(1600,860); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',20,[Drawing.FontStyle]::Bold); $row=0
foreach($r in @(@('tree','worldtree','t',2,-1,@('1e2606','4a6410','a8c830')),@('pup','pup','p',-1,-2,@('2e0e06','8a2410','ee7a20')))){
  $items=@(,@('now',(Load "img/p/$($r[1]).png")))
  foreach($i in 1..3){ $res=Fin "$($r[2])$i" $r[0] $r[3] $r[4] $r[5]; $res | Where-Object { $_ -is [string] } | Write-Host; $items+=,@("$($r[2].ToUpper())$i",($res | Where-Object { $_ -is [Drawing.Bitmap] })) }
  $k=0; foreach($it in $items){ $g.DrawImage($it[1],$k*400+8,$row*430+30,384,384); $g.DrawImage($it[1],$k*400+320,$row*430+10,64,64); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$k*400+10,$row*430+8); $k++ }
  $row++ }
$z.Save((Join-Path (Get-Location) "$d/variants.png"))
