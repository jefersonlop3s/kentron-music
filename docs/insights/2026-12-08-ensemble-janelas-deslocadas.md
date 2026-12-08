# Ensemble de janelas deslocadas: dois testes, um negativo e um método errado (2026-12-08)

**Status:** insight. **Não é decisão e não entra no motor.** A hipótese do dono:
rodar duas passadas com divisões temporais diferentes, comparar e usar a palavra
que **não caiu no corte**, elevando o acerto.

A hipótese é sólida (é o *shifted-window ensemble* / consenso tipo ROVER), e a
nossa própria borda mostrou que o corte importa: **0,2 s** de deslocamento
trocou o erro da 13 e da 12. Mas os dois primeiros testes **não pagaram**.

## Teste 1 — grade do separador (MIMO small2)

Duas passadas de separação com a mesma correção final (N−2,3 s) e grades
deslocadas: A = 0,2,…,26 s; B = 1,3,…,27 s. Merge por palavra com
`probabilidade do Whisper × distância da borda` (palavra no meio pesa mais).

| | erros/254 | WER (9) |
|---|---|---|
| A (grade 0) | **29** | 0,114 |
| B (grade 1) | 47 | 0,185 |
| merge p×dist | 34 | 0,134 |
| merge conservador (A base) | 29 | 0,114 |
| **oráculo por faixa** | **28** | 0,111 |

O limite superior é **1 palavra** (B só melhora a 08; piora 10/11 muito). A
passada deslocada **degrada faixas inteiras** (10: 0,227 → 0,500; 11: 0,206 →
0,529) — o modelo é sensível à grade, e o erro não é só de borda. O merge cego
pega as palavras erradas de B porque não tem sinal de **confiabilidade global**
da passada. A correção determinística de 27,7 s já capturou o ganho da borda.

## Teste 2 — janelas de 30 s do Whisper (método errado)

Para deslocar as janelas do Whisper, tentei **15 s de silêncio no início** do
áudio e depois subtrair 15 s dos tempos. O Whisper **alucinou a linha de
créditos** (“Transcrição e Legendas por Quintena Coelho”) repetidas vezes no
silêncio — o `-sns` não impediu. O método correto é **cortar em chunks de 30 s
com offset de 15 s** (sem silêncio), rodar cada chunk e somar os offsets.

Mesmo com o método correto, a música inteira tem intro/outro instrumental, e o
Whisper alucina (“A CIDADE NO BRASIL” já apareceu no mix). O WER da música
inteira é dominado por isso — o **gate de presença vocal** (PENDING) é
pré-requisito, não o merge.

## O que fica

- **Não colocar no motor ainda.** O ensaio não bateu a passada única corrigida;
  o oráculo de 1 palavra nas 9 não justifica 2× o custo.
- **Onde ainda pode pagar:** (a) nos motores com WER pior (mix 34, SCNet 35,
  Demucs 41), onde há mais erros para corrigir; (b) em **música inteira**, com
  muitas janelas; (c) com **3 passadas + maioria** e um peso de confiabilidade
  global por passada; (d) **depois do gate vocal**, para o instrumental não
  contaminar o texto.
- **O que já foi ganho:** a correção da borda em **N−2,3 s** (27,7 s para 30 s),
  que é a versão determinística da mesma intuição — a palavra no meio da janela,
  não no corte.
- **Se o teste refinado vencer**, o motor já tem o encanamento: `PalavraTempo`,
  timestamps do `-ojf` e o alinhamento por tempos. O merge seria um módulo
  genérico sobre palavras, não um remendo por modelo.
