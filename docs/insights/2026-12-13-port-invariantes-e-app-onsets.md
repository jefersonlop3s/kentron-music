# Port dos invariantes e o modelo nos onsets do app (2026-12-13)

**Status:** invariantes portados e validados; o descritor foi retreinado nos
**onsets do próprio app** e integrado. O número honesto é **96,74% OOF
(89/92)**, sem nenhuma confusão pública e com 3 abstenções.

## 1. O port dos 10 invariantes

O v2 depende de B, H8, nparc, entalhe, decaimento, AM e ataque. O módulo
`crates/mir_engine/src/invariantes.rs` porta o pipeline de
`invariantes_audio.py` (STFT 1024/256, ajuste B ponderado com 3 iterações
robustas, decaimento por STFT, ataque 10–90% e flatness dos 30 ms).

Golden no C4 do SampleTank (onset 195,2 s, midi 60), Rust × Python:

| feature | Python | Rust | veredito |
|---|---|---|---|
| `f_inarm_logb` | −3,5792298 | −3,579228 | 1e−6 |
| `f_desvio_h8_cents` | 14,47570 | 14,47584 | 1e−4 |
| `f_inarm_nparc` | 7 | 7 | exato |
| `f_entalhe_h7_9_db` | 6,787 | 6,792 | 1e−3 (f32) |
| `f_decai_h1_db_s` | −65,37483 | −65,37508 | 1e−4 |
| `f_decai_h2_4_db_s` | −40,70198 | −40,70232 | 1e−4 |
| `f_curvatura_decai` | 13,36120 | 13,36176 | 1e−3 |
| `f_am_desvio_db` | 2,25531 | 2,25530 | 1e−5 |
| `f_ataque_ms` | 30,97506 | 30,97506 | exato |
| `f_ataque_flatness` | 0,010774 | 0,006435 | **diverge** |

**A flatness diverge pelo resampler**, não pela conta: recalculando no Python
o segmento reamostrado pelo Rust, a flatness dá **0,00643** nos dois. O
resampler do projeto (sinc/Blackman) difere do `resample_poly` do treino e
muda só o conteúdo de alta frequência, ao qual a flatness é sensível. As
outras 9 features não são sensíveis.

Dois bugs de porta foram encontrados e travados por teste:

- **mediana**: o Rust usava o central de cima em lista par; `np.median` usa a
  média dos dois centrais. Dava entalhe **3,47** em vez de **6,79**.
- **nparc**: o Rust devolvia `len(parciais)` (9); o Python devolve o número
  que sobrevive ao filtro robusto (7).

## 2. O app não usava os onsets do treino

O modelo v1/v2 foi treinado na tabela do extrator Python (151 notas numa
gravação); o `classificar_material` usa `notas_isoladas`, que achou **48**
na mesma gravação. Rodando o pipeline real do app (92 gravações), o v1 deu
**81,5%** — com **4 piano→violão** e **6 guitarra→violão** —, não os 94,6%
medidos na tabela.

A causa não é só o número de onsets: a distribuição muda. A correção é
treinar no que o app vê.

## 3. Retreino nos onsets do app

Tabela gerada pelo próprio Rust (`tabela_app`): 92 gravações, **11.367 notas**
de `notas_isoladas`, 50 features, gravação normalizada por pico. Avaliação
**out-of-fold por gravação**, com a decisão exata do app (binário piano-first
+ 4 classes):

| normalização | OOF app | confusões |
|---|---|---|
| por gravação (v1 atual) | 70,65% | 5 piano→violão, 1 guitarra→piano, 1 guitarra→violão |
| global | 95,65% | 2 violão→piano |
| **global + balance** | **96,74% (89/92)** | **0** — 1 guitarra e 2 piano absteram |

O **global + balance** não confunde nenhuma classe pública; as 3 falhas são
**abstenções**. É o mesmo mecanismo do v2 (normalização global), agora sobre
os onsets do app e **sem precisar de altura (MIDI)**.

O resultado **in-sample** com o modelo final é 100% (ele viu as 92); não é
número de generalização. O número publicado é o **OOF 96,74%**.

## 4. O bloqueio da altura (para o v2 completo)

A receita v2 completa (F0, rel_f0 e invariantes) precisa do MIDI por nota. O
app não tem: `Nota` só carrega onset/envelope. A autocorrelação no onset
testada erra a oitava em ~40% (E2 vira 89 Hz; C4 vira 42 Hz) e não serve. Por
isso o modelo integrado é **pitch-free** (50 features + global + balance); o
F0/rel_f0/invariantes ficam no pipeline de pesquisa até existir um estimador
de altura robusto.

Consequência: o **gate C2/E2** (C2 não é violão/guitarra; piso E2) **não está
aplicado** — ele exige a altura. Fica registrado como pendência do estimador
de pitch.

## 5. Custo do import corrigido

`features_da_nota` reamostrava a **gravação inteira por nota** (até 200 vezes
no `classificar_material`). O app agora reamostra **uma vez** e usa
`features_do_trecho`; o mesmo vale para o avaliador. A normalização por pico
entrou no `classificar_material` porque o modelo global foi treinado assim.

## Próximo

- **Estimador de altura** por nota (para F0/rel_f0/invariantes e o gate C2/E2).
- **Calibração** (ECE) do modelo global por cadeia.
- Validação externa (Ana/ao vivo) e a amostra de C6 do violão.
