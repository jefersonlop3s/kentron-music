# Oitava do baixo é livre — o contrato é classe certa + afinação

**Data:** 2026-12-02
**Origem:** o dono pediu para testar, no nosso motor, o risco de erro de oitava
em 61,7–82,4 Hz. O teste achou +12 semitons com fundamental fraca — e o dono
decidiu o que fazer com isso: **nada**, desde que a nota não desafine e não saia
da harmonia.
**Severidade:** **nenhuma** para a cifra; **baixa** para o guia MIDI.
**Status:** **fechado como comportamento aceito** (não é defeito a corrigir);
o que resta aberto são **classe** e **afinação**, medidos abaixo.

---

## O que foi medido (2026-12-02)

Sonda `crates/mir_engine/tests/probe_oitava.rs` (ignorada no CI; rodar com
`--ignored --nocapture`): 11 fundamentais × 3 perfis harmônicos = 33 casos.

| condição | resultado |
|---|---|
| fundamental forte (`1/h`) | oitava e classe certas |
| fundamental fraca (E1–A2) | **+12 semitons** — oitava acima |
| D1 (36,71 Hz, fora da banda de 40 Hz) | **+12** nos três perfis |
| **classe de altura** | **0 erros em 33** |
| confiança | 1,00 — e é a confiança **da classe**, que está certa |

**19 casos mudam de oitava; nenhum muda de classe.** O erro é sempre +12, nunca
−12, e nunca troca a nota.

## Por que acontece

Os candidatos saem dos **picos**; com a fundamental fraca ela não é pico, e o 2º
harmônico — que é a fundamental da oitava acima — vira candidato. A regra "o mais
grave vence" (`MARGEM_GRAVE = 0,85`) não salva um candidato que não entrou na
lista. O D1 é outro caso: está abaixo da banda de 40 Hz e não é candidato nunca.

## A decisão do dono (2026-12-02)

> *"O importante é não desafinar, e baixistas brincam entre oitavas. Não
> colocando uma nota que não faça sentido na harmonia, tudo certo."*

Portanto:

1. **A oitava é livre — dentro da tessitura do instrumento.** O contrabaixo tem
   **~3 oitavas** (E1 41,2 Hz a G4 392 Hz, 4 cordas); a 5ª corda desce a **B0**
   (30,9 Hz) e o drop A a **A0** (27,5 Hz). O guia escolhe o registro que serve à
   linha (o mais próximo da mediana do baixo, como o `guiado.py` já faz) **entre
   as posições que o instrumento alcança** — não em qualquer oitava. O +12 da
   sonda cabe nessa faixa (é nota jogável, afinada e na harmonia); erro de 2–3
   oitavas sairia do instrumento e não seria aceitável.
   **Piso por afinação, não por constante:** o material de *Um Lugar para 2* tem
   baixo em **D1 (36,7 Hz)** — abaixo do E1 padrão, logo drop D (ou 5 cordas). O
   `faixa=(28, 55)` do script (E1–G3) exclui D1 e A0 e empurraria o guiado uma
   oitava acima; o piso tem de vir da afinação/banda detectada.
2. **A classe é o contrato.** É o que a harmonia exige; o motor acerta em 33/33
   na sonda, e é isso que a cifra usa (`do_trecho` conta por classe).
3. **A afinação é o contrato duro.** Um guia em temperamento 440 sobre gravação a
   435 Hz bate — e bater é desafinar. O desvio medido (`afinacao.rs`) tem de
   entrar na **síntese** do guia, não só no croma.

## Prior de registro (proposta do dono, em avaliação — 2026-12-02)

> *"O mais grave é ao menos 1 oitava abaixo do acorde do teclado/guitarra/violão.
> Tome como base o Mi solto na corda do violão/guitarra."*

- **Mi solto do violão/guitarra = E2 (82,41 Hz)**; uma oitava abaixo = **E1
  (41,2 Hz)**, o Mi solto do contrabaixo. A zona do baixo é **~D1..E2 (26..40)**.
- Contra a sonda: o prior pega **14 dos 19** casos de +12 (todos os que caem
  acima do E2). Os **5 de fronteira** — D2 (38) e E2 (40) — caem **dentro** da
  zona e passam: o D1→D2 precisa da **banda de 30 Hz** (36,7 < 40), e o
  E1→E2 do **limite**, resolvido por **continuidade de registro**.
- **Suave, não dura:** baixista sobe para preencher (D3, G3 existem). Candidato
  acima do E2 é **penalizado e marcado**, não proibido — mesmo desenho do prior
  tonal.
- Serve ao detector (desempata a oitava) e ao **guia** (escolhe o registro na
  oitava abaixo da harmonia).
- **Limite declarado:** a base E2 é default de violão/guitarra; teclado com a
  mão esquerda abaixo (C2 = 65,4 Hz) muda a base, e a sonda é sintética — quem
  decide no acervo é o gabarito.
- **Medido em 27 gravações de blues (2026-12-02): o teto fixo em E2 NÃO se
  sustenta.** A linha vive legitimamente em **E2–F2** (pico espectral de 80,7–
  88,8 Hz em 4 faixas conferidas), e "100% acima de E2" em algumas faixas não é
  erro de oitava. O prior tem de ser **relativo ao acorde** — a nota de baixo é a
  mais grave da harmonia —, não um índice fixo. Ver
  [medição](../insights/2026-12-02-medicao-do-baixo-em-27-gravacoes-de-blues.md).

## O que sobra aberto (e é o que importa)

1. **Classe em material real** — a sonda é sintética e prova só a direção. A
   taxa de erro de **classe** no acervo não foi medida; o gabarito anotado é o
   instrumento.
2. **Afinação do guia** — o motor mede o desvio (`afinacao::desvio_de_afinacao`),
   mas o guia ainda não o aplica na hora de gerar a nota. Sem isso, o guia
   pode estar afinado nele mesmo e desafinado contra a gravação.
3. **`raiz_pc` do guiado** — a nota de preenchimento tem de ser a **mais grave
   da harmonia** (ADR-0030), não a raiz genérica do acorde; e a nota `guiado`
   fica **fora** das métricas de acerto do baixo e do R05.

## O que **não** se afirma

- Que a classe acerte no acervo na mesma taxa da sonda: perfis sintéticos não
  cobrem dobramento, vazamento de voz nem bumbo.
- Que a oitava do `baixo.rs` sirva para **outra** aplicação que não a cifra e o
  guia: para registro (tablatura, partitura) ela continua sendo um palpite, não
  uma medida.
