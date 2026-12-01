# E-005 · Integração do motor no app (áudio → análise → estudo → cifra)

**Aberto em 2026-11-30** pelo replanejamento do brief (o mapa de lacunas de 2026-11-30 mostra o estado: *"motor forte, produto raso"* — 24 módulos no `mir_engine`, nenhum exposto no app além de `sheet`/`uso`). Estado: **aceito pelo dono em 2026-12-01** — nenhuma linha desta frente foi executada ainda; este épico é a fila da maior lacuna do produto.

## Objetivo

Levantar o **motor de áudio até o app**: importar a gravação do usuário, analisar (BPM, compasso, tom, acordes, estrutura, dinâmica), separar stems, permitir o estudo por stem e devolver tudo à **cifra** — a primeira metade do produto que só existe por CLI. É o caminho que sustenta as telas do brief: **Importação de áudio**, **Estudo**, **Dicionário** (pitch/afinação) e a coluna de harmonia do **Palco**.

## O que já existe (medido, 2026-11-30)

- **Motor:** `decode` (Symphonia sem ffmpeg, ADR-0016), `tempo`/`structure`, `compasso` (+ nível/`grade_confiavel`), `chords` (com origem da terça), `tonality`, `dynamics` (EBU R128), `percussao`/`pecas`, `baixo`, `melody` (classe de altura), `motivo`, `stems_onnx` (htdemucs_6s, ADR-0017), `cauda`, `lyrics`/`aderencia`/`fonte` (métrica dupla, F1–F2c), `fichas`, `sheet::montar` (cifra) e `sheet::barras_da_linha` (grade quando confiável). **320+ testes.**
- **Ponte:** `kentron_ffi` com 15 funções (cifra, biblioteca, agenda, uso) — **nenhuma de áudio**.
- **Precedentes:** IDs e licenças de pesos registrados (ADR-0017 + registro de 2026-11-30: `sha256` do `htdemucs_6s`); o contrato do ASR experimental (nota técnica + termo §7.6); a decisão de modelo/voz de 2026-11-30 (`small-q5` como padrão em áudio cru, `turbo` como fallback; separador validado `htdemucs_6s`; stem cacheado + versões com hash como doutrina de previsibilidade).

## Fases e subtarefas

### F1 · Importação e análise no app *(o degrau mais barato)*
- [ ] **F1.1** FFI: `analisar_audio(caminho) -> ResumoAnalise` no `kentron_ffi` (decode + tempo + compasso + tom + acordes + estrutura + dynamics), com progresso por etapa (a tela do brief pede as 4 etapas).
- [ ] **F1.2** Tela de importação ligada ao dado real (substitui a da prévia): seleção de arquivo, gravação por microfone (opcional), erros com diagnóstico.
- [ ] **F1.3** Persistência do resultado no bundle (ADR-0006): a análise vira metadado da música (`bpm`, `tonality`, `compasso_s`, seções), com o **hash da entrada**.
- [ ] **Critérios de saída:** os números da tela são os do relatório do motor (nunca fixture); o motor **abstém** onde já abstém (compasso sem confiança, inversão sem baixo) e a tela mostra a abstenção.

### F2 · Stems no app *(custo medido, fila declarada)*
- [ ] **F2.1** FFI: `separar_stems(caminho) -> Stems` com **stem cacheado** por hash (a doutrina de 2026-11-30: separar uma vez; a não-determinação do separador é inócua com o cache).
- [ ] **F2.2** Fila de separação + estado por música na biblioteca (badge "stems prontas" da prévia vira campo real).
- [ ] **F2.3** Empacotamento dos pesos: `scripts/baixar-pesos.sh` + `MANIFEST.toml` (sha256 já registrado) — **nada de peso no git**.
- [ ] **Critério de saída:** uma música analisada no app produz stems e o relatório diz **qual separador e qual hash** (previsibilidade por versão).

