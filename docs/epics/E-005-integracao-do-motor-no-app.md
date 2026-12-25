# E-005 · Integração do motor no app (áudio → análise → estudo → cifra)

**Aberto em 2026-11-30** pelo replanejamento do brief (o mapa de lacunas de 2026-11-30 mostra o estado: *"motor forte, produto raso"* — 24 módulos no `mir_engine`, nenhum exposto no app além de `sheet`/`uso`). Estado: **entregue em 2026-12-01** — as cinco fases (F1 importação/análise, F2 stems, F3 estudo, F4 cifra/letra/transcrição, F5 dicionário) estão **fechadas e integradas** na `main` local (**push retido** até a primeira entrega, ato do dono).

## Objetivo

Levantar o **motor de áudio até o app**: importar a gravação do usuário, analisar (BPM, compasso, tom, acordes, estrutura, dinâmica), separar stems, permitir o estudo por stem e devolver tudo à **cifra** — a primeira metade do produto que só existe por CLI. É o caminho que sustenta as telas do brief: **Importação de áudio**, **Estudo**, **Dicionário** (pitch/afinação) e a coluna de harmonia do **Palco**.

## O que já existe (medido, 2026-11-30)

- **Motor:** `decode` (Symphonia sem ffmpeg, ADR-0016), `tempo`/`structure`, `compasso` (+ nível/`grade_confiavel`), `chords` (com origem da terça), `tonality`, `dynamics` (EBU R128), `percussao`/`pecas`, `baixo`, `melody` (classe de altura), `motivo`, `stems_onnx` (htdemucs_6s, ADR-0017), `cauda`, `lyrics`/`aderencia`/`fonte` (métrica dupla, F1–F2c), `fichas`, `sheet::montar` (cifra) e `sheet::barras_da_linha` (grade quando confiável). **320+ testes.**
- **Ponte:** `kentron_ffi` com 15 funções (cifra, biblioteca, agenda, uso) — **nenhuma de áudio**.
- **Precedentes:** IDs e licenças de pesos registrados (ADR-0017 + registro de 2026-11-30: `sha256` do `htdemucs_6s`); o contrato do ASR experimental (nota técnica + termo §7.6); a decisão de modelo/voz de 2026-11-30 (`small-q5` como padrão em áudio cru, `turbo` como fallback; separador validado `htdemucs_6s`; stem cacheado + versões com hash como doutrina de previsibilidade).

## Fases e subtarefas

### F1 · Importação e análise no app *(o degrau mais barato)*
- [x] **F1.1** FFI: `analisar_audio(caminho) -> ResumoAnalise` no `kentron_ffi` (decode + tempo + compasso + tom + acordes + estrutura + dynamics), com progresso por etapa (a tela do brief pede as 4 etapas).
  - [x] **F1.1a — a análise *(entregue 2026-12-01)*** — `analisar_audio(caminho) -> ResumoAnalise` na ponte, DTO mapeado 1:1 ao `report::Report`, abstenções preservadas (`batidas = 0` ⇒ sem nome, sem grade). **Medido:** `cargo test -p kentron_ffi` **38 verdes** (3 novos: WAV válido, arquivo ausente, lixo); `flutter test` **112 verdes** (2 novos atravessando o **cdylib real**, `apps/kentron_app/test/bridge_test.dart`); `flutter analyze` **0 issues**; `clippy -D warnings` e `cargo fmt --check` limpos; bindings regerados (frb 2.13.0). Branch `feat/e005-f1-analise`.
  - [x] **F1.1b — o progresso *(entregue 2026-12-01)*** — `analisar_audio_com_progresso(caminho, sink) -> Stream<ProgressoAnalise>`: **primeiro `StreamSink` da ponte** (frb 2.13). Emite `Decodificar` (0,1) → `Analisar` (0,4) → `Concluida` (1,0, com o `resumo`); em falha, o evento final traz o `erro`. O **smoke test** que o plano exigia está em `apps/kentron_app/test/bridge_test.dart` (o evento chega ao Dart, nos dois desfechos). **Medido:** `cargo test -p kentron_ffi` **41 verdes**; `flutter test` **114 verdes** (2 novos do stream, cdylib real); `analyze`/`clippy -D warnings`/`fmt` limpos.
