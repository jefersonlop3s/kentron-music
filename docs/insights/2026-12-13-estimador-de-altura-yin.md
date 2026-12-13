# Estimador de altura por nota: a autocorrelação falha, o YIN resolve (2026-12-13)

**Status:** YIN portado para o Rust e validado no SampleTank. Na faixa do
produto (E2–C6), **45/45 notas, 0 erro de oitava**; a autocorrelação dava
**53/87** no SampleTank inteiro, com 10 erros de oitava e 10 sem estimativa.

## O que estava errado

O `midi_da_nota` usava `f0_do_quadro` (autocorrelação normalizada) num quadro de
2048 amostras 30 ms após o onset. No SampleTank (87 notas cromáticas A0–B7,
pitch conhecido), o resultado foi:

| estimador | notas certas | oitava errada | sem estimativa |
|---|---|---|---|
| autocorrelação 2048 | 53/87 | 10 | 10 |
| **YIN 4096** | **61/87** | **3** | 0 |
| **YIN 4096, E2–C6** | **45/45** | **0** | 0 |

Os erros da autocorrelação são sistemáticos: notas graves (23–36) voltavam um
valor fixo alto (~88), e notas agudas (90–105) voltavam uma oitava abaixo. É o
clássico erro de oitava: a autocorrelação escolhe o harmônico quando a
fundamental é fraca.

## Por que o YIN

O YIN (de Cheveigné & Kawahara, 2002) usa a **função de diferença** com
normalização cumulativa e um **limiar absoluto** (0,1). Isso evita o harmônico
como pico dominante. Medido no Python no mesmo SampleTank, na faixa do produto:

| método | notas certas | oitava | cents (mediana) |
|---|---|---|---|
| YIN 2048, 30 ms | 45/45 | 0 | 2,8 |
| YIN 4096, 30 ms | 45/45 | 0 | 2,0 |
| YIN 4096, 100 ms | 45/45 | 0 | 1,8 |
| pyin 8192 | 45/45 | 0 | 0,8 |
| HPS 2048 | 43/45 | 1 | 7,0 |
| HPS 4096 | 41/45 | 2 | 3,9 |

O YIN empata com o pyin na faixa do produto e é bem mais simples. O HPS fica
atrás.

## O port

`crates/mir_engine/src/identidade.rs`:

- `f0_yin(quadro, taxa, fmin, fmax)` — diferença, normalização cumulativa,
  limiar 0,1, interpolação parabólica do vale.
- `midi_do_audio(amostras, inicio_s)` — YIN em 4096 amostras, 30 ms após o
  onset, faixa 65–2100 Hz; `midi_da_nota` reamostra e delega.
- Dois testes travam o comportamento: senoides de 82,41/261,63/523,25/1046,5 Hz
  e o caso **220 Hz fraco + 440 Hz forte** (onde a autocorrelação errava a
  oitava).

## O que a validação ainda não cobre

- **Material real polifônico:** comparar com o `midi` do pyin não é verdade
  (o pyin estima uma voz, o acorde tem várias). Nas escalas monofônicas
  (`Registro_Grave_Guitarra_Notas_*`), o YIN e o pyin **concordam** nas notas
  limpas (40,18 × 40,21; 41,69 × 41,51); as divergências são quadros ambíguos
  (harmônico/sobreposição), não o algoritmo.
- **Fora de E2–C6:** A0–E2 tem poucos períodos na janela e o topo C7–B7 fica
  ambíguo; o produto não usa essas faixas (piso E2, topo C6).
- **Gate C2/E2:** com a altura disponível, o gate pode enfim rejeitar nota
  abaixo de E2 como evidência de corda. Falta ligá-lo no `classificar_material`.

## Piano: A0–C8 (o piso de E2 é do produto, não do estimador)

O piso **E2** é uma regra das **cordas** (violão/guitarra); o piano vai de
**A0 (27,5 Hz)** a **C8 (4.186 Hz)** — as 88 teclas. O estimador procurava
**65–2100 Hz (C2–C7)** e por isso errava as notas graves do piano; a janela não
era o problema (o `tau` máximo de A0 é 802 < 4096).

Alargado para **27,5–4200 Hz** e medido no SampleTank inteiro:

| faixa | notas certas | oitava errada |
|---|---|---|
| A0–B6 (oitavas 0–6) | **75/75** | 0 |
| C7–B7 (oitava 7) | 1/12 | 0 |

A "falha" da oitava 7 é **artefato da referência**: nas linhas finais do CSV o
pico espectral cai para 110–121 Hz (notas graves) e, de C7 em diante, o pico já
está 1–2 semitons acima do `21+i`. As notas reais até C7 (2.093 Hz) estão dentro
da faixa e o YIN as acha. C8 (4.186 Hz) está coberta pela faixa e passa no teste
sintético (tolerância de 40 cents no extremo).

**Futuro (não é feature de hoje):** a mesma faixa cobre **violoncelo** (C2,
65 Hz) e **baixo acústico** (E1 41 Hz; B0 31 Hz). Para B0, a janela de 4096 dá
~5,8 períodos — o teste sintético de 27,5 Hz passa, mas uma janela de 8192
(372 ms) é mais segura para o registro gravíssimo. O insight fica registrado
para quando a identidade cobrir essas famílias.

## Próximo

1. Usar o YIN no `classificar_material` para o **gate C2/E2** (nota < E2 não
   conta como corda; se o arquivo só tiver isso, `Indefinido`).
2. Com a altura, medir a receita **v2 completa** (F0 + rel_f0 + invariantes)
   no pipeline do app e comparar com o modelo pitch-free (96,74% OOF).
3. Calibração por cadeia e validação externa.
