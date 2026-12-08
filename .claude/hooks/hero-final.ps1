# Stop hook: review a hero sample before the turn ends, and send it back to Codex up to 3 times. (ASCII only: PowerShell 5.1 reads BOM-less files as ANSI.)
# A sample to review is img/codex/<job>/<name>_final.png. Each new content of that file blocks the stop once; the same content never blocks twice.
# Only the session whose transcript mentions the file is blocked, so other sessions are not interrupted.
param([string]$StateFile = (Join-Path $env:TEMP 'hero-final.state.txt'))
$ErrorActionPreference = 'Stop'
try { [Console]::InputEncoding = [Text.Encoding]::UTF8; $in = [Console]::In.ReadToEnd() | ConvertFrom-Json } catch { exit 0 }
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$files = @(Get-ChildItem (Join-Path $root 'img\codex') -Recurse -Filter '*_final.png' | Where-Object { $_.LastWriteTime -gt (Get-Date).AddHours(-1) })
if (-not $files -or -not $in.transcript_path -or -not (Test-Path $in.transcript_path)) { exit 0 }
$state = @{}
if (Test-Path $StateFile) { Get-Content $StateFile | ForEach-Object { $p = $_ -split '\|'; if ($p.Count -eq 3) { $state[$p[0]] = @($p[1], [int]$p[2]) } } }
$out = @()
foreach ($f in $files) {
  if (-not (Select-String -LiteralPath $in.transcript_path -SimpleMatch $f.Name -Quiet)) { continue }
  $key = $f.FullName.Substring($root.Length + 1)
  $hash = (Get-FileHash $f.FullName).Hash
  $round = 0
  if ($state[$key]) { if ($state[$key][0] -eq $hash) { continue }; $round = $state[$key][1] }
  $round++
  $state[$key] = @($hash, $round)
  $check = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'face-check.ps1') -Strict -Files $f.FullName) -join "`n"
  $fails = $check -match 'FAIL|skipped'
  $out += "HERO REVIEW $key (version $round)"
  $out += $check
  $out += "Now open the image and look: curl texture follows the spiky outline; side hair is hair (not lines) and wraps the face; bangs have no straight or '^^' edge; highlight small, upper right; hair 3 tones, body 2 tones; eyes not deformed."
  if ($round -le 3) {
    $why = if ($fails) { 'The rule check FAILED.' } else { 'The rule check passed.' }
    $out += "$why If anything fails or looks awkward, ask Codex again (retry $round of 3), save the result over this _final.png, and finish. If it all looks right, just finish and show it."
  } else {
    $out += 'All 3 Codex retries are used. Do NOT ask Codex again: show the sample and tell the user what is still awkward.'
  }
}
$state.GetEnumerator() | ForEach-Object { "$($_.Key)|$($_.Value[0])|$($_.Value[1])" } | Set-Content -Encoding utf8 $StateFile
if ($out) { [Console]::Error.WriteLine(($out -join "`n")); exit 2 }
exit 0
