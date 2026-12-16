# Tempo expressivo, tatum e repertório popular — pesquisa para o motor

**Data:** 2026-12-16
**Escopo:** pesquisa bibliográfica e leitura crítica para o motor de cifras do
Kentron; repertório popular, secular e gospel. Não autoriza implementação —
encaminha proposta na [ADR-0042](../adr/0042-tempo-expressivo-e-repertorio-popular.md)
e trabalho aberto no [PENDING](../PENDING.md).
**Questão:** como o motor deve entender antecipação de acordes, tocar fora do
click, tempo que acelera/retarda e ataques que são notas de passagem, sem
perder compasso e colocando o acorde onde é musicalmente necessário?

## Evidências e hipóteses

Esta pesquisa nasceu da validação de 2026-12-16
([insight de validação](2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md)):
em *Tudo é Teu* o motor foi de ~46% para **70,2% de básico** contra
`cifras.com.br` (76,0% CifraClub; 80,9% bananacifras; 83,3–91,3% de sequência);
no Hillsong *Take It All* ao vivo, **73,1% de básico** e coros 2–6 em
**83,6–90,1%** de básico / **93,3–100%** de sequência. Mas **73% dos segundos
errados** em *Tudo é Teu* (empate no Hillsong ao vivo em 76% e no estúdio em
63%) são o acorde anterior/seguinte da referência, e o acerto por terços do
evento no Hillsong ao vivo cai **84,4% → 79,0% → 54,0%**. A referência por
divisão igual da linha do ASR mede tempo como se fosse acorde; o detector
atual decide acordes em blocos fixos de ~0,1 s com Viterbi de permanência 0,8,
o compasso usa cortes harmônicos como escala (circular) e o tempo é um BPM
global. O dono pediu explicitamente que o motor entenda a variação humana,
preserve o compasso e diferencie passagem de troca de acorde, com a cozinha
como referência — e delimitou o alvo em popular/secular/gospel, separando
clássico/erudito.

### 1. Ataque não é fronteira de acorde; passagem e vizinhança são armadilha

- O detector clássico de mudança harmônica por centroide tonal/HDCF (Harte,
  Sandler & Gasser, 2006) mede **recall médio 84% e precisão 53%** em 16
  músicas dos Beatles: picos causados por movimento de baixo, melodia e arpejo
  viram falsas fronteiras. O melhor F-measure ali é 64,9% (HCDF) contra 45,8%
  do Hainsworth.
- Em música simbólica, Masada & Bunescu (TISMIR, 2019, BaCh) mostram que
  **figuras de passagem e vizinhança aparecem em posições métricas fracas** e
  suspensões em tempos fortes; remover as features de acento métrico reduz o
  acerto de evento de **83,6% para 77,7%** (F 77,6 → 71,2). O acento métrico é
  evidência importante, mas o artigo o usa como feature de segmento, não como
  bloqueio.
- Yoshioka et al. (ISMIR 2004) reconhecem **símbolo e fronteira de acorde
  conjuntamente** (hipóteses de `(acorde, fronteira, tom)` avaliadas por
  acústica, progressão e baixo), em resolução de **colcheia**; o trabalho
  relata ~77% de acerto em 7 canções pop e mostra que o método de janela curta
  erra terça (maior/menor) quando a terça não aparece.
- COCHONUT (ISMIR 2008) argumenta que em violão popular a mudança de acorde
  costuma ser marcada por **várias notas simultâneas** em janela curta (de uma
  semicolcheia a uma colcheia) e usa isso como evidência de segmentação; uma
  nota de passagem isolada não deve fechar segmento.
- **Conclusão para o Kentron:** o motor deve tratar a fronteira de acorde como
  variável latente decidida junto com o símbolo, por evidência sustentada
  (conjunto de classes após o ataque, baixo, multi-nota, ajuste de template,
  duração), e **rejeitar** ataque isolado que não sustente mudança. A hipótese
  a testar: “nota de passagem no `3&`” deve continuar no acorde anterior, não
  iniciar um acorde novo.

### 2. Acorde no tempo 3 ou no “e” do 3: tatum, não batida; e não é microtiming

- Mauch (PhD QMUL, 2010) dá o exemplo de *You Won't See Me*: o acorde `A`
  começa na **terceira batida antecipada** do compasso; um sistema puramente
  beat-synchronous, por definição, não consegue transcrever o instante da
  troca. Ele sugere trabalhar em **tatum** (menor pulso regular, em geral
  colcheia) e agrupar para batida/compasso depois.
