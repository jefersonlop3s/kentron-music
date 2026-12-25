# Smoke test do instalador Windows (E-010 W1).
#
# Instala em silêncio, confere hash/versão, abre o app e verifica que o
# processo continua vivo, encerra e desinstala, conferindo que não sobrou o
# executável. Funciona tanto por RDP quanto por SSH (sem sessão gráfica, o
# processo sobe e a janela não é inspecionada).
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File smoke-instalador.ps1 `
#     -Instalador C:\caminho\Kentron-vX-windows-x64-setup.exe `
#     -VersaoEsperada 0.1.0-alpha.2
param(
  [Parameter(Mandatory = $true)][string]$Instalador,
  [string]$VersaoEsperada = "",
  [int]$EsperaSegundos = 8
)

$ErrorActionPreference = 'Stop'
$Instalador = (Resolve-Path -LiteralPath $Instalador).Path
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Instalador).Hash.ToLower()
Write-Output "SMOKE_SHA256=$hash"

$app = $null
$processo = $null
$instalou = $false
try {
  $p = Start-Process -FilePath $Instalador `
    -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' `
    -Wait -PassThru
  $instalou = $true
  Write-Output "SMOKE_INSTALL_EXIT=$($p.ExitCode)"
  if ($p.ExitCode -ne 0) { throw "instalador saiu $($p.ExitCode)" }

  $dirs = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\Kentron Music Hub'),
    (Join-Path $env:ProgramFiles 'Kentron Music Hub')
  )
  if (${env:ProgramFiles(x86)}) {
    $dirs += (Join-Path ${env:ProgramFiles(x86)} 'Kentron Music Hub')
  }
  foreach ($d in $dirs) {
    $cand = Join-Path $d 'kentron_app.exe'
    if (Test-Path -LiteralPath $cand) { $app = $cand; break }
  }
  if (-not $app) { throw 'kentron_app.exe nao encontrado apos instalar' }
  $vi = (Get-Item -LiteralPath $app).VersionInfo
  Write-Output "SMOKE_APP=$app"
  Write-Output "SMOKE_VERSION=$($vi.ProductVersion)|$($vi.FileVersion)"
  if ($VersaoEsperada -and -not $vi.ProductVersion.StartsWith($VersaoEsperada)) {
    throw "versao instalada '$($vi.ProductVersion)' nao comeca com '$VersaoEsperada'"
  }

  $processo = Start-Process -FilePath $app -PassThru
  Start-Sleep -Seconds $EsperaSegundos
  $vivo = Get-Process -Name 'kentron_app' -ErrorAction SilentlyContinue
  if (-not $vivo) { throw "app nao ficou vivo apos $EsperaSegundos s" }
  Write-Output "SMOKE_ALIVE=1 pid=$($vivo[0].Id) title=$($vivo[0].MainWindowTitle)"
} finally {
  if ($processo) {
    Stop-Process -Id $processo.Id -Force -ErrorAction SilentlyContinue
  }
  Get-Process -Name 'kentron_app' -ErrorAction SilentlyContinue |
    Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 1
  if ($app -and (Test-Path -LiteralPath $app)) {
    $unins = Join-Path (Split-Path -Parent $app) 'unins000.exe'
    if (Test-Path -LiteralPath $unins) {
      $u = Start-Process -FilePath $unins `
        -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' `
        -Wait -PassThru
      Write-Output "SMOKE_UNINSTALL_EXIT=$($u.ExitCode)"
      Start-Sleep -Seconds 2
    }
  }
  if ($instalou) {
    if ($app -and (Test-Path -LiteralPath $app)) {
      Write-Output 'SMOKE_LEFTOVER=1'
    } else {
      Write-Output 'SMOKE_LEFTOVER=0'
    }
  }
}
Write-Output 'SMOKE_DONE=1'
