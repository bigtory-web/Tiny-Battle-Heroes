# Make doubled dark outline 1px everywhere except the confirmed face box. In: bl_hi.png  Out: bl_one.png, bl_one_black.png
Add-Type -AssemblyName System.Drawing
function Open-Bmp($p){$t=[Drawing.Bitmap]::FromFile($p);$b=New-Object Drawing.Bitmap $t;$t.Dispose();,$b}
$b=Open-Bmp "$PSScriptRoot\bl_hi.png"
$line=[Drawing.ColorTranslator]::FromHtml('#3a190b'); $L=@{}; $L[$line.ToArgb()]=1; $L[[Drawing.ColorTranslator]::FromHtml('#3d0704').ToArgb()]=1
$dirs=@(@(1,0),@(-1,0),@(0,1),@(0,-1))
function IsLine($x,$y){ $c=$b.GetPixel($x,$y); $c.A -and $L[$c.ToArgb()] }
# a line pixel is needed if it touches the background or separates two different colours
function Needed($x,$y){ $seen=@{}; foreach($d in $dirs){ $c=$b.GetPixel($x+$d[0],$y+$d[1]); if(-not $c.A){return $true}; if(-not $L[$c.ToArgb()]){$seen[$c.ToArgb()]=1} }; return ($seen.Count -ge 1) }
$n=0
foreach($y in 1..62){foreach($x in 1..62){
  if($x -ge 30 -and $x -le 42 -and $y -ge 38 -and $y -le 45){continue}
  if($x -ge 33 -and $x -le 39 -and $y -ge 46 -and $y -le 48){continue}  # collar V
  if(-not (IsLine $x $y)){continue}
  foreach($d in $dirs){
    $a=$b.GetPixel($x+$d[0],$y+$d[1]); $ox=$x-$d[0]; $oy=$y-$d[1]
    if(-not $a.A -or $L[$a.ToArgb()] -or -not (IsLine $ox $oy) -or -not (Needed $ox $oy)){continue}
    $other=$false; foreach($e in $dirs){ $c=$b.GetPixel($x+$e[0],$y+$e[1]); if(-not $c.A -or (-not $L[$c.ToArgb()] -and $c.ToArgb() -ne $a.ToArgb())){$other=$true} }
    if(-not $other){ $b.SetPixel($x,$y,$a); $n++; break }
  }
}}
$b.Save("$PSScriptRoot\bl_one.png"); "thinned $n"
$blk=[Drawing.ColorTranslator]::FromHtml('#0c0a0a'); $k=New-Object Drawing.Bitmap $b
foreach($y in 0..63){foreach($x in 0..63){ $c=$k.GetPixel($x,$y); if($c.A -and $L[$c.ToArgb()]){$k.SetPixel($x,$y,$blk)} }}
$k.Save("$PSScriptRoot\bl_one_black.png")
$z=New-Object Drawing.Bitmap (3*400+32),500; $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(110,110,120)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=New-Object Drawing.Font 'Malgun Gothic',18
$i=0; foreach($v in @(@("bl_hi.png",([string][char]0xC804)),@("bl_one.png",([string][char]0xAC08+[char]0xC0C9+' 1'+[char]0xCE78)),@("bl_one_black.png",([string][char]0xAC80+[char]0xC815+' 1'+[char]0xCE78)))){
  $s=Open-Bmp "$PSScriptRoot\$($v[0])"; $g.DrawString($v[1],$f,[Drawing.Brushes]::White,($i*416+8),4)
  $g.DrawImage($s,(New-Object Drawing.Rectangle ($i*416),40,400,460),12,18,40,46,'Pixel'); $i++}
$z.Save("$PSScriptRoot\blone.png")
