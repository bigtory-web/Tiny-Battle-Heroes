# Bloom hair rules: 3 colors, light band from top going down-right ~30deg, dark outer/face edge, few strands
Set-Location "$PSScriptRoot"
Add-Type -AssemblyName System.Drawing
function Open-Bmp($p){$t=[Drawing.Bitmap]::FromFile((Resolve-Path $p).Path);$b=New-Object Drawing.Bitmap $t;$t.Dispose();,$b}
function Clr($h){[Drawing.ColorTranslator]::FromHtml($h)}
$hi=Clr '#fcd668'; $mid=Clr '#f0b446'; $sh=Clr '#cc8230'; $line=Clr '#3a190b'; $skin=Clr '#fdd2a6'
$hairSet=@{}; foreach($h in '#f0b446','#d68c31','#c27829'){$hairSet[(Clr $h).ToArgb()]=1}
foreach($k in '3','4'){
  $s=Open-Bmp "bl_gap${k}b.png"; $b=New-Object Drawing.Bitmap $s
  # bang parting between the eyes (not a bowl cut)
  foreach($x in 35,36){ $b.SetPixel($x,38,$skin); $b.SetPixel($x,37,$line) }
  $b.SetPixel(34,38,$line); $b.SetPixel(37,38,$line)
  $mask=@()
  foreach($y in 26..44){foreach($x in 18..46){ if($hairSet[$b.GetPixel($x,$y).ToArgb()]){$mask+=,@($x,$y)} }}
  foreach($p in $mask){ $x=$p[0]; $y=$p[1]
    $band=29 + 0.55*($x-28)
    $c=$mid
    if($x -ge 27 -and $x -le 43 -and $y -ge $band-1 -and $y -lt $band+1){$c=$hi}
    if($y -ge 40 -or ($y -ge 37 -and $x -le 26)){$c=$sh}
    $b.SetPixel($x,$y,$c) }
  # a few strands only
  foreach($q in @(@(27,33),@(26,34),@(26,35),@(25,36), @(32,35),@(31,36),@(31,37), @(40,36),@(41,37),@(41,38))){
    if($mask | Where-Object {$_[0] -eq $q[0] -and $_[1] -eq $q[1]}){ $b.SetPixel($q[0],$q[1],$sh) } }
  # outer silhouette and hair-face boundary are dark
  $n=0
  foreach($p in $mask){ $x=$p[0]; $y=$p[1]
    foreach($d in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){ $c=$b.GetPixel($x+$d[0],$y+$d[1])
      if((-not $c.A) -or $c.ToArgb() -eq $skin.ToArgb()){ $b.SetPixel($x,$y,$line); $n++; break } } }
  $b.Save("$PSScriptRoot\bl_gap${k}h.png"); "gap$k hair=$($mask.Count) edge=$n"
}
$z=New-Object Drawing.Bitmap (3*400+32),380; $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(60,60,70)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=New-Object Drawing.Font 'Malgun Gothic',18
$i=0; foreach($p in @(@('..\..\p\sprout.png','원본'),@('bl_gap3h.png','3칸 + 머리'),@('bl_gap4h.png','4칸 + 머리'))){
 $g.DrawString($p[1],$f,[Drawing.Brushes]::White,($i*416+8),4)
 $g.DrawImage((Open-Bmp $p[0]),(New-Object Drawing.Rectangle ($i*416),40,400,340),12,19,40,34,'Pixel'); $i++}
$z.Save("$PSScriptRoot\blhair.png")
