# Ida e volta de UDP cru, lado Windows (par do rtt_udp.py; mesmo protocolo e mesma porta, 40485).
# Este arquivo NAO recebe parametros: quem o roda define, antes dele, $modo ('eco'|'ping'), $difusao,
# $alvoU (IP unicast do outro lado), $n (amostras por via) e $duracao (segundos do eco). Exemplo:
#   $modo="ping"; $difusao="192.168.6.255"; $alvoU="192.168.6.130"; $n=30; $duracao=0
$ErrorActionPreference = 'Continue'
$PORTA = 40485
$c = New-Object System.Net.Sockets.UdpClient
$c.ExclusiveAddressUse = $false
$c.Client.SetSocketOption([System.Net.Sockets.SocketOptionLevel]::Socket, [System.Net.Sockets.SocketOptionName]::ReuseAddress, $true)
$c.Client.Bind((New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, $PORTA)))
$c.EnableBroadcast = $true
function Receber($ms) {
  $c.Client.ReceiveTimeout = [Math]::Max(1, [int]$ms)
  $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
  try {
    $b = $c.Receive([ref]$ep)
    return @{ txt = [System.Text.Encoding]::ASCII.GetString($b); de = $ep.Address.ToString() }
  } catch { return $null }
}
function Enviar($txt, $dest) {
  $b = [System.Text.Encoding]::ASCII.GetBytes($txt)
  [void]$c.Send($b, $b.Length, $dest, $PORTA)
}
$inv = [System.Globalization.CultureInfo]::InvariantCulture
if ($modo -eq 'eco') {
  $fim = (Get-Date).AddSeconds($duracao)
  $vistos = 0
  while ((Get-Date) -lt $fim) {
    $r = Receber 1000
    if ($r -eq $null) { continue }
    $p = $r.txt.Split('|')
    if ($p.Length -eq 4 -and $p[0] -eq 'rtt' -and $p[1] -eq 'ping') {
      $vistos++
      if ($p[2] -eq 'b') { $dest = $difusao } else { $dest = $r.de }
      Enviar ('rtt|pong|' + $p[2] + '|' + $p[3]) $dest
    }
  }
  Write-Output ('eco: ' + $vistos + ' pings respondidos')
} else {
  foreach ($via in 'b','u') {
    if ($via -eq 'b') { $destino = $difusao } else { $destino = $alvoU }
    $rtts = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $n; $i++) {
      $sw = [System.Diagnostics.Stopwatch]::StartNew()
      Enviar ('rtt|ping|' + $via + '|' + $i) $destino
      $esperado = 'rtt|pong|' + $via + '|' + $i
      while ($true) {
        $resta = 1000 - $sw.ElapsedMilliseconds
        if ($resta -le 0) { break }
        $r = Receber $resta
        if ($r -eq $null) { break }
        if ($r.txt -eq $esperado) { [void]$rtts.Add($sw.Elapsed.TotalMilliseconds); break }
      }
      $resta = 1000 - $sw.ElapsedMilliseconds
      if ($resta -gt 0) { Start-Sleep -Milliseconds ([int]$resta) }
    }
    $o = @($rtts | Sort-Object)
    if ($o.Count -gt 0) {
      $med = $o[[int][Math]::Floor($o.Count / 2)]
      $p95 = $o[[int][Math]::Round(($o.Count - 1) * 0.95)]
      Write-Output ('RTT-CRU ping via=' + $via + ' recebidos=' + $o.Count + '/' + $n + ' min=' + $o[0].ToString('F1', $inv) + ' ms mediana=' + $med.ToString('F1', $inv) + ' ms p95=' + $p95.ToString('F1', $inv) + ' ms max=' + $o[$o.Count - 1].ToString('F1', $inv) + ' ms')
    } else {
      Write-Output ('RTT-CRU ping via=' + $via + ' recebidos=0/' + $n)
    }
  }
}
