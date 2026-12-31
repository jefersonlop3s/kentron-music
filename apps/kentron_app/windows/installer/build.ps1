# Empacota o build release do Windows num instalador Inno Setup.
#
#   powershell -ExecutionPolicy Bypass -File windows/installer/build.ps1 -Version 0.0.0
#
# -SoCompilar para antes do Inno Setup e -SoEmpacotar começa nele: o release assina o
# kentron_app.exe e o kentron_ffi.dll entre os dois (ADR-0065).
#
# Pré-requisitos: Flutter no PATH (ou -Flutter) e Inno Setup 6 (iscc).
param(
  [string]$Version = "0.0.0",
  [string]$Flutter = "flutter",
  [string]$Iscc = "",
  [switch]$SoCompilar,
  [switch]$SoEmpacotar
)

$ErrorActionPreference = "Stop"
if ($Version -notmatch '^(\d+)\.(\d+)\.(\d+)(?:-(.+))?$') {
  throw "Versao invalida para o instalador (esperado X.Y.Z[-pre]): $Version"
}
$major = $Matches[1]; $minor = $Matches[2]; $patch = $Matches[3]; $pre = $Matches[4]
$quarto = 0
if ($pre -and ($pre -match '(\d+)$')) { $quarto = [int]$Matches[1] }
$AppNumericVersion = "$major.$minor.$patch.$quarto"
$app = Resolve-Path (Join-Path $PSScriptRoot "..\..")
Set-Location $app
if (-not $SoEmpacotar) {
  & $Flutter build windows --release
  if ($LASTEXITCODE -ne 0) { throw "flutter build windows falhou" }
}
if ($SoCompilar) { exit 0 }

if ([string]::IsNullOrWhiteSpace($Iscc)) {
  $Iscc = Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'
  if (-not (Test-Path -LiteralPath $Iscc)) {
    $Iscc = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
  }
  if (-not (Test-Path -LiteralPath $Iscc)) {
    throw "ISCC (Inno Setup 6) não encontrado: instale com winget install JRSoftware.InnoSetup"
  }
}
& $Iscc "/DAppVersion=$Version" "/DAppNumericVersion=$AppNumericVersion" (Join-Path $PSScriptRoot "kentron.iss")
if ($LASTEXITCODE -ne 0) { throw "iscc falhou" }
Get-ChildItem (Join-Path $app "build\windows\installer") | Format-Table Name, Length
