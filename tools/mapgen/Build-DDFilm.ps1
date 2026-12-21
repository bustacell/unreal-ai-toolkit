<#
.SYNOPSIS
  Build the bot-film package unreal\DDFilm (DDFilm.u) with Unreal's compiler (ucc make) and put it into System.
.DESCRIPTION
  Needed once, and after every update of the toolkit that changes unreal\DDFilm. Used by tools\mapgen\Film-Map.ps1.
  Adds one file to the install (System\DDFilm.u); Unreal.ini stays untouched (the build reads a copy that lists the
  package). The sources are copied to <Unreal>\DDFilm\Classes for the build and removed again; a previous DDFilm.u
  is restored when the build fails. Unreal must be closed.
#>
param([string]$Root)
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot)
if (-not $Root) { $Root = (Get-Content -LiteralPath (Join-Path $repo 'config.json') -Raw | ConvertFrom-Json).unrealRoot }
$sys = Join-Path $Root 'System'
$ucc = Join-Path $sys 'ucc.exe'
if (-not (Test-Path -LiteralPath $ucc)) { throw "ucc.exe not found in $sys (config.json unrealRoot)" }
if (Get-Process -Name Unreal, UnrealEd -ErrorAction SilentlyContinue) { throw 'Unreal is running: close it first.' }

$src = Join-Path $repo 'unreal\DDFilm\Classes'
$stage = Join-Path $Root 'DDFilm'
$pkg = Join-Path $sys 'DDFilm.u'
$work = Join-Path $repo 'runtime'
[void][IO.Directory]::CreateDirectory($work)
$ini = Join-Path $work 'DDFilm-make.ini'
$bak = Join-Path $work 'DDFilm.u.bak'

# the game's ini with one more EditPackages line, in a copy
$lines = Get-Content -LiteralPath (Join-Path $sys 'Unreal.ini')
$last = -1
for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^EditPackages=') { $last = $i } }
if ($last -lt 0) { throw 'no EditPackages lines in Unreal.ini' }
$out = for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -notmatch '^EditPackages=DDFilm$') { $lines[$i] }
    if ($i -eq $last) { 'EditPackages=DDFilm' }
}
[IO.File]::WriteAllLines($ini, $out, [Text.Encoding]::Latin1)

if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
[void][IO.Directory]::CreateDirectory((Join-Path $stage 'Classes'))
Copy-Item -Path (Join-Path $src '*.uc') -Destination (Join-Path $stage 'Classes')
if (Test-Path -LiteralPath $pkg) { Move-Item -Force -LiteralPath $pkg $bak }
try {
    Push-Location $sys
    try { $log = & $ucc Editor.MakeCommandlet "-ini=$ini" 2>&1 | ForEach-Object { "$_" } } finally { Pop-Location }
    $bad = @($log | Where-Object { $_ -match 'Error|Failure|Warning.*DDFilm' })
    if (-not (Test-Path -LiteralPath $pkg) -or ($log -match 'Failure')) {
        $bad | ForEach-Object { Write-Host $_ }
        throw 'DDFilm.u was not built (see the lines above and System\ucc.log)'
    }
    $bad | ForEach-Object { Write-Warning $_ }
    if (Test-Path -LiteralPath $bak) { Remove-Item -LiteralPath $bak }
    "built $pkg"
} catch {
    if (Test-Path -LiteralPath $pkg) { Remove-Item -LiteralPath $pkg }
    if (Test-Path -LiteralPath $bak) { Move-Item -Force -LiteralPath $bak $pkg }
    throw
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
}