### F3 · Estudo: o player e o mixer *(a tela que o brief desenha)*
- [ ] **F3.1** Player de estúdio: play/pause/seek, **time-stretch com pitch lock** (0.75×–1.0×) e loop A-B — decide-se aqui o DSP (candidato: time-stretch clássico sem modelo; **não** é o mesmo eixo do ASR).
- [ ] **F3.2** Mixer de stems (Voz, Bateria, Baixo, Guitarras, Teclado, Click) com solo/mute/fader — contrato do brief §estudo.
- [ ] **F3.3** Metrônomo e click alinhados ao `compasso_s` do motor (com o aviso de nível quando o motor abstém).
- [ ] **F3.4** Grade DAW multitrack (onda + playhead) e os modos Baixo (clave de fá) / Drum chart — dados que o motor já tem (`pecas`, `baixo`).
- [ ] **Critério de saída:** sessão de estudo real com uma gravação do dono, sem ffmpeg (ADR-0016), com stems e BPM do motor.

### F4 · A cifra recebe a grade e a letra
- [ ] **F4.1** Expor `sheet::barras_da_linha` e desenhar **as barras** na cifra do app (hoje a grade vai no comentário; o leitor não traça).
- [ ] **F4.2** Importador de letra do usuário + `aderencia` exposta: cobertura, fora-da-letra, aviso de letra incompleta (F5 do E-001, humano no circuito) — **letra é do usuário, nunca de portal** (ADR-0012).
- [ ] **F4.3** Transcrição experimental (nota técnica + §7.6): só com o usuário pedindo, com tempo declarado e revisão humana; **sem LLM como prompt** (medido: ruína).
- [ ] **Critério de saída:** a cifra do app mostra grade (quando confiável), transposição e letra alinhada; nenhum conteúdo de terceiro armazenado.

### F5 · Dicionário vivo (pitch/afinação)
- [ ] **F5.1** Pitch monitor (Hz/cent por corda) e dicionário de acordes por instrumento/afinação — na prévia é desenho; aqui consome `melody`/`chords`.
- [ ] **Critério de saída:** afinação medida de gravação real bate com o afinador de referência dentro de ±5 cents; senão, **não sai**.

## Mapa de integração (o que cada tela pede da ponte)

| Tela (brief) | Consome | Estado do motor | Falta |
|---|---|---|---|
| Importação de áudio | `decode`, `tempo`, `compasso`, `chords`, `tonality`, `structure`, `dynamics` | pronto (CLI) | FFI + tela |
| Importação (stems) | `stems_onnx` (`htdemucs_6s`), cache | pronto (CLI, pesos fora do git) | FFI + fila + empacotamento |
| Estudo (player/mixer) | stems + `compasso_s` | motor pronto | player com time-stretch (novo) |
| Estudo (baixo/bateria) | `baixo`, `pecas` | pronto | FFI + tela |
| Dicionário | `chords`, `melody` | pronto | FFI + tela |
| Leitor/palco (grade) | `sheet::barras_da_linha`, `compasso` | **entregue** | FFI + desenho das barras |
| Letra/alinhamento | `lyrics`, `aderencia`, `fonte` | **entregue** | importação + UI + F5 humano |

## Dependências

- **ADR-0007/0008** (ponte e empacotamento) — toda função nova entra no `kentron_ffi`.
- **ADR-0016** (sem ffmpeg) e **ADR-0017** (pesos/licença do separador — registro de 2026-11-30).
- **ADR-0012** (letra) e o **runbook** de transcrição experimental.
- **E-004** — a prévia é o alvo visual desta frente e sai tela a tela.

## Aceite

- **(a)** Uma gravação real do dono percorre importar → analisar → separar → estudar → cifra **no app**, com números vindos do motor e versões registradas (hash de modelo/entrada).
- **(b)** Nenhum conteúdo de terceiro armazenado; letra só do usuário.
- **(c)** Gates verdes (clippy/test Rust; analyze/test Flutter) e o pacote ainda instala em Android arm64.

## Referências

- [ADR-0011](../adr/0011-mir-primeiro-incremento-de-analise-de-audio.md) (MIR), [ADR-0012](../adr/0012-letra-fonte-alinhamento-e-limites.md), [ADR-0016](../adr/0016-decodificacao-de-audio-sem-ffmpeg.md), [ADR-0017](../adr/0017-separacao-de-bateria-por-modelo.md).
- [E-001](E-001-registro-do-evento-e-alinhamento-metrico.md) (letra/evento) · [E-002](E-002-identidade-de-instrumento.md) (instrumento — bloqueado por material).
- [E-004](E-004-previa-navegavel-das-telas.md) · [E-006](E-006-palco-conectado.md).
- `docs/insights/2026-11-30-aprendizados-do-asr-dos-modelos-e-da-separacao.md` (o contrato medido de modelo/separador).
