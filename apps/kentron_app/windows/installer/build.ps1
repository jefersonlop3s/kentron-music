# Empacota o build release do Windows num instalador Inno Setup.
#
#   powershell -ExecutionPolicy Bypass -File windows/installer/build.ps1 -Version 0.0.0
#
# Pré-requisitos: Flutter no PATH (ou -Flutter) e Inno Setup 6 (iscc).
param(
  [string]$Version = "0.0.0",
  [string]$Flutter = "flutter",
  [string]$Iscc = ""
)

$ErrorActionPreference = "Stop"
$app = Resolve-Path (Join-Path $PSScriptRoot "..\..")
Set-Location $app
& $Flutter build windows --release
if ($LASTEXITCODE -ne 0) { throw "flutter build windows falhou" }

if ([string]::IsNullOrWhiteSpace($Iscc)) {
  $Iscc = Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'
  if (-not (Test-Path -LiteralPath $Iscc)) {
    $Iscc = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
  }
  if (-not (Test-Path -LiteralPath $Iscc)) {
    throw "ISCC (Inno Setup 6) não encontrado: instale com winget install JRSoftware.InnoSetup"
  }
}
& $Iscc "/DAppVersion=$Version" (Join-Path $PSScriptRoot "kentron.iss")
if ($LASTEXITCODE -ne 0) { throw "iscc falhou" }
Get-ChildItem (Join-Path $app "build\windows\installer") | Format-Table Name, Length
