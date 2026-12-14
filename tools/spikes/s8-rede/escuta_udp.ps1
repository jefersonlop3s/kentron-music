# Escuta UDP na VM Windows (spike S8, ADR-0037). Nao altera firewall nem configuracao:
# abre a porta de teste por N segundos, imprime origem + carga de cada datagrama e fecha.
# Uso (do terminal do dono; o -Command - por stdin termina sem o rodapé, não usar):
#   ssh -o BatchMode=yes windows11 powershell -NoProfile -NonInteractive -EncodedCommand $(iconv -f UTF-8 -t UTF-16LE escuta_udp.ps1 | base64 | tr -d '\n')
# O stderr traz um bloco '#< CLIXML' de progresso do PowerShell: ruído, ignorar.
# Subir a escuta ANTES de rodar sonda_udp.py; a janela é de 45 s.
$porta = 40485
$segundos = 45
$grupo = '239.255.42.99'
$u = New-Object System.Net.Sockets.UdpClient($porta)
$u.Client.ReceiveTimeout = 1000
try { $u.JoinMulticastGroup([System.Net.IPAddress]::Parse($grupo)) } catch { Write-Output ("multicast: nao entrou no grupo: " + $_.Exception.Message) }
Write-Output ("escutando UDP " + $porta + " por " + $segundos + "s em " + $env:COMPUTERNAME)
$fim = (Get-Date).AddSeconds($segundos)
$recebidos = 0
while ((Get-Date) -lt $fim) {
  try {
    $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
    $b = $u.Receive([ref]$ep)
    $recebidos++
    Write-Output ("{0}  {1}" -f $ep.ToString(), [System.Text.Encoding]::UTF8.GetString($b))
  } catch { }
}
$u.Close()
Write-Output ("fim: " + $recebidos + " datagramas")
