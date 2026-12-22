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

**Montagem.** Mac mestre (`192.168.6.130`), VM `windows11` cliente (`192.168.6.240`, no Proxmox), 540 sondas a cada 5 s (45 min), sonda compilada em release nos dois. **Correção de 2026-12-21:** esta frase dizia que o Mac não estava em Wi-Fi; a leitura não era confiável. `en0` é a porta **Wi-Fi** do Mac (`networksetup -listallhardwareports`, `ifconfig en0` ativa) e o `ping` dele ao roteador deu mín 7,2 / média 17 / máx 36 ms. Esta medição foi, portanto, **Wi-Fi do Mac → Proxmox**, e não cabo. Dados brutos em [2026-12-20-s2-medicoes](2026-12-20-s2-medicoes/README.md).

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
3. O resultado é do **par Mac × VM**, uma direção, uma rodada, e o Mac estava em Wi-Fi. Não vale para o Wi-Fi do ensaio nem para celulares. A segunda rodada (Mac × workspace Linux, abaixo) mostrou o mesmo perfil de atraso: a VM Windows não era a causa. As rodadas B, C e D do runbook continuam abertas.

## Medição física 2: Mac × workspace Linux (2026-12-21)

**Montagem.** Mac mestre (`192.168.6.130`, Wi-Fi), `workspace` cliente (`192.168.6.207`): contêiner Linux (Ubuntu, kernel `pve`) **no mesmo Proxmox da VM Windows**, sem nada do Kentron além do crate `stage_clock` copiado e compilado em release. Mesma sonda, mesmo intervalo (540 sondas a cada 5 s, 45 min): 531 respostas, 9 perdidas, 0 inválidas. Dados em [2026-12-20-s2-medicoes](2026-12-20-s2-medicoes/README.md). O mestre foi encerrado pelo PID; não ficou processo nos dois lados.

| | Mac × VM Windows | Mac × workspace Linux |
|---|---|---|
| Atraso mín / p50 / p90 / p99 / máx | 4,7 / 28,8 / 119 / 146 / 165 ms | 4,0 / 18,8 / 121 / 149 / 324 ms |
| Trocas com atraso ≤ 6 ms | 75 de 539 | 147 de 531 |
| Deriva relativa | **89 ppm** | **≈ 0** (−0,53 ppm na série; 0,24 ppm com 300 s) |
| Previsão em silêncio, calibração 300 s | p50 196 µs · máx **790 µs** | p50 1473 µs · máx **2386 µs** |
| Calibração 150 s / 600 s (máx) | 2061 / 760 µs | 16457 / 5663 µs |
| Teto de assimetria | ±2,4 ms | ±2,0 a ±2,3 ms |

**Meta de 0,5 ms: não atendida, de novo, e pior.** O que a tabela mostra, só com o medido:

1. **O perfil de atraso é quase o mesmo nos dois clientes** (piso ~4 ms, p90 ~120 ms, p99 ~148 ms), embora um seja Windows e o outro Linux. O que os dois têm em comum é o enlace Wi-Fi do Mac e o host Proxmox; esta rodada **não separa** os dois. O que ela refuta é a ideia de que o ruído venha do sistema operacional ou da VM Windows.
2. **Aqui quase não há deriva a compensar**: os 25 % melhores trocas deslocaram −881 µs entre os primeiros 10 min e depois dos 35 min (cerca de −0,4 ppm). O `timedatectl` do contêiner diz "synchronized: yes" com o serviço NTP inativo, o que é compatível com o contêiner usar o relógio do host, mas **não verifiquei** isso.
3. **Ajustar uma reta onde a deriva é ~0 piora a previsão.** Com janela curta (150 s) o ajuste inventou 6,19 ppm a partir do ruído e o erro em silêncio chegou a 16 ms; com 600 s, −2,31 ppm e 5,7 ms. Hipótese, **não testada** nesta rodada: um estimador que só adota a inclinação quando ela é maior que o ruído da janela (e, senão, fica em deriva zero) ficaria perto do limite de assimetria. Para a F3.1 isso vira requisito a provar com este CSV antes de qualquer decisão.
4. **O teto de assimetria (~±2 ms) ainda é 4× a meta**, e nenhuma medição de um lado só consegue reduzi-lo.

