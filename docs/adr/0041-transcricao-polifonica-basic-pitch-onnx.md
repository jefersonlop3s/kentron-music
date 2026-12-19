# ADR-0041: Transcrição polifônica de notas por modelo ONNX (Basic Pitch)

**Status**: Aceito pelo dono em 2026-12-16 ("ADR-0041 aceita") — spike medido; em 2026-12-17 integrado à ponte FFI e à `ScorePage` com peso por download verificado por sha256 e confiança por nota medida por ataque (LOO AUC 0,825, skill +0,27; flag de baixa confiança por ataque, sem probabilidade calibrada; gabarito de performance real/mix segue pendente)
**Data**: 2026-12-16
**Repositório(s) afetado(s)**: kentron-music

## Contexto

O corte B/C do R4 entrega **cifra com grade + linha do baixo monofônica**:
`mir_engine::notacao::transcrever` posiciona acordes e converte `linha_baixo`
em tablatura de contrabaixo, mas não transcreve várias notas simultâneas. O
caso de aceite *Take Five* real (Kenny Banks Jr., **piano solo**) não fecha
partitura sem isso, e o dono pediu explicitamente um **rastreador de pitch
polifônico e/ou peso ONNX** (`docs/PENDING.md`, R4).

O motor já carrega o crate `ort` (usado por `stems_onnx` e pelo descritor de
material) e tem `models/MANIFEST.toml` como registro canônico de peso, licença e
sha256. Faltava um modelo de transcrição de notas que fosse **licença
compatível**, pequeno o bastante para o aparelho e operável sem Python.

**Spike medido (2026-12-16):** o modelo oficial da Spotify, `nmp.onnx` de
`spotify/basic-pitch` (ICASSP 2022, *A Lightweight Instrument-Agnostic Model
for Polyphonic Note Transcription and Multipitch Estimation*) é publicado sob
**Apache-2.0**, tem **230.444 bytes** (sha256 `2c3c1d14…a0ec`) e recebe **áudio
cru** mono a 22.050 Hz (janela de 43.844 amostras = 2 s − 256), devolvendo
ativações `note`/`onset` de forma `[1, 172, 88]` por janela (86 quadros/s,
88 semitons MIDI 21..=108). No grafo ONNX exportado, `conv2d_3`
(`StatefulPartitionedCall:1`) é a cabeça `note` e `conv2d_5`
(`StatefulPartitionedCall:2`) é a `onset` (conferido pela topologia do grafo;
o `:0` de 264 colunas é o contorno, ignorado).

Medições do spike em `crates/mir_engine/src/pitch_polifonico.rs` (inferência
`ort` em CPU, release, 2 threads, repositório local):
- **tríade de Dó maior sintética** (C4-E4-G4, 2 s a 44,1 kHz reamostrada): as
  três notas 60/64/67 saem reconhecidas; silêncio não gera nota; nota curta
  demais (8 quadros < 11) é descartada; duas notas seguidas da mesma altura
  separam no ataque;
