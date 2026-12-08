# Cut bl_body.png into face / hair / body by coordinate + colour rules, and make the original-previous-current sheet.
Add-Type -AssemblyName System.Drawing
function Open-Bmp($p){$t=[Drawing.Bitmap]::FromFile($p);$b=New-Object Drawing.Bitmap $t;$t.Dispose();,$b}
$src=Open-Bmp "$PSScriptRoot\bl_body.png"
$faceCol=@{}; foreach($h in '#fdd2a6','#591e0d','#964c11','#d38721','#c8b2b5','#fcfcfa','#fdf9f2','#fdf9f3','#f5f4f3','#fcfcfb','#fdfbfa'){$faceCol[[Drawing.ColorTranslator]::FromHtml($h).ToArgb()]=1}
$lines=@{}; foreach($h in '#3a190b','#3d0704'){$lines[[Drawing.ColorTranslator]::FromHtml($h).ToArgb()]=1}
$face=New-Object Drawing.Bitmap 64,64; $hair=New-Object Drawing.Bitmap 64,64; $body=New-Object Drawing.Bitmap 64,64
foreach($y in 0..63){foreach($x in 0..63){
  $c=$src.GetPixel($x,$y); if(-not $c.A){continue}
  $isFace=$false
  if($x -ge 30 -and $x -le 42 -and $y -ge 37 -and $y -le 45){
    if($faceCol[$c.ToArgb()]){$isFace=$true}
    elseif($lines[$c.ToArgb()]){ foreach($d in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){ if($faceCol[$src.GetPixel($x+$d[0],$y+$d[1]).ToArgb()]){$isFace=$true} } }
  }
  if($isFace){$face.SetPixel($x,$y,$c)} elseif($y -ge 45){$body.SetPixel($x,$y,$c)} else {$hair.SetPixel($x,$y,$c)}
}}
function Sheet($items,$out){
  $z=New-Object Drawing.Bitmap ($items.Count*416-16),500; $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(110,110,120)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
  $f=New-Object Drawing.Font 'Malgun Gothic',18
  $i=0; foreach($v in $items){ $g.DrawString($v[1],$f,[Drawing.Brushes]::White,($i*416+8),4); $g.DrawImage($v[0],(New-Object Drawing.Rectangle ($i*416),40,400,460),12,18,40,46,'Pixel'); $i++ }
  $z.Save($out)
}
Sheet @(@($src,'전체'),@($face,'얼굴만'),@($hair,'머리만'),@($body,'몸만')) "$PSScriptRoot\blsplit.png"
Sheet @(@((Open-Bmp (Resolve-Path "$PSScriptRoot\..\..\p\sprout.png").Path),'원본'),@((Open-Bmp "$PSScriptRoot\bl_one.png"),'이전'),@($src,'수정')) "$PSScriptRoot\bl3way.png"
