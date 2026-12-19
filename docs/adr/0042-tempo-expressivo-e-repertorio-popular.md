# ADR-0042: Tempo expressivo e repertório popular — a cozinha marca o relógio, o tatum marca o acorde

**Status**: Aceito pelo dono em 2026-12-16 ("ADR-0042 aceita") — F1–F3 implantadas; F4 parcial (cores na camada avançada + grade/offset expostos na ponte/UI; golden set por performance e calibração da confiança em aberto)
**Data**: 2026-12-16
**Repositório(s) afetado(s)**: kentron-music

## Contexto

O motor hoje entrega a cifra em cima de uma grade rígida, mesmo quando o
repertório é popular/secular/gospel — onde a performance é elástica de
propósito. A validação contra cifras de uso real e áudios dos links em
2026-12-16 mediu onde isso dói (`tools/bench/validar_cifras.py`; relatório em
[insight de validação](../insights/2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md)):

- Em *Tudo é Teu* (138,7 s sem o solo), o motor novo faz **70,2% de básico /
  83,3% de sequência** contra `cifras.com.br`, **76,0% / 88,0%** contra
  CifraClub e **80,9% / 91,3%** contra `bananacifras`; nas 3 cifras onde elas
  concordam (117,9 s = 85% do tempo), o básico é 81,9% e o centro 87,3%. O
  erro contra `cifras.com.br` está concentrado onde as próprias cifras divergem
  (`Em` × `Am` no fim do refrão; o áudio mede baixo A2 e o motor diz `Am`).
- No Hillsong *Take It All*, o ao vivo faz **73,1% de básico / 82,0% de
  sequência**, com os coros 2–6 em **83,6–90,1% de básico** e **93,3–100% de
  sequência** (`B F# G#m E B F# C#m`); o estúdio faz 57,8% / 72,4%, com o
  trecho 145,3–158,1 s sob **pedal de B** no arranjo (divergente da cifra) e
  o trecho 63–68 s com croma `D#/A#/E`, não `C#m`.
- **73% dos segundos errados** em *Tudo é Teu* (bananacifras), **76%** no
  Hillsong ao vivo e **63%** no estúdio são o **acorde anterior ou seguinte**
  da referência, não um acorde fora da harmonia. No ao vivo, o acerto por
  terços do evento cai **84,4% → 79,0% → 54,0%**. As referências atuais foram
  montadas dividindo a linha do ASR em partes iguais — a régua já nasce
  metronômica e cobra do motor uma pontualidade que o músico não tem.
- O solo instrumental de *Tudo é Teu* (169,4–182,2 s) mostra o outro lado: o
  ASR do arquivo inteiro alucinava o refrão ali, o ASR isolado devolve
  `[Música]`, o grave 40–250 Hz cai ~24× e o motor emite `G` (confiança 0,056)
  e `Bm` (0,044). O mesmo vale para a introdução instrumental do Hillsong ao
  vivo. Sem suporte harmônico, o motor não deve extrair acorde da linha do
  solo; deve manter o compasso e abster.

O dono definiu a leitura de produto (2026-12-16): *"Antecipação de acordes,
tocar fora do click (bom), acelerar ou reduzir o BPM… fazem os humanos o que
são… O que precisamos é que o motor entenda essa variação humana e não perca
compasso e coloque os acordes onde é preciso musicalmente."* E delimitou o
escopo: **estamos para repertório popular, secular e gospel**; partituras
clássicas/eruditas são outra "pegada" (outra relação com erro, compasso e
polifonia) e não devem contaminar os priors deste modo. O mesmo dono alertou:
há ataque que é **nota de passagem**; acordes podem entrar no **tempo 3 de um
4/4 ou no "e" do tempo 3**, e a **bateria (a cozinha)** é quem diz quando isso
é síncope, *push*/atraso ou mudança proposital de tempo.

### O que está no código hoje (por que o desenho precisa mudar)

- `crates/mir_engine/src/chords.rs::detect_triades` decide acordes em **blocos
  fixos de ~0,10 s** (24 tríades, bônus diatônico 0,10, Viterbi com
  *permanência* 0,8). É o que levou *Tudo é Teu* de ~46% para ~70–81% de
  básico, mas o Viterbi com penalidade constante não distingue passagem de
  troca, nem acorde curto/antecipado de alongamento.
- `crates/mir_engine/src/lib.rs` chama `structure::estimate_tempo` (um **BPM
  global**) e só depois `chords`; `compasso::analisar` recebe
  `cortes_harmonicos` (os inícios dos trechos de acorde) como **escala** da
  barra e a percussão como fase. Quando o acorde muda fora de compasso, a
  mudança mexe no relógio que deveria julgá-la — há circularidade.
- `compasso::rastrear_grade` já implementa pulsos contínuos com tempo variável
  (DP estilo Ellis/2007) e está medido no *Take Five* real (5/4), mas é
  **diagnóstico** (CLI `--grade-continua`), não o relógio de `analyze`.
- `baixo::extrair`/`linha_baixo` existem e alimentam o relatório; `percussao` e
  `stems` existem; `report` publica `chords`, `baixo`, `linha_baixo`,
  `melodia`, `compasso`, `sections`, `tempo`. Faltam **tatum**, **curva local
  de tempo**, **fase de compasso** e **offset expressivo** como cidadãos de
  primeira classe.
- As referências de áudio atuais (`tools/bench/referencias/*.json`) usam
  timestamps de linha do ASR com divisão igual; servem para diagnosticar o
  detector, não para medir fronteira/tatum.

### Pesquisa (fontes completas e leitura crítica no insight)

A pesquisa está registrada em
[insight 2026-12-16 — tempo expressivo e repertório popular](../insights/2026-12-16-tempo-expressivo-repertorio-popular-pesquisa.md).
Cinco achados mudam a decisão:

