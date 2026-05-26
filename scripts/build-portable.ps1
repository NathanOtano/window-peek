[CmdletBinding()]
param(
  [string]$Ahk2ExePath,
  [string]$AutoHotkeyBasePath
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path $repoRoot "window-peek.ahk"
$distDir = Join-Path $repoRoot "dist"
$outputExe = Join-Path $distDir "WindowPeek.exe"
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

if ([string]::IsNullOrWhiteSpace($Ahk2ExePath)) {
  $Ahk2ExePath = Resolve-ExistingPath @(
    (Resolve-CommandSource "Ahk2Exe.exe"),
    (Join-Path $env:ProgramFiles "AutoHotkey\Compiler\Ahk2Exe.exe"),
    (Join-Path $env:ProgramFiles "AutoHotkey\v2\Compiler\Ahk2Exe.exe"),
    (Join-Path ${env:ProgramFiles(x86)} "AutoHotkey\Compiler\Ahk2Exe.exe")
  )
}

if ([string]::IsNullOrWhiteSpace($Ahk2ExePath)) {
  throw "Ahk2Exe.exe was not found. Install the AutoHotkey compiler, then rerun this script."
}

if ([string]::IsNullOrWhiteSpace($AutoHotkeyBasePath)) {
  $AutoHotkeyBasePath = Resolve-ExistingPath @(
    (Resolve-CommandSource "AutoHotkey64.exe"),
    (Join-Path $env:ProgramFiles "AutoHotkey\v2\AutoHotkey64.exe"),
    (Join-Path $env:ProgramFiles "AutoHotkey\v2.0.22\AutoHotkey64.exe")
  )
}

if ([string]::IsNullOrWhiteSpace($AutoHotkeyBasePath)) {
  throw "AutoHotkey64.exe was not found. Install AutoHotkey v2 or pass -AutoHotkeyBasePath."
}

New-Item -ItemType Directory -Force -Path $distDir | Out-Null

& $Ahk2ExePath /in $sourcePath /out $outputExe /base $AutoHotkeyBasePath
if ($LASTEXITCODE -ne 0) {
  throw "Ahk2Exe failed with exit code $LASTEXITCODE."
}

$hash = Get-FileHash -Algorithm SHA256 -LiteralPath $outputExe
$line = "$($hash.Hash.ToLowerInvariant())  WindowPeek.exe"
Set-Content -LiteralPath $sumsPath -Value $line -Encoding utf8

[pscustomobject]@{
  exe = $outputExe
  sha256 = $hash.Hash.ToLowerInvariant()
  size = (Get-Item -LiteralPath $outputExe).Length
  sums = $sumsPath
} | ConvertTo-Json
