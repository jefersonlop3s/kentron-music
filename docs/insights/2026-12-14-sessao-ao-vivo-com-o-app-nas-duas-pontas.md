# A sessão ao vivo com o app nas duas pontas: nenhum ACK se perde, mas a volta do broadcast é instável (2026-12-14)

**Data:** 2026-12-14. **Pedido do dono:** medir o app real em dois nós pela LAN, com o Mac e a VM Windows 11 (a VM só se alcança pelo terminal do dono; o ambiente do agente não vê a rota). **O que isto cobre:** a medição que a [ADR-0035](../adr/0035-sessao-ao-vivo-na-lan.md) exige ("dois aparelhos reais na mesma rede") e o F5.7 do [E-006](../epics/E-006-palco-conectado.md), **só em parte**: a entrega está provada; o aceite de **200 ms não se confirma no transporte padrão** (broadcast).

## 1. O arranjo

- **Mac** (macOS, Wi-Fi `en0`, `192.168.6.130`) e **VM Windows 11** (`192.168.6.240`, Proxmox, mesma `/24`), o app real em cada um, **build debug**: `flutter test` com `apps/kentron_app/integration_test/mesh_duas_pontas_test.dart`. A VM compilou o app numa cópia nova (`C:\kentron-e2e`, apagada ao fim; `C:\kentron` e `C:\kentron-build` ficaram intactos); a primeira compilação levou 199,5 s.
- **Três modos**, por `--dart-define`: sem `PAPEL`, líder e seguidor **no mesmo aparelho**; `PAPEL=lider` e `PAPEL=seguidor`, uma ponta por máquina. `VIA=broadcast` (padrão) ou `multicast`; `SEGUNDOS` é a espera pela outra ponta; `JANELA` (padrão 10) é a duração, em segundos, da medição dos estados periódicos.
- O **líder** publica (1 Hz e a cada mudança), espera o primeiro ACK e faz `proxima`, `pausar` e `retomar`. De cada mudança mede a **volta**: do envio do estado ao primeiro ACK dele. **Reprova se a volta passa de 200 ms**, o teto que a ADR-0035 dá à aplicação no seguidor (o ACK só sai depois de aplicar). Depois, na janela, conta quantos estados periódicos receberam ACK e relata a distribuição da volta (sem limite). O **seguidor** confere que viu a próxima, a pausa e a retomada e termina após 4 s de silêncio.
- A medição é um **decorador** do transporte; o código do app não muda.
- **Nenhuma regra de firewall foi criada**: a VM já tinha uma regra de entrada para UDP 40485 (contada, não inspecionada além disso).

## 2. O teste reprova quando deve

No macOS, modo local, alterando o código de produção e restaurando depois (`git diff` vazio):

- **sem o envio do ACK** no seguidor: reprova com "nenhum ACK em 6 s: o seguidor não respondeu";
- **ACK atrasado em 300 ms**: reprova com `proxima=304.5 ms`, "a volta de "proxima" passou de 200 ms (ADR-0035)".

As mutações não foram repetidas nos outros aparelhos: o código do ACK é o mesmo Dart nas quatro plataformas.

## 3. Líder e seguidor no mesmo aparelho (a linha de base)

Janela de 10 s; volta em ms, de cada mudança. Todos passaram, e o seguidor viu a próxima, a pausa e a retomada.

| Aparelho | Via | próxima | pausa | retomada | periódicos com ACK |
|---|---|---|---|---|---|
| macOS | broadcast | 0,4 | 2,2 | 1,2 | 10/10 |
| macOS | multicast | 0,5 | 1,1 | 1,0 | 10/10 |
| Android 16 (emulador) | broadcast | 1,8 | 9,1 | 1,7 | 10/10 |
| Android 16 (emulador) | multicast | 15,1 | 6,0 | 17,3 | 10/10 |
| iOS 27.2 (simulador) | broadcast | 0,5 | 1,2 | 0,5 | 10/10 |
| iOS 27.2 (simulador) | multicast | 0,6 | 0,4 | 0,4 | 10/10 |
| Windows 11 (VM) | broadcast | 1,9 | 2,6 | 1,7 | 10/10 |

Sem rede entre as pontas, o app responde em **poucos ms** (até 17,3 ms no emulador Android). O custo do app, portanto, não explica o que vem a seguir.

