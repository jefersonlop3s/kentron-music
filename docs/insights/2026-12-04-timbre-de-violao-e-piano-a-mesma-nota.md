# Violão × piano: a mesma nota, o mesmo gesto — o centroide separa 2,4–2,9×

**Data:** 2026-12-04 · **Material:** próprio (SampleTank, `Berlin Grand Piano Natural` ×
`Steel String F`) · **Instrumento de medida:** `tools/bench/timbre_de_nota.py`

O E-002 estava **bloqueado por material** com uma pergunta precisa: o centroide foi
reprovado porque o controle que o derrubou tinha **altura e instrumento variando
juntos** (136 loops, cada um num registro). Aqui o confundidor foi controlado: a
**mesma nota** (C4), o **mesmo gesto** (uma nota sustentada, mesma velocity), dois
instrumentos distintos.

## O que foi medido

Captura digital (BlackHole → `ffmpeg`, 48 kHz), sem microfone e sem sala. Duas
tomadas por instrumento: C4 e a mesma nota uma oitava acima.

| feature | piano C4 | violão C4 | piano C5 | violão C6 |
|---|---|---|---|---|
| F0 | 260,7 Hz | 260,7 Hz | 524,4 Hz | 1046,9 Hz |
| **centroide** | **772 Hz** | **2257 Hz** | **892 Hz** | **2149 Hz** |
| HNR | 1,00 | 0,92 | 1,00 | 0,97 |
| h2 (dB) | +1,6 | −2,8 | −15,0 | −11,6 |
| h5 (dB) | −22,3 | **−8,2** | −33,4 | −28,5 |
| h7 (dB) | −21,3 | **−8,7** | −72,9 | −33,8 |
| ataque | 6,7 ms | 9,3 ms | 30,7 ms | 7,3 ms |
| decaimento | −4,0 dB/s | −3,9 dB/s | −27,1 dB/s | −23,3 dB/s |

**O que separa:** o **centroide** (2,9× em C4, 2,4× uma oitava acima) e o **envelope
harmônico** — o violão tem h5/h7 cerca de **13 dB acima** do piano, o que é o corpo
de aço/caixa excitando harmônicos altos. **O que não separa:** o **HNR** (1,00 ×
0,92/0,97) — a energia do piano também está quase toda nas parciais; ele mede
pureza, não família.

**Invariância ao registro, nesta dupla:** o centroide do piano sobe 15% de C4 para
C5 e o do violão **cai** 5% de C4 para C6 — a distância entre as classes fica em
**2,4–2,9×** nos dois registros. É a primeira vez que o centroide é medido com o
registro controlado **nesta frente**, e ele não morreu: o que morreu antes foi o
controle, não a feature.

## Duas lições de método que custaram tempo

1. **O rótulo errado se vê no número.** A primeira tomada "de violão" era o **piano**:
   dez parciais dentro de **0,4 dB**, centroide 889 × 892 Hz, decaimento −28,0 ×
   −27,1 dB/s. Não foi preciso ouvir para saber — a coincidência de dez parciais é
   prova de que o som era o mesmo instrumento. **A part do multi não tinha trocado.**
2. **O `Steel String F Strummer` não toca nota.** No patch Strummer as teclas
   **C3–F3 disparam padrão de batida** (a faixa C2–D#2 escolhe o acorde): por isso
   "tocar C3" virou um estalo de **0,2 s** e a tecla travou. A nota sustentada é o
   patch **`Steel String F`** (sem "Strummer").

## Limites declarados

- **Efeitos ligados** nos dois patches: há bandas laterais de **±15 Hz** no piano —
  não é timbre seco. A comparação é válida porque os dois passaram pela mesma
  captura, mas os valores absolutos não são de amostra crua.
- **Um gesto, uma velocity, um par de patches.** Isto mede o **sampler** (Berlin ×
  Steel String), não o piano e o violão acústicos — o critério (d) do E-002
  (sampler da mesma família ≠ instrumento acústico) continua valendo.
- **O rótulo da tecla não é a altura.** Alguns patches do SampleTank são mapeados
  com **deslocamento de oitava** (a tecla "C3" soa C4): a referência é a **F0
  medida**, nunca o nome da tecla.
- **T60 não é medido** em takes de ~3 s: o medidor exige **≥20 dB** de queda e
  devolve `nan` em vez de extrapolar.
- **Inarmonicidade B** só é medível acima de ~1e-5 (o piano sintético de 2e-5 sai
  como 0).

## O que isto muda

- O **centroide** volta à mesa como candidato a separador **violão × piano**, agora
  com o confundidor de registro controlado e a invariância medida nesta dupla.
- O **HNR/planicidade** sai do critério de família (já estava reprovado no F5; aqui
  confirma-se que ele não distingue nem dois instrumentos com a mesma nota).
- O próximo passo do E-002 é o **controle negativo** (c (d)): o mesmo teste com um
  **pad** e com um **violão elétrico** (AmpliTube) para ver se o centroide separa
  **instrumento** ou apenas **brilho de patch**.

## Arquivos

- Medidor: `tools/bench/timbre_de_nota.py` (provado nos dois sentidos com dois
  sintéticos de T60, ataque, brilho e B conhecidos).
- Tomadas: `~/Music/kentron-amostras/` (`piano_C4`, `violao_C4`, `violao_C6`).

## Controle negativo (c (d) do E-002): quatro pads, três oitavas

Mesmo protocolo (captura digital, uma nota por patch, C4/C5/C6 medidos pela F0),
com quatro patches de pad do Sigma Centauri. **Resultado: o centroide não
identifica instrumento — ele acompanha o brilho, e o brilho do pad sobe com a
altura.**

| centroide (Hz) | C4 | C5 | C6 |
|---|---|---|---|
| piano | 772 | 892 | — |
| violão (Steel String) | 2257 | — | **2149** |
| Pad | 597 | 1413 | **2082** |
| Pad Ens | 1045 | 1692 | **1979** |
| Pad PH | 801 | 1110 | (curto) |
| Pad Spin | 565 | 1766 | **1895** |

Em **C6 a distância violão × Pad é de 3%** (2149 × 2082): qualquer corte do tipo
">2000 = violão" rotularia o pad como violão. Normalizando pela fundamental
(`centroide / f0`), o violão dá **8,6 em C4** e **2,05 em C6**, enquanto os pads
ficam em **2,0–4,0** em todas as oitavas — o brilho do violão é do corpo (formante
fixo) e **converge com o dos pads no agudo**.

**O que o controle salva:**

- o **ataque** separa **percussivo × sustentado** com folga: **6,7 ms** (piano) e
  **9,3 ms** (violão) contra **140–385 ms** nos pads;
- mas ele **não** separa piano × violão, que é o par do produto.

**Conclusão:** o ganho de 2,4–2,9× medido na seção anterior é **real para aquele
par e aquele registro**, e **não** autoriza tratar o centroide como identidade de
família. Ele volta à posição que o F7 já tinha dado (brilho/registro) e a
identidade tem de vir da **estrutura de parciais/envelope** e do **ataque**, não
de um corte de brilho. O E-002 segue **bloqueado** — agora com o controle (d)
executado e reprovado, não apenas declarado.