**Limites.** Uma rodada por cliente, uma direção (Mac mestre), Wi-Fi do Mac nos dois casos, o mesmo Proxmox nos dois, o `ping` do workspace a outro host não é permitido no contêiner (sem `cap_net_raw`). Não vale para o Wi-Fi do ensaio nem para celulares.

## Hipótese do portão de deriva testada nos CSVs reais (2026-12-22)

**Hipótese (da leitura de 2026-12-21):** um estimador que só adota a inclinação quando ela é maior que o ruído da janela (e, senão, fica em deriva zero) ficaria perto do limite de assimetria.

**Implementado e medido:** `Estimador::com_limiar_de_deriva(limiar)` em `crates/stage_clock` (adota a inclinação só se `|deriva| >= limiar × erro padrão`; `erro_padrao_deriva_ppm` e `deriva_descartada` viajam em `Estimativa`), `analise::prever_o_silencio_com_limiar` e o terceiro argumento opcional de `sonda_s2 analisar <csv> [calibracao_s] [limiar]`. A referência independente continua sem portão; o padrão segue **sem** portão até decisão da F3.1.

| CSV / calibração | sem portão (máx) | limiar 2× | limiar 3× | deriva (erro padrão) |
|---|---:|---:|---:|---|
| Mac × Linux, 150 s | 16 457 µs | 16 457 µs | **2 110 µs** | 6,19 ppm (3,07 ppm) → 0 |
| Mac × Linux, 300 s | 2 386 µs | **2 073 µs** | **2 073 µs** | 0,24 ppm (0,37 ppm) → 0 |
| Mac × Linux, 600 s | 5 663 µs | 5 663 µs | 5 663 µs | −2,31 ppm (0,27 ppm) — passa no portão |
| Mac × Linux, 900 s | 4 254 µs | 4 254 µs | 4 254 µs | −1,65 ppm (0,10 ppm) — passa no portão |
| Mac × VM Windows, 150–900 s | 2 061 / 790 / 760 / 2 202 µs | igual | igual | 88,1–88,9 ppm (0,18–1,10 ppm) — passa sempre |

**Veredito: a hipótese vale só na janela curta e é parcialmente refutada.** Em 150 s (Linux) o portão 3× corta o erro de **16,5 ms para 2,1 ms**; em 300 s qualquer portão ≥ 2× zera a deriva inventada (0,24 ppm contra erro padrão 0,37) e baixa o máx de 2,39 para 2,07 ms. Mas em 600/900 s a inclinação **vence** o erro padrão (t = −8,7 e −16,2) e continua errada: o ruído de rede desta série não é ruído branco em volta de deriva zero — há estrutura que a reta confunde com deriva. O portão não resolve a janela longa; a meta de 0,5 ms continua **não atendida** (o teto de assimetria ±2,1–2,4 ms já é 4× a meta). No Mac × VM Windows a deriva é real e enorme (~89 ppm), então o portão não muda nada. **Próximo:** as redes do ensaio (runbook) e, na F3.1, uma regra que lide com deriva não constante/estrutura de rede — o portão fica como opção provada, não como default.

## O que falta (e de quem)

- **Do dono:** rodar a sonda nas redes que importam (Wi-Fi do ensaio, cabo, hotspot) e devolver os CSVs — [runbook](../runbooks/2026-12-20-medicao-s2-rede-fisica.md). Com os números, a F3.1 escolhe intervalo de sonda e calibração.
- **Da F3.1 (depois da medição):** formato do pacote de produção (cifrado pela sessão da ADR-0037, ao contrário da sonda), onde o estimador mora no app e como o ACK e o failover (< 800 ms) usam a hora compartilhada.
