# Body in 3 tones per material, sun at about 1 o'clock. In: bl_one.png  Out: bl_body2.png, blbody2.png
Add-Type -AssemblyName System.Drawing
function Open-Bmp($p){$t=[Drawing.Bitmap]::FromFile($p);$b=New-Object Drawing.Bitmap $t;$t.Dispose();,$b}
$src=Open-Bmp "$PSScriptRoot\bl_one.png"; $out=New-Object Drawing.Bitmap $src
# material = dark, mid, light, share of light, share of dark
$mat=@{
  green=@('#51612f','#7c8b43','#a6b555',0.28,0.34)
  navy =@('#1c1e42','#2b2f63','#434c8c',0.22,0.34)
  cream=@('#e2b683','#fbe4bd','#fff5da',0.30,0.28)
  hair =@('#b96a25','#f0b446','#fcd668',0.10,0.34)
  gold =@('#a45d1e','#d98f30','#f6c150',0.28,0.30)
  boot =@('#74381c','#a65823','#d08a36',0.22,0.36)
}
function Kind($x,$y){
  $c=$src.GetPixel($x,$y); if(-not $c.A){return $null}
  $k='{0:x2}{1:x2}{2:x2}' -f $c.R,$c.G,$c.B
  if($k -in '7c8b43','64753c','506030'){return 'green'}
  if($k -eq '262953'){return 'navy'}
  if($k -in 'fce9c5','ffdaa9','f0c38f'){ if($y -le 50 -and $x -ge 31 -and $x -le 43){return 'cream'} else {return 'skin'} }
  if($k -in 'f0b446','e3a13f','b96a25'){ if($x -le 30){return 'hair'} else {return 'gold'} }
  if($k -eq 'd68c31'){ if($y -le 46){return 'hair'} else {return 'gold'} }
  if($y -ge 58 -and $k -in 'c27829','aa5c25','873d23','6d301b'){return 'boot'}
  if($k -eq 'c27829'){return 'gold'}
  return $null
}
foreach($k in @($mat.Keys)){ if($k -ne 'hair'){ $mat[$k][3]=0 } }  # body: 2 tones (mid + shade), hair stays 3
$kind=@{}; foreach($y in 45..63){foreach($x in 0..63){$t=Kind $x $y; if($t){$kind["$x,$y"]=$t}}}
foreach($y in 16..29){foreach($x in 0..63){$c=$src.GetPixel($x,$y); if($c.A -and $c.G -gt $c.R){$kind["$x,$y"]='green'}}} # sprout on the head
$done=@{}
foreach($key in @($kind.Keys)){
  if($done[$key]){continue}
  $t=$kind[$key]; $q=New-Object Collections.Queue; $q.Enqueue($key); $done[$key]=1; $pts=@()
  while($q.Count){ $k=$q.Dequeue(); $x,$y=[int[]]($k -split ','); $pts+=[pscustomobject]@{x=$x;y=$y;p=0.42*$x-0.91*$y}
    foreach($dy in -1..1){foreach($dx in -1..1){$nk="$($x+$dx),$($y+$dy)"; if($kind[$nk] -eq $t -and -not $done[$nk]){$done[$nk]=1;$q.Enqueue($nk)}}}}
  if($t -eq 'skin'){ foreach($p in $pts){$out.SetPixel($p.x,$p.y,[Drawing.ColorTranslator]::FromHtml('#fdd2a6'))}; continue }
  $m=$mat[$t]; $sorted=@($pts | Sort-Object p -Descending); $n=$sorted.Count
  $nl=[math]::Round($n*$m[3]); $nd=[math]::Round($n*$m[4]); if($n -lt 3){$nl=0;$nd=0}
  for($i=0;$i -lt $n;$i++){ $tone=$(if($i -lt $nl){2}elseif($i -ge $n-$nd){0}else{1}); $out.SetPixel($sorted[$i].x,$sorted[$i].y,[Drawing.ColorTranslator]::FromHtml($m[$tone])) }
}
$out.Save("$PSScriptRoot\bl_body2.png")
$orig=Open-Bmp (Resolve-Path "$PSScriptRoot\..\..\p\sprout.png").Path; $prev=Open-Bmp "$PSScriptRoot\bl_body.png"
$z=New-Object Drawing.Bitmap (3*400+32),500; $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(110,110,120)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=New-Object Drawing.Font 'Malgun Gothic',18
$i=0; foreach($v in @(@($orig,'원본'),@($prev,'이전 (몸 3색)'),@($out,'수정 (몸 2색)'))){
  $g.DrawString($v[1],$f,[Drawing.Brushes]::White,($i*416+8),4)
  $g.DrawImage($v[0],(New-Object Drawing.Rectangle ($i*416),40,400,460),12,18,40,46,'Pixel'); $i++}
$z.Save("$PSScriptRoot\blbody2.png")