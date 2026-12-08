# Teste cego do “só voz”: a escuta contradiz o SCNet (2026-12-08)

**Status:** medido com o dono (1 ouvinte, 3 trechos). Muda a decisão de “só voz”.

## Método

3 trechos (15 Tudo é Teu, 11 Better, 12 Meus Passos) × 5 candidatas
licenciadas — **MIMO small2, SCNet, Mel-Band, htdemucs_ft e o mix** (controle)
— todas niveladas em **−18 LUFS**, rotuladas A–E e ordenadas às cegas pelo dono
(1 melhor, 5 pior).

## Resultado

| trecho | 1º | 2º | 3º | 4º | 5º |
|---|---|---|---|---|---|
| 15 | **Mel** | **MIMO** | ft | mix | SCNet |
| 11 | **Mel** | **MIMO** | SCNet | ft | mix |
| 12 | **MIMO** | **Mel** | mix | ft | SCNet |
| **média** | **Mel 1,33** | **MIMO 1,67** | ft 3,67 | mix 4,00 | **SCNet 4,33** |

**A observação do dono:** *“em alguns casos, é preferível para mim o instrumental
de fundo que um ruído distorcido”*. É a explicação do placar: o **SCNet
distorce**; onde o isolado vira ruído, o **mix** (com o instrumental de fundo)
é preferível. O SCNet ficou em último em 2 dos 3 trechos.

## O que o WER não viu

O WER dizia SCNet 0,138, Mel 0,117, MIMO 0,116, mix 0,134, ft 0,145. A escuta
diz: **Mel e MIMO no topo; SCNet no fim**. Métrica de texto não mede artefato
de separação — o teste cego era necessário.

## Implicação para o produto

1. **O SCNet não pode ser o default de “só voz”** (o ADR-0031 o aprovou por
   custo/WER em 2026-12-07). O barato não passa no ouvido; o 12,9 MB/4,7 s não
   compensa o ruído.
2. **Mel-Band (MIT)** é o preferido de escuta; 712 MB e ~105 s/30 s — pesado,
   mas desktop é viável. **MIMO small2** é o 2º, a 0,33 de média do Mel, com
   **68 MB**, 22,7 s/30 s e 3,7 GiB — o compromisso desktop.
3. **O mix é fallback válido**: onde o isolado distorce, o original é melhor.
   A UI deve oferecer “original” ao lado de “isolado”, não esconder o mix.
4. **O ft (já no app, 136 MB, 3,67)** é melhor que o SCNet para escuta. Para o
   R1 mobile, não há modelo novo que ganhe: o SCNet perde, o Mel é pesado, o
   MIMO é desktop. O R1 deve ficar no **mix + ft existente**; o “só voz” de
   qualidade é **pós-R1/desktop** (MIMO/Mel).
5. **O SCNet continua útil para o gate** (razão vocal/mix na 03) e como
   **preview barato com aviso** — não como default de escuta.

## Limites

1 ouvinte (o dono), 3 trechos de 30 s, nível equalizado. Mel × MIMO (1,33 ×
1,67) é próximo; SCNet último é o sinal claro. Não é uma população; é a
preferência do dono, que é o critério do produto.

## Segunda rodada (2026-12-08) — o 6-stem **corrigido** vence 6/6

A rodada anterior julgou o caminho **quebrado** do app (entrada intercalada num
tensor planar): o "ft" e o mix foram ranqueados sobre stems trocados. Corrigido
o layout, a pergunta voltou a ser só de escuta — e agora com **mix × voz**, não
com cinco versões.

**Desenho:** 6 trechos de 30 s (02, 05, 08, 11, 12, 15), **A/B** com **nível
equalizado** (mesmo RMS), rótulos sorteados **3/3** numa página servida em
`127.0.0.1`, com o mapa **só no servidor** (403 antes do envio). Ouvinte: o dono.

**Resultado: a voz isolada foi escolhida nos 6 de 6.**

| # | escolha | era | 
|---|---|---|
| 02 Há Beleza | B | **voz** |
| 05 The Great Flood | B | **voz** |
| 08 Quarryman's Lament | A | **voz** |
| 11 Better | A | **voz** |
| 12 Meus Passos | A | **voz** |
| 15 Tudo é Teu | B | **voz** |

**O dono registrou dois defeitos e os aceitou:** ruído no início de *Meus
Passos* e gritos de público em *Tudo é Teu* — *"mesmo com o ruído, é aceitável
para o motor e com menor custo perto dos demais"*.

**Leitura:**
- **6/6** com sorteio 3/3: se não houvesse preferência, a chance de acertar
  tudo por sorte é **1/64 ≈ 1,6%**. É sinal, com **um** ouvinte e 6 estímulos.
- O "convém separar?" muda de lado **na escuta**: a rodada anterior dizia
  "onde o isolado distorce, o mix é melhor" — era o modelo rodando em material
  trocado. Corrigido, o mix perde em todos os trechos.
- **Custo:** 136 MB já no app, pico de 2,64 GiB no host — **o mais barato** dos
  candidatos (Mel 712 MB/105 s; MIMO 68 MB mas 3,7 GiB e desktop; SCNet 12,9 MB
  e avaliado como pior na escuta).
- **Limites:** 1 ouvinte, 6 estímulos escolhidos por mim (viés de seleção —
  skill `conjunto-de-teste-de-fora`); as 3 janelas **sem letra** não entraram,
  porque "só voz" não é o uso delas. Para o **texto**, a auditoria por palavra
  continua empatada com o mix (2 faixas para a voz, 2 para o mix, 5 empates).
