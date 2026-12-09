# Pesquisas oficiais — triagem contra o motor (2026-12-08)

**O que é esta pasta:** as 12 pesquisas que o dono trouxe, salvas em texto
(pandoc, do HTML oficial do arXiv) para leitura, com a **triagem** contra o nosso
motor — o que serve, o que é fora de escopo, e o que vira ação. Fonte de cada uma
no cabeçalho da respectiva seção.

> **Regra de entrada:** paper não entra no motor por ser paper. Vale o crivo do
> projeto: licença de código/pesos, reprodutibilidade no **nosso** material, e se
> a ideia resolve um gap medido. Nenhuma foi implantada nesta triagem.

## Triagem (12)

| # | arXiv | título | toca o motor? | veredito |
|---|---|---|---|---|
| 1 | 1706.09588 | Multi-scale Multi-band DenseNets for Audio Source Separation | separação de fontes (histórico, 2017) | **referência** — o Demucs 6s é superior; nada a adotar |
| 2 | 2612.07074 | LC-Beating: online beat/downbeat com latência controlada | **compasso/tempo e palco ao vivo (R3)** | **spike** — código MIT |
| 3 | 2612.09442 | Mnemotif: melody development agêntico em DAW | `motivo`/`melody` e o assistente | **inspiração** — sem ação de motor |
| 4 | 2612.09564 | RoomSFX: video-to-audio com RIR e stems editáveis | geração de áudio | fora de escopo |
| 5 | 2612.10275 | R²Sing: clonagem de voz cantada zero-shot | geração de voz | fora de escopo |
| 6 | 2612.10289 | EnergyDance | dança | fora de escopo (e **CC BY-NC-SA**: NC) |
| 7 | 2612.10578 | LSCoT-ASR: CoT estruturado leve p/ ASR de baixo recurso | **camada de transcrição** | **spike pequeno** — o achado transfere |
| 8 | 2612.10640 | Pikaia Chord: turn-taking | assistente de voz | fora de escopo |
| 9 | 2612.11144 | Equal ε, Unequal Exposure (LDP p/ música) | privacidade de dados musicais | **referência futura** |
| 10 | 2612.11193 | Vulnerabilidades adversariais de codecs neurais | segurança de codec | fora do modelo de ameaça (local-first) |
| 11 | 2612.11348 | MusicJudge: benchmark de estética musical | **avaliação (teste cego)** | **referência a adotar** nas dimensões |
| 12 | 2612.11383 | AVCache: caching para difusão áudio-vídeo | geração | fora de escopo |

## Os três que valem ação

### 2 · LC-Beating (beat/downbeat online, latência controlada)

**Claim:** modelos de batida com estrutura dilatada (TCN, DSAN) precisam ver todo
o contexto; o mecanismo **latency-controlled** deixa o modelo olhar só alguns
quadros à frente e ainda assim melhora o online. Código **MIT**
(`github.com/meteroad/LC-beating`, `inference.py`).

**Onde toca:** o `compasso` (BPM, grade, metrônomo) e o **palco ao vivo (R3)** —
hoje o motor mede BPM em janela e a grade local; um rastreador online com latência
controlada é exatamente o que o ao vivo pede. O dono já mediu que **o tempo
respira** (variação de 5% em 200 s), e a grade fixa falha por isso.

**Validação proposta (spike):** rodar o modelo em 2–3 músicas do acervo (onde há
BPM/compasso medidos) e comparar batida/downbeat com o `compasso` e com a grade
conhecida; medir latência e memória. **Não entra** sem reproduzir.

### 7 · LSCoT-ASR (CoT estruturado, baixo recurso)

**Claim:** um **padrão estrutural** de raciocínio antes de transcrever reduz CER
**14,09% → 12,48%** no hokkien, comparável a um Whisper-large-v3 ajustado
(12,54%) com <40% dos parâmetros. **O ablacionamento é o achado:** o benefício vem
da **estrutura**, não do conteúdo — um *placeholder* vazio rende quase o mesmo, e
contexto rico gerado por LLM **piora**.

