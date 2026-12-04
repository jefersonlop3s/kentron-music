# Ganho por timbre em vez da separação dura — o insight do dono

**Data:** 2026-12-04
**Origem:** o dono, depois de ouvir as stems de *Eu Sou Livre*: *"ao invés de
separar as stems, com o algoritmo melhorarmos aumentando o volume daquela
frequência instrumental/timbre… eliminamos o mute de outros instrumentos, eles
soam, mas mais baixo… é como um normalize para baixo de tudo, menos para o
instrumento selecionado."*
**Status:** direção registrada; a **máscara suave** (o ganho) é o próximo
experimento, depois do baixo/timbre no mix.

---

## A ideia

A separação dura tenta **mutar** as outras fontes. O que o ouvido aprova (no
Moises, quando funciona) é outra coisa: o **mix continua inteiro** e o alvo é
**enfatizado** — os outros instrumentos **soam, mais baixos**. O "0,5×", a voz
grave, a guitarra com pads e o piano mudo vêm de reconstruir o sinal a partir de
fontes separadas (com fase, cauda e clipping próprios); o ganho **não reconstrói**
nada: aplica uma **máscara** ao mix.

## A conta

Com as magnitudes das fontes `S_i` (o modelo já as dá), a máscara do alvo é

```
mask_i = |S_i| / Σ_j |S_j|
```

e a saída com o alvo enfatizado é

```
y = mix × (mask_alvo + α × (1 − mask_alvo))
```

- `α = 1` → o mix inteiro; `α = 0` → só o alvo (a separação dura, com os
  artefatos); `α ≈ 0,2` → o alvo em 1, os outros em 20% — o "normalize para
  baixo de tudo, menos o alvo".
- A **fase é a do mix** (não a da fonte estimada), então não há o deslocamento de
  1,1 s nem a voz "grunhida" da reconstrução.
- A **soma com o ganho do alvo** não perde o original: o gate de reconstrução
  passa por construção (o sinal é o próprio mix, mascarado).

## O que isso muda

1. **O estudo não precisa de stems** para ouvir o alvo: precisa do **mix com o
   alvo enfatizado** (o "minus-one" suave), o que preserva a banda.
2. **O baixo/timbre no mix** é o primeiro caso: a máscara do baixo
   (`|S_bass| / Σ|S_j|`) aplicada ao mix; o `so_bass` como verdade da linha; o
   gate de timbre decide se a máscara é do baixo ou do bumbo/guitarra.
3. **Vale para todos os instrumentos** — é o mesmo `α` por alvo; a diferença é a
   fonte que a máscara enfatiza.
4. **O gate de reconstrução** deixa de ser um risco: o mix mascarado contém o
   mix; a comparação com o original é direta (a identidade quando α = 1).

## O experimento

Com as fontes do `htdemucs_6s` de *Eu Sou Livre* (as mesmas que não somam):
medir a máscara do baixo; aplicar ao mix com α = 0,2; comparar com o original
(α = 1) e com o `bass.wav` (α = 0); ouvir o que o dono aprovava no Moises. O
critério: a **soma** com α = 1 é o original (exata) e o α = 0,2 não tem os
artefatos da separação dura.