- Oudre et al. (2011) mediram que substituir croma por beat-synchronous
  **piorou** o reconhecimento de acordes em ~6–7% em média; parte do problema
  é a segmentação por batida e não distinguir on-beat de off-beat. A filtragem
  por vizinhança de batida também piorou (~2–4%).
- Mauch & Dixon (TASLP, 2010) modelam a mudança de acorde por posição métrica
  como probabilidade: início de compasso é mais provável que tempo 3, que é
  mais provável que tempos 2/4 — condicionada ao tom e à progressão. É um
  prior estatístico, não uma proibição de síncope.
- Goto & Muraoka (Speech Communication, 1999) calculam **possibilidade de
  troca no nível de quarto de nota (batida) e de colcheia** a partir de
  tiras do espectro nos tempos provisórios, justamente para pegar trocas no
  “e”.
- Em aprendizado profundo (tese 2025, arXiv:2512.22621), previsão por batida
  não superou a previsão por quadro; o autor observa que a maioria das
  transições ocorre em frequências menores que a batida e às vezes mal
  alinhada, e que divisão “perfeita” pelas transições verdadeiras não é uma
  comparação justa. Em 2008, a geração beat-synchronous de lead sheets usava
  Viterbi para suavizar a fase e evitar off-beats, mas mantinha o tatum para a
  melodia.
- **Duas resoluções distintas:** (a) **tatum** (~colcheia/semicolcheia) para
  posição harmônica — acorde no 3 ou `3&` é síncope/harmonia em subdivisão,
  centenas de ms; (b) **microtempo** (~10–50 ms) para *feel* (push/laid-back)
  — não é a mesma coisa.

### 3. A cozinha manda no relógio; a harmonia é fallback

- Goto & Muraoka (ICMC 1998; JNMR 2001) descrevem o BTS para música popular
  com bateria e são explícitos: usam **padrões de bateria** (bumbo/caixa) como
  conhecimento de nível de quarto/meio-compasso e dão **prioridade a esse
  conhecimento sobre o de mudança de acorde** quando há bateria; sem bateria,
  usam a possibilidade de mudança de acorde. O sistema trackeou a batida em
  **42 de 44** músicas populares em tempo real (ICMC 1998); em JNMR 2001,
  reconheceu medida em 34/39 com bateria e 32/34 sem bateria.
- O mesmo Goto relata falhas quando os acordes mudavam **no quarto tempo** ou a
  cada dois tempos: tentar derivar o compasso da harmonia quebra. É a
  justificativa empírica para não usar `cortes_harmonicos` como escala
  primária do compasso quando a cozinha está tocando.
- A pesquisa posterior reforça: Robertson & Plumbley (NIME 2007, B-Keeper)
  sincronizam ao vivo pelo bumbo; Stark et al. (2013/2014) fazem beat tracking
  percussivo com bandas de bumbo (~≤120 Hz) e caixa (~200–500 Hz); o
  *Drum-Aware Ensemble* (2021) separa percussivo/não percussivo antes de beat
  e downbeat e funde as decisões; o *Beat Transformer* (ISMIR 2022) usa stems
  demixados com atenção por instrumento (bateria, piano, baixo, voz, outros).
- **Conclusão para o Kentron:** a grade rítmica (batida, tatum, fase de
  compasso, curva de tempo) deve vir da percussão/banda grave — mix ou stem de
  bateria quando houver (ADR-0017/0028/0029) — e a harmonia só deve sugerir
  compasso quando não há percussão. Em solo/breakdown, manter o relógio e
  abster do acorde; quando a cozinha volta, reancorar.

### 4. Tempo não é um número: evento expressivo, fase e mudança de tempo

- Ellis (2007) estima um tempo global e usa DP com custo de intervalo; tolera
  cerca de **±10%** de variação de tempo — bom para pop com tempo ~constante,
  insuficiente para rubato/accelerando longo.
- Wu et al. (ISMIR 2011) usam **DP em duas dobras** — curva de tempo a partir
  do tempograma e depois posições de batida — e foram nº 1 em 6 das 10
  métricas do MIREX 2010 no conjunto de tempo variável.
