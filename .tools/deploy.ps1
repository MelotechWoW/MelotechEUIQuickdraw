#Requires -Version 7.2
param([Parameter(Mandatory)][string]$AddOns)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$name = 'MelotechEUIQuickdraw'
$files = Get-Content (Join-Path $PSScriptRoot 'runtime.txt')
if ($files -match '[/\\:]|^\.') { throw 'Expected runtime filenames only' }
& pwsh -NoProfile -File (Join-Path $PSScriptRoot 'check.ps1')
if ($LASTEXITCODE) { throw 'Validation failed' }
$base = (Resolve-Path -LiteralPath $AddOns).Path
if ((Split-Path $base -Leaf) -ne 'AddOns') { throw 'Expected an AddOns directory' }
$dest = Join-Path $base $name
if ($dest -eq $root) { throw 'Deployment cannot target source' }
if (!(Test-Path -LiteralPath $dest)) { New-Item -ItemType Directory -Path $dest | Out-Null }
if ((Get-Item -LiteralPath $dest).LinkType) { throw 'Refusing linked deployment target' }
foreach ($item in Get-ChildItem -LiteralPath $dest -Force) {
    if ($item.Name -cnotin $files -or $item.PSIsContainer -or $item.LinkType) { throw "Review unexpected destination entry $($item.Name)" }
}
foreach ($file in $files) {
    $source = Join-Path $root $file
    $target = Join-Path $dest $file
    Copy-Item -LiteralPath $source -Destination $target
    if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash) { throw "Mismatch $file" }
}
Write-Host "Verified $($files.Count) runtime files in $dest"
