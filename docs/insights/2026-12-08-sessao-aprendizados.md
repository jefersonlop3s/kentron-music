# Sessão de 2026-12-07/08 — o que ficou medido, decidido e aprendido

**Status:** registro de sessão. As **skills** novas/atualizadas são o que se
carrega daqui; este documento é o mapa.

## O arco

Veio da pesquisa do dono (MIMO/SCNet/Qwen3-ASR) e terminou em: **WER real das 11
letras**, **MIMO medido/portado**, **gate vocal**, **idioma por p_min**,
**cifra na sílaba** e uma **decisão de "só voz"** que o ouvido mudou.

## O que ficou medido

### WER com a verdade (9 faixas válidas; 11 PDFs)

| pipeline | WER (9) | erros/254 | tempo/30 s | peso | licença |
|---|---|---|---|---|---|
| BS viperx | **0,112** | 28 | 400–577 s | 158 MB | ❌ sem licença |
| MIMO small2 | **0,114** | 29 | **22,7 s** (ORT CPU) | 68 MB | ✅ MIT |
| Mel-Band | 0,117 | 29 | ~105 s | 712 MB | ✅ MIT |
| mix + large | 0,134 | 34 | — | 1,6 GB (ASR) | — |
| SCNet | 0,138 | 35 | **4,2 s** | 12,9 MB | ✅ MIT |
| htdemucs_ft | 0,145 | 41 | ~8,6 s | ~330 MB | ✅ MIT |

- **Statistical limit:** as 9 são amostra de conveniência; **0,114 ± 0,06
  (IC95)**, sd 0,078; BS/MIMO/Mel são **ruído** entre si. O catálogo total não
  foi medido.
- **Ad-libs:** o “Quanto” da 13 e o “Jesus!” da 12 são **cantados** (performance),
  não o PDF; o WER contra o PDF pune o acerto. A 01 é medley.
- **A borda:** o 27,7 s é um **ponto medido** (não regra); 0,2 s troca palavra;
  a 15 prova que a cauda pode ser canto. O fix é o gate/trim, não o offset.

### "Só voz" — o teste cego

**Mel 1,33 · MIMO 1,67 · ft 3,67 · mix 4,00 · SCNet 4,33** (3 trechos, 1 ouvinte,
nível −18 LUFS). O dono: *“prefiro o instrumental de fundo a um ruído
distorcido”*. **O WER não previu a escuta.** Decisão: **SCNet fora do default**
(preview/gate); **Mel/MIMO** desktop; **R1 = mix + ft**; UI com “original”.

### Gate vocal

Só a **03** é instrumental; **06/07/09 têm vocal** (o lixo era a intro). A
**razão vocal/mix** (fração válida < 0,1) rejeita a 03 (0,002 × 0,44–0,52) e
**o ft já instalado** basta. O `frases_vocais`/trim/máscara **piora** as 9.

### Idioma

`-l auto`/`-l en` **piora a 08** (0,056 → 0,306) e melhora a 11 (0,265 → 0,235);
o **p_min** escolhe por música (08→pt, 11→en). **Implementado** no
`transcreverComWhisper` (pt/en/es).

### Cifra na sílaba

O `sheet` já põe o acorde na sílaba (`na[D5]da`, `pas[Fsus2]sa`); o **renderer**
quebrava acordes e letra em pontos diferentes. A **13** tem 5 acordes num
subtokens (32 chars); a **11/15** frases de 10–11 ataques (linha 271 chars).
Correção: `softWrap: false` + scroll horizontal.

## O que ficou implementado

- **Gate vocal** no app (`gate_vocal.dart`; ft; aviso “Instrumental”).
- **Idioma por p_min** (`transcreverComWhisper` pt/en/es).
- **Renderer** da cifra sem quebra (scroll horizontal).
- **Exemplos Rust** de medição (`medir_aderencia`, `cifra_com_grade`).
- **Skills**: `teste-cego-de-audio`, `gate-vocal-e-instrumental`,
  `cifra-acorde-por-silaba`, `separador-onnx-em-rust`; `medicao-sem-autoengano`
  atualizada.

## Decisões de produto (confirmadas)

1. **R1**: mix + htdemucs_ft; sem “só voz” novo no mobile.
2. **SCNet**: preview barato com aviso + gate; **não** default de escuta.
3. **Mel/MIMO**: qualidade desktop, pós-R1; MIMO 68 MB, Mel 712 MB.
4. **BS**: sem licença, **não entra** (local-only, no laboratório).
5. **MIMO**: desktop-only; hospedagem **depois da R1**.
6. **Cifra**: acorde na sílaba; “original” ao lado de “isolado”.

## Aberto

- **Sílaba escrita × subtokens do ASR** (a 13: 5 ataques no ASR, 2–3 sílabas na
  letra). Hoje a letra manda; alinhar as duas grades é o próximo refinamento.
- **Holdout** com mais músicas anotadas (o IC de 9 não é o catálogo).
- **Mel/MIMO desktop**: integração + hospedagem (pós-R1).
- **SCNet preview** com aviso (se entrar).
- **Idioma**: a UI mostrar o idioma escolhido; as inglesas.
- **Gate** semeado no app; a transcrição sem stems ainda usa o mix.