- Chiu et al. (2023) apontam que post-processadores com hipóteses globais
  falham em rubato expressivo de piano clássico; propõem **pulso local
  predominante (PLPDP)**. Mesmo assim, o F1 de beat tracking fica em ~0,49 no
  ASAP e ~0,84 no Maz-5 — um lembrete de que tempo expressivo é difícil e não
  se resolve com um parâmetro mágico. Em música popular com cozinha, a
  variação costuma ser menor e ancorada em bateria/baixo, mas live worship
  pode acelerar, retardar, fazer fermata e repetir vamps.
- Robertson (ISMIR 2012) separa três fenômenos que o motor não deve colapsar:
  1. **expressive timing** — um evento isolado antecipado/atrasado, com o
     pulso subjacente inalterado;
  2. **phase shift** — a banda desloca a fase e continua no novo alinhamento;
  3. **tempo change** — accelerando/ritardando, com mudança progressiva dos
     intervalos.
- A consequência é arquitetural: estimar **curva local de tempo** e **offset
  de cada evento** separadamente, não um BPM global nem um offset médio. Na
  régua, um deslocamento global da ordem de 0,1 s já mudou o básico do
  Hillsong ao vivo de 73,1% para 74,5% no teste amostrado; o efeito local por
  linha é maior (terços 84→54%).

### 5. Microtiming de groove: pequeno, deliberado e com correlatos sonoros

- Estudos instruindo músicos a tocar *laid-back*, *on-the-beat* e *pushed*
  encontram desvios sistemáticos de dezenas de ms (Câmara et al., JASA 2020,
  21 guitarristas e 21 baixistas; *There's More to Timing than Time*, Music
  Perception 2024, com bateristas, guitarristas e baixistas). O desvio vem
  acompanhado de mudanças de intensidade, duração do ataque e centroide
  espectral — “não é só timing”.
- Groove/PD theory de Keil fala de desvios em torno de ±50 ms; batidas
  percebidas são tolerantes (beat bins): no swinguing, downbeats atrasados e
  offbeats sincronizados melhoram a sensação de swing (Nelias et al.,
  Communications Physics 2022, 456 improvisações de jazz).
- Em música com kick/baixo, assincronias de ~40 ms entre os dois foram
  preferidas em ranking de groove no exemplo de D'Angelo (*Really Love*), mas
  ±80 ms já pioraram; aceitação de microtiming depende do padrão e do
  contexto, não é universal.
- **Conclusão:** o motor não deve “corrigir” 10–50 ms para o grid nem deixar
  que isso mude o compasso; deve estimar o pulso subjacente e preservar o
  offset como expressão. O “e do 3” (meia batida) é outra ordem de grandeza e
  pertence ao tatum.

### 6. Limites e o que ainda é hipótese para o nosso caso

- A maior parte da literatura mede música clássica, pop anglo-americano ou
  bases simbólicas; não há garantia de que os mesmos números valham para
  gospel/live worship brasileiro (público alto, free worship, modulações,
  vamps, igreja). Isso é **hipótese a medir** nas nossas gravações.
- Beat-synchronous/quantização rígida melhora a robustez em muitos estilos,
  mas a evidência é mista (Oudre et al. 2011 piora 6–7%; tese 2025 não ganha
  em beat-wise; Oudre também cita Bello & Pickens melhorando em outro
  contexto). Não é “tatum resolve tudo”: o erro do beat tracker e a
  ambiguidade half/double-time continuam.
- HCDF/novidade de croma sozinha tem precisão baixa; acento métrico e
  segmento ajudam, mas o prior métrico pode viésar síncope se for rígido.
- Detecção de baixo no nosso motor ainda erra registro/timbre em trecho denso
  (Eb4 a 311 Hz com confiança baixa no coro do Hillsong estúdio); o prior de
  baixo só é confiável com gate de registro/timbre e confiança.
- No estúdio do Hillsong, o “take take take it all” tem croma `D#/A#/E` em
  63–68 s enquanto a cifra diz `C#m`; no ao vivo o mesmo trecho sai `C#m`.
  Isso pode ser arranjo/performance diferente, não erro do detector — a régua
  precisa ser por gravação e adjudicada por áudio.

## Alternativas e crítica

1. **Manter o Viterbi de blocos fixos e só calibrar bônus/permanência:**
   barato, mas mantém a circularidade compasso↔cortes harmônicos, não
   distingue passagem de troca e persegue erro de referência metronômica.
   Ganho esperado pequeno; risco de overfit.
