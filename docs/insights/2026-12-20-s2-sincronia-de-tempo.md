# S2 — sincronia de tempo: o que o simulador já diz e o que só a rede física dirá (2026-12-20)

**Data:** 2026-12-20
**Origem:** spike S2, portão de entrada da R3 ([E-006](../epics/E-006-palco-conectado.md) F3.1; prioridade da [ADR-0061](../adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)).
**Código:** [`crates/stage_clock`](../../crates/stage_clock) — estimador, simulador, sonda UDP e análise do CSV.
**Status:** **parte simulada pronta; a medição em rede física é do dono** ([runbook](../runbooks/2026-12-20-medicao-s2-rede-fisica.md)). Tudo abaixo vem de relógios e rede **simulados**; nada aqui foi medido em Wi-Fi real.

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

## O que falta (e de quem)

- **Do dono:** rodar a sonda nas redes que importam (Wi-Fi do ensaio, cabo, hotspot) e devolver os CSVs — [runbook](../runbooks/2026-12-20-medicao-s2-rede-fisica.md). Com os números, a F3.1 escolhe intervalo de sonda e calibração.
- **Da F3.1 (depois da medição):** formato do pacote de produção (cifrado pela sessão da ADR-0037, ao contrário da sonda), onde o estimador mora no app e como o ACK e o failover (< 800 ms) usam a hora compartilhada.
