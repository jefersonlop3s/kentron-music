# Empacota o build release do Windows em MSIX para a Microsoft Store.
#
#   powershell -ExecutionPolicy Bypass -File windows/msix/build.ps1 `
#     -Version 0.1.0-alpha.5 -Build 5 `
#     -IdentityName <Package/Identity/Name> -Publisher "CN=..." `
#     -PublisherDisplayName "<nome do editor>"
#
# Antes, compile: windows/installer/build.ps1 -Version X -SoCompilar.
# O pacote sai SEM assinatura: a Microsoft Store assina ao publicar. Os três
# valores de identidade estão no Partner Center, em "Product identity".
param(
  [Parameter(Mandatory = $true)][string]$Version,
  [Parameter(Mandatory = $true)][int]$Build,
  [Parameter(Mandatory = $true)][string]$IdentityName,
  [Parameter(Mandatory = $true)][string]$Publisher,
  [Parameter(Mandatory = $true)][string]$PublisherDisplayName
)

$ErrorActionPreference = "Stop"
# A Store exige quatro números, o primeiro diferente de zero e o último zero, e
# cada envio maior que o anterior: usa o número de build, o mesmo da Google Play.
if ($Build -lt 1 -or $Build -gt 65535) { throw "Build fora de 1..65535: $Build" }
$versaoDoPacote = "1.0.$Build.0"

$app = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$release = Join-Path $app "build\windows\x64\runner\Release"
if (-not (Test-Path -LiteralPath (Join-Path $release "kentron_app.exe"))) {
  throw "Sem build release em $release. Rode windows/installer/build.ps1 -SoCompilar."
}

$makeappx = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\makeappx.exe" -ErrorAction SilentlyContinue |
  Sort-Object { [version]$_.Directory.Parent.Name } | Select-Object -Last 1
if ($null -eq $makeappx) { throw "makeappx.exe não encontrado (Windows SDK)." }

$saida = Join-Path $app "build\windows\msix"
$pasta = Join-Path $saida "conteudo"
if (Test-Path -LiteralPath $pasta) { Remove-Item -LiteralPath $pasta -Recurse -Force }
New-Item -ItemType Directory -Force -Path $pasta | Out-Null
Copy-Item -Path (Join-Path $release "*") -Destination $pasta -Recurse
Copy-Item -Path (Join-Path $PSScriptRoot "Assets") -Destination $pasta -Recurse

$manifesto = Get-Content -LiteralPath (Join-Path $PSScriptRoot "AppxManifest.xml") -Raw -Encoding UTF8
$campos = @{
  '{{IDENTITY_NAME}}'          = $IdentityName
  '{{PUBLISHER}}'              = $Publisher
  '{{PUBLISHER_DISPLAY_NAME}}' = $PublisherDisplayName
  '{{VERSION}}'                = $versaoDoPacote
}
foreach ($campo in $campos.Keys) {
  $manifesto = $manifesto.Replace($campo, [System.Security.SecurityElement]::Escape($campos[$campo]))
}
[System.IO.File]::WriteAllText(
  (Join-Path $pasta "AppxManifest.xml"), $manifesto, [System.Text.UTF8Encoding]::new($false))

$pacote = Join-Path $saida "Kentron-$Version-windows-x64.msix"
& $makeappx.FullName pack /o /d $pasta /p $pacote
if ($LASTEXITCODE -ne 0) { throw "makeappx falhou" }
Get-Item -LiteralPath $pacote | Format-Table Name, Length