2. **Croma/corte só por batida (beat-synchronous):** reduz custo e suaviza,
   mas a literatura mostra erro sistemático para acorde fora da batida
   (Mauch 2010; Oudre 2011). Só aceitável como feature adicional, nunca como
   única resolução.
3. **Ataque/novidade de croma = nova fronteira:** reage rápido a síncope, mas
   erra feio em passagem, arpejo e melodia (HCDF precisão 53%; Yoshioka/COCHONUT
   usam evidência cumulativa). precisa de confirmação por sustentação/baixo/
   duração.
4. **Tracker neural de beat/downbeat (madmom/BeatNet/Beat Transformer) agora:**
   melhor em muitos benchmarks, mas adiciona peso/dependência (licença, memória,
   ADR-0028) e ainda precisa de fusão percussivo/não percussivo; o DSP local
   já tem `rastrear_grade`. A proposta é manter a interface `GradeRitmica`
   aberta para plugar um modelo ONNX depois de medir o baseline DSP.
5. **Perfil clássico/erudito junto:** rejeitado por escopo — partitura escrita
   como autoridade, compasso formal, polifonia e rubato alinhado à notação
   pedem outro perfil e outra régua; misturar contamina o popular.

## Encaminhamento

- [ADR-0042 proposta](../adr/0042-tempo-expressivo-e-repertorio-popular.md):
  perfil popular como padrão, `GradeRitmica` ancorada na cozinha, decodificador
  conjunto de fronteira+símbolo por tatum com prior métrico suave, expressão
  preservada, abstenção em solo/breakdown e régua por performance em quatro
  eixos. **Aceite é do dono**; nada implementado nesta rodada.
- [PENDING](../PENDING.md): item aberto de pesquisa/ADR e próximos incrementos.
- [Insight de validação](2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md):
  números e referências que motivaram a decisão.
- Hipóteses a medir nos próximos cortes: (H1) grade ancorada na cozinha reduz
  os erros-vizinhos e a perda de compasso em solo/vamp; (H2) decodificador em
  tatum com prior métrico suave e rejeição de passagem melhora o tempo 3/`3&`
  sem piorar os coros; (H3) abstenção por confiança/baixo melhora o acerto
  entregue; (H4) referência por performance com fronteira beat-aware remove
  falsos erros de timing; (H5) o DSP puro é suficiente em popular/gospel ou
  justifica modelo neural de beat/downbeat.

## Execução (2026-12-16)

A ADR-0042 foi **aceita pelo dono** ("ADR-0042 aceita") e as fases **F1–F3**
foram implantadas: `GradeRitmica`, `detect_triades_expressivo`, portão
harmônico de solo/breakdown, `posicao_compasso`/`deslocamento_tatum`,
`PerfilRepertorio::Popular` default e a régua com `tolerante(±0,3 s)`. Medido:
*Tudo é Teu* 71,1–81,7% de básico conforme a referência; Hillsong ao vivo
75,0% básico / 85,1% sequência. **F4** (cores/extensões e golden set
beat-a-tatum por performance) permanece aberto; ver
[ADR-0042](../adr/0042-tempo-expressivo-e-repertorio-popular.md) e
[PENDING](../PENDING.md).

## Referências

- Mauch, M. *Automatic Chord Transcription from Audio Using Computational
  Models of Musical Context*. PhD, Queen Mary University of London, 2010.
  <https://webspace.eecs.qmul.ac.uk/s.e.dixon/pub/2010/Mauch-PhD-2010.pdf>
- Mauch, M.; Dixon, S. *Simultaneous Estimation of Chords and Musical Context
  from Audio*. IEEE TASLP, 2010.
  <https://webspace.eecs.qmul.ac.uk/s.e.dixon/pub/2010/Mauch-Dixon-TASLP-2010.pdf>
- Oudre, L. et al. *Exploring Common Variations in State of the Art Chord
  Recognition Systems*. 2010/2011.
  <https://www.laurentoudre.fr/publis/OGF-IEEE-11.pdf>
- Goto, M.; Muraoka, Y. *An Audio-based Real-time Beat Tracking System for
  Music With or Without Drum-sounds*. JNMR, 2001.
  <https://staff.aist.go.jp/m.goto/PAPER/JNMR2001goto.pdf>
- Goto, M.; Muraoka, Y. *An Audio-based Real-time Beat Tracking System and Its
  Applications*. ICMC, 1998.
  <https://staff.aist.go.jp/m.goto/PAPER/ICMC98goto.pdf>
