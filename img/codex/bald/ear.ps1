# jaw: one diagonal from the ear root to the chin (nape hair behind it); ear: 3 shapes, hand-placed
Add-Type -AssemblyName System.Drawing
$d='img/codex/bald'
function C($h){[Drawing.ColorTranslator]::FromHtml("#$h")}
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); $b }
$ink=C '461205'; $skin=C 'f9c99d'; $sh=C 'eaa578'; $hair=C '7a3a22'; $hairD=C '5e2414'
function IsSkin($c){ $c.A -and $c.R -gt 220 -and $c.G -gt 140 -and $c.B -gt 100 }
$ears=[ordered]@{
 A=@(33,@('..oo.....','..osoo...','...ossoo.','...osdsso','....osdso','.....osso','......ooo'))
 B=@(31,@('oo.......','osoo.....','.ossoo...','..osdsoo.','...osdsso','....osdso','.....osso','......ooo'))
 C=@(35,@('ooooo....','ossssooo.','.oosddsso','...oosdso','.....ooso','.......oo'))
}
$imgs=@(,@('now',(Load "$d/bolan_final.png")))
foreach($k in $ears.Keys){ $o=Load "$d/bolan_final.png"
  # old ear -> hair
  for($y=32;$y -le 39;$y++){ for($x=16;$x -le 27;$x++){ if(IsSkin $o.GetPixel($x,$y)){ $o.SetPixel($x,$y,$(if($y -ge 37){$hairD}else{$hair})) } } }
  # jaw
  $jaw=@{39=29;40=30;41=31}
  foreach($y in $jaw.Keys){ for($x=26;$x -lt $jaw[$y];$x++){ if(IsSkin $o.GetPixel($x,$y)){ $o.SetPixel($x,$y,$hairD) } }; $o.SetPixel($jaw[$y],$y,$ink) }
  foreach($y in 39,40){ $o.SetPixel($jaw[$y]+1,$y,$sh) }
  $top=$ears[$k][0]; $rows=$ears[$k][1]
  for($j=0;$j -lt $rows.Count;$j++){ for($i=0;$i -lt 9;$i++){ $ch=$rows[$j][$i]; if($ch -ne '.'){ $o.SetPixel(20+$i,$top+$j,$(if($ch -eq 'o'){$ink}elseif($ch -eq 'd'){$sh}else{$skin})) } } }
  $o.Save((Join-Path (Get-Location) "$d/ear_$k.png")); $imgs+=,@($k,$o) }
$z=[Drawing.Bitmap]::new(1600,660); $g=[Drawing.Graphics]::FromImage($z); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
$f=[Drawing.Font]::new('Arial',18,[Drawing.FontStyle]::Bold); $i=0
foreach($it in $imgs){ $b=$it[1]
  $g.DrawImage($b,[Drawing.Rectangle]::new($i*400+8,40,384,336),18,24,24,21,'Pixel'); $g.DrawImage($b,[Drawing.Rectangle]::new($i*400+72,390,256,256),0,0,64,64,'Pixel'); $g.DrawImage($b,$i*400+320,580,64,64); $g.DrawString($it[0],$f,[Drawing.Brushes]::White,$i*400+10,8); $i++ }
$z.Save((Join-Path (Get-Location) "$d/ears.png"))