**Onde toca:** a transcrição experimental (whisper-cli + `--prompt`). A ideia
transfere como **template estruturado** no prompt, não como LLM gerando contexto.

**Validação proposta:** no harness de WER das 9 letras, comparar o prompt atual
com um template estrutural (e um placeholder vazio como controle). Baixo custo.

### 11 · MusicJudge (avaliação estética)

**Claim:** os benchmarks existentes são enviesados para música **gerada por IA e
vocal**; o MusicJudge equilibra humano × IA e vocal × instrumental (10.532
faixas) e propõe **seis dimensões**: letra, melodia, arranjo, canto, mixagem e
qualidade geral.

**Onde toca:** o **teste cego** de escuta — hoje ele pergunta "só voz" numa
escala. As dimensões dão um vocabulário melhor para o dono julgar (e para separar
o que é do separador e o que é da mixagem).

**Validação proposta:** adotar as dimensões no próximo teste cego; sem código a
integrar.

## Os demais (por que ficam fora)

- **1 (DenseNets 2017):** histórico; o Demucs 6s (Hybrid Transformer) é superior.
- **3 (Mnemotif):** bom desenho de **agente que propõe tema** no DAW; inspira o
  assistente, não o motor de análise.
- **4, 5, 6, 12 (geração de áudio/vídeo/dança):** fora do produto.
- **8 (turn-taking):** assistente de voz em tempo real; fora.
- **9 (LDP):** referência de privacidade — se um dia exportarmos dados musicais.
- **10 (codecs adversariais):** o produto é local-first; o modelo de ameaça não
  inclui ataque adversarial em codec.

## Varredura das listas recentes (cs.SD e cs.MM, 2026-12-08)

As duas listas do dia foram lidas (**84 entradas**, com repetições entre elas) e
guardadas em [`listas-recentes-2026-12-08.md`](listas-recentes-2026-12-08.md).
**Oito** tocam o motor além das 12 do lote anterior:

| arXiv | paper | o que serve | veredito |
|---|---|---|---|
| 2612.06959 | **ChainSep** — separação **iterativa** guiada por texto (ordem fácil→difícil) | o buraco das **famílias** (órgão/pads/strings) que nenhum stem aberto cobre: separar por **consulta** | **spike prioritário** (checar código/licença) |
| 2612.08680 | **M0TET** — multi-pitch para **ensembles vocais** (5 slots, trajetória + voicing + timbre) | `melody`/`chords`/`baixo`: hoje são monofônicos/classe; multi-pitch daria **vozes simultâneas** e voicing | **spike** (checar licença) |
| 2612.07089 | **Right for the Wrong Reasons** — atalhos triviais (duração, silêncio, loudness) em datasets de áudio | **nosso E-002**: o classificador pode aprender loudness/duração em vez de timbre — checar atalhos no material rotulado | **gate de avaliação** |
| 2612.07640 | **The Corrupted Yardstick** — referência limpa engana sob corrupção de codec/banda/reamostragem | avaliação: nossos WER/testes passam por codec e reamostragem | **referência de método** |
| 2612.07092 | **Post-hoc FX Registration** — cadeia de efeitos executável, verificada por render | classe 3 ("com efeito"): detectar/reproduzir a **cadeia** | referência |
| 2612.06339 | **Diffugue** — difusão discreta com **ABC** + BPE para música simbólica | representação simbólica da partitura (R1.1 MusicXML/ATEX) | referência |
| 2612.10622 | **Which Sounds Should Be Seen** — pré-triagem de fala/voz/instrumento/ambiente | o gate vocal (pré-seleção antes do ASR) | referência |
| 2612.08104 | **Do We Need Autoregression…** — enhancement NAR × AR | "só voz": enhancement ≠ separação; baixa prioridade | referência |

**Os dois que mudam o mapa:**

- **ChainSep** ataca o gap declarado mais duro — **famílias sem modelo aberto**
  (órgão/pads/sopro/cordas). Se a separação por consulta de texto funcionar no
  nosso material, deixa de ser "pesquisa sem modelo" e vira **stem sob demanda**.
  Spike: licença, código, e um teste com "organ"/"piano"/"guitar" nas nossas
  faixas.