1. **Ataque não é fronteira de acorde.** O HCDF clássico (Harte et al., 2006)
   tem recall alto (~84%) e precisão baixa (~53%) em 16 músicas dos Beatles
   por picos de baixo, melodia e arpejo. Em música simbólica, passagens e
   vizinhanças aparecem em posições métricas fracas e o acento métrico importa
   (Masada & Bunescu, TISMIR 2019); fronteira e símbolo devem ser decididos
   juntos (Yoshioka et al., ISMIR 2004, em nível de colcheia).
2. **Beat-synchronous puro erra síncope.** Mauch (PhD 2010) documenta o acorde
   `A` entrando na terça batida antecipada de *You Won't See Me* e conclui que
   segmentação por batida não consegue datar a troca; Oudre et al. (2011)
   mediram piora média de ~6–7% ao trocar croma por beat-synchronous; Mauch &
   Dixon (TASLP 2010) modelam a posição métrica como **probabilidade** (início
   do compasso mais provável, tempo 3 menos, 2/4 ainda menos), não como
   bloqueio. Goto (1999) já calculava possibilidade de troca no nível de
   **colcheia**.
3. **A cozinha manda no relógio.** Goto & Muraoka (ICMC 1998; JNMR 2001) dão
   prioridade aos padrões de bateria sobre a mudança de acorde para inferir
   batida/compasso em música popular com bateria; sem bateria, a harmonia vira
   a pista de fallback. O mesmo Goto relata falhas quando os acordes mudavam no
   quarto tempo ou a cada dois tempos. Trabalhos modernos separam percussivo ×
   não percussivo para beat/downbeat (Drum-Aware Ensemble 2021; Beat
   Transformer 2022), usam bandas de bumbo/caixa (Stark et al. 2014) e tracking
   percussivo em tempo real (B-Keeper, 2007).
4. **Há três variações temporais diferentes.** Robertson (ISMIR 2012) separa
   **expressive timing** de um evento, **phase shift** (a banda desloca a fase
   e continua) e **tempo change** (accelerando/ritardando). O DP de tempo fixo
   de Ellis (2007) tolera ~±10%; Wu et al. (ISMIR 2011) usam DP de duas dobras
   para tempo variável; Chiu et al. (2023) propõem pulso local predominante
   (PLPDP) e ainda medem F1 ~0,49 em ASAP e ~0,84 em Maz-5 em piano clássico —
   é problema difícil, não ajuste fino.
5. **Microtiming ≠ síncope.** Estudos de groove mostram *laid-back*,
   *on-the-beat* e *pushed* com desvios sistemáticos de dezenas de ms,
   acompanhados de intensidade/duração/brilho (Câmara et al., JASA 2020;
   *There's More to Timing than Time*, 2024; swing com atraso de downbeats,
   Nelias et al., 2022). O motor não deve corrigir esses 10–50 ms para o grid;
   já o acorde no "e" do 3 é **tatum** (síncope/harmonia em subdivisão),
   centenas de ms, resolvido em outra escala.

## Decisão

Adotar, para o repertório popular/secular/gospel, um **modelo de tempo
expressivo** com quatro compromissos estruturais. A implementação fica em
fases; nada em `analisar`/FFI/renderer muda antes de a proposta ser aceita e
medida.

### 1. Perfil de repertório: `Popular` é o padrão; clássico/erudito fica separado

- O perfil padrão do produto passa a ser **popular/gospel/secular** (este ADR
  só decide esse perfil). O perfil `classico/erudito` — partitura como
  autoridade, compasso formal, polifonia, rubato alinhado à notação — será
  objeto próprio, sem emprestar priors nem métricas a este.
- Os priors do perfil popular: 4/4, 2/2, 6/8 e half/double-time como hipóteses
  concorrentes; tolerância a síncope, *vamp*, repetição espontânea, modulação,
  respiração, *breakdown* e tempo elástico; vocabulário base de tríades (24,
  empréstimo preservado) e cores/extensões em camada separada.

### 2. `GradeRitmica`: a cozinha ancora batida, tatum, compasso e curva de tempo

Criar uma **grade rítmica expressiva** como primeiro artefato do núcleo
(estendendo `compasso::rastrear_grade`, não começando do zero):

- Saída: `batidas_s`, **tatum** (subdivisão regular local, tipicamente
  colcheia/semicolcheia), `periodo_local_s`/curva de tempo, `batidas_por_compasso`,
  `fase_compasso` e confiança por batida/compasso.
- **Fonte primária:** percussão/banda grave — bumbo (~até 120 Hz), caixa
  (~200–500 Hz) e fluxo percussivo; usar o stem de bateria quando disponível
  (ADR-0017/0028/0029) e o mix com HPSS/percussão quando não. A harmonia só
  fornece evidência de fallback quando **não há percussão** (Goto 1998/2001).
- **Algoritmo:** DP de período local/tempo variável (Ellis/Wu/PLPDP — pulsos
  com custo de variação de período, não BPM único), com **múltiplas hipóteses**
  de nível/compasso/fase (half/double-time, 4/4 × 2/2, fase deslocada por
  síncope), escolhidas por padrão de bateria + acento métrico + repetição de
  seção. Protótipo inicial em DSP puro; a interface fica aberta para um modelo
  ONNX de beat/downbeat (ADR-0041) se a medição justificar.
- **Continuidade:** manter batida/compasso através de solo, breakdown, fermata
  e *vamp*; não reiniciar a contagem quando a harmonia ou o grave somem;
  reancorar no retorno da cozinha. Em trecho sem percussão, prolongar a última
  grade estável e usar ataques harmônicos como evidência fraca, rebaixando a
  confiança em vez de inventar compasso novo.