- Goto, M.; Muraoka, Y. *Real-time Beat Tracking for Drumless Audio Signals:
  Chord Change Detection for Musical Decisions*. Speech Communication 27,
  1999. <https://staff.aist.go.jp/m.goto/PAPER/SPECOM1999goto.pdf>
- Masada, K.; Bunescu, R. *Chord Recognition in Symbolic Music: A Segmental
  CRF Model, Segment-Level Features, and Comparative Evaluations on Classical
  and Popular Music*. TISMIR, 2019.
  <https://transactions.ismir.net/articles/10.5334/tismir.18>
- Yoshioka, T. et al. *Automatic Chord Transcription with Concurrent
  Recognition of Chord Symbols and Boundaries*. ISMIR, 2004.
  <https://archives.ismir.net/ismir2004/paper/000149.pdf>
- Harte, C.; Sandler, M.; Gasser, M. *Detecting Harmonic Change in Musical
  Audio*. 2006. <https://www.ofai.at/papers/oefai-tr-2006-13.pdf>
- Ellis, D. P. W. *Beat Tracking by Dynamic Programming*. JNMR, 2007.
  <http://labrosa.ee.columbia.edu/projects/beattrack/>
- Wu, H.-C. et al. *A Two-Fold Dynamic Programming Approach to Beat Tracking
  for Audio Music with Time-Varying Tempo*. ISMIR, 2011.
  <https://ismir2011.ismir.net/papers/PS2-4.pdf>
- Chiu, C.-Y. et al. *Local Periodicity-Based Beat Tracking for Expressive
  Classical Piano Music*. IEEE/ACM TASLP, 2023.
  <https://arxiv.org/html/2308.10355>
- Robertson, A. *Decoding Tempo and Timing Variations in Music Recordings
  from Beat Annotations*. ISMIR, 2012.
  <https://archives.ismir.net/ismir2012/paper/000475.pdf>
- Robertson, A.; Plumbley, M. *B-Keeper: A Beat-Tracker for Live
  Performance*. NIME, 2007.
  <https://nime.org/proceedings/2007/nime2007_234.pdf>
- Stark, A. et al. *Real-Time Percussive Beat Tracking*. 2013/2014.
  <https://adamstark.co.uk/pdf/papers/percussive-beat-tracking-2013.pdf>
- *Drum-Aware Ensemble Architecture for Improved Joint Musical Beat and
  Downbeat Tracking*. 2021. <https://arxiv.org/html/2106.08685v1>
- *Beat Transformer: Demixed Beat and Downbeat Tracking with Dilated
  Self-Attention*. ISMIR, 2022.
  <https://archives.ismir.net/ismir2022/paper/000019.pdf>
- Câmara, G. S. et al. *Effects of Instructed Timing on Electric Guitar and
  Bass Sound in Groove Performance*. JASA, 2020.
  <https://pubs.aip.org/asa/jasa/article/147/2/1028/993482/Effects-of-instructed-timing-on-electric-guitar>
- *There's More to Timing than Time*. Music Perception, 2024.
  <https://online.ucpress.edu/mp/article/41/3/176/199793/There-s-More-to-Timing-than-TimeInvestigating>
- Nelias, C. et al. *Downbeat Delays Are a Key Component of Swing in Jazz*.
  Communications Physics, 2022.
  <https://www.nature.com/articles/s42005-022-00995-z>
- COCHONUT. *Recognizing Complex Chords from MIDI Guitar Sequences*. ISMIR,
  2008. <https://archives.ismir.net/ismir2008/paper/000200.pdf>
- Heydari, M.; Duan, Z. *BeatNet+: Real-Time Rhythm Analysis for Diverse
  Music Audio*. TISMIR, 2024.
  <https://transactions.ismir.net/articles/10.5334/tismir.198>
- *Chord Recognition with Deep Learning* (tese, 2025; discussão de
  beat-synchronous × frame-wise). <https://arxiv.org/pdf/2512.22621>
- *Automatic Beat-Synchronous Generation of Music Lead Sheets* (2008;
  tatum/tempo path). <https://ceur-ws.org/Vol-379/paper17.pdf>
- *ChordSync: Conformer-based Alignment of Chord Annotations* (SMC 2024;
  alinhamento de acordes, tolerância de 0,3 s). 
  <https://cris.unibo.it/bitstream/11585/1000453/1/SMC2024_paper_id205.pdf>