- [x] **F1.2 — a tela real *(entregue 2026-12-01)*** — `apps/kentron_app/lib/src/stage/audio_import_page.dart`: seleção com o pacote **oficial** `file_selector` (BSD-3-Clause), análise **real** pelo stream do F1.1b (progresso por etapa), números **do motor** (nunca fixture) com a **abstenção** marcada, e erro com diagnóstico via `AreaDeErro`. Ligada na `HomeScreen`; strings nos ARBs (pt/en/es + `pt_PT`). A tela **mock** saiu da prévia (ADR-0024 §4). **Medido:** `flutter analyze` **0 issues**; `flutter test` **118 verdes** (4 novos da tela; o `preview_test` cobre **10** famílias). **Adiado (opcional):** gravação por microfone.
- [x] **F1.3 — a persistência *(entregue 2026-12-01)*** — a análise é salva com o **hash da entrada** (`sha256`) e volta com a **validade**: `salvar_analise` + `ler_analise` na ponte, `hash_entrada` no `ResumoAnalise`. **Onde:** `analises/<id>.json` **lateral** — *não* dentro do bundle, porque o `bundle_store` **recusa arquivo não declarado no manifesto** e acoplar `notation_bundle` aos tipos do MIR seria o caminho errado (decisão declarada). A tela de importação salva sob o `id` derivado do arquivo e mostra o estado. **Medido:** `cargo test -p kentron_ffi` **45 verdes** (4 novos: round-trip com hash, ausência = `None`, **invalidação** quando o áudio muda, id-traversal); `flutter test` **121 verdes** (3 novos).
- [x] **Critérios de saída *(cumpridos)*** — os números da tela são os do relatório do motor (nunca fixture); o motor **abstém** onde já abstém e a tela mostra a abstenção ("o motor não decidiu").

- [x] **Pico verdadeiro (dBTP) na dinâmica — entregue (2026-12-25).** `dynamics::analyze` separa `pico_amostra_dbfs` (o pico das amostras, inalterado) de `pico_verdadeiro_dbfs`: sobreamostragem 4× nas fases 1/4, 1/2 e 3/4 com o mesmo `sinc × Blackman` da reamostragem (meia-janela 16, 33 taps/fase contra o overshoot de 19 kHz). Stems não pagam o custo: `analisar_para_stem` mantém loudness/LRA/pico de amostra. A ponte `DynamicsResumo` ganhou `pico_verdadeiro_dbfs: Option<f32>` (`serde(default)` para análise salva antiga abrir como `null`, nunca 0 dBTP); bindings FRB 2.13.0 regerados. **Provas:** `cargo test -p mir_engine dynamics` **3/3** (senoide em fs/4 com fase 45°: amostra −4,95 dBFS × verdadeiro −1,94 dBTP; silêncio −∞; grave próximo ao pico de amostra); `cargo test -p mir_engine` completo e `cargo test -p kentron_ffi` no fechamento; `report` CLI mostra os dois campos. **Limite:** é estimador por sinc janelado (erro ~0,1 dB no senoide de teste), não um medidor certificado; a tela ainda não exibe o campo (nova apresentação entra com o padrão de UX do E-016).

