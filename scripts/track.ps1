[CmdletBinding()]
param([switch]$Offline,[switch]$FailOnChange)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$base=(Get-Content -LiteralPath (Join-Path $root 'docs/android.rev') -Raw).Trim()
if ($base -notmatch '^[a-f0-9]{40}$') { throw 'Invalid upstream revision' }
$url='https://codeberg.org/readeck/readeck-android.git'
if ($Offline) {
    $head=git -C (Join-Path $root '.upstream') rev-parse HEAD
} else {
    $line=git -c http.version=HTTP/1.1 ls-remote --exit-code $url HEAD
    $head=($line -split '\s+')[0]
}
if ($LASTEXITCODE -ne 0 -or $head -notmatch '^[a-f0-9]{40}$') { throw 'Cannot resolve upstream HEAD' }
Write-Output "baseline $base"
Write-Output "observed $head"
if ($base -ne $head) {
    Write-Warning "Review https://codeberg.org/readeck/readeck-android/compare/$base...$head"
    if ($FailOnChange) { throw 'Upstream changed. Review docs/MAPPING.md.' }
}