- **M0TET** dá o que o motor não tem: **várias alturas simultâneas com voicing**.
  Hoje `chords` dá o acorde e `melody` a classe de altura; um multi-pitch
  resolveria voicing e segunda voz.

**O que a lista reforça (método):** dois dos oito papers são sobre **como a
avaliação engana** (atalhos e referência corrompida) — o mesmo eixo das lições da
sessão (seleção de material, rótulo falado, condições diferentes). O crivo do
E-002 deve incluir a checagem de **atalhos** (duração, silêncio, loudness) no
material rotulado.

## Licenças checadas (2026-12-08)

| peça | licença | veredito |
|---|---|---|
| **ChainSep** (`asip-cslt/ChainSep`) | **NENHUMA** (`license: null`) | **estudo local apenas** — não entra no produto |
| **CLAPSep** (`Aisaka0v0/CLAPSep`, a base do ChainSep) | **MIT** | **caminho licenciado** para a separação por consulta |
| Pesos **CLAP** (`lukewys/laion_clap`) | **CC0-1.0** | livre |
| **M0TET** (`Junst/M0TET`) | código **MIT**, **pesos CC-BY-NC-4.0** | **fora do produto** (regra: nada NC) — estudo local |
| **LC-Beating** (`meteroad/LC-beating`) | código **MIT**, **sem checkpoint** (só treino) | **bloqueado** — exigiria treinar em base licenciada |

**Consequência:** o ChainSep (o paper) é **estudo local**; a **ideia** (ordem
fácil→difícil, contexto dos eventos já separados) pode ser implementada sobre o
**CLAPSep (MIT)** com os **pesos CLAP (CC0)**. É o mesmo padrão do BS-RoFormer:
o paper orienta, a implementação licenciada é nossa.

**Spike iniciado:** CLAPSep (CLAP + `best_model.ckpt`, 2,5 GB) rodando no nosso
material; alvo = **órgão/pads/guitarra por consulta de texto**, o gap das
famílias. Material de teste: `Project 1` (loop + órgão SampleTank + baixo +
guitarra distorcida) e o *Tudo é Teu* (piano + guitarra).

## Spike do CLAPSep: o modelo carrega e separa; no nosso material, fraco (2026-12-08)

Ambiente montado (torch 2.15 + `laion_clap` + `torchlibrosa` + `loralib`), CLAP
(2,35 GB, CC0) e `best_model.ckpt` (178 MB), 20 s de `Project 1` (órgão
SampleTank + guitarra distorcida + loop + baixo).

**O carregamento está correto** (correção da primeira leitura): o checkpoint é
**LoRA (36 A + 36 B) + decoder (156)**; a base vem do CLAP e `stft`/`istft`/
`resampler` são analíticos. As 256 chaves "faltando" eram a **base do CLAP**
(carregada do arquivo dela), não peso ausente. **A máscara varia** — média 0,177,
desvio **0,167**, min 0,001, max 0,999. O modelo **separa**.

**O resultado no nosso material é fraco:** as saídas de `organ` e `guitar` ficam
**próximas do mix** (corr **0,86–0,95**) e **próximas entre si** (corr **0,81**).
Ou seja: a consulta condiciona a máscara, mas neste trecho (demo denso, guitarra
distorcida + órgão + loop) a separação não isola o alvo.

**Leitura honesta:** não é bug de carregamento; é **fora de distribuição** (o
modelo foi avaliado em AudioCaps/MUSIC21, não em demo denso de celular). Próximo
teste justo: material in-domain — órgão/piano **sozinhos** misturados com um
acompanhamento simples — ou o `evaluation/` oficial. Só então mede-se o gap das
famílias.

### O teste com verdade controlada: o CLAPSep não separa o nosso material

Mistura **controlada**: 20 s do **órgão solo** (Roland, `ig_ChAQawXgOVN`) + 20 s
da **guitarra limpa** (`ig_Cmjs4QRBE59`), 32 kHz, mesma duração — a verdade é
conhecida. Consultas `organ` e `guitar`:

