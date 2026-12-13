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

## 6. V2 completo × pitch-free (medido nos mesmos onsets)

Com o YIN, a tabela do app passou a ter MIDI por nota (11.362 notas) e os 10
invariantes. Medido out-of-fold por gravação, com a decisão exata do app:

| receita | OOF app | erros |
|---|---|---|
| global, 50 features | 96,74% (89/92) | 2 violão→piano, 1 guitarra absteve |
| **global + balance, 50** | **97,83% (90/92)** | 1 violão→piano, 1 guitarra absteve |
| v2 completo (50 + 10 invariantes + F0 + 3 rel_f0) | 96,74% (89/92) | 1 violão→piano, 1 piano absteve, 1 guitarra absteve |

**O v2 completo não supera o pitch-free.** Os invariantes/F0 não pagam nos
onsets do app; o ganho real vem do **balance por classe × oitava**, que usa o
MIDI do YIN **só no treino**. A inferência continua pitch-free (50 features +
scaler global), e o MIDI entra em dois lugares: o peso de balanceamento
(treino) e o **gate C2/E2** (inferência).

O controle confirma: no mesmo conjunto, com `midi=60` (balance por classe) o
OOF é **95,65%**; com as oitavas reais do YIN, **97,83%**.

## 7. O gate C2/E2 foi revertido (medido)

O gate que remove evidência de corda para notas < E2 foi implementado e
**reprovou na medição**: no pipeline real, o acerto caiu de 100% (in-sample)
para **50% (46/92)**. A causa é o estimador de altura: em material
**polifônico** (acordes/arpejos), o YIN erra o subharmônico e devolve A0/G1
para notas de violão. O gate então remove a evidência de corda de violões
reais — 4 gravações `violao_aco` e 1 piano ficariam `Indefinido`, e muitas
outras perdem parte da evidência.

O estimador é confiável em **notas isoladas monofônicas** (SampleTank:
45/45 em E2–C6; A0–B6 = 75/75), não em material polifônico.

**Gate espectral (implementado no lugar do YIN):** mede a fração de energia
abaixo de **55 Hz (A1)**. Um baixo/contrabaixo tem energia real lá; a guitarra
em C2 (65,4) e o violão em D2 (73,4) não. Medido no corpus: violão aço ≤ 0,0013,
elétrica ≤ 0,017; no sintético, C2 = 0,0002 e D2 = 0. Com corte 55 Hz e limiar
0,05, o gate remove a evidência de corda só de baixo/contrabaixo e **não bloqueia
a guitarra em C/Eb/D**. In-sample 92/92.

## 8. O piso E2 e a afinação abaixada (pergunta do dono)

Bandas afinam em **Eb/D/C**: a guitarra elétrica desce a **C2**; o violão em
**DADGAD** ou um tom abaixo desce a **D2**. O piso **E2** da ADR-0019 exclui
essas notas. A proposta do dono — abrir **C2–D#2** para a guitarra elétrica e
**D2** para o violão — é fisicamente correta.

O que a medição **não** sustenta hoje: o corpus não tem evidência limpa de
afinação abaixada. As notas "< E2" da tabela são, em maioria, **erro de
subharmônico** do pyin/YIN em gravações polifônicas (`violao_aco` com pico
espectral em 108–781 Hz, não em 27–65 Hz). Então:

- a **regra de produto** pode descer o piso para **C2** (guitarra elétrica) e
  **D2** (violão DADGAD/D), mantendo o **7 cordas C2/B1** manual;
- o **gate** precisa de um detector de grave **confiável** (não o YIN
  polifônico) e de **material real afinado em C** (Oficina G3) para medir;
- o **piano** não é gated: A0–C8 cobertos pelo YIN de faixa larga.

**Aumento por pitch bend (stopgap):** o material de guitarra que já temos foi
descido por pitch bend em 1–4 semitons (D#2/D2/C#2/C2) e entrou no treino. Os
92 originais ficam em **97,83% OOF**; as versões desafinadas viram **guitarra**
(8/8 in-sample; **11/12 no OOF** — só a escala de braço em C2 fica
`Indefinido`). As gravações reais das 4 notas ficam para a próxima coleta.

**Decidido (dono, 2026-12-13):** o piso desce para **C2** (guitarra elétrica) e
**D2** (violão); o 7 cordas C2/B1 fica manual; o **gate não é aplicado**
enquanto não houver detector de grave confiável. A guitarra em C **não é
bloqueada**. Ver [ADR-0019, emenda 2](../adr/0019-identidade-de-instrumento.md).

## 9. Calibração (medida)

O ECE do modelo atual é **0,082 por nota** e **0,100 por gravação** — o v2 dava
0,429. A calibração melhora a confiança:

- **binário piano** (Platt `a=2,2478, b=−0,1777`): ECE 0,100 → **0,008**;
- **público 3 classes** (multinomial sobre os 3 scores): ECE 0,131 → **0,010**
  (Brier 0,039 → 0,004).

A **decisão não muda** (97,83% OOF): as regras continuam nos scores crus; só a
**confiança exibida** é calibrada. O `calibrar_publico` está na ponte, com teste
que prova a soma 1 e a classe dominante. O 4-class isolado também calibra
(temperature T≈0,2: ECE 0,198 → 0,007), mas a confiança pública é o que a
interface mostra.

## Próximo

- **Estimador de altura** por nota (para F0/rel_f0/invariantes e o gate C2/E2).
- **Calibração** (ECE) do modelo global por cadeia.
- Validação externa (Ana/ao vivo) e a amostra de C6 do violão.
