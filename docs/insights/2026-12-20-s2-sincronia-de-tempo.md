# S2 — sincronia de tempo: o que o simulador já diz e o que só a rede física dirá (2026-12-20)

**Data:** 2026-12-20
**Origem:** spike S2, portão de entrada da R3 ([E-006](../epics/E-006-palco-conectado.md) F3.1; prioridade da [ADR-0061](../adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)).
**Código:** [`crates/stage_clock`](../../crates/stage_clock) — estimador, simulador, sonda UDP e análise do CSV.
**Status:** simulador pronto e **uma medição física feita (Mac × VM Windows 11, 2026-12-20)**; faltam as redes do ensaio ([runbook](../runbooks/2026-12-20-medicao-s2-rede-fisica.md)). As seções até "Hipóteses refutadas" vêm de relógios e rede **simulados**; a seção "Medição física" abaixo é dado real.

---

## O método (estilo NTP, 4 carimbos)

Cada troca carrega `t1` (cliente envia), `t2` (mestre recebe), `t3` (mestre responde), `t4` (cliente recebe).
`θ = ((t2−t1)+(t3−t4))/2` é o deslocamento; `δ = (t4−t1)−(t3−t2)` é o atraso de rede.
O estimador guarda as últimas 60 trocas, fica com as **25 % de menor atraso** (a fila vazia é quando ida e volta mais se parecem) e ajusta uma reta de deslocamento × tempo: o termo constante é o deslocamento, a inclinação é a **deriva** em ppm.

## O que a matemática garante, e o que não

- **Garante:** o erro de uma troca nunca passa de `δ/2` (testado em 4 000 trocas sorteadas).
- **Não garante, e ninguém garante:** uma **assimetria** de caminho. Ida 3 ms e volta 1 ms parecem 2 ms e 2 ms, e o erro é exatamente 1 ms, sem aviso. A estimativa carrega `incerteza = δ_mín/2` como **teto**, não como erro típico. Wi-Fi com economia de energia é o candidato clássico a assimetria; só a rede do dono diz se ela existe.

## Tabela do simulador (relógio com 25 ppm de deriva constante, sonda a cada N s)

`regime` = erro da conversão logo antes de cada nova sonda (30 min, depois de 2 min de aquecimento). `silêncio` = para de sondar depois de 5 min de calibração e mede 30 min de relógio solto (a pergunta da meta do dono, **< 0,5 ms em 30 min**).

| jitter médio | sonda a cada | regime p99 | regime máx | silêncio 30 min, máx |
|---:|---:|---:|---:|---:|
| 0,1 ms | 1 s | 32 µs | 38 µs | 85 µs |
| 0,1 ms | 5 s | 23 µs | 26 µs | 23 µs |
| 0,1 ms | 30 s | 135 µs | 183 µs | 319 µs |
| 0,3 ms | 1 s | 93 µs | 113 µs | 238 µs |
| 0,3 ms | **5 s** | 71 µs | 77 µs | **61 µs** |
| 0,3 ms | 30 s | 413 µs | 560 µs | 983 µs |
| 1 ms | 1 s | 309 µs | 377 µs | 801 µs |
| 1 ms | 5 s | 236 µs | 259 µs | 218 µs |
| 1 ms | 30 s | 1 381 µs | 1 873 µs | 3 294 µs |
| 3 ms | 1 s | 928 µs | 1 132 µs | 2 391 µs |
| 3 ms | 5 s | 710 µs | 777 µs | **658 µs** |
| 3 ms | 30 s | 4 144 µs | 5 620 µs | 9 869 µs |
| 10 ms | 5 s | 2 366 µs | 2 591 µs | 2 197 µs |

Reprodução: `cargo run -p stage_clock --bin sonda_s2 -- simular` (determinístico pela semente).

## O que a tabela já ensina (e vira critério para a F3.1)

1. **A deriva precisa de linha de base longa, não de muitas amostras.** Com a mesma janela de 60 amostras, sondar a cada 1 s (janela de 1 min) deixa 238 µs de erro em 30 min de silêncio; a cada 5 s (janela de 5 min) deixa 61 µs. Quatro vezes melhor com cinco vezes menos tráfego.
2. **Sondar a cada 30 s piora**, não melhora (silêncio: 983 µs contra 61 µs a 0,3 ms de jitter). A causa **não foi isolada**: na coluna de silêncio a calibração de 5 min só junta 10 amostras a 30 s; na de regime a janela de 60 amostras passa a cobrir 30 min. O intervalo bom do simulador é o de **~5 s**; testar outros tamanhos de janela é trabalho da F3.1.
3. **A meta de 0,5 ms em 30 min vale até um jitter de ~1 ms** com sonda a cada 5 s e 5 min de calibração (218 µs a 1 ms). A 3 ms já não vale (658 µs). A rede do dono decide de que lado ela cai: é o que a medição física responde.
4. **Pico de fila (+50 ms em 10 % das trocas) não derruba a estimativa** por causa do filtro de menor atraso; sem o filtro, o erro p99 fica mais de 3 vezes maior (teste `o_filtro_de_menor_atraso_vence_o_pico_de_fila`).

## Por que isto é otimista (limites do simulador)