- **Desacoplar o compasso dos cortes harmônicos:** quando há percussão,
  `compasso::analisar` não usa `cortes_harmonicos` como escala primária; usa a
  grade rítmica. A harmonia continua podendo sugerir compasso só em fallback
  sem percussão (ex.: piano solo).

### 3. Fronteira e símbolo do acorde decididos juntos, na resolução de tatum

Substituir, no caminho de tom confiante, o Viterbi de blocos fixos por um
decodificador de **eventos harmônicos** (HSMM/semi-CRF/Viterbi com duração
explícita), mantendo `detect_triades`/`detect_com_melodia` como fallback
durante a migração:

- **Evidência de fronteira candidata:** mudança sustentada de croma (não um
  pico isolado), ataque múltiplo/energia harmônica, mudança de baixo (com gate
  de registro/timbre), melhora de ajuste do template do acorde. **Rejeitar**
  nota de passagem, vizinhança, arpejo e melodia quando não houver sustentação
  do novo conjunto de classes, baixo coerente ou duração mínima de tatum.
- **Resolução de tatum, não só de batida:** a fronteira pode cair no tempo 3 ou
  no `3&` (colcheia/semicolcheia). O acento métrico entra como **prior suave
  e aprendível** (downbeat > tempo 3 > tempos 2/4 > subdivisão fraca), nunca
  como regra que proíbe síncope. Duração em **tatuns** (sem piso universal de
  0,6 s; acordes de 0,5–1 tempo são legítimos; mínimo e distribuição por
  estilo/evidência).
- **Símbolo:** croma treble/baixo separados (ou croma + `linha_baixo`),
  templates de 24 tríades + empréstimo; prior de tom por contexto; baixo como
  prior de raiz/inversão **só** com confiança, timbre e registro de baixo
  válidos (hoje o detector chega a reportar `Eb4` a 311 Hz com confiança baixa
  em trecho de guitarra/teclado). Cores/extensões (`9`, `7`, `sus`…) ficam
  para a camada avançada, calculadas sobre a tríade correta, sem alterar a
  métrica básica.
- **Confiança e abstenção:** cada trecho publica confiança separada de
  harmonia e de grade; em solo/breakdown sem suporte harmônico (baixa energia
  40–250 Hz + baixa confiança + linha monofônica), **abster do acorde** e
  marcar instrumental/solo, preservando batida/compasso.

### 4. Expressividade preservada, não corrigida

- Separar no relatório e no cálculo: (a) **onset real** do acorde; (b) posição
  no tatum/batida; (c) `deslocamento` (push/laid-back em fração de tatum/ms);
  (d) **curva de tempo**; (e) **mudança de fase** de seção (Robertson 2012).
- Não quantizar o onset para a batida/barra nem tratar 10–50 ms de microtiming
  como erro de compasso. A cifra pode posicionar o símbolo na sílaba/batida
  musical (como o renderer já pensa) mantendo o onset/offset para o motor e
  para a régua.
- A saída da cifra permanece legível para o músico: acorde na sílaba/frase,
  sem partitura metronômica; a precisão expressiva não precisa aparecer como
  notação clássica.

### 5. Nova régua por performance, não por música

- Referências de `tools/bench/referencias/` passam a ser **por gravação**, com
  grade de batida/tatum e compasso anotados; não dividir linha de ASR em partes
  iguais. Manter as atuais como diagnóstico histórico de detecção.
- Medir em quatro eixos separados (o relatório não esconde num único número):
  1. **identidade harmônica** (sequência/LCS, sem tempo exato);
  2. **fronteira/tempo** com tolerância de tatum/batida (e distribuição de
     deslocamento expressivo push/atraso);
  3. **continuidade de compasso** (drift de fase, reinícios falsos em
     solo/vamp/breakdown, perda de barra);
  4. **cobertura × acerto por confiança** (abstenção).
- Casos mínimos novos: acorde no tempo 3 e no `3&`; nota de passagem no `3&`
  sem troca; arpejo de violão/guitarra com baixo sustentado; push/laid-back de
  ±10–50 ms; accelerando/ritardando; drums-off/fermata/free worship; solo,
  retorno da cozinha; tons menores, empréstimos, 3/4 e 6/8; estúdio × ao vivo.

### 6. Ordem de execução e alternativas rejeitadas

Fases (cada uma com fallback e teste próprio; sem tocar FFI/renderer/`ScorePage`
até validado):

1. **F1 — `GradeRitmica`** (batida/tatum/compasso/curva de tempo) + relatório
   e CLI diagnósticos; manter o detector de acordes atual usando a grade só
   como observação; medir em *Tudo é Teu* e Hillsong (estúdio + ao vivo).
2. **F2 — decodificador harmônico por tatum** (fronteira+símbolo juntos,
   duração em tatuns, prior métrico suave, supressão de passagem/arpejo, gate
   de baixo); comparar contra o detector atual nas referências beat-aware,
   preservando o modo antigo como fallback.
3. **F3 — expressividade e abstenção** (offset push/laid-back, fase, confiança
   harmônica/grade, gate de solo/breakdown, posição na sílaba).
4. **F4 — camada de cores/extensões + expansão do golden set** (5–10
   gravações de performances diferentes; tons menores/6-8/3-4/free worship) e
   calibração da confiança.

Alternativas rejeitadas para o primeiro incremento:

- **Manter blocos fixos de 0,1 s e só calibrar `BONUS_PERMANENCIA`/bônus
  diatônico:** rejeitado — a circularidade compasso↔cortes harmônicos e a
  régua metronômica fazem o ajuste perseguir erro de referência; a literatura
  mostra que beat-synchronous puro também piora síncope/off-beat.
