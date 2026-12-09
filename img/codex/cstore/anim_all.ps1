# 8-frame staff sheets for the convenience-store game: 0-3 walk (body bob, feet step in turn), 4-7 work (held item moves, body fixed)
# usage: anim_all.ps1 <key>   (reads img/codex/cstore/<key>.png, writes img/codex/cstore/out/<key>.png)
param([string]$Key)
Add-Type -AssemblyName System.Drawing
# item box x0,y0,x1,y1 쨌 pivot (hand) 쨌 mode rot (angles) / lift (dy) / bob
$cfg=@{
 npc_bartender=@{box=@(38,33,50,47); pv=@(41.5,44.5); mode='lift'; v=@(0,-1,-2,-1)}
 npc_bard     =@{mode='bob'}
 alchemist    =@{box=@(41,26,50,38); pv=@(44.5,38.5); mode='rot'; v=@(0,8,0,-8)}
 inspector    =@{box=@(48,29,58,45); pv=@(50.5,43.5); mode='rot'; v=@(0,10,0,-10)}
 shield       =@{mode='bob'}
 ev_swampshop =@{box=@(41,28,51,41); pv=@(44.5,41.5); mode='rot'; v=@(0,-20,0,25)}
 ev_cryshop   =@{box=@(41,33,54,47); pv=@(44.5,43.5); mode='rot'; v=@(0,6,0,-6)}
 ev_trader    =@{box=@(46,13,62,41); pv=@(49.5,40.5); mode='rot'; v=@(0,10,0,-10)}
}
$c=$cfg[$Key]
$s=New-Object System.Drawing.Bitmap ([IO.Path]::GetFullPath("img\codex\cstore\$Key.png"))
$px=@{}; $fl=99; $fr=0
for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $q=$s.GetPixel($x,$y); if($q.A -gt 0){ $px["$x,$y"]=$q; if($y -eq 62){ if($x -lt $fl){$fl=$x}; if($x -gt $fr){$fr=$x} } } } }
function InItem([int]$x,[int]$y){ if($c.mode -eq 'bob'){ return $false }; $b=$c.box; $x -ge $b[0] -and $y -ge $b[1] -and $x -le $b[2] -and $y -le $b[3] }
$mid=[math]::Floor(($fl+$fr)/2)
function Foot([int]$x,[int]$y){ if($y -lt 57 -or (InItem $x $y)){ return 0 }; if($x -le $mid){ 1 } else { 2 } }
$o=New-Object System.Drawing.Bitmap 512,64
function Put($f,[int]$x,[int]$y,$col){ if($x -ge 0 -and $x -lt 64 -and $y -ge 0 -and $y -lt 64){ $o.SetPixel($f*64+$x,$y,$col) } }
# walk
for($f=0;$f -lt 4;$f++){
  $bd = if($f % 2 -eq 1){-1}else{0}; $d1 = if($f -eq 3){-2}else{0}; $d2 = if($f -eq 1){-2}else{0}
  foreach($k in $px.Keys){ $p=$k.Split(','); $x=[int]$p[0]; $y=[int]$p[1]; $ft=Foot $x $y
    if($ft -eq 1){ Put $f $x ($y+$d1) $px[$k] } elseif($ft -eq 2){ Put $f $x ($y+$d2) $px[$k] } }
  foreach($k in $px.Keys){ $p=$k.Split(','); $x=[int]$p[0]; $y=[int]$p[1]
    if((Foot $x $y) -eq 0){ Put $f $x ($y+$bd) $px[$k]; if($bd -ne 0 -and $y -eq 56){ Put $f $x 56 $px[$k] } } } }
# work
$ol=[System.Drawing.ColorTranslator]::FromHtml('#3a1206')
for($i=0;$i -lt 4;$i++){ $f=4+$i
  if($c.mode -eq 'bob'){ # sway to the rhythm: everything above the feet sinks 1 on frames 5 and 7
    $dn = if($i % 2 -eq 1){1}else{0}
    for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ $sy = if($y -ge 57 -or $dn -eq 0){$y}else{$y-$dn}; if($px.ContainsKey("$x,$sy")){ Put $f $x $y $px["$x,$sy"] } } }
    continue }
  foreach($k in $px.Keys){ $p=$k.Split(','); $x=[int]$p[0]; $y=[int]$p[1]; if(-not (InItem $x $y)){ Put $f $x $y $px[$k] } }
  if($c.mode -eq 'lift'){ $dy=$c.v[$i]
    foreach($k in $px.Keys){ $p=$k.Split(','); $x=[int]$p[0]; $y=[int]$p[1]; if(InItem $x $y){ Put $f $x ($y+$dy) $px[$k] } }
    continue }
  $a=[double]$c.v[$i]*[math]::PI/180; $ca=[math]::Cos($a); $sa=[math]::Sin($a); $hx=$c.pv[0]; $hy=$c.pv[1]
  for($y=0;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){
    $dx=$x+0.5-$hx; $dy=$y+0.5-$hy; $sx=[int][math]::Floor($hx + $dx*$ca + $dy*$sa); $sy=[int][math]::Floor($hy - $dx*$sa + $dy*$ca)
    if($px.ContainsKey("$sx,$sy") -and (InItem $sx $sy)){ Put $f $x $y $px["$sx,$sy"] } } }
  if($c.v[$i] -ne 0){ $add=@() # outline repair around the rotated item
    $b=$c.box; for($y=[math]::Max(0,$b[1]-8);$y -lt [math]::Min(64,$b[3]+9);$y++){ for($x=[math]::Max(0,$b[0]-8);$x -lt [math]::Min(64,$b[2]+9);$x++){ if($o.GetPixel($f*64+$x,$y).A -ne 0){continue}
      foreach($d in @(@(1,0),@(-1,0),@(0,1),@(0,-1))){ $nx=$x+$d[0]; $ny=$y+$d[1]; if($nx -lt 0 -or $nx -ge 64 -or $ny -lt 0 -or $ny -ge 64){continue}
        $q=$o.GetPixel($f*64+$nx,$ny); if($q.A -ne 0 -and ($q.R -gt 90 -or $q.G -gt 60 -or $q.B -gt 60)){ $add+=,@($x,$y); break } } } }
    foreach($p in $add){ Put $f $p[0] $p[1] $ol } } }
New-Item -ItemType Directory -Force img\codex\cstore\out | Out-Null
$o.Save([IO.Path]::GetFullPath("img\codex\cstore\out\$Key.png"))
"$Key feet $fl..$fr mid $mid"



