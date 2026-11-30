# stamp the approved Willow eyes+brows onto the new heroes, iris in the hair colour
Add-Type -AssemblyName System.Drawing
$d='img/codex/head2'
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
$src=Load 'img/codex/bald/willow_final.png'
$iris=@{ '2e0e06'='top'; '7a3010'='mid'; 'e09024'='bot' }   # right eye middle row x38 is skin-brown in the source: fixed after stamping
function Stamp([string]$in,[string]$out,[int]$lx,[int]$ly,[int]$rshift,$col){
  $o=Load $in; $dy=$ly-39
  foreach($side in @(@(31,35,($lx-32),38,41),@(36,40,($lx-32+$rshift),37,40))){
    for($y=$side[3];$y -le $side[4];$y++){ for($x=$side[0];$x -le $side[1];$x++){ $c=$src.GetPixel($x,$y); if(-not $c.A){continue}
      $k='{0:x2}{1:x2}{2:x2}' -f $c.R,$c.G,$c.B
      if($iris.ContainsKey($k)){ $c=C $col[@('top','mid','bot').IndexOf($iris[$k])] }
      $o.SetPixel($x+$side[2],$y+$dy,$c) } } }
  foreach($e in @(@(33,39),@(38,38))){ $x=$e[0]+($lx-32); if($e[0] -eq 38){ $x+=$rshift }; $k=0; foreach($h in $col){ foreach($i in 0,1){ $c=$o.GetPixel($x+$i,$e[1]+$dy+$k); if($c.R -lt 235 -or $c.G -gt 150 -and $c.B -lt 120){ $o.SetPixel($x+$i,$e[1]+$dy+$k,(C $h)) } }; $k++ } }
  # leftover bottom row of the right eye that Codex drew -> skin
  $rx=38+($lx-32)+$rshift; foreach($i in 0,1){ $o.SetPixel($rx+$i,41+$dy,$o.GetPixel($rx-2,41+$dy)) }
  $o.Save((Join-Path (Get-Location) $out)) }
Stamp "$d/tree.png" "$d/tree_final.png" 34 38 0 @('1e2606','4a6410','a8c830')
Stamp "$d/pup.png" "$d/pup_final.png" 31 37 -1 @('2e0e06','8a2410','ee7a20')
Stamp "$d/pupdraw.png" "$d/pupdraw_final.png" 31 37 -1 @('2e0e06','8a2410','ee7a20')
# tree: the glowing seed gem got lost in snapping; ember: arrow fletching to the bow teal
$t=Load "$d/tree_final.png"; foreach($p in @(@(38,30),@(39,30),@(38,31),@(39,31))){ $t.SetPixel($p[0],$p[1],(C $(if($p[1] -eq 30){"9ffcee"}else{"1fc8b4"}))) }; foreach($p in @(@(37,30),@(37,31),@(40,30),@(40,31),@(38,29),@(39,29),@(38,32),@(39,32))){ $t.SetPixel($p[0],$p[1],(C "1e3c32")) }; $t.Save((Join-Path (Get-Location) "$d/tree_final.png"))
foreach($f in "pup_final","pupdraw_final"){ $t=Load "$d/$f.png"; for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 32;$x++){ $c=$t.GetPixel($x,$y); if($c.A -and $c.B -gt 150 -and $c.R -lt 120){ $t.SetPixel($x,$y,(C $(if($c.G -gt 90){"1f8a8c"}else{"0f4a5a"}))) } } }; $t.Save((Join-Path (Get-Location) "$d/$f.png")) }
$z=[Drawing.Bitmap]::new(1600,820); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',18,[Drawing.FontStyle]::Bold); $i=0
foreach($it in @(@('worldtree now','img/p/worldtree.png'),@('worldtree new',"$d/tree_final.png"),@('ember now','img/p/pup.png'),@('ember new (idle)',"$d/pup_final.png"))){ $b=Load $it[1]
  $g.DrawImage($b,$i*400+8,40,384,384); $g.DrawImage($b,[Drawing.Rectangle]::new($i*400+30,440,340,306),24,26,20,18,'Pixel'); $g.DrawImage($b,$i*400+170,752,64,64); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$i*400+10,8); $i++ }
$z.Save((Join-Path (Get-Location) "$d/compare.png"))