- **Croma/corte só por batida (beat-synchronous):** rejeitado — erro
  sistemático para acorde que não cai na batida (Mauch 2010; Oudre et al.
  2011); precisamos de tatum e fronteira contínua.
- **Cada ataque/novidade de croma vira troca de acorde:** rejeitado — falsos
  positivos de passagem/vizinhança/arpejo (HCDF ~53% de precisão; COCHONUT usa
  várias notas simultâneas; acento métrico/segmento importam).
- **Adotar agora um tracker neural de beat/downbeat (madmom/BeatNet/Beat
  Transformer):** rejeitado para o primeiro incremento por peso/licença/
  dependência e porque o resultado ainda depende da fusão percusivo/não
  percussivo; a interface de `GradeRitmica` fica pronta para plugar um modelo
  ONNX depois de medir o DSP puro (estilo ADR-0041). O *Take Five* de piano
  solo mostra que o fallback harmônico continua necessário.
- **Perfil clássico/erudito no mesmo modelo:** rejeitado por escopo — a
  decisão é popular/secular/gospel; o erudito tem outra verdade (partitura) e
  não deve ser julgado pela régua expressiva popular. O `PerfilRepertorio::Classico`
  é a explicitação do caminho sem priors populares (nota de 2026-12-17), não
  um perfil erudito.

## Consequências

- **Ganhos:** os acordes deixam de ser punidos por *push*/antecipação e
  passam a cair onde soam; síncope no tempo 3/`3&` é representada; compasso
  não se perde em solo/vamp/breakdown; a cozinha vira âncora (e a harmonia não
  define o relógio quando há bateria); a régua separa erro de harmonia, erro
  de fronteira, expressividade e abstenção — o que permite melhorar o detector
  sem overfit em referência mal alinhada; o modo popular fica coerente com o
  escopo do produto.
- **Custos e riscos:** aumenta a complexidade do núcleo (grade rítmica + HSMM
  + novos campos de relatório) e o tempo de análise; tracker de batida em
  gravações sem percussão, com público alto, free worship ou rubato continua
  difícil (literatura: PLPDP F1 ~0,49 em ASAP); a escolha de hipótese
  half/double-time/fase pode errar; a supressão de passagem pode apagar um
  acorde curto legítimo se o prior for rígido; o prior métrico pode viesar
  síncope se não for aprendido/calibrado; o detector de baixo ainda erra
  registro/timbre (Eb4 em 311 Hz) e precisa de gate; a régua nova exige
  anotação trabalhosa por performance e quebra a comparabilidade direta com
  os números antigos (manter os dois em paralelo); extensões/cores continuam
  pendentes de evidência de camada; clássico/erudito fica explicitamente fora
  até perfil próprio.
- **Pressupostos declarados:** o produto-alvo deste ADR é repertório
  popular/secular/gospel; o áudio é do usuário (ADR-0013); o primeiro
  incremento é DSP puro sem peso novo; `baixo`/`stems` podem faltar e o motor
  deve degradar com abstenção explícita (fail-loud, sem fallback silencioso).
- **Reversibilidade:** as fases entram atrás de `PerfilRepertorio::Popular` e
  de interfaces (`GradeRitmica`, decodificador), mantendo o caminho atual como
  fallback; até F2/F3 não há mudança de comportamento de produto; se a
  medição não pagar o custo, o perfil pode ficar restrito ou o incremento
  revertido sem tocar os consumidores.

## Referências

### Origem e documentos internos

- Pedido e direção do dono (2026-12-16): validação contra cifras de uso real e
  áudios dos links, seguida da diretriz sobre variação humana, passagem no
  tempo 3/`3&`, cozinha como âncora e escopo popular/gospel.
  Registro em [PENDING](../PENDING.md), [CONCLUSION](../CONCLUSION.md) e
  [ROADMAP — R4](../ROADMAP.md).
- Validação que originou o problema:
  [insight 2026-12-16 — cifras usadas como referência e detector de tríades](../insights/2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md);
  ferramenta `tools/bench/validar_cifras.py`; referências em
  `tools/bench/referencias/`.
- Pesquisa completa (síntese, limites e bibliografia):
  [insight 2026-12-16 — tempo expressivo e repertório popular](../insights/2026-12-16-tempo-expressivo-repertorio-popular-pesquisa.md).
- Código e contratos vizinhos: ADR-0011 (MIR), ADR-0014 (análise harmônica
  pós-extração), ADR-0017 (separação de bateria/modelo no motor), ADR-0028/0029
  (stems/requisitos), ADR-0030 (nomenclatura de acorde por tonalidade),
  ADR-0032 (alinhador de sílaba), ADR-0041 (Basic Pitch ONNX — interface futura
  para tracker neural).
- Arquivos de implementação previstos: `crates/mir_engine/src/compasso.rs`
  (`rastrear_grade`, `analisar`), `crates/mir_engine/src/lib.rs`,
  `crates/mir_engine/src/chords.rs`, `crates/mir_engine/src/report.rs`,
  `crates/mir_engine/src/baixo.rs`, `crates/mir_engine/src/percussao.rs`,
  `crates/mir_engine/src/bin/mir.rs`.

### Pesquisa externa (fontes principais; lista completa no insight)

- Mauch, *Automatic Chord Transcription from Audio Using Computational Models
  of Musical Context* (PhD, QMUL 2010) —
  <https://webspace.eecs.qmul.ac.uk/s.e.dixon/pub/2010/Mauch-PhD-2010.pdf>
- Mauch & Dixon, *Simultaneous Estimation of Chords and Musical Context from
  Audio* (TASLP 2010) —
  <https://webspace.eecs.qmul.ac.uk/s.e.dixon/pub/2010/Mauch-Dixon-TASLP-2010.pdf>
