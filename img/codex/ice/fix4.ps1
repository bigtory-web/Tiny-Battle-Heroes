# remove skin dots floating in the bangs: replace with the most common neighbour hair tone
Add-Type -AssemblyName System.Drawing
$t=[Drawing.Bitmap]::new((Resolve-Path "img\codex\ice\ice2_cut2.png").Path); $b=[Drawing.Bitmap]::new($t); $t.Dispose()
$HL=[Drawing.Color]::FromArgb(255,238,233,249); $HM=[Drawing.Color]::FromArgb(255,190,178,222); $HK=[Drawing.Color]::FromArgb(255,130,112,172)
$cells=@(@(32,35),@(39,35),@(40,35),@(29,37),@(30,37),@(31,37),@(32,37),@(38,37),@(39,37),@(40,37))
$n=@(); foreach($s in $cells){ $cnt=@{L=0;M=0;K=0}
 foreach($dy in -1..1){foreach($dx in -1..1){ if($dx -or $dy){ $c=$b.GetPixel($s[0]+$dx,$s[1]+$dy); $k='{0:x2}{1:x2}{2:x2}' -f $c.R,$c.G,$c.B; if($k -eq 'eee9f9'){$cnt.L++}elseif($k -eq 'beb2de'){$cnt.M++}elseif($k -eq '8270ac'){$cnt.K++} }}}
 $n+=,@($s,$(if($cnt.K -gt $cnt.M -and $cnt.K -gt $cnt.L){$HK}elseif($cnt.L -gt $cnt.M){$HL}else{$HM})) }
foreach($e in $n){ $b.SetPixel($e[0][0],$e[0][1],$e[1]) }
$b.Save((Join-Path (Get-Location) "img\codex\ice\ice2_cut3.png"))
