# C5: piano × aço × nylon — a faixa de sobreposição (2026-12-13)

**Status:** medição registrada. O **teste pareado** (mesma sala/mic, piano + nylon
+ aço no C5) fica para o **momento apropriado** — decisão do dono em 2026-12-13.
Não altera o modelo nem o motor; é evidência para a próxima iteração.

**Origem:** o dono ouviu jazz e levantou a hipótese de que a confusão
aço × nylon × piano aparece no **C5** (~523 Hz), onde os três tocam na mesma
região. A medição confirma em parte: o **piano e o aço** compartilham os
primeiros harmônicos; o **nylon é o fora-da-curva**; e a **cadeia** decide mais
que a nota.

## Método

- C5 localizado por `pyin` e onset nas amostras do corpus; segmento de **0,6 s**
  a partir do onset (o mesmo do descritor).
- Perfil harmônico por FFT de 8192 pontos: **H2–H5 em dB relativos a H1**.
- Features do descritor (centroide, rolloff, flatness) e as **probabilidades do
  modelo de 4 classes** e do **binário piano × corda**, com o z-score **por
  gravação** (a nota C5 dentro do contexto do arquivo, não isolada).
- Flatness do **ataque** nos primeiros 30 ms — o “estalar metálico”.

## Amostras (mesma nota, ~523–528 Hz)

| classe | amostra | H2 | H3 | H4 | H5 | centroide | rolloff | flatness | 4 classes | p(piano) |
|---|---|---|---|---|---|---|---|---|---|---|
| nylon | `nylon_00_01` | −6,5 | −27,2 | −34,4 | −40,9 | 865 Hz | 1232 | 0,00040 | nylon **0,473** | 0,384 |
| nylon | `nylon_54_raiz` | −15,4 | −16,5 | −19,4 | −35,6 | 900 Hz | 1377 | 0,00035 | nylon **0,419** | 0,314 |
| aço | `aco_45_58` (CSF-TA) | −4,2 | −8,0 | −17,7 | −20,9 | 1352 Hz | 2580 | 0,00118 | nylon 0,331 · aço 0,306 · piano 0,294 | 0,366 |
| aço | violão do dono (escala) | +3,4 | −1,4 | −3,0 | −22,7 | 2554 Hz | 4930 | 0,00552 | **elétrica 0,410** | 0,265 |
| aço | violão do dono (mic) | −11,9 | −14,6 | −18,1 | −7,6 | 2352 Hz | 4826 | 0,00477 | **elétrica 0,332** | 0,292 |
| piano | captura **mic** | −4,0 | **+0,8** | −20,4 | −29,5 | 1172 Hz | 1682 | 0,00040 | piano **0,418** | **0,670** |
| piano | captura **digital** | −13,7 | −20,6 | −24,2 | −26,4 | 1029 Hz | 1742 | 0,00014 | **nylon 0,505** | **0,531** |
| piano | SampleTank | −13,0 | −21,0 | −25,8 | −28,2 | 910 Hz | 1385 | 0,00026 | piano **0,367** | **0,638** |
| piano | `piano_56` | −24,4 | −35,9 | −34,3 | −65,7 | 642 Hz | 628 | 0,00012 | piano **0,458** | **0,683** |

“4 classes” é a maior probabilidade; “p(piano)” é o binário piano × corda.
As tomadas elétricas de C5 não entraram: o onset escolhido caiu em outra nota.

**Flatness do ataque (30 ms):** nylon **0,0026** · aço CSF-TA **0,0069** · aço do
dono **0,0334 / 0,0672** · piano mic **0,0020** · piano digital **0,0030**.

## O que apareceu

1. **Piano e aço se aproximam; o nylon se afasta.** O piano no mic (H2 −4,0,
   H3 **+0,8**) e o aço CSF-TA (H2 −4,2, H3 −8,0) têm os primeiros harmônicos
   parecidos; o nylon tem H3 −27,2/−16,5. O centroide do piano-mic (**1172 Hz**)
   cai entre o nylon (900) e o aço (1352) — a faixa de sobreposição.
2. **O aço é o caso difícil.** O CSF-TA fica **empatado** (aço 0,306 · nylon
   0,331 · piano 0,294) e o violão do dono, mais brilhante (centroide 2352–2554,
   rolloff 4826–4930), é chamado de **elétrica (0,41/0,33)**. O “aço brilha
   mais” é literal: no C5 o brilho cruza a fronteira da guitarra elétrica.
3. **O nylon é o mais distinto no C5** — escuro (centroide 865–900) e tonal
   (flatness 0,0004). O modelo acerta nylon 0,42–0,47.
4. **A cadeia decide mais que a nota.** A **mesma performance de piano**, no mic
   × na saída digital: mic → piano 0,418; digital → **nylon 0,505**. O 4-class
   depende da sala/mic; o **binário p(piano) segura** (0,670 × 0,531).
5. **O binário é robusto no C5.** Pianos: p(piano) **0,531–0,683**; nylon/aço:
   **0,265–0,366**. O 4-class falha no digital e empata no aço; o binário separa.
6. **O ataque metálico aparece.** Flatness do ataque: nylon 0,0026 · piano 0,0020
   × aço 0,0069–0,067. O “estalar de metal” é a feature que separa o aço do
   nylon; o **sustain** não separou neste material.

## Consequências

- O **piano-first** é a defesa certa no C5: ele acerta o piano e **abstém** no
  aço ambíguo. O 4-class não deve decidir sozinho nessa faixa.
- O **aço eletrificado/brilhante** é o que mais engana: ele parece elétrica no
  C5. O rótulo de **cadeia** continua necessário — e o limiar de 0,45/0,50 faz
  esses casos **abstraírem** em vez de virarem “guitarra” errada.
- A taxonomia pública (**nylon + aço = violão**) absorve a ambiguidade
  nylon × aço; o risco público que sobra no C5 é **aço → guitarra elétrica**,
  que a abstenção cobre (as probabilidades ficam < 0,45).

## Limites

- **Não é um par controlado.** As amostras vêm de gravações/cadeias diferentes;
  o par **mic × digital do mesmo piano** é o único controle de cadeia.
- O **ataque/resíduo** é o separador que o modelo não usa: ver
  [resíduo de ataque](2026-12-13-residuo-de-ataque.md).
- O **ataque/decaimento** medido por onset é ruidoso (o onset pode cair antes ou
  depois da nota); só a **flatness do ataque** e o **perfil harmônico** são
  estáveis o bastante para a leitura.
- A probabilidade do C5 é **dentro do contexto do arquivo** (z-score por
  gravação); uma nota isolada não classifica — é a decisão do produto.
- O violão do dono está como **corda não declarada**; o timbre é de aço.

## Próximo (quando apropriado)

O teste pareado: **piano + nylon + aço, mesmo mic/sala/interface, C5**, com
p/mf e pedal no piano. Critério: se o piano e o aço convergirem no mesmo C5 e o
modelo confundir, o mecanismo é **registro/cadeia**; se o binário piano-first
continuar separando, ele está validado também no C5. Não implementar nada antes
disso.