- Oudre et al., *Exploring Common Variations in State of the Art Chord
  Recognition Systems* (2010/2011) —
  <https://www.laurentoudre.fr/publis/OGF-IEEE-11.pdf>
- Goto & Muraoka, *An Audio-based Real-time Beat Tracking System for Music With
  or Without Drum-sounds* (JNMR 2001) —
  <https://staff.aist.go.jp/m.goto/PAPER/JNMR2001goto.pdf>; ICMC 1998 —
  <https://staff.aist.go.jp/m.goto/PAPER/ICMC98goto.pdf>
- Goto & Muraoka, *Real-time Beat Tracking for Drumless Audio Signals* /
  chord-change possibilities at quarter/eighth level (Speech Communication
  1999) — <https://staff.aist.go.jp/m.goto/PAPER/SPECOM1999goto.pdf>
- Masada & Bunescu, *Chord Recognition in Symbolic Music: A Segmental CRF
  Model, Segment-Level Features, and Comparative Evaluations on Classical and
  Popular Music* (TISMIR 2019) —
  <https://transactions.ismir.net/articles/10.5334/tismir.18>
- Yoshioka et al., *Automatic Chord Transcription with Concurrent Recognition
  of Chord Symbols and Boundaries* (ISMIR 2004) —
  <https://archives.ismir.net/ismir2004/paper/000149.pdf>
- Harte et al., *Detecting Harmonic Change in Musical Audio* (2006) —
  <https://www.ofai.at/papers/oefai-tr-2006-13.pdf>
- Ellis, *Beat Tracking by Dynamic Programming* (2007) —
  <http://labrosa.ee.columbia.edu/projects/beattrack/>
- Wu et al., *A Two-Fold Dynamic Programming Approach to Beat Tracking for
  Audio Music with Time-Varying Tempo* (ISMIR 2011) —
  <https://ismir2011.ismir.net/papers/PS2-4.pdf>
- Chiu et al., *Local Periodicity-Based Beat Tracking for Expressive Classical
  Piano Music* (2023) — <https://arxiv.org/html/2308.10355>
- Robertson, *Decoding Tempo and Timing Variations in Music Recordings from
  Beat Annotations* (ISMIR 2012) —
  <https://archives.ismir.net/ismir2012/paper/000475.pdf>
- Robertson & Plumbley, *B-Keeper: A Beat-Tracker for Live Performance* (NIME
  2007) — <https://nime.org/proceedings/2007/nime2007_234.pdf>
- Stark et al., *Real-Time Percussive Beat Tracking* (2013/2014) —
  <https://adamstark.co.uk/pdf/papers/percussive-beat-tracking-2013.pdf>
- *Drum-Aware Ensemble Architecture for Improved Joint Musical Beat and
  Downbeat Tracking* (2021) — <https://arxiv.org/html/2106.08685v1>
- *Beat Transformer: Demixed Beat and Downbeat Tracking with Dilated
  Self-Attention* (ISMIR 2022) —
  <https://archives.ismir.net/ismir2022/paper/000019.pdf>
- Câmara et al., *Effects of Instructed Timing on Electric Guitar and Bass
  Sound in Groove Performance* (JASA 2020) —
  <https://pubs.aip.org/asa/jasa/article/147/2/1028/993482/Effects-of-instructed-timing-on-electric-guitar>
- *There's More to Timing than Time* (Music Perception 2024) —
  <https://online.ucpress.edu/mp/article/41/3/176/199793/There-s-More-to-Timing-than-TimeInvestigating>
- Nelias et al., *Downbeat Delays Are a Key Component of Swing in Jazz*
  (Communications Physics 2022) —
  <https://www.nature.com/articles/s42005-022-00995-z>
- COCHONUT, *Recognizing Complex Chords from MIDI Guitar Sequences* (ISMIR
  2008) — <https://archives.ismir.net/ismir2008/paper/000200.pdf>
- Heydari & Duan, *BeatNet+: Real-Time Rhythm Analysis for Diverse Music
  Audio* (TISMIR 2024) —
  <https://transactions.ismir.net/articles/10.5334/tismir.198>
- [E-009 — Fidelidade da cifra e da análise](../epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md) — vínculo criado na triagem do PENDING de 2026-12-19.

## Nota de execução — F1–F3 implantadas (2026-12-16)

Depois do aceite do dono, entraram no núcleo:

- **F1 — `GradeRitmica`** (`compasso::grade_ritmica` e `GradeRitmica`):
  batidas por DP com período local variável (`rastrear_pulsos_dp_local` e
  `curva_periodo_local`), tatum 1/2, compasso 2..=5 (guarda do 5/4), fase,
  margem e `fonte` (`mix+percussao`, `stem+percussao` ou
  `harmonia_fallback`). Usa banda de bumbo 30–120 Hz + caixa 150–450 Hz;
  aceita `drums.wav` quando o diretório de stems existe; fallback para fluxo
  harmônico sem percussão. CLI `mir <audio> --grade-ritmica [--json]`; o
  relatório publica `grade_ritmica` e o resumo mostra a linha `grade`.
- **F2 — detector expressivo** (`chords::detect_triades_expressivo`):
  Viterbi em blocos de ~0,093 s com candidatos de 24 tríades + bônus
  diatônico; **prior métrico suave** vindo da grade (downbeat 0,08 > tempo 3
  0,05 > demais tempos 0,025 > tatum 0,01 > fora da grade −0,02, este último
  só sobre a troca), **prior de raiz do baixo** (+0,06, só `midi <= 55` e
  `tonalidade >= 0,12`), permanência 0,8; **limpeza por tatum** absorve flicker
  (< 0,55 tatum), segmento curto e fraco (< 0,95 tatum e margem < 0,10) e
  curto sem vantagem de template (< 1 batida e vantagem < 0,06), rejeitando
  passagem/arpejo curto e mantendo acorde no tempo 3/`3&` quando há tríade
  clara; rejunta segmentos iguais após a limpeza. Sem grade cai em
  `detect_triades`.
