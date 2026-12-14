# Face rule check for 64x64 hero PNGs (ASCII only on purpose: Windows PowerShell 5.1 reads BOM-less files as ANSI).
#   no args : check 게임/img/p/<id>.png and <id>_anim.png (8 frames, each frame on its own) written in the last 180 s (PostToolUse hook, prints only when something is wrong)
#   -Files a.png,b.png : check those files (manual run, prints OK too)
# Rules (user, 2026-12-06): right eye = mirror of left eye (same white height), right eye 1 row higher,
#   skin under the right eye's outer white column counts 1,2,3 going left, and no column below the eyes goes deeper than 3 (chin row = right-eye bottom + 4).
#   skin left of the left eye (outside, same rows) is 0..1 cell, never 2 or more.
#   -Strict : also the 2026-12-08 sample rules (left skin on every eye row, eye gap 3-4, white-only sclera, left jaw, nothing dark stacked on the brow, 1px head outline)
param([string[]]$Files, [switch]$Strict)
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if ($Files) { $Files = @($Files | ForEach-Object { $_ -split "," }) }
$manual = [bool]$Files
if (-not $Files) {
  $Files = Get-ChildItem (Join-Path $root '게임\img\p') -Filter '*.png' | Where-Object { $_.BaseName -match '^[a-z0-9]+(_anim)?$' -and $_.LastWriteTime -gt (Get-Date).AddSeconds(-180) } | ForEach-Object { $_.FullName }
}
function IsWhite($c) { $c.A -gt 200 -and $c.R -ge 236 -and $c.G -ge 236 -and $c.B -ge 232 -and ([Math]::Max($c.R, [Math]::Max($c.G, $c.B)) - [Math]::Min($c.R, [Math]::Min($c.G, $c.B))) -le 14 }
function IsSkin($c) { $c.A -gt 200 -and $c.R -ge 225 -and $c.G -ge 160 -and $c.B -ge 110 -and $c.B -le 205 -and ($c.R - $c.B) -ge 35 }
function Check($b, $name) {
  $msgs = @()
  # white pixels in the head area -> 8-connected components
  $seen = @{}; $comps = @()
  foreach ($y in 12..52) { foreach ($x in 0..63) {
    if ($seen["$x,$y"] -or -not (IsWhite $b.GetPixel($x, $y))) { continue }
    $q = [Collections.Generic.Queue[object]]::new(); $q.Enqueue(@($x, $y)); $seen["$x,$y"] = 1; $pts = @()
    while ($q.Count) { $p = $q.Dequeue(); $pts += , $p
      foreach ($dy in -1..1) { foreach ($dx in -1..1) { $nx = $p[0] + $dx; $ny = $p[1] + $dy
        if ($nx -ge 0 -and $nx -lt 64 -and $ny -ge 12 -and $ny -le 52 -and -not $seen["$nx,$ny"] -and (IsWhite $b.GetPixel($nx, $ny))) { $seen["$nx,$ny"] = 1; $q.Enqueue(@($nx, $ny)) } } } }
    $xs = $pts | ForEach-Object { $_[0] }; $ys = $pts | ForEach-Object { $_[1] }
    $comps += [pscustomobject]@{ minX = ($xs | Measure-Object -Minimum).Minimum; maxX = ($xs | Measure-Object -Maximum).Maximum; minY = ($ys | Measure-Object -Minimum).Minimum; maxY = ($ys | Measure-Object -Maximum).Maximum; n = $pts.Count }
  } }
  $comps = @($comps | Where-Object { $_.n -ge 2 -and ($_.maxY - $_.minY) -le 3 -and ($_.maxX - $_.minX) -le 2 })
  $L = $null; $R = $null; $good = $null
  foreach ($a in ($comps | Sort-Object minX)) { foreach ($c in ($comps | Sort-Object minX)) {
    $dx = $c.maxX - $a.maxX
    if ($dx -ge 5 -and $dx -le 14 -and [Math]::Abs($c.minY - $a.minY) -le 2) {
      if (-not $L) { $L = $a; $R = $c }
      if (-not $good -and (IsSkin $b.GetPixel($c.maxX, [Math]::Min(63, $c.maxY + 1)))) { $good = @($a, $c) } } } }
  if ($good) { $L = $good[0]; $R = $good[1] }  # prefer a pair with skin right under the right eye (skips white crowns, collars)
  if (-not $L) { return $null }
  $yb = $R.maxY; $xw = $R.maxX
  if (($L.maxY - $L.minY) -ne ($R.maxY - $R.minY)) { $msgs += "eye height differs (left $($L.maxY - $L.minY + 1) rows, right $($R.maxY - $R.minY + 1) rows)" }
  if ($R.minY -ne $L.minY - 1) { $msgs += "right eye must start 1 row above the left eye (left top y=$($L.minY), right top y=$($R.minY))" }
  function Run($x) { $n = 0; $y = $yb + 1; while ($y -lt 64 -and (IsSkin $b.GetPixel($x, $y))) { $n++; $y++ }; $n }
  $want = @(1, 2, 3); $got = @(); foreach ($i in 0..2) { $got += (Run ($xw - $i)) }
  if (($got -join ',') -ne '1,2,3') { $msgs += "skin under right eye (outer column inwards) is $($got -join '-'), must be 1-2-3" }
  $lx = $L.minX - 1; $ls = 0; while ($lx -ge 0 -and (IsSkin $b.GetPixel($lx, $L.maxY))) { $ls++; $lx-- }
  if ($ls -gt 1) { $msgs += "skin left of the left eye is $ls cells, max is 1" }
  foreach ($x in ($L.maxX)..($xw - 3)) { $deep = Run $x; if ($deep -gt 3) { $msgs += "column x=$x has $deep skin cells under the eye, chin must stop at 3 (1-2-3, not 1-2-3-$deep)"; break } }
  if ($Strict) {
    function Dark($x, $y) { $c = $b.GetPixel($x, $y); $c.A -gt 200 -and $c.R -lt 100 -and $c.G -lt 45 }
    foreach ($y in $L.minY..$L.maxY) { $x = $L.minX - 1; $k = 0; while (IsSkin $b.GetPixel($x, $y)) { $k++; $x-- }; if ($k -gt 1) { $msgs += "skin left of the left eye is $k cells on row $y, max is 1" } }
    $gap = $R.minX - $L.maxX - 5
    if ($gap -lt 3 -or $gap -gt 4) { $msgs += "gap between the irises is $gap, must be 3 (4 allowed)" }
    foreach ($e in $L, $R) { $c = $b.GetPixel($e.minX, $e.minY - 1); if ($c.R -gt 150 -and $c.B -gt 150 -and -not (IsWhite $c) -and -not (IsSkin $c)) { $msgs += "grey shade above the eye white at x=$($e.minX), white must be white only" } }
    $x = $L.minX; $y = $L.maxY
    if (-not ((IsSkin $b.GetPixel($x, $y + 1)) -and (Dark $x ($y + 2)) -and (Dark ($x - 1) ($y + 2)) -and (Dark ($x - 2) ($y + 2)))) { $msgs += "left jaw: under the left white must be 1 skin, then the jaw line, with 2 line cells to its left" }
    if (@(0..2 | Where-Object { Dark ($L.minX + $_) ($L.minY - 2) }).Count -ge 2) { $msgs += "dark cells stacked on the left brow, brow must be one line" }
    if (@(-2..0 | Where-Object { Dark ($R.minX + $_) ($R.minY - 2) }).Count -ge 2) { $msgs += "dark cells stacked on the right brow, brow must be one line" }
    $thick = @(); foreach ($y in 14..($L.minY - 3)) { foreach ($x in 1..61) { if ((Dark $x $y) -and (Dark ($x + 1) $y) -and (Dark $x ($y + 1)) -and (Dark ($x + 1) ($y + 1))) { $thick += "($x,$y)" } } }
    if ($thick) { $msgs += "outline is 2 cells thick at $($thick -join ' ')" }
  }
  return ,$msgs
}
$bad = @()
foreach ($f in $Files) {
  $name = Split-Path $f -Leaf
  $t = [Drawing.Bitmap]::new((Resolve-Path $f).Path); $img = [Drawing.Bitmap]::new($t); $t.Dispose()
  if ($img.Height -ne 64 -or ($img.Width -ne 64 -and $img.Width -ne 512)) { $img.Dispose(); continue }
  $n = $img.Width / 64; $ok = $true; $seenAny = $false
  foreach ($fr in 0..($n - 1)) {
    $b = $img.Clone([Drawing.Rectangle]::new($fr * 64, 0, 64, 64), $img.PixelFormat)
    $label = if ($n -gt 1) { "$name frame $($fr + 1)" } else { $name }
    $m = Check $b $label; $b.Dispose()
    if ($null -eq $m) { if ($manual) { Write-Output "$label : eye whites not found (skipped)" }; continue }
    $seenAny = $true
    if (@($m).Count) { $ok = $false; $bad += "$label : " + (@($m) -join "; ") }
  }
  if ($manual -and $ok -and $seenAny) { Write-Output "$name : OK (1-2-3, eyes mirrored, right eye 1 higher, left skin 0-1)" }
  $img.Dispose()
}
if ($bad) { $bad | ForEach-Object { if ($manual) { Write-Output "FAIL $_" } else { [Console]::Error.WriteLine("FACE CHECK: $_") } }; if (-not $manual) { exit 2 } }