## 4. O app nas duas pontas, pela LAN

Oito rodadas, todas com o líder numa máquina e o seguidor na outra. Volta em ms.

| # | Líder → seguidor | Via | Janela | próxima | pausa | retomada | periódicos com ACK | volta mín / mediana / p95 / máx | Resultado |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Mac → VM | broadcast | 10 s | 11,0 | 8,2 | 14,3 | 10/10 | 7,0 / 27,8 / — / 205,8 | passou |
| 2 | Mac → VM | multicast | 10 s | 6,3 | 7,6 | 67,2 | 10/10 | 7,8 / 21,7 / — / 146,5 | passou |
| 3 | VM → Mac | broadcast | 10 s | 11,7 | 8,1 | **210,7** | 10/10 | 9,5 / 180,0 / — / 335,4 | **reprovou** |
| 4 | VM → Mac | multicast | 10 s | 9,1 | 6,6 | 7,5 | 10/10 | 6,8 / 8,3 / — / 64,6 | passou |
| 5 | Mac → VM | broadcast | 60 s | 7,0 | 17,3 | 45,5 | 60/60 | 7,3 / 9,0 / 59,3 / 59,7 | passou |
| 6 | Mac → VM | multicast | 60 s | 29,0 | 12,9 | 11,4 | 60/60 | 6,8 / 8,8 / 17,1 / 29,2 | passou |
| 7 | VM → Mac | broadcast | 60 s | 7,7 | **285,4** | **207,1** | 60/60 | 7,9 / 189,0 / 426,4 / 505,7 | **reprovou** |
| 8 | VM → Mac | multicast | 60 s | 9,2 | 78,2 | 102,7 | 60/60 | 7,4 / 57,5 / 148,5 / 249,0 | passou |

(O p95 entrou no teste depois das quatro primeiras rodadas, por isso o "—".) Nas oito, o seguidor viu a próxima, a pausa e a retomada (14 a 15 estados em 10 s; 64 a 65 em 60 s). **Seis passaram e duas reprovaram: as duas de broadcast com a VM como líder.** Nas rodadas que passaram, os periódicos também tiveram picos acima de 200 ms (205,8 ms na rodada 1, 249,0 ms na 8); esses não reprovam, só se relatam.

## 5. O mesmo caminho sem o app: UDP cru

Para separar rede de app, `tools/spikes/s8-rede/rtt_udp.py` (Mac) e `rtt_udp.ps1` (VM) fazem o mesmo gesto sem o app: um lado manda `ping` e o outro responde, pela mesma via. Trinta amostras por via, uma por segundo, na porta 40485. Volta em ms.

| Quem pergunta | Via | Recebidos | mín | mediana | p95 | máx |
|---|---|---|---|---|---|---|
| VM (o Mac ecoa) | broadcast | 30/30 | 6,7 | **326,7** | 513,5 | 549,6 |
| VM (o Mac ecoa) | unicast | 30/30 | 4,8 | 7,7 | 60,3 | 75,5 |
| Mac (a VM ecoa) | broadcast | 30/30 | 8,2 | **172,5** | 337,4 | 345,4 |
| Mac (a VM ecoa) | unicast | 30/30 | 5,7 | 10,8 | 22,3 | 34,5 |

## 6. O que se lê