- **F3 — expressão/abstenção**: `ChordSegment` ganhou
  `posicao_compasso` (batidas, 0 = tempo 1; 2,5 = `3&`) e
  `deslocamento_tatum` (offset assinado em fração de tatum, negativo = push);
  `aplicar_portao_harmonico` corta acordes onde a energia 40–250 Hz (suavizada
  ~0,35 s) fica abaixo de 0,18 da mediana por ≥0,20 s (solo/breakdown),
  mantendo o relógio. `PerfilRepertorio::{Popular, Classico}` com `Popular` como
  default; `Classico` mantém o caminho anterior; CLI `--repertorio`.
- **Régua** (`tools/bench/validar_cifras.py`): coluna **tolerante(±0,3 s)** de
  fronteira/antecipação, linha de `grade_ritmica` e distribuição de
  `deslocamento_tatum` (push/on/late).
- **Exposição na ponte/UI**: `GradeRitmicaResumo` e `ResumoAnalise.grade_ritmica`
  + `TrechoAcorde.posicao_compasso`/`deslocamento_tatum` no
  `crates/kentron_ffi/src/bridge.rs`; bindings regenerados com
  `flutter_rust_bridge_codegen` 2.13.0; o cartão da importação mostra a leitura
  **grade expressiva** (BPM local · compasso, e “grade fraca” quando
  `confiavel` é falso — `batidas_por_compasso ≥ 2` e `margem_compasso ≥
  MARGEM_MINIMA`, o mesmo critério do `Compasso` de notação; o escore cru
  `confianca` continua não calibrado) e o modo avançado mostra a posição
  `@3&`/`@2`/… do início
  (`posicao_compasso`, 1-based) e o chip `antecipado/atrasado X tatum` quando
  `|deslocamento| ≥ 0,25`; 5 chaves novas nos ARBs `en/pt/es`; testes de widget
  cobrindo grade, posição e offset. **Abstenção explícita**: `aplicar_portao_harmonico`
  agora devolve também `Report.abstencoes` (`AbstencaoSegment {inicio_s, fim_s,
  motivo}` — trechos 40–250 Hz abaixo de 0,18 por ≥0,20 s com o relógio
  preservado), expostos em `ResumoAnalise.abstencoes`/`AbstencaoResumo` e
  desenhados no modo avançado como “sem acorde (instrumental/solo)” com o
  intervalo; 1 chave ARB nova (`audioImportAbstencao`). Testes novos/atualizados
  no motor, ponte e widget. **Correção do aviso “grade fraca”**: o limiar da
  tela passou a usar `GradeRitmica::confiavel()` (margem do compasso ≥
  `MARGEM_MINIMA`), não o produto cru de pulso e margem que ficava em
  0,008–0,028 e marcava toda grade como fraca; medido nas referências, a margem
  é 0,064 (*Tudo é Teu*) e 0,082 (Hillsong estúdio) — confiáveis — e 0,020 ao
  vivo — fraca. `confiavel` viaja no `GradeRitmicaResumo` (bindings FRB
  regerados); teste unitário de limiar e de widget com `confianca` baixa e
  `confiavel` verdadeiro.
- **F4 parcial — cores na camada avançada**: `chords::extensoes` agora também
  devolve, para tríades `Maior`/`Menor`, as cores (9ª=2, 11ª=5, 6ª=9, 7ª=10/11)
  com evidência sustentada no croma a partir de `LIMIAR_COR_MIN = 0,35`
  (`sobrevive` acima de `LIMIAR_EXTENSAO = 0,50` ou se for o baixo). Entre 7ª
  menor e maior fica só a mais sustentada (sem dois `+7`); o nome base
  (`acorde`) e o `qualidade_simplificada` continuam sendo a tríade — a cor vive
  na camada avançada (`extensoes`, já exibida em chips pelo app). Medido em
  2026-12-16: 48/89 acordes de *Tudo é Teu* recebem ao menos uma cor (21 com
  alguma sobrevivente); no Hillsong ao vivo, 96/112 (56 com sobrevivente) —
  mostrando a limitação já registrada de evidência de cor no croma do mix. O
  golden set por performance e a calibração da confiança seguem pendentes.

**Medido (mesmas referências, binário release final; antes → depois):**
*Tudo é Teu* cifras.com.br 70,2→**71,1%** básico, 74,2→**75,5%** centro,
78,2→**78,7%** tolerante, sequência 83,3→82,4%; CifraClub 76,0→76,8%,
81,7→83,0% centro; bananacifras 80,9→81,7%, 86,6→**87,9%** centro, 89,8→90,3%
tolerante, sequência 91,3→90,3%. Hillsong estúdio 57,8→**58,1%** básico,
57,3→**59,8%** centro, 67,8→**69,2%** tolerante, 72,4→**73,5%** sequência;
ao vivo 73,1→**75,0%** básico, 79,0→**80,9%** centro, 79,0→**82,3%** maioria,
81,6→**84,3%** tolerante, 82,0→**85,1%** sequência (coros 2–6 entre 83,6 e
90,9% de básico). O solo 174,5–181,9 s de *Tudo é Teu* deixou de receber
acorde; o passo `--grade-ritmica` em *Tudo* dá 76,0 BPM local, 4/4 fase 2,
324 batidas; no Hillsong 152,0 BPM local, 4/4.