- **Take Five real** (`tmp/takefive/WmGFM0j-fus.wav`, 403,2 s, fora do repo):
  **3.584 eventos**, faixa MIDI **27–99** (D#1–D#7), **~11,9 s** de
  inferência + decodificação (inclui a reamostragem) — ~2% do tempo real;
- o decodificador foi portado em Rust de `note_creation` (`get_infered_onsets`,
  picos locais, recorte por tolerância de energia, `melodia_trick`), com
  limiares oficiais (`onset 0,5`, `frame 0,3`, mínimo 11 quadros, `energy_tol
  11`).

**Limite medido:** não há gabarito próprio de notas simultâneas/ataques para
medir precisão/recordação; os 3.584 eventos podem conter oitavas/ecos e ainda
não são critério de aceite. A extração de pitch bend (contorno) ficou fora.

Alternativas consideradas:
- **DSP (HPSS + picos espectrais / multi-pitch clássico):** não depende de
  peso, mas não foi medido e tende a confundir harmônicos com notas; fica como
  linha de comparação futura.
- **Modelos maiores de AMT (Onsets and Frames, MT3, BTC etc.):** mais peso e
  memória, licenças variadas e, em vários casos, treino/fine-tune para piano;
  não trazem vantagem demonstrada para um primeiro spike no motor.
- **Basic Pitch ONNX:** Apache-2.0, 230 KB, áudio cru, `ort` já existente,
  instrument-agnóstico e com decodificador pequeno. Venceu por custo e
  compatibilidade; não por acurácia medida contra gabarito (que ainda falta).

## Decisão

Adotar o **Basic Pitch (`nmp.onnx`)** como **modelo candidato de spike** para
a transcrição polifônica, de forma **isolada do produto**:

1. O peso entra no `models/MANIFEST.toml` (id `basic_pitch_nmp_onnx`,
   Apache-2.0, bytes, sha256, URL da **origem oficial pinada no commit**
   `dfb20ef5` de `spotify/basic-pitch`, distribuição por download com hash) e
   a atribuição/licença em `THIRD_PARTY_NOTICES.md`.
2. O download é `scripts/baixar-peso-basic-pitch.sh` (`.part` → confere sha256
   e tamanho → promove); nada de peso no git (`models/weights/` é ignorado).
3. O módulo `crates/mir_engine/src/pitch_polifonico.rs` expõe
   `inferir`, `decodificar` e `transcrever_polifonico`; o decodificador é
   testado sem o peso em ativações sintéticas, e um teste com o peso só roda
   quando o arquivo está presente (como nos stems).
4. A CLI ganha `--notas-polifonicas [--modelo <caminho>]` (e `--json`).
5. **Não** alterar `analisar`, `notacao::transcrever`, os escritores
   MusicXML/GPIF, a ponte FFI nem o renderer nesta proposta. A integração na
   partitura só acontece depois de: (a) aceite do dono; (b) gabarito próprio de
   notas simultâneas/ataques medido (precisão/recordação por faixa); (c) gate de
   abstenção/confiança definido; (d) decisão de onde o peso mora no app (hoje só
   existe no disco do desenvolvimento).

## Consequências

- **Ganhos:** o motor passa a ter um caminho medido de transcrição polifônica
  em Rust puro sobre `ort`, com licença compatível (Apache-2.0) e peso de
  230 KB; o caso *Take Five* real ganha base para a redução de piano; a
  validação do decodificador independe do peso (ativações sintéticas).
- **Custos e riscos:** ~11,9 s para 7 min de áudio em CPU no spike (aceitável
  para análise sob demanda, caro para lote grande); o modelo tem ~3,5 mil
  eventos no Take Five sem gabarito — falsos positivos/octavas são possíveis;
  o decodificador Rust é uma porta do oficial e precisa de teste de regressão
  quando o peso mudar; a distribuição no app (bundle × download) e o gate de
  confiança ficam em aberto; o peso ocupa memória de ativações proporcional à
  duração (~24 MB para 7 min).
- **Não muda:** a grade global de `analisar` (A.1–A.4), a notação B/C e a
  política de diretrizes de licença; o modelo só entra no produto se o dono
  aceitar a proposta depois de medido.

## Nota de execução — gabarito próprio e perfil medido (2026-12-16)

Depois do aceite do dono, o spike foi medido contra quatro gabaritos
controlados montados com amostras reais de piano do SampleTank
(`tools/bench/polifonia.py` + exemplo `medir_polifonia`, critério `mir_eval` de
50 ms): o perfil oficial teve F1 médio 0,72 (0,750/0,667/0,826/0,647) e o
perfil **medido** — `Limiares::medido`: ataque **0,7**, quadro **0,3**, sem
`melodia_trick` — teve F1 médio **0,83** (0,871/0,817/0,818/0,804), com
precisão subindo de 0,49–0,73 para 0,72–0,79. `Limiares::oficial` preserva os
defaults do Basic Pitch; o medido virou o default de `decodificar`; o CLI
ganhou `--perfil medido|oficial`. No *Take Five* real o medido gera 2.450
eventos (faixa MIDI 38–99) contra 3.584 do oficial (27–99). O gabarito é de
amostras reais encadeadas, não de performance humana nem mix; ainda faltam mais
material e o gate de abstenção/confiança antes da integração — nada entrou em
`analisar`/notação/FFI/`ScorePage`. Detalhes em `docs/PENDING.md` e no insight
§24. Em 2026-12-16 o rastreador passou a ser consumido pelo caminho diagnóstico
`notacao::transcrever_polifonico`/`--musicxml-polifonico`, que usa a grade
contínua para gerar a primeira partitura polifônica (224 compassos de 5/4,
2.450 notas) do *Take Five* real — ainda sem gabarito de notas do áudio real e
fora da ponte/`ScorePage` (ver insight §25).

## Referências

- Pedido e pauta: `docs/PENDING.md` — "R4 · rastreador de pitch polifônico
  e/ou peso ONNX para partitura completa".
- Modelo e licença: <https://github.com/spotify/basic-pitch> (Apache-2.0,
  `LICENSE`; peso `basic_pitch/saved_models/icassp_2022/nmp.onnx`, commit
  `dfb20ef559dff1792e11e022f3f0c7008c1dee6d`).
- Código de decodificação de referência: `basic_pitch/inference.py`
  (`unwrap_output`, `window_audio_file`) e `basic_pitch/note_creation.py`
  (`output_to_notes_polyphonic`, `get_infered_onsets`,
  `model_frames_to_time`).