| consulta | SI-SDR vs a verdade | corr vs a verdade | SI-SDR vs o outro |
|---|---|---|---|
| `organ` | **+2,89 dB** | **0,81** | −13,87 dB |
| `guitar` | **−15,39 dB** | **0,17** | +4,70 dB |

**A referência do próprio mix:** `corr(órgão, mix) = 0,862` e
`corr(guitarra, mix) = 0,522`.

**Leitura:**
- A consulta `organ` devolve o órgão (corr 0,81, o outro −13,9 dB) — **mas não
  melhora o mix** (0,81 × 0,862): o mix já é, em boa parte, o órgão.
- A consulta `guitar` **falha**: devolve o órgão (+4,70 dB) e não a guitarra
  (−15,39 dB).
- **Veredito do spike:** o modelo roda (máscara varia), mas **não separa** o
  nosso material — que é fora de distribuição (reels de celular; o paper avalia em
  AudioCaps/MUSIC21). **O gap das famílias continua aberto**, e não há número a
  publicar em favor da ideia. Para decidir, o caminho é o `evaluation/` oficial
  nos benchmarks dele — não o nosso material.

## O veredito do lote: nenhum modelo adotável (2026-12-08)

Os três candidatos de modelo caíram por motivos diferentes:

| paper | código | pesos | veredito |
|---|---|---|---|
| **CLAPSep** (base do ChainSep) | MIT | **CLAP CC0** | **licença limpa** — mas **não separa** o nosso material (verdade controlada) |
| **ChainSep** | **sem licença** | — | estudo local |
| **M0TET** | MIT | **CC-BY-NC-4.0** | **fora do produto** (regra do projeto) |
| **LC-Beating** | MIT | **não publicados** (só treino) | bloqueado |

**Conclusão:** o lote **não entrega modelo pronto** para o motor. O que ele entrega
é **método e referência** — e a decisão de **não** adotar peso NC nem peso sem
licença é o resultado mais valioso. Para o gap das famílias, o caminho segue:
**CLAPSep (licença limpa) testado in-domain** nos benchmarks do paper, ou modelo
próprio; para batida online, **treinar o LC-Beating** com base licenciada.

## Modelo próprio para as famílias: o teto e o piso (2026-12-08)

**Pergunta do dono:** "ou modelo próprio — temos como ter?" Medido em misturas
**sintéticas** das nossas fontes solo (10 s, 32/44,1 kHz), com a verdade conhecida:

| mistura | **oráculo** (máscara de Wiener com a verdade) | **mix** | **Demucs 6s** (melhor stem) |
|---|---|---|---|
| órgão + guitarra | **+15,6 dB** | +3,4 | **−7,9** |
| piano + violão | **+13,1 dB** | +3,4 | **−2,0** |
| órgão + piano | **+9,0 dB** | −0,3 | — |

- **O teto existe e é grande**: há **9–16 dB** a ganhar separando essas fontes.
- **O piso é negativo**: o Demucs 6s **não isola** órgão (−7,9 dB) nem piano
  (−2,0) nessas misturas — o mix é melhor. Ele não serve de base para as
  famílias.

**Logo: sim, dá para ter modelo próprio — e o espaço é medido.** O que ele exige:

1. **Dados**: as fontes solo que já temos (órgão, piano, violão, guitarra) +
   as do dono; **misturas sintéticas** (recortes aleatórios e soma) dão milhares
   de pares (mistura, alvo) sem custo.
2. **Modelo**: um preditor de máscara pequeno (U-Net sobre a magnitude), treinado
   nas misturas sintéticas e exportado para **ONNX** (o motor já roda ORT).
3. **Custo**: treino no Mac (MPS) — horas, não semanas, para um modelo pequeno;
   o resultado é **nosso** (dados do dono, código nosso).
4. **Risco declarado**: mistura sintética **não** é gravação real; a validação
   final é em música real, com a régua do oráculo como teto.

**O que não é:** não é o ChainSep (sem licença) nem o M0TET (pesos NC); é modelo
próprio, com a licença limpa por construção.
