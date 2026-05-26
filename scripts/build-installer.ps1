[CmdletBinding()]
param(
  [string]$IsccPath
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$distDir = Join-Path $repoRoot "dist"
$portableExe = Join-Path $distDir "WindowPeek.exe"
$installerScript = Join-Path $repoRoot "installer\WindowPeek.iss"
$setupExe = Join-Path $distDir "WindowPeekSetup.exe"
$sumsPath = Join-Path $distDir "SHA256SUMS.txt"

function Resolve-ExistingPath {
  param([string[]]$Candidates)

  foreach ($candidate in $Candidates) {
    if (-not [string]::IsNullOrWhiteSpace($candidate) -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
      return (Resolve-Path -LiteralPath $candidate).ProviderPath
    }
  }

  return ""
}

function Resolve-CommandSource {
  param([string]$Name)

  $command = Get-Command $Name -ErrorAction SilentlyContinue
  if ($null -ne $command) {
    return $command.Source
  }

  return ""
}

if (-not (Test-Path -LiteralPath $portableExe -PathType Leaf)) {
  throw "WindowPeek.exe is missing. Run scripts/build-portable.ps1 first."
}

if ([string]::IsNullOrWhiteSpace($IsccPath)) {
  $IsccPath = Resolve-ExistingPath @(
    (Resolve-CommandSource "ISCC.exe"),
    (Join-Path ${env:ProgramFiles(x86)} "Inno Setup 6\ISCC.exe"),
    (Join-Path $env:ProgramFiles "Inno Setup 6\ISCC.exe")
  )
}

if ([string]::IsNullOrWhiteSpace($IsccPath)) {
  throw "ISCC.exe was not found. Install Inno Setup 6 or pass -IsccPath."
}

& $IsccPath $installerScript
if ($LASTEXITCODE -ne 0) {
  throw "Inno Setup failed with exit code $LASTEXITCODE."
}

$hashes = @()
foreach ($asset in @($portableExe, $setupExe)) {
  if (Test-Path -LiteralPath $asset -PathType Leaf) {
    $hash = Get-FileHash -Algorithm SHA256 -LiteralPath $asset
    $hashes += "$($hash.Hash.ToLowerInvariant())  $([System.IO.Path]::GetFileName($asset))"
  }
}

Set-Content -LiteralPath $sumsPath -Value $hashes -Encoding utf8

[pscustomobject]@{
  installer = $setupExe
  size = (Get-Item -LiteralPath $setupExe).Length
  sums = $sumsPath
} | ConvertTo-Json
