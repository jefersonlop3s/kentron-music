# Item 4 — F4 e os três spikes de papers (2026-12-18)

## 1. F4 (ADR-0042) — o que está entregue e o que fica bloqueado

O que era implementável sem material novo já estava entregue antes desta
rodada: a **camada de cores/extensões** na camada avançada (`chords::extensoes`,
`LIMIAR_COR_MIN`/`LIMIAR_EXTENSAO`, exibida em chips), a **grade e o offset** na
ponte/UI (`GradeRitmicaResumo`, `posicao_compasso`, `deslocamento_tatum`), o
**golden set beat-a-tatum** do Harmonix (26 faixas locais + `regua_grade.py`) e
a **régua de estrutura** com a leitura da grade (it. 2).

O que resta de F4 é **bloqueado por material do dono**:

1. golden gospel/worship com anotação humana beat-a-tatum por performance
   (ou áudio alinhado ao original) — revisão agendada para **sábado,
   2026-12-19**;
2. calibração **probabilística** da confiança da grade — hoje o escore bruto
   `forca_pulso` tem skill LOO (+0,063), mas ECE alto em n=26 pop; o próprio
   PENDING proíbe avançar como se a dependência estivesse resolvida.

Nenhum código de motor foi forçado nesta rodada. A regra que fica é a mesma:
sem as performances anotadas, não se publica probabilidade nova nem se troca
`GradeRitmica` por um número de golden pop apenas.

## 2. Spike LC-Beating (arXiv 2612.07074)

**Verificado no repositório oficial** (`meteroad/LC-beating`, clone raso em
2026-12-18): commit `3351eee668b082adb20edb6ea1c0fc483fa41d1d`, **548 KB** de
código, **MIT** (`LICENSE`, Copyright 2026 Xinlu Liu), sem tags e sem releases
(o endpoint de releases do GitHub devolveu lista vazia).

**Resultado do spike: BLOQUEADO por pesos — não é executável no nosso material
sem treino.** Evidência:

- o `README.md` diz explicitamente: *"The repository is released as source code
  only. Training datasets, generated checkpoints, logs, and audio examples are
  not included."*;
- `inference.py` instancia `lc42_inference(weight_path='./model/.../157.pkl')` e
  `network_infer.py` faz `torch.load(weight_path)` — o checkpoint não existe no
  repositório;
- o `inference_test.py` depende de `models/model_{1,2,3}_weights.pt` do
  **BeatNet** e de `madmom` — também ausentes;
- `param_file/params.py` lista os dados de treino (HJDB, Hainsworth,
  RWC-Popular, Ballroom, Beatles2, SMC) e `requirements.txt` exige torch,
  torchaudio, madmom, nnAudio, librosa, h5py etc. — nenhum está instalado no
  ambiente do projeto (não há `torch`).

Três músicas com BPM/compasso medidos não podem ser comparadas com batida/
downbeat do modelo **sem os pesos**. Não se treina um modelo de batida em seis
datasets sem material licenciado e sem decisão de produto. **Decisão:** não
adotar; fica a referência da ideia (módulo temporal com latência controlada) no
`docs/insights/2026-12-08-papers/2612.07074.md`; nenhum código no motor/app.

## 3. Spike LSCoT-ASR (arXiv 2612.10578)

**Pergunta:** o achado do paper (prefixo `<CONTEXT>` estrutural, com placeholder
vazio quase igual ao contexto completo) transfere para o `whisper-cli` no nosso
material? O paper treina o backbone com LoRA para **gerar** o prefixo; aqui o
`--prompt` do whisper.cpp é texto prefixado, não o mesmo mecanismo.

**Harness reconstruído (9 letras):** o `/tmp/amostra30.tsv` original foi
limpo; 6 clipes de 30 s seguem em `~/Music/kentron-6s/ouvir` (`02,05,11,12,15`
usados; o `08` de lá transcrevia ruído de introdução) e 4 foram recortados do
áudio completo (16 kHz mono): `04` 33,5–63,5 s, `08` 30–60 s, `10` 64–94 s,
`13` 27,9–57,9 s. A verdade de cada clipe é o trecho **exato da letra do PDF**
(`/private/tmp/letras_pdf`, linhas 1-based: 02 3–6 · 04 7–10 · 05 1–3 · 08 3–4
com `(x2)` expandido duas vezes · 10 9–13 · 11 3–7 · 12 3–6 · 13 1–3 · 15
3–8). Modelo único `ggml-large-v3-turbo.bin` (o mesmo arquivo usado nas medições
anteriores; 1.624.555.275 bytes), `-l` correto por faixa (pt/en), `-np -nt -sns
-tp 0,4`; uma execução por braço. O script reprodutível está em
`tools/bench/medir_prompt_lscot.py` (manifesto local fora do repo).

**Braços (texto literal do `--prompt` + `--carry-initial-prompt`):**

| braço | prompt |
|---|---|
| `sem_prompt` | nenhum (o que o produto faz hoje) |
| `instrucao` | `Transcrição literal da letra cantada no idioma original, uma linha por verso:` |
| `estrutural` | `<CONTEXT>` + `domínio: canção cantada / idioma: português|inglês / duração: 30 s / troca de idioma: não` + `</CONTEXT>` |
| `placeholder` | o mesmo `<CONTEXT>` com os quatro campos **vazios** |

