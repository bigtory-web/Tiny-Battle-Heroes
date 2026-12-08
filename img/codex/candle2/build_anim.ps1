# 8-frame sheet from the approved still only: body and face never change, only the candelabra (and the arm holding it) moves.
Add-Type -AssemblyName System.Drawing
function Clr($h){[Drawing.ColorTranslator]::FromHtml($h)}
$t=[Drawing.Bitmap]::FromFile("$PSScriptRoot\..\..\p\candle.png"); $still=New-Object Drawing.Bitmap $t; $t.Dispose()
$line=Clr '#570e0e'
function InStaff($x,$y){ ($y -ge 29 -and $y -le 52 -and $x -ge 44 -and -not ($y -le 31 -and $x -le 47) -and -not ($x -eq 44 -and $y -le 38) -and -not ($x -eq 45 -and $y -le 33)) -or ($y -ge 53 -and $x -ge 43) }
$body=New-Object Drawing.Bitmap $still; $staff=New-Object Drawing.Bitmap 64,64
foreach($y in 0..63){foreach($x in 0..63){ $c=$still.GetPixel($x,$y); if($c.A -and (InStaff $x $y)){$staff.SetPixel($x,$y,$c); $body.SetPixel($x,$y,[Drawing.Color]::Transparent)} }}
# close the body's outline where the staff was cut away
$cut=New-Object Drawing.Bitmap $body
foreach($y in 1..62){foreach($x in 1..62){ if($staff.GetPixel($x,$y).A){
  foreach($d in @(@(-1,0),@(0,-1),@(0,1))){ $n=$body.GetPixel($x+$d[0],$y+$d[1]); if($n.A -and $n.R -gt 110){$cut.SetPixel($x,$y,$line); break} } } }}
$body=$cut
$sheet=New-Object Drawing.Bitmap 512,64
function Put($f,$img,$dx,$dy){ foreach($y in 0..63){foreach($x in 0..63){ $c=$img.GetPixel($x,$y); if($c.A -and $x+$dx -lt 64 -and $y+$dy -ge 0 -and $y+$dy -lt 64){$sheet.SetPixel($f*64+$x+$dx,$y+$dy,$c)} }} }
# idle 1-4: breathe (upper body 1px up, candelabra 2px on the third)
foreach($f in 0..3){
  $up=$(if($f -eq 1 -or $f -eq 2){1}else{0}); $su=$(if($f -eq 2){2}else{$up})
  foreach($y in 0..63){foreach($x in 0..63){
    $u=$(if(InStaff $x $y){$su}else{$up}); $sy=$(if($y -le 53){$y+$u}else{$y}); if($sy -gt 63){continue}
    $c=$still.GetPixel($x,$sy); if($c.A){$sheet.SetPixel($f*64+$x,$y,$c)} }}
}
# attack 5-8: raise, thrust, hold, pull back
$f=4; foreach($m in @(@(0,-3),@(4,0),@(4,0),@(2,0))){
  $dx=$m[0]; $dy=$m[1]
  Put $f $body 0 0
  if($dx){   # bell sleeve out to a gold cuff, so the hand reads as a separate hand
    foreach($i in 0..$dx){ $x=$f*64+43+$i; $low=$(if($i -ge $dx-1){53}else{52})
      foreach($y in 48..($low-1)){ $sheet.SetPixel($x,$y,(Clr $(if($y -ge $low-2){'#ddb592'}else{'#fae0bb'}))) }
      $sheet.SetPixel($x,47,$line); $sheet.SetPixel($x,$low,$line) }
    foreach($y in 48..52){ $sheet.SetPixel($f*64+43+$dx,$y,(Clr '#fcad22')) } }
  Put $f $staff $dx $dy
  if($dx){   # a round fist closed over the pole, one finger line
    $r=0; foreach($row in '.LLL.','LSSSL','LSTTL','LSSSL','.LLL.'){
      foreach($i in 0..4){ $k=[string]$row[$i]; if($k -ne '.'){ $sheet.SetPixel($f*64+44+$dx+$i,48+$r,(Clr @{L='#570e0e';S='#fdd2a6';T='#e09566'}[$k])) } }; $r++ } }
  $f++
}
$sheet.Save("$PSScriptRoot\candle_anim.png")
# preview 6x: idle row, attack row
$z=New-Object Drawing.Bitmap 1536,768; $g=[Drawing.Graphics]::FromImage($z); $g.Clear((Clr '#55607c')); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($i in 0..7){ $g.DrawImage($sheet,(New-Object Drawing.Rectangle (($i%4)*384),([math]::Floor($i/4)*384),384,384),($i*64),0,64,64,'Pixel') }
$z.Save("$PSScriptRoot\anim_preview.png")