1. **Nada se perde.** Todos os periódicos das oito rodadas receberam ACK, e os 120 datagramas do UDP cru voltaram. O problema é **latência**, não entrega.
2. **O app não é a causa.** O UDP cru reproduz o atraso do broadcast, e com mediana ainda maior (326,7 ms) do que a pior rodada do app (189,0 ms).
3. **Só o broadcast (e, em menor grau, o multicast) sofre.** O unicast cru ficou em mediana de 7,7 a 10,8 ms e p95 de até 60,3 ms, nos dois sentidos.
4. **A instabilidade não é fixa por sentido.** Nas rodadas 1, 2, 5 e 6 o Mac liderando foi rápido (mediana de 8,8 a 27,8 ms), mas o UDP cru iniciado no Mac, minutos depois, deu mediana de 172,5 ms no broadcast. Varia com o tempo ou com o padrão de tráfego; **a causa não foi medida**.
5. **Hipótese, não testada:** o ponto de acesso Wi-Fi segura quadros de broadcast e multicast até o próximo beacon DTIM quando algum cliente está em economia de energia, e cada perna de broadcast pode custar até um intervalo de DTIM, enquanto o unicast não espera. É compatível com o padrão (mínimos de 7 a 10 ms, medianas de 170 a 330 ms, máximos de 335 a 550 ms), mas outras causas dariam o mesmo desenho. **O que a refutaria:** o mesmo teste cru com as duas pontas por cabo, em que o broadcast deveria igualar o unicast. Não foi feito: o Mac estava no Wi-Fi (`en0`), e o enlace da VM e o ponto de acesso não foram inspecionados.
6. **A falha de 2026-12-11 não reproduziu.** Lá, multicast e unicast do Mac para a VM deram `No route to host` ([medição](2026-12-11-mesh-medido-broadcast-vence-multicast.md)); aqui o unicast cru e o multicast do app chegaram a 100%, nos dois sentidos. A causa daquela falha **segue desconhecida** (a hipótese da permissão de "Rede local" do macOS continua sem teste).

## 7. O que isto muda

- **ADR-0035, "seguidor aplica em < 200 ms":** **não confirmado no transporte padrão.** A volta de uma mudança passou de 200 ms em 2 das 4 rodadas de broadcast e em nenhuma das 4 de multicast (os periódicos de uma rodada de multicast chegaram a 249,0 ms, mas esses só se relatam). A volta acima de 200 ms **não prova** que o seguidor aplicou depois de 200 ms (não há relógio comum para medir a ida); prova que o líder só soube depois, que é o que "N em sync" mostra.
- **ADR-0037 (aceita)** já manda o líder publicar em **unicast** para cada membro depois do pareamento, e o P7 dispensa o broadcast no iOS. Esta medição **dá razão à direção**: o unicast ficou estável onde o broadcast não. O `TransporteBroadcast` do v1 é, então, transitório, e o aceite de 200 ms deve ser **refeito sobre o unicast** quando o app o tiver (hoje não tem transporte unicast).
- Isto é recomendação de método; **não altera nenhuma decisão aceita**.

## 8. Não coberto

- **Um só par de máquinas** (Mac no Wi-Fi × VM Proxmox) numa rede, numa tarde. Sem repetição em outros horários nem em outra rede.
- **Celular físico**, Wi-Fi com isolamento de clientes e Bluetooth: não medidos. O emulador Android e o simulador iOS rodaram só o modo local.
- **A volta, não a ida:** não há relógio comum entre as máquinas.
- **Build debug** nos dois nós (o modo local indica que o custo do app é de poucos ms).
- **Multicast no iOS** exige o entitlement da Apple (ADR-0037); nenhum iPhone rodou o teste.
- No UDP cru, 30 amostras por via, uma passada em cada sentido.

## 9. Como repetir

Um terminal em cada máquina (o Windows precisa do código copiado e compilado: ver o [build na VM](2026-12-11-build-windows-na-vm.md)). Suba o seguidor primeiro:

```bash
flutter test integration_test/mesh_duas_pontas_test.dart -d macos --dart-define=PAPEL=seguidor --dart-define=VIA=broadcast --dart-define=SEGUNDOS=420 --dart-define=JANELA=60
flutter test integration_test/mesh_duas_pontas_test.dart -d windows --dart-define=PAPEL=lider --dart-define=VIA=broadcast --dart-define=SEGUNDOS=420 --dart-define=JANELA=60
```

UDP cru (o eco num lado, o `ping` no outro; o `.ps1` pede `$modo`, `$difusao`, `$alvoU`, `$n` e `$duracao` definidos antes dele, como diz o cabeçalho):

```bash
python3 tools/spikes/s8-rede/rtt_udp.py eco 192.168.6.255 110
python3 tools/spikes/s8-rede/rtt_udp.py ping 192.168.6.255 192.168.6.240 30
```

**Atualização (2026-12-14):** o app ganhou o transporte unicast e o aceite de 200 ms foi refeito sobre ele, nos dois sentidos: [o unicast na sessão ao vivo](2026-12-14-transporte-unicast-da-sessao-ao-vivo.md).
