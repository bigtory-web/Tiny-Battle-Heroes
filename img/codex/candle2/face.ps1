# Stamp the face approved on Bloom (bl_white.png), iris in her hair colour. -Dx/-Dy = left-eye position relative to Bloom.
param([string]$In='candle2.png', [int]$Dx=-1, [int]$Dy=0, [string]$Out='candle_a_final.png', [switch]$FaceOnly)
Add-Type -AssemblyName System.Drawing
function Open-Bmp($p){$t=[Drawing.Bitmap]::FromFile($p);$b=New-Object Drawing.Bitmap $t;$t.Dispose();,$b}
function Clr($h){[Drawing.ColorTranslator]::FromHtml($h)}
$f=Open-Bmp "$PSScriptRoot\..\hair3\bl_white.png"; $b=Open-Bmp "$PSScriptRoot\$In"
$map=@{}
$map[(Clr '#591e0d').ToArgb()]=Clr '#5c140d'; $map[(Clr '#964c11').ToArgb()]=Clr '#a23316'; $map[(Clr '#d38721').ToArgb()]=Clr '#e2781e'
$skin=Clr '#fdd2a6'; $line=Clr '#3f2118'; $mid=Clr '#8a2a18'
$face=@{}; foreach($h in '#fdd2a6','#591e0d','#964c11','#d38721','#fcfcfa'){$face[(Clr $h).ToArgb()]=1}
$lines=@{}; foreach($h in '#3a190b','#3d0704'){$lines[(Clr $h).ToArgb()]=1}
$done=@{}
foreach($y in 38..45){foreach($x in 30..41){
  $c=$f.GetPixel($x,$y); $take=[bool]$face[$c.ToArgb()]
  if(-not $take -and $lines[$c.ToArgb()]){ foreach($ey in -1..1){foreach($ex in -1..1){ if($face[$f.GetPixel($x+$ex,$y+$ey).ToArgb()]){$take=$true} }} }
  if($take){ $o=$(if($lines[$c.ToArgb()]){$line}elseif($map[$c.ToArgb()]){$map[$c.ToArgb()]}else{$c}); $b.SetPixel($x+$Dx,$y+$Dy,$o); $done["$($x+$Dx),$($y+$Dy)"]=1 }
}}
# left jaw: 1 skin under the left white, then the line with 2 cells to its left
$lx=32+$Dx; $ly=40+$Dy
$b.SetPixel($lx,$ly+3,$skin); $b.SetPixel($lx-1,$ly+3,$line); foreach($x in ($lx-2)..$lx){$b.SetPixel($x,$ly+4,$line)}
foreach($y in $ly..($ly+2)){$b.SetPixel($lx-1,$y,$skin); $b.SetPixel($lx-2,$y,$line)}
if($FaceOnly){$b.Save("$PSScriptRoot\$Out"); exit}
# 1px outline in the head: turn the inner pixel of every 2x2 dark block into its neighbour colour
function Dk($x,$y){$c=$b.GetPixel($x,$y); $c.A -and $c.R -lt 100 -and $c.G -lt 45}
foreach($y in 8..($ly-3)){foreach($x in 4..58){
  if(-not((Dk $x $y) -and (Dk ($x+1) $y) -and (Dk $x ($y+1)) -and (Dk ($x+1) ($y+1)))){continue}
  $hit=$false
  foreach($q in @(@($x,$y),@(($x+1),$y),@($x,($y+1)),@(($x+1),($y+1)))){ if($hit){break}
    $near=@(@(1,0),@(-1,0),@(0,1),@(0,-1) | ForEach-Object { $b.GetPixel($q[0]+$_[0],$q[1]+$_[1]) })
    if($near | Where-Object {-not $_.A}){continue}
    $col=$near | Where-Object {-not($_.R -lt 100 -and $_.G -lt 45)} | Select-Object -First 1
    if($col){$b.SetPixel($q[0],$q[1],$col); $hit=$true} }
}}
# hair meets the brow directly: no dark cells stacked on the left brow
foreach($x in $lx..($lx+2)){ if(Dk $x ($ly-2)){$b.SetPixel($x,$ly-2,(Clr '#c9632c'))} }
$b.Save("$PSScriptRoot\$Out")
$orig=Open-Bmp (Resolve-Path "$PSScriptRoot\..\..\p\candle.png").Path
$z=New-Object Drawing.Bitmap (3*520+32),560; $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(110,110,120)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$font=New-Object Drawing.Font 'Malgun Gothic',18
$i=0; foreach($v in @(@($orig,'원본'),@((Open-Bmp "$PSScriptRoot\$In"),'코덱스 새 안'),@($b,'수정(얼굴 규칙)'))){
  $g.DrawString($v[1],$font,[Drawing.Brushes]::White,($i*536+8),4)
  $g.DrawImage($v[0],(New-Object Drawing.Rectangle ($i*536),40,520,520),6,8,56,56,'Pixel'); $i++}
$z.Save("$PSScriptRoot\compare.png")
