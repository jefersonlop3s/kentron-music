# GAP: o baixo erra a oitava **para cima** quando a fundamental é fraca

**Data:** 2026-12-02
**Origem:** o dono pediu para testar, no nosso motor, o risco de erro de oitava
na faixa de 61,7–82,4 Hz que ele suspeitava num detector de soma de harmônicos.
**Severidade:** **alta** para o **guia MIDI** do baixo (registro importa);
**nenhuma** para a **cifra** (a nota é contada por classe de altura).
**Status:** aberto — medido, não corrigido.

---

## O sintoma (medido, 2026-12-02)

Sonda `crates/mir_engine/tests/probe_oitava.rs` (ignorada no CI; rodar com
`--ignored --nocapture`): 11 fundamentais × 3 perfis harmônicos = 33 casos.

| fundamental | perfil | esperado | obtido | erro |
|---|---|---|---|---|
| 36,71 Hz (D1) | todos os três | D1 | **D2** | **+12** |
| 41,20–110 Hz (E1–A2) | fundamental fraca / 2º domina | E1…A2 | **E2…A3** | **+12** |
| 146,83 e 196 Hz | todos | D3 / G3 | D3 / G3 | ok |

**19 de 33 casos erram — e todos erram +12 semitons, nenhum erra −12.** O erro
aparece exatamente quando a **fundamental é fraca** (`0,08` no perfil
"fundamental fraca", `0,15` no "2º domina") e some quando a corda tem a
fundamental forte (perfil `1/h`).

**A confiança não avisa:** é **1,00 em todos os casos**, inclusive nos erros. O
campo que devia dizer "incerto" diz "certeza".

## Por que acontece

1. Os **candidatos saem dos picos** do espectro. Com a fundamental fraca, o pico
   dela fica abaixo do corte e o candidato **não existe**; o pico do 2º
   harmônico vira o candidato — e o 2º harmônico é a fundamental da oitava
   acima.
2. A regra "o mais grave vence" (`MARGEM_GRAVE = 0,85`) **não pode salvar** um
   candidato que não entrou na lista.
3. **D1 (36,71 Hz) está fora de `BANDA_HZ` (40–250 Hz)** e não é candidato em
   nenhum perfil — por isso erra sempre, e não é um caso de "fundamental fraca":
   é a **banda**.

## O limite da gravidade

- **A cifra não sofre.** `baixo::do_trecho` conta por **classe de altura**, não
  por MIDI exato (decisão de 2026-11-22): `C/E` continua `C/E` mesmo com a nota
  uma oitava acima. O erro é de **registro**, não de harmonia.
- **O guia MIDI do baixo sofre por inteiro.** Um guia uma oitava acima deixa de
  ser baixo — é o que o dono quer evitar no [GAP dos stems](2026-12-02-stems-nao-isolam-instrumento.md).

## O que a correção precisa fazer

1. **Gerar candidatos com a sub-oitava de cada pico** (ou todos os MIDI da banda,
   não só os picos) — senão a fundamental fraca é invisível.
2. **Separar `f` de `2f` pelos harmônicos ímpares**: `3f` e `5f` só existem se a
   fundamental for `f`; um espectro só com harmônicos pares é oitava acima. É o
   discriminador que o croma não tem.
3. **Continuidade de registro**: a linha de baixo raramente salta uma oitava
   entre notas vizinhas — usar a nota anterior como desempate.
4. **Confiança que reflita a ambiguidade**: 1,00 com fundamental ausente é o
   sintoma mais perigoso; o certo é cair e declarar a oitava incerta.
5. **Banda por preset** (pedido do dono): 40 Hz hoje; 30 Hz pega D1 e B0;
   **A0 de drop A (27,5 Hz) só com ~26 Hz** — medido pelo dono no material dele.

## Como fechar

- Sonda vira **teste de regressão** com o resultado correto (hoje ela falharia —
  é a prova no sentido negativo).
- Aceite: os 33 casos da sonda acertam a oitava (ou **abstêm** com confiança
  baixa), e o material real (*Um Lugar para 2*) deixa de perder as 8 notas D1.
- O guia só entra no produto depois disso; até lá, o guia do baixo **não** pode
  usar a oitava do `baixo.rs` sem marca de incerteza.

## O que **não** se afirma

- Que o erro apareça no repertório com a mesma frequência da sonda: os perfis são
  sintéticos e extremos de propósito. O que está provado é a **direção** (+12),
  a **condição** (fundamental fraca) e a **confiança que não avisa**.
- Que a correção por harmônicos ímpares resolva todos os casos: com fundamental
  realmente ausente (baixo sintético, subwoofer) a oitava é ambígua por
  natureza — aí a saída é **declarar**, não adivinhar.
