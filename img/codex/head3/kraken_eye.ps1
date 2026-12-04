# Abby eyes: right = mirrored left, gold iris -> hair navy. Still + 8 frames. Run once.
Add-Type -AssemblyName System.Drawing
function Load($p){ $t=[Drawing.Bitmap]::new((Resolve-Path $p).Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose(); ,$b }
$still=Load 'img/p/kraken.png'; $anim=Load 'img/p/kraken_anim.png'; $src=Load 'img/p/kraken.png'
$hi=$src.GetPixel(30,40); $lo=$src.GetPixel(30,43)
# new eye cells, relative to the still
$new=@()
foreach($y in 45..47){ foreach($x in 34..37){ $c=$src.GetPixel($x,$y); if($y -gt 45 -and $x -ge 36){ $c= $(if($y -eq 46){$lo}else{$hi}) }; $new+=,@($x,$y,$c); $new+=,@((80-$x),$y,$c) } }
foreach($n in $new){ $still.SetPixel($n[0],$n[1],$n[2]) }
$still.Save((Join-Path (Get-Location) 'img/codex/head3/kraken_new.png'))
# per frame: left iris right column, right iris left column, iris top row
$at=@(@(31,37,36),@(31,36,36),@(31,36,35),@(31,37,36),@(31,36,38),@(30,36,36),@(30,35,36),@(31,37,36))
foreach($f in 0..7){ $L,$R,$T=$at[$f]; for($i=0;$i -lt $new.Count;$i++){ $n=$new[$i]; $dx=$(if($i%2){$R-43}else{$L-37}); $anim.SetPixel($f*64+$n[0]+$dx,$n[1]+$T-46,$n[2]) } }
$anim.Save((Join-Path (Get-Location) 'img/codex/head3/kraken_anim_new.png'))
$v=[Drawing.Bitmap]::new(1536,768); $g=[Drawing.Graphics]::FromImage($v); $g.Clear([Drawing.Color]::FromArgb(86,96,122)); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
foreach($row in 0,1){ $g.DrawImage($anim,[Drawing.Rectangle]::new(0,($row*384),1536,384),[Drawing.Rectangle]::new(($row*256),0,256,64),'Pixel') }
$v.Save((Join-Path (Get-Location) 'img/codex/head3/kraken_frames.png'))