- **A deriva simulada é constante.** Cristal real anda com a temperatura (um aparelho esquentando no bolso muda de ppm em minutos); a previsão de 30 min sem sondar fica **pior** que a tabela.
- **O jitter é independente entre trocas.** Wi-Fi real tem rajadas (economia de energia, roaming, coexistência com Bluetooth) e **assimetria**, que o simulador só modela como constante.
- **Os carimbos são tirados no espaço do usuário** (a sonda), não na placa de rede: o escalonador do SO soma dezenas a centenas de µs que a tabela não tem. Em celular, a economia de energia pode segurar o pacote por milissegundos.
- **A sonda só roda em computador** (macOS e Windows). Os aparelhos Android e iOS entram quando a F3.1 levar o estimador ao app; até lá a medição cobre as redes, não os celulares.

## Hipóteses refutadas no caminho

- **"Comparar a previsão com o deslocamento de cada troca posterior mede o erro da estimativa."** Refutada pelo próprio teste: a assimetria de **uma** troca (a cauda exponencial das duas pernas) já vai a ~0,5 ms, então o resultado dava 539 µs mesmo com a estimativa certa. Mediria o ruído da troca, não a estimativa. A análise passou a comparar com uma **referência independente** (estimativa da janela de ±150 s em volta de cada ponto).

## Medição física: Mac × VM Windows 11 (2026-12-20)

**Montagem.** Mac mestre (`192.168.6.130`), VM `windows11` cliente (`192.168.6.240`, no Proxmox), 540 sondas a cada 5 s (45 min), sonda compilada em release nos dois. O Mac não estava associado a Wi-Fi (`networksetup` em `en0`), mas **não confirmei** que a ligação dele é cabo. Dados brutos em [2026-12-20-s2-medicoes](2026-12-20-s2-medicoes/README.md).

| Medida | Resultado |
|---|---|
| Respostas | 539 de 540 (1 perdida) |
| Atraso de rede | mín **4,7 ms** · p50 **28,8 ms** · p90 119 ms · p99 146 ms · máx 165 ms |
| Trocas com atraso ≤ 6 ms | 75 de 539 (14 %) |
| Deriva (calibração 300 s / série inteira) | **88,9 ppm / 89,1 ppm** |
| Teto de assimetria (δ_mín/2) | **± 2,4 ms** |
| Previsão em silêncio, calibração de 300 s, 37 pontos até 37 min | p50 196 µs · p99 e máx **790 µs** → meta de 0,5 ms **não atendida** |

**Calibrar mais não ajuda.** Mesma série, outras calibrações: 150 s → máx 2 061 µs; 300 s → 790 µs; 600 s → 760 µs; 900 s → p50 1 213 µs (e só 27 min de cobertura). A deriva estimada varia **88,1 a 89,1 ppm** entre as calibrações (150 s: 88,27; 300 s: 88,92; 600 s: 88,84; 900 s: 88,14). Variação de ~1 ppm já explica o erro: 1 ppm × 30 min = 1,8 ms, e a meta de 0,5 ms exigiria acertar a deriva em 0,28 ppm. Com jitter desta ordem a reta não chega a essa precisão em minutos. É a explicação que cabe nos números; **não testei** se o relógio da VM também anda (deriva não constante).

**Controles que descartam o instrumento.**
- Loopback **dentro da VM**: atraso mín 68 µs, p50 115 µs, máx 796 µs (200 sondas). O Windows e o código da sonda não explicam os 28 ms.
- `ping` do Mac à VM: mín 5,1 ms · média 17,5 ms · máx 57,5 ms com intervalo de 5 s, e mín 4,8 · média 16,9 · máx 72,3 ms com 0,2 s. O mesmo padrão com a sonda parada entre pacotes: não é o Mac "dormindo" entre sondas.
- Logo o **caminho Mac↔VM** (rede e/ou a placa virtual do Proxmox) tem piso de 5 ms e jitter de dezenas de ms. Não separei rede de virtualização.

**O que isto muda.**
1. **A meta de 0,5 ms em 30 min não vale neste caminho** (790 µs no melhor caso medido), e o teto de ±2,4 ms de assimetria é maior que a própria meta: mesmo com deriva perfeita, a hora compartilhada **entre estes dois computadores** não se garante abaixo de ~2 ms.
2. A deriva é grande (89 ppm; sem compensar, ~160 ms em 30 min) e **estável o bastante para compensar** o grosso (88,1–89,1 ppm entre calibrações), mas não o suficiente para a meta (ver acima).
3. O resultado é do **par Mac × VM**, uma direção, uma rodada. Não vale para o Wi-Fi do ensaio nem para celulares; a VM em si pode ser a pior parte. As rodadas B, C e D do runbook continuam abertas.

## O que falta (e de quem)

- **Do dono:** rodar a sonda nas redes que importam (Wi-Fi do ensaio, cabo, hotspot) e devolver os CSVs — [runbook](../runbooks/2026-12-20-medicao-s2-rede-fisica.md). Com os números, a F3.1 escolhe intervalo de sonda e calibração.
- **Da F3.1 (depois da medição):** formato do pacote de produção (cifrado pela sessão da ADR-0037, ao contrário da sonda), onde o estimador mora no app e como o ACK e o failover (< 800 ms) usam a hora compartilhada.