**Provas:** testes unitários novos em `compasso` (grade com cozinha, aceleração
local, abstenção em silêncio, posição de tempo 3/`3&`), `chords` (acorde no
tempo 3 e no `3&`; passagem e flicker rejeitados) e `lib` (perfil padrão e
portão harmônico); correção de áudio curto em `structure::estimate_tempo`
(guardava contra lag maior que a curva, achado pelo teste de 0,18 s da ponte).
`mir_engine` **315** testes (2 ignorados), `kentron_ffi` **208** (1 ignorado),
Flutter **854** (5 pulados), clippy/fmt/l10n limpos. **Limites ainda abertos:**
golden set por performance (beat-a-tatum) e calibração da confiança da grade
como probabilidade; a evidência de cor no croma do mix é densa (96/112 acordes
no Hillsong ao vivo com alguma cor, 56 com sobrevivente), e a métrica de
permanência segue sensível a trechos de arranjo divergente (estúdio do
Hillsong).

## Nota de execução — golden set beat-a-tatum, calibração, notação e perfil clássico (2026-12-17)

**Golden set beat-a-tatum por performance (feito; número corrigido em
2026-12-17 após detectar desalinhamento do download).** Entraram
`tools/fixtures/harmonix/grade_golden.json` (anotações humanas de batida e
downbeat do Harmonix Set, MIT, 30 faixas da seleção, sem áudio/letra/título),
`tools/regua_grade.py` (±70 ms; batida, downbeat, tatum 1/2 derivado do
intervalo anotado e tabela de calibração; `--autoteste` de 17 checagens no
`ci-local.sh`) e o alinhamento de fase de bancada
`tools/fixtures/harmonix/grade_alinhamento_croma.json` (gerado por
`tools/bench/alinhar_harmonix_croma.py`; `--sem-alinhamento` mostra o cru).
**A correção:** o áudio cru do YouTube tem silêncio/quadro de entrada
diferente do original anotado (até ~4 s); no cru a batida/downbeat pareciam
0,30/0,14, mas isso punia o offset do download. Alinhado por fase de croma nas
**26** faixas com áudio local: batida F **0,61**, downbeat **0,29**, tatum
derivado **0,83**. `confiável` (margem ≥ 0,06) seleciona 16/26: batida 0,58,
downbeat 0,31; nas 10 fracas: batida 0,67, downbeat 0,27 — o corte não separa
batida. Detalhe, retratação dos casos `0651`/`0330` e tabela por faixa no
[insight 2026-12-17](../insights/2026-12-17-golden-set-beat-a-tatum-e-calibracao.md).

**Rodada 2 — tempo/nível e fase de compasso (2026-12-17).** Em
`crates/mir_engine/src/compasso.rs`: (a) `grade_ritmica` compara o período
refinado do próprio BPM de entrada com o pico de autocorrelação pela média do
envelope nos ataques da grade e, se o `p0` explicar ≥5% mais, usa-o e ancora a
curva local em ±20% (em vez de ±38%) — corrige `0038_bringmetolife`
126,0→97,5 BPM (batida 0,29→0,42; downbeat 0,08→0,27); (b) a fase do tempo 1
dentro do compasso decidido passa a usar o acento do **bumbo** (banda grave
30–120 Hz), não o fluxo combinado que soma a caixa (`0340` downbeat 0,00→0,85,
`0651` 0,00→0,93, `0116` 0,17→0,57; trade-off declarado em `0330` e `0827`).
No golden alinhado a batida F atualiza de 0,609 para **0,614**, o downbeat de
0,247 para **0,292** e o tatum de 0,833 para **0,835**. Teste novo
`grade_ritmica_escolhe_tempo_1_pelo_bumbo_no_4_4`; cozinha e aceleração local
seguem verdes. **Limite:** o alinhamento de croma não diz qual tempo da barra
é o 1 quando a harmonia muda em toda batida; o downbeat F por faixa carrega
essa ambiguidade (a melhora agregada é o sinal; cada faixa isolada não é
diagnóstico sem outra âncora de barra).

**Calibração probabilística (medida e bloqueada, nos dois modos).** No
alinhado o escore bruto `confianca` contra o evento "batida prevista a ≤70 ms
de uma anotada" tem taxa-base 0,61, Brier 0,556 (base 0,237), skill −1,35,
ECE 0,565 e AUC 0,497 — **sem skill preditivo** (no cru: Brier 0,285 × 0,215,
ECE 0,266, AUC 0,476; mesma conclusão). Não é honesto publicar probabilidade
calibrada a partir dele; a pendência fica **construir um novo sinal de
confiança** (fase/tempo/meter) e revalidar neste golden set.

**Compasso de notação (não migrar agora, com o número corrigido).** No
alinhado o gate legado (`Compasso::grade_confiavel()`) aceita 6/26, com batida
F 0,44 e downbeat F 0,22 nelas; a `GradeRitmica` aceita 16/26 com downbeat
0,29 (médias gerais: legado batida 0,53 / downbeat 0,30). O legado segue mais
restritivo, com downbeat praticamente empatado (0,30 × 0,29); a `GradeRitmica`
ainda erra nível/tempo em quatro faixas (`0067`, `0113`, `0868`, `0276`:
metade/dobro/4:3), fase de compasso em parte delas (`0330`, `0342`, `0827`
entre outros) e lê 6|8 como 3 tempos (`0362` 0,85/0,30). Decisão:
`notacao::transcrever` continua sob o gate estrito legado; a régua está pronta
para medir a migração quando a grade resolver tempo/nível/fase.