**Placar (WER por faixa e por braço):**

| id | lang | ref palavras | sem_prompt | instrução | estrutural | placeholder |
|---|---|---:|---:|---:|---:|---:|
| 02 | pt | 27 | 0,222 | 0,222 | 0,222 | 0,519 |
| 04 | pt | 32 | 0,000 | 0,000 | 0,062 | 0,500 |
| 05 | en | 30 | 0,033 | 0,033 | 0,033 | 0,733 |
| 08 | en | 37 | **0,027** | 1,000 | 1,000 | 0,351 |
| 10 | pt | 26 | 0,269 | 0,231 | 0,385 | 0,231 |
| 11 | en | 29 | 0,207 | 0,172 | **0,138** | 0,172 |
| 12 | pt | 34 | 0,029 | 0,029 | 0,059 | 0,500 |
| 13 | pt | 15 | 0,000 | 0,000 | 0,000 | 0,333 |
| 15 | pt | 26 | 0,077 | 0,000 | 0,077 | 0,077 |
| **média (9)** | | | **0,096** | 0,188 | 0,220 | 0,380 |
| **mediana** | | | **0,033** | 0,033 | 0,077 | 0,351 |
| **usáveis (<0,5)** | | | **9/9** | 8/9 | 8/9 | 5/9 |

**Veredito:** o template estrutural **não transfere** para o `whisper-cli`
zero-shot — ele piora a média (0,220 × 0,096), principalmente porque a
instrução/prefixo faz o modelo falhar em `08` (1,000 × 0,027), enquanto o
`placeholder` é o pior de todos (0,380; 5/9 usáveis). O achado do LSCoT-ASR é
do **fine-tuning** que ensina o modelo a gerar o prefixo estruturado; não é
equivalente a colocar um prefixo textual no prompt de um modelo não ajustado.
Ação: **não adotar**; o produto segue sem `--prompt` (decisão anterior do
runbook de transcrição). O script fica para repetir o teste em outro modelo ou
em modelo afinado.

## 4. Spike MusicJudge (arXiv 2612.11348)

**Adoção feita (sem código/pesos/dados):** as **seis dimensões** do MusicJudge
entraram no protocolo do próximo teste cego:

- **Letra** (coerência narrativa, rima, expressividade, cantabilidade);
- **Melodia** (contorno, fluxo rítmico, progressão, memorabilidade);
- **Arranjo** (orquestração, camadas, transições, suporte à melodia/voz);
- **Canto** (execução vocal, afinação, dicção, expressividade);
- **Mixagem** (equilíbrio voz/instrumento, dinâmica, clareza espectral, limpeza);
- **Geral** (harmonia entre elementos, consistência estilística, impacto
  emocional).

Em instrumental, Letra e Canto são omitidas (4 dimensões). Nota de 1,0–5,0 em
passos de 0,5, com **razão curta por dimensão**; o ranking cego/equalizado e o
mapa no servidor continuam decidindo a preferência. Foi atualizada a skill
`teste-cego-de-audio` (seção “As seis dimensões do MusicJudge”) e criada a
ficha `docs/runbooks/2026-12-18-ficha-teste-cego-musicjudge.md`. Nenhum código
do MusicJudge entrou no app.

## Provas

- `python3 tools/bench/medir_prompt_lscot.py --manifest ... --model ...`:
  números da tabela acima; `ruff check` e `ruff format --check` limpos.
- Clone LC-Beating conferido em `meteroad/LC-beating` (commit, LICENSE MIT,
  README sem checkpoints, ausência de releases).
- Skill e ficha do MusicJudge passam `verificar_refs.py` e
  `documentation.py check`.
- `scripts/ci-local.sh` completo verde (sem mudança no motor/flutter nesta
  rodada; o `medir_prompt_lscot.py` é ferramenta de diagnóstica fora do gate).

## Limites

- LSCoT: harness de 9 letras reconstruído (4 clipes recortados por nós), uma
  execução por braço, modelo zero-shot — mede o uso de `--prompt` no
  `whisper-cli`, não o modelo fine-tuned do paper. O resultado não afirma que o
  LSCoT-ASR não funcione no backbone ajustado; afirma que o prompt estrutural
  não é um ganho portável para o nosso ASR atual.
- LC-Beating: não houve medição de batida/downbeat, latência ou memória porque
  não há pesos; para fazê-lo seria preciso treinar/obter checkpoint e datasets
  licenciados.
- MusicJudge: as dimensões foram adotadas no protocolo; o próximo teste cego
  concreto ainda é ato do dono (o teste de escuta não foi executado nesta
  rodada).

## Referências

- [Pesquisas oficiais triadas](../insights/2026-12-08-papers/README.md) ·
  [LC-Beating](../insights/2026-12-08-papers/2612.07074.md) ·
  [LSCoT-ASR](../insights/2026-12-08-papers/2612.10578.md) ·
  [MusicJudge](../insights/2026-12-08-papers/2612.11348.md)
- [ADR-0042](../adr/0042-tempo-expressivo-e-repertorio-popular.md) ·
  [Golden set e calibração](2026-12-17-golden-set-beat-a-tatum-e-calibracao.md)
- [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) ·
  [CHANGELOG](../../CHANGELOG.md)