- Registro do peso: `models/MANIFEST.toml` (`basic_pitch_nmp_onnx`);
  atribuição: `THIRD_PARTY_NOTICES.md`.
- Implementação do spike: `crates/mir_engine/src/pitch_polifonico.rs`,
  `scripts/baixar-peso-basic-pitch.sh`, `crates/mir_engine/src/bin/mir.rs`
  (`--notas-polifonicas`).
- Contexto do R4: ADR-0011 (MIR), ADR-0017 (modelo no motor), ADR-0027
  (distribuição de pesos por download com hash).
- [E-009 — Fidelidade da cifra e da análise](../epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md) — vínculo criado na triagem do PENDING de 2026-12-19.

## Nota de execução — integração na ponte/`ScorePage` e confiança por nota (2026-12-17)

**Confiança por nota (atualizada em 2026-12-17 — etapa 2).** `NotaPolifonica`
ganhou `ataque` (ativação de onset), `pico` (máximo de nota) e
`preenchimento` (fração de quadros acima do limiar); o perfil medido subiu o
ataque de 0,70 para **0,75**, melhorando o F1 nas quatro peças: **0,900 /
0,874 / 0,837 / 0,843** (A/B/C/D; antes 0,871 / 0,826 / 0,818 / 0,804). Em LOO
por gabarito (`tools/bench/calibrar_polifonia.py` sobre `--exportar`), a
feature **ataque** tem AUC 0,825, Brier 0,106 e skill **+0,273** (ECE 0,065);
`amplitude` tem AUC 0,732 e skill −0,024; `pico` −0,009; `preenchimento`
−0,057; a combinação das cinco chega a AUC 0,900/skill +0,330, mas usa
`duracao_s` (escala dependente da peça) e não virou probabilidade. A marcação
`notas_baixa_confianca` passou a usar **ataque < 0,80**
(`ATAQUE_BAIXA_CONFIANCA`), mantendo as notas na partitura. A amplitude tinha
AUC 0,836/0,814/0,935/0,662 e skill +0,07/+0,12/+0,46/−0,15 (ECE 0,140/0,145/
0,226/0,189), mas o filtro 0,5 piorava D (F1 0,804→0,703); a decisão de não
calibrar probabilidade em performance real/mix continua (gabarito de amostras
reais, fora do domínio). O gate de publicação segue o de sanidade
(`GradeContinua::confiavel`, ≥1 nota, densidade ≤ 10 notas/s). No *Take Five*
real com ataque 0,75 saem **2130** notas notadas (eram 2450 com 0,70), 0 fora
da grade, 252 cortadas e 401 de baixa confiança (ataque <0,80).

**Ponte e peso.** `crates/kentron_ffi/src/bridge.rs` ganhou
`notacao_polifonica_da_analise(base_dir, caminho, titulo)`,
`informacoes_peso_polifonico(base_dir)` e `instalar_peso_polifonico(base_dir, arquivo)`.
O peso mora em `<biblioteca>/modelos/basic_pitch/nmp.onnx` (fora do git), é
baixado da origem oficial pinada pelo app com `Range`/`.part` reutilizando o
mecanismo do separador, e só é promovido depois de conferir sha256
(`2c3c1d14…a0ec`) e tamanho (230.444 bytes). `NotacaoResumo` ganhou
`notas_baixa_confianca` e `polifonica`; bindings FRB 2.13.0 regenerados.
Abstem com erro legível sem peso, com sha256 errado, sem grade contínua
confiável, sem notas ou com densidade acima do teto.

**Tela.** `ScorePage` ganhou o botão **Partitura polifônica (piano)**
(`scorePolyphonicOpen`), visível inclusive quando a notação legada abstém (o
caso do solo de piano), com carregamento, abstenção legível, contador de notas
de baixa confiança e volta para **Cifra e baixo** (`scoreShowBassChart`).
`apps/kentron_app/lib/src/stage/pesos_da_polifonia.dart` baixa/instala o peso;
testes de widget e do downloader com servidor local; três ARBs atualizados.
Auditoria de segurança em `docs/audit/2026-12-17-polifonia-e-confianca.pdf`
(0 crítico/alto/médio; o caminho do peso é fixo sob a biblioteca e o hash é a
fronteira de integridade).

**Limites:** sem gabarito de notas de performance real/mix (só as quatro
peças de amostras, F1 médio 0,83), o *Take Five* real segue diagnóstico (224
compassos de 5/4, 2.450 notas, 704 baixa confiança); tempo variável não vai
para o MusicXML (BPM mediano), notas cortadas sem ligaduras; o peso exige o
primeiro download com rede; a decisão do dono de sábado (golden gospel) segue
para a confiança calibrada.