### F2 · Stems no app *(custo medido, fila declarada)*
- [x] **F2.1 — a separação com cache *(entregue 2026-12-01)*** — `separar_stems(base_dir, caminho) -> Stems` na ponte: separa **uma vez** por faixa e guarda em `<base_dir>/stems/<sha256>/` (a não-determinação do separador vira inócua com o cache). O `Stems` declara **separador**, **hash do modelo** e **hash da entrada** (`cacheado` indica se veio do cache). Separador **injetável** (`separar_com_separador`) — os testes rodam com um dublê, sem os 136 MB dos pesos. **Medido:** `cargo test -p kentron_ffi` **48 verdes** (3 novos: cache hit sem separar de novo, entradas diferentes → caches diferentes, sem pesos → falha alto).
- [x] **F2.2 — a fila/estado na tela:**
  - [x] **F2.2a — separação na tela de importação *(entregue 2026-12-01)*** — após a análise, "Separar stems" chama a ponte e mostra **separador · cache/agora · hash do modelo**. **Revisão 2026-12-23:** progresso **real** por chunk (`separar_stems_com_progresso`, `ProgressoStems`, porcentagem 0–100%), ícone `(i)` explicando o processo e a pressão de RAM, confirmação "Tentar mesmo assim" quando `MemoriaParaSeparar.pode == false`, alerta de falha (inline + diálogo) e leitura Android por `ActivityManager.MemoryInfo.availMem`; medição nos emuladores de 2/4/8 GB (ver [ADR-0062](../adr/0062-separacao-de-stems-aviso-de-memoria-sem-bloqueio.md), Emenda 1).
  - [x] **F2.2b — o badge por música na biblioteca** *(com a [ADR-0025](../adr/0025-vinculo-audio-obra.md) **aceita**)* — a **versão** é a unidade (o bundle) e a **obra** é o agrupador.
    - [x] **F2.2b-i — o domínio *(entregue 2026-12-01)*** — `notation_bundle` ganha `Versao { obra, interprete, ano, tom, arranjo, instrumentos, gravacao }` e `Gravacao { hash, caminho, rotulo }`; o `SongBundle` carrega a versão e o `meta.json` a persiste — **`schema_version` 3**, com a migração **v2→v3**. **Medido:** `cargo test -p notation_bundle` **149 verdes**.
    - [x] **F2.2b-ii — a FFI e a tela *(entregue 2026-12-01)*** — `anexar_gravacao(base_dir, versao_id, caminho, rotulo)` na ponte (hash + vínculo no manifesto); o `SongSummary` expõe `obra`/`interprete`/**`temGravacao`** e a **biblioteca mostra o badge "áudio"**; a tela de importação **anexa a gravação à versão** quando aberta com contexto. A análise passou a ser **content-addressed** (`analises/<sha256>.json`, ADR-0025 D4). **Medido:** `cargo test -p kentron_ffi` **49 verdes** (1 novo: anexar + badge); `flutter test` **122 verdes**; analyze/clippy/fmt + gate de segurança + **gate de l10n** + refs OK.
- [x] **F2.3 — empacotamento dos pesos *(já existia)*** — `scripts/baixar-pesos.sh` (confere o sha256) + `models/MANIFEST.toml`; **nada de peso no git** (só o hash).
- [x] **F2.4 — o peso instalável pelo app *(entregue 2026-12-01, ADR-0027)*** — a ponte expõe `informacoes_dos_pesos` e `instalar_pesos` (confere o sha256 e promove por `rename`); o app baixa da **origem oficial** com **retomada por `Range`** e progresso, e oferece **"Instalar de um arquivo…"** para quem está sem rede. O botão de separar fica **desligado** sem o peso. **Medido:** `kentron_ffi` **67** \(+ o `#[ignore]` do peso real\), `flutter test` **155** (6 do downloader contra `HttpServer` local com `Range` real). **Prova em dispositivo (2026-12-01, Android 16 arm64):** download real **136.428.532 bytes em 24–36 s** e instalação OK. A separação **rodou**, mas o app era **morto pelo sistema** de forma intermitente (pico de PSS **5,2 GB**): a causa **não** é o tamanho do arquivo — medido no host, **5 s → 2,95 GiB** e **168 s → 3,19 GiB** —, é o custo fixo do modelo inflado pelo **arena do `ort`**. **Corrigido** (`ep::CPU` com arena e memory pattern desligados): **4,34 GB → 3,19 GB** no host e **duas execuções seguidas verdes** no aparelho (separação **148 s** e **123 s**, pico **4,1 GiB**). Ver [GAP da memória](../gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md). **Aberto:** a **guarda de memória** (recusar com mensagem em vez de morrer), o **streaming dos stems** (~0,7 GB), a **decisão de produto** sobre o custo fixo do modelo (modelo mais leve × desktop/host × requisito declarado), a prova em **iOS** e o **convite no onboarding** (não existe onboarding real — entra com o E-004 F7/F8).
- [x] **Critério de saída *(cumprido)*** — uma gravação produz stems **na tela** (separador + hash declarados) e a **biblioteca mostra o badge** por versão, com o vínculo áudio↔obra da ADR-0025.

### F3 · Estudo: o player e o mixer *(a tela que o brief desenha)*

> **Revisão de 2026-12-02 (uso real):** F3.2 (mixer) e F3.4 (grade/modos por stem)
> **saíram da tela** — a separação em 6 stems não isola instrumento (piano quase
> mudo, voz vazada no baixo, guitarra↔piano; [GAP](../gaps/2026-12-02-stems-nao-isolam-instrumento.md)).
> O Estudo toca **só a gravação** (F3.1 + F3.3). O código da separação e do mixdown
> fica parqueado; o retorno do mixer depende de um modelo que isole.
>
> **Revisão de 2026-12-08:** metade daquela frase era **defeito nosso**, não do
> modelo. O `stems_onnx` montava o segmento **intercalado** num tensor planar
> (corrigido em `4900932`); remedido, o piano tem conteúdo (−71,4 → −26,5 dB), o
> baixo não carrega a voz (bass × vocals 0,005) e os seis stems reconstroem o mix
> (SDR ~20–24 dB). **O que continua:** guitarra × piano (0,27) — identidade de
> instrumento é o **E-002**, e a UI declara abstenção nessa faixa. O retorno do
> mixer ao Estudo deixa de estar bloqueado pelo bug.
>
> **Revisão de 2026-12-20:** o Estudo ganha o **foco de escuta** com os stems já
> separados — Mix completa ou um stem destacado (ganho 1,0 no alvo, 0,2 nos
> demais) — sem depender de identidade de instrumento do E-002; o player segue
> único e a preferência vive em `ajustes.json`.

- [x] **F3.1 — o player *(entregue 2026-12-01)*** — `apps/kentron_app/lib/src/stage/player_engine.dart` (`PlayerEngine` abstrato + `JustAudioEngine`) e a tela de **Estudo**: play/pause/seek, **time-stretch com trava de tom** pela via validada no **spike** — `just_audio` MIT, `setSpeed` a **1,0×/0,9×/0,8×/0,75×** (a plataforma preserva a altura) — e **loop A-B**. Um motor por **stem**, tocados juntos (o primeiro é o mestre da posição). **Medido:** `flutter test` **126 verdes** (4 novos do Estudo, motor dublado).
- [x] **F3.2 — o mixer *(entregue 2026-12-01)*** — cada stem (Voz, Bateria, Baixo, Guitarras, Piano, Outros) com **fader + mute + solo**; o volume efetivo zera no mute e quando outro canal está em solo.
- [x] **F3.3 — o metrônomo *(entregue 2026-12-01)*** — o **pulso visual** no `compasso_s`/`batidas` **e** o **click audível**: a trilha é gerada pelo **motor** (`mir_engine::click::gerar` — um tique por batida, acento na primeira) e tocada como um **canal do mixer**, em sincronia com os stems (mesmo transporte). Onde o motor **abstém**, a trilha sai **muda** — a tela não inventa pulso. **Medido:** `cargo test -p mir_engine click` **3 verdes** + `kentron_ffi` **50** (1 novo: `gerar_click`); `flutter test` **126**.
- [x] **F3.4 — a grade e os modos *(entregue 2026-12-01)*** — o Estudo ganha **três leituras** sobre os dados que o motor já produzia: a **grade multitrack** (`onda::picos` por balde → `picos_do_audio` na ponte) com a régua do compasso, o loop A/B, o cursor da reprodução e **busca pelo toque**; o **Baixo** em **clave de fá** (`baixo` do relatório → `BaixoTrecho` no resumo, com a cifra de barra `C/E`) com pauta desenhada, linhas suplementares e as notas; e o **Drum chart** (`pecas` do stem de percussão → `mapear_pecas`), uma faixa por peça com os golpes no tempo. Cada leitura diz o que o motor **absteve** (sem baixo, sem stem, sem golpe) — não desenha fantasma. **Achado e corrigido (medido em gravação real):** o detector de peças **inventava 222 "crash" com energia ~0** contra 175 bumbo a ~60 no stem de `Tua Mão` — a banda morta (pico < 1% do pico do stem) agora **não produz golpe**. **Medido:** `mir_engine` **+7** (`onda` 5 + `pecas` 1 + regressão da banda morta), `kentron_ffi` **61** (3 novos: envelope, golpes, baixo no disco), `flutter test` **141** (7 novos: grade/baixo/bateria/abstenções + pauta + contagem); `--pecas` na CLI prova no stem real (`Tua Mão`: 175→**240 kick**, 118→**162 snare**, 0 crash-fantasma).
- [~] **Critério de saída *(parcial)*** — **prova em dispositivo FEITA (2026-12-01) com gravação real do dono**: o app (**Android 16 arm64** e **iOS 27.2**) decodificou um MP3 de **48 kHz** e o motor devolveu `dur=266,78 s · bpm=70,13 · 3/4 · G · 106 acordes · 13 seções`; no **host**, o pipeline real roda **inteiro** (análise + 6 stems + mix×stems + cifra 3/4). A prova **achou e corrigiu um bloqueio**: o separador **recusava** taxa ≠ 44,1 kHz e as 40 gravações do acervo são 48 kHz → **reamostragem** nova no motor ([GAP](../gaps/2026-12-01-separador-recusa-taxa-nao-44k.md)). **Falta:** o separador **no mobile** (pesos ONNX + runtime `ort` não empacotados — roda no host/desktop) e o **estudo audível** (`just_audio`, canal de plataforma, não roda no ambiente de teste).

### F4 · A cifra recebe a grade e a letra
- [x] **F4.1 — as barras na cifra *(entregue 2026-12-01)*** — o **motor** desenha: `sheet::cifra_com_barras` insere o `|` na **régua da linha** (a mesma em que os acordes caem) e a ponte expõe `cifra_com_grade(caminho, letra, titulo)` — a tela de importação ganha **"Ver cifra com grade"**, gerando a cifra a partir do áudio + da letra do usuário. **Só com grade confiável** (`Compasso::grade_confiavel`): sem confiança, a linha sai **sem barra** — contar errado é pior que não contar. **Medido:** `cargo test -p mir_engine sheet` **2 verdes** + `kentron_ffi` **54** (1 novo); `flutter test` **128** (1 novo).
- [x] **F4.2 — a letra do usuário *(entregue 2026-12-01)*** — `medir_aderencia(letra, transcricao, fonte)` na ponte (o **motor decide**; a ponte só adapta): a tela de importação (contexto da análise) ganha **duas entradas** — a **letra do usuário** (texto livre/ChordPro, com a ordem cantada `{bloco}`/`{canta}`) e a **transcrição** (colada; do ASR virá na F4.3) — e mostra a **métrica dupla** (cobertura, fora-da-letra, repetições, linhas derrubadas) e o **aviso de letra incompleta**. **Letra é do usuário, nunca de portal** (ADR-0012). **Medido:** `cargo test -p kentron_ffi` **53 verdes** (3 novos: aderência, transcrição vazia, fora-da-letra); `flutter test` **127** (1 novo).
- [x] **F4.3 — a transcrição experimental *(entregue 2026-12-01)*** — o botão **"Transcrever (experimental)"** na tela de importação roda o **`whisper-cli` local** quando ele existe (desktop apenas; o mobile explica que não roda), com o **aviso do termo §7.6** antes de executar (sem garantia, pode errar sem avisar, tempo declarado, conferência humana obrigatória). Um passe sobre o áudio **como veio** (o mix — a nota técnica mediu que separar a voz não paga; `-sns` obrigatório em voz cantada). **Nada é empacotado**: binário e modelo vivem fora do repositório (`/tmp/whisper.cpp/…`). Sem o binário, o botão desliga e diz por quê. **Medido:** `flutter test` **145** (4 novos: transcrever com aviso, cancelar, sem whisper, mobile).
- [ ] **Critério de saída:** a cifra do app mostra grade (quando confiável), transposição e letra alinhada; nenhum conteúdo de terceiro armazenado. **Aberto em 2026-12-02:** a geração automática foi entregue, mas não é aceita como cifra tocável nem aparece no Estudo — [GAP](../gaps/2026-12-02-cifra-da-gravacao-nao-entregue.md).

### F5 · Dicionário vivo (pitch/afinação)
- [x] **F5.1 — o afinador por corda *(entregue 2026-12-01)*** — sob a [ADR-0026](../adr/0026-afinador-por-corda.md) (aceita; emenda a ADR-0019): o **motor** ganha o estimador por corda (`afinacao::medir` — autocorrelação **não-viciada** com interpolação parabólica, banda por biquads em cascata, **porta de energia** e **porta de dispersão** — um mix **abstém**, não inventa corda); a **ponte** expõe `medir_afinacao(caminho, alvos_hz)`; a **tela de importação** ganha a seção **Afinação** (catálogo de 4 afinações + pitch monitor global e por corda, com abstenção).
- [x] **F5.2 — o dicionário de acordes por afinação *(entregue 2026-12-01)*** — `shapes::desenhar(acorde, abertura_hz)` procura **onde a mão cabe**: fundamental obrigatória no baixo (ou o baixo da barra), abafadas só na ponta grave, janela de 4 casas, até 4 dedos (pestana conta um), **só a quinta justa é omissível** (terça, sétima, sexta, nona e quinta alterada são a identidade). A ponte expõe `dicionario_de_acordes(acordes, abertura_hz)`; a tela de importação abre a página **Dicionário de acordes** com as notas (nome · grau), o braço desenhado por posição e o seletor de afinação (o mesmo catálogo do afinador). **Sem posição, abstém com motivo** — não desenha acorde inventado. **Medido:** `mir_engine` **+13** (posições), `kentron_ffi` **57** (1 novo), `flutter test` **134** (5 novos); cobertura nos 28 acordes distintos que o motor tirou de uma gravação real (`Eu Sou`): **28/28 desenhados, 0 abstenções**.
- [x] **Critério de saída *(a afinação cumprida)*** — **medido nos dois sentidos**: sintético (tom exato **0¢**; **+20¢** detectado; corda dedilhada; tom instável abstém) e **gravação real** cruzada com referência independente — `Eu Sou` motor **+0,3** × referência **−0,6**; `Tua Mão` motor **−1,0** × referência **−2,2** cents (≤ 1,2 ¢, dentro de ±5). O **dicionário por afinação** fecha na F5.2.

## Plano detalhado (aprovado 2026-12-01)

> Registrado por decisão do dono (*"Aprova, registre e prossiga"*). É a **fonte de execução** deste épico; o [ROADMAP](../ROADMAP.md) o põe em **1º na ordem de execução**. **Web fica fora de F1–F3 nesta entrega** — decisão do dono: *"se o motor realmente estiver pronto, adicionamos web"* (o `caminho` não existe no web; o motor é provado primeiro em mobile/desktop).

### Fronteiras
- Ponte `flutter_rust_bridge` **2.13.0**, bindings gerados de `crate::bridge`. Toda função nova entra em `crates/kentron_ffi`.
- Decodificação por Symphonia, **sem ffmpeg** (ADR-0016); o motor recebe um **caminho**.
- Layering: `mir_engine` calcula, `kentron_ffi` adapta (DTOs, **sem regra**), o app desenha.

### Contrato FFI (F1)
`ResumoAnalise` mapeia **1:1** de `report::Report` (nomes conferidos em `crates/mir_engine/src/report.rs`):

| campo | origem no motor |
|---|---|
| `taxa`, `duracao_s`, `afinacao_cents` | `AudioInfo` |
| `bpm` | `Tempo::bpm` |
| `compasso.batidas` · `nome_sugerido` · `compasso_s` · `confiavel` · `aviso_de_nivel` | `Compasso::leitura.batidas` · `Leitura::sugestao()` · `Compasso::compasso_s` · `Compasso::grade_confiavel()` · `Compasso::aviso_de_nivel` |
| `tonalidade.nome` · `segunda_nome` · `correlacao` · `margem` · `fragil` | `Tonalidade::rotulo()` · `segunda_nome` · `correlacao` · `margem` (`fragil = margem < 0,10`) |
| `acordes[].inicio_s/fim_s/acorde/confianca/origem_terca` | `ChordSegment` (`origem_terca` ∈ `Template\|Croma\|Melodia\|Ausente`) |
| `secoes[].inicio_s/fim_s/rotulo/papel/energia_relativa` | `Section` |
| `dynamics.lufs/lra_lu/pico_dbfs` | `Dynamics::lufs_integrado/lra_lu/pico_amostra_dbfs` |

**Abstenções preservadas:** `batidas = 0` e `nome_sugerido = None` quando o motor não decide — a tela mostra a abstenção, nunca um palpite.

### Progresso e concorrência (F1.1b)
- Canal por **`StreamSink`** do frb (`pub async fn …(sink: StreamSink<T>)` — conferido na fonte 2.13.0). **O primeiro passo é um smoke test** provando que o evento chega ao Dart (o projeto não usa stream hoje; não se assume).
- **Fallback declarado:** `iniciar_analise() -> id` + `progresso(id)` por polling — mesmo contrato observável.

### Persistência (F1.3)
- `sha2` para o **`hash_entrada`** (nova dep Rust, MIT/Apache — entra junto da F1.3).
- **Recomendado:** `<bundle>/analise.json` **lateral**, declarado no manifesto (mesmo padrão de `tabs/*.atex`) — **não acoplar `notation_bundle` a tipos do MIR**. Se o arquivo mudar (hash difere), a análise é **invalidada**, nunca reaproveitada em silêncio.

### Telas reais (substituem as mock da prévia, ADR-0024 §4)
F1.2 Importação · F2.2 Biblioteca (badge de stems) · F3 Estudo · F4.1 Leitor (barras) · F4.2 Letra/aderência · F5.1 Dicionário.

### Dependências novas e governança
Dart: `file_selector` (seleção, F1.2 — MIT/BSD) e `just_audio` (player, F3 — **MIT**, aprovado pelo dono em 2026-12-01); Rust: `sha2` (F1.3).

### Sequência
1) **F1.1a** (ponte) → **F1.1b** (progresso) → **F1.2** (tela) → **F1.3** (persistência); 2) **F4.1**; 3) **F2**; 4) **F3** (após o **spike** do time-stretch); 5) **F4.2** → **F4.3** → **F5**. Paralelizável por path: F1/F4 (ponte+leitor) × F2/F3 (stems+estudo).

### Validação por fase
Rust (fixture WAV **gerada**, com controles), Flutter (ponte injetável, padrão `erro_do_nucleo.dart`), **real** (uma gravação do dono percorre importar → analisar → separar → estudar → cifra, sem ffmpeg), gates `clippy`/`test` + `analyze`/`test` + **APK arm64 instala**.

### Prova em dispositivo (feita 2026-12-01)
- `apps/kentron_app/integration_test/app_e2e_test.dart` — navega as **telas reais** (Home → Importação → Biblioteca → Agenda → Prévia) com o núcleo pela ponte; capturas pelo `test_driver/integration_test.dart` em `build/screenshots/`.
- `apps/kentron_app/integration_test/motor_e2e_test.dart` — o **motor real** com fixture sintética: WAV PCM gerado no teste → `analisarAudio`, `gerarClick`, `medirAderencia`, `cifraComGrade`.
- `apps/kentron_app/integration_test/motor_real_test.dart` — o **motor com uma gravação real do dono** (48 kHz, `~/Music/MP3/`, **fora** do repositório; o arquivo é empurrado para o dispositivo e apontado por `--dart-define=REAL_AUDIO`; sem o define, salta).
- **Verde em Android 16 (arm64, `emulator-5554`) e iOS 27.2 (iPhone 17)** — no Android com os valores impressos (`bpm=70,13 · 3/4 · G · 106 acordes · 13 seções`).
- **Achados corrigidos:** (1) a biblioteca não nascia vazia — `garantir_biblioteca(base_dir)` na ponte + chamada no `main`; (2) o separador **recusava** taxa ≠ 44,1 kHz e o acervo é 48 kHz → **`resample`** no motor ([GAP](../gaps/2026-12-01-separador-recusa-taxa-nao-44k.md)).
- **Fora do app (host):** o pipeline real completo, com os pesos ONNX — `mir "<arq>.mp3" --stems onnx` escreve 6 stems e a comparação mix×stems vira o **3/4**.

### Decisões e fora de escopo
1) **Web fora** de F1–F3 nesta entrega (reavaliar com o motor provado) · 2) progresso por **stream** (com smoke test) · 3) **spike** do time-stretch antes de F3 · 4) análise em **arquivo lateral** · 5) novas deps com licença · 6) transcrição por último.

**Fora de escopo:** pitch monitor em **tempo real**; `band_mesh`/`stage_clock`/FOH (E-006); pauta MusicXML renderizada (R1.1).

## Mapa de integração (o que cada tela pede da ponte)

| Tela (brief) | Consome | Estado do motor | Falta |
|---|---|---|---|
| Importação de áudio | `decode`, `tempo`, `compasso`, `chords`, `tonality`, `structure`, `dynamics` | pronto (CLI) | FFI + tela |
| Importação (stems) | `stems_onnx` (`htdemucs_6s`), cache | **entregue** (F2.1/F2.2a/F2.4) — peso instalável pelo app; separação **roda** no aparelho | **memória**: pico ~5 GB mata o app ([GAP](../gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md)) |
| Estudo (player/mixer) | stems + `compasso_s` | **entregue** | — |
| Estudo (baixo/bateria) | `baixo`, `pecas`, `onda` | **entregue** | — |
| Dicionário | `chords`, `melody`, `afinacao`, `shapes` | **entregue** | — |
| Leitor/palco (grade) | `sheet::barras_da_linha`, `compasso` | **entregue** | FFI + desenho das barras |
| Letra/alinhamento | `lyrics`, `aderencia`, `fonte`, `whisper-cli` | **entregue** | — |

## Dependências

- **ADR-0007/0008** (ponte e empacotamento) — toda função nova entra no `kentron_ffi`.
- **ADR-0027** (distribuição dos pesos do separador — **aceita em 2026-12-01**): o runtime ONNX já viaja com o app; os **136 MB** de pesos vêm por download explícito conferido por sha256 (com espelho próprio sob MIT), não como *asset*.
- **ADR-0016** (sem ffmpeg) e **ADR-0017** (pesos/licença do separador — registro de 2026-11-30).
- **ADR-0012** (letra) e o **runbook** de transcrição experimental.
- **E-004** — a prévia é o alvo visual desta frente e sai tela a tela.

## Aceite

- **(a)** Uma gravação real do dono percorre importar → analisar → separar → estudar → cifra **no app**, com números vindos do motor e versões registradas (hash de modelo/entrada).
- **(b)** Nenhum conteúdo de terceiro armazenado; letra só do usuário.
- **(c)** Gates verdes (clippy/test Rust; analyze/test Flutter) e o pacote ainda instala em Android arm64.

## Referências

- [ADR-0011](../adr/0011-mir-primeiro-incremento-de-analise-de-audio.md) (MIR), [ADR-0012](../adr/0012-letra-fonte-alinhamento-e-limites.md), [ADR-0016](../adr/0016-decodificacao-de-audio-sem-ffmpeg.md), [ADR-0017](../adr/0017-separacao-de-bateria-por-modelo.md).
- [E-001](E-001-registro-do-evento-e-alinhamento-metrico.md) (letra/evento) · [E-002](E-002-identidade-de-instrumento.md) (instrumento — congelado; material existente suficiente, sem pendência de gravação).
- [E-004](E-004-previa-navegavel-das-telas.md) · [E-006](E-006-palco-conectado.md).
- `docs/insights/2026-11-30-aprendizados-do-asr-dos-modelos-e-da-separacao.md` (o contrato medido de modelo/separador).