**Perfil clássico (explicitado).** `Report.perfil` publica o regime,
`PerfilRepertorio::usa_priors_populares()` nomeia o corte, e o teste
`classico_e_explicito_sem_grade_expressiva_nem_abstencao` prova que `Classico`
mantém o detector por template/tom sem grade expressiva, sem
`posicao_compasso`/`deslocamento_tatum` e sem abstenção por grave. Não é um
analisador de partitura erudita; essa verdade própria (compasso formal, rubato
alinhado à notação, polifonia) segue fora de escopo da ADR-0042.

**Provas:** `regua_grade.py --autoteste` (17 checagens, incluindo o
deslocamento de referência) verde; `mir_engine` **318** (2 ignorados),
`kentron_ffi` **208** (1 ignorado), clippy/fmt/refs/ADR/docs limpos; Flutter
inalterado nesta fatia (sem UI nova).

**Dependência aberta (sábado, 2026-12-19):** golden set gospel/worship com
anotação humana beat-a-tatum por performance (ou áudio já alinhado ao original)
— sem isso, downbeat e calibração de confiança seguem limitados ao pop do
Harmonix e à ambiguidade de fase de barra do alinhamento por croma; revisão
agendada com o dono para sábado.

**Rodada 3 — nível, 6 batidas e novo sinal de confiança (2026-12-17).**

- **Nível do tempo:** `grade_ritmica` passou a testar as razões racionais do
  período (`1/2, 2/3, 3/4, 4/3, 3/2, 2`) na faixa 70–190 BPM, com limiares
  assimétricos (rápido ≥7,5%; lento ≥10% **e** mais acento total capturado) e
  a exceção da oitava rápida (≥95% da média e autocorrelação ≥5% maior). A
  curva local protegida mantém a referência quando a autocorrelação local no
  período escolhido é fraca. No golden o BPM mediano dentro de ±5% sobe de
  **23/26 para 26/26**, corrigindo `0067_deep` (83,4→166,7), `0113_giveituptome`
  (129,2→95,7) e `0868_puton` (92,3→136,0).
- **6 batidas:** `COMPASSOS_GRADE = [2, 3, 4, 5, 6]`, com margem ≥
  `MARGEM_MINIMA` para 5 e 6. `0362_crazygirl` (6|8) deixa de ler 3 tempos
  (downbeat 0,32→**0,44**), `0276` (6|4) 3→6 (downbeat 0,12→**0,18**) e
  `0091` (6|4) 4→6. **Trade-off declarado:** `0071_dirtypool` (3|4) e
  `0751_inlovewithagirl` (4|4) também passam a 6 (downbeat 0,00→0,25 e
  0,27→0,17); separar 6 de 3/4 exige âncora de barra que a grade ainda não
  tem, e não se ajusta um limiar absoluto ao golden.
- **Golden alinhado:** batida F **0,60**, downbeat F **0,29**, tatum derivado
  **0,84** (v2: 0,61/0,29/0,83). O BPM melhorou, mas a batida fixa não subiu:
  o alinhamento de croma tem erro residual de fase ~0,1–0,2 s em `0113`/`0868`
  (maior que os ±70 ms). Diagnosticamente, com defasagem residual ótima de
  ±0,25 s por faixa a batida F média sobe de **0,715** (v2) para **0,768**
  (v7); a referência **não** é realinhada ao detector (regra 23 de
  `medicao-sem-autoengano`). Próximo instrumento: DTW oficial ou âncora de
  fase independente.
- **Confiança:** `GradeRitmica` ganhou `forca_pulso`,
  `desvio_periodo_relativo`, `estabilidade_periodo`, `margem_nivel`,
  `coerencia_bumbo_caixa`, `fase_bumbo_coincide`, `margem_fase_bumbo` e
  `escores_por_compasso`. O produto antigo `forca × margem` foi **retratado**
  (AUC 0,416; Brier 0,528 × base 0,243, skill −1,17, ECE 0,528): a margem tem
  relação inversa com acerto de batida. `confianca` passou a ser `forca_pulso`
  (escore bruto, não probabilidade): AUC **0,668**, Brier 0,234 × 0,243 (skill
  +0,04), ECE 0,126; em LOO por faixa, Platt 1D dá AUC 0,639, skill +0,063,
  ECE 0,113. `estabilidade_periodo` tem AUC 0,665 mas skill LOO −0,02; o
  `acordo_bpm_hint` (AUC 0,672) não entra porque usa o mesmo estimador de
  `tempo.bpm` e pune as correções de nível. A calibração probabilística segue
  bloqueada até o golden gospel/worship.
- **Detalhe, tabelas e limites:** [insight 2026-12-17](../insights/2026-12-17-grade-nivel-seis-oito-confianca-e-partitura-polifonica.md).


## Nota de execução — F4 e spikes dos papers (2026-12-18)

**F4:** o que era implementável sem material novo está entregue (cores/extensões
na camada avançada, grade/offset na ponte/UI, golden Harmonix 26 + réguas,
leitura da grade na régua de estrutura). O restante — golden gospel/worship
anotado e calibração probabilística da confiança — está **bloqueado por
material do dono** (revisão de sábado, 2026-12-19), sem código forçado.

**Spikes dos três papers de 2026-12-08:** LC-Beating bloqueado (código MIT sem
checkpoint; treino exige datasets/deps ausentes); LSCoT-ASR negativo no
`whisper-cli` zero-shot (WER médio sem prompt 0,096 × estrutural 0,220 ×
placeholder 0,380 em 9 letras — o prefixo estrutural do paper depende do
fine-tuning, não do prompt de texto); MusicJudge adotado como protocolo (seis
dimensões na skill `teste-cego-de-audio` e na ficha de teste cego). Detalhe em
[insight 2026-12-18](../insights/2026-12-18-item-4-f4-e-spikes-dos-tres-papers.md).
