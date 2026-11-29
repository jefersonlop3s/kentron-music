# Aprendizados: o ASR, os modelos e a separação — a decisão com número, e onde o ruído mora

**Data:** 2026-11-30 · **Escopo:** a frente que começou com *"quantas vezes o Whisper pequeno/médio pode ser otimizado para detectar improvisos vocais?"* e terminou com a **decisão de onboard medida**, o **separador validado** e a **variância com endereço**. Tudo contra a **verdade verificada** (a letra da *Incondicional*, que o dono conferiu **100% aderente** ✗) e na **track de voz separada** — que é o caso de uso real ✗.

## 1 · A métrica certa não é o WER — é o **erro de conteúdo**

O WER trata igual a palavra que a letra não perde (a preposição, o artigo, a átona ✗) e a que ela perde (o substantivo ✗). Medindo **só as palavras de conteúdo** (sem a lista de *stopwords* do português ✗), o quadro virou: **os erros do small caem no que não importa**, e **os do turbo atingem o que importa** ✗. ⇒ **A partir de hoje, a régua de qualidade de letra é esta.** Sem ela, a conclusão sobre os modelos teria sido a oposta.

## 2 · O modelo: **small-q5 (181 MB) bate o turbo (1549 MB) no áudio cru**

| modelo | WER | **conteúdo** | memória | tempo |
|---|---|---|---|---|
| **small-q5** | 0,109 | **0,048** ✔ | **181 MB** | **3 s** |
| turbo | 0,189 | 0,163 | 1549 MB | 7 s |

**8,5× menos memória, 2,3× menos tempo, e a letra mais fiel** ✗ — **sem otimização nenhuma** ✔. E o melhor turbo otimizado (`-mc 16/32` ✗) **iguala** os 0,048 do small cru ✗: o mesmo resultado pelo oitavo do custo.

## 3 · O contrato do onboard — e a fronteira

**small-q5 + voz separada + NENHUM processamento + nenhum `-mc` + nenhum `--prompt`** ✗. Cada intervenção foi testada e **ou não ajuda ou colapsa o small**:
- **as atenuações** (−6/−12/−18 dB ✗) levam o conteúdo a **1,000** (= 100% de erro ✗) — o turbo nem se move ✗;
- **o `-mc`**, que é o ganho do turbo (2,7× ✗), **prejudica o small** em todos os valores ✗;
- **a instrução sem o carry** destrói o small (0,760 ✗) e só arranha o turbo (0,135 ✗);
- e **o `-nf`/o `-nth 0.8`** são nulos nos dois ✗.
**Fronteira:** na **voz AO VIVO** (a *Reina* ✗) o small **perde metade da letra** (70 × 158 palavras ✗) e o turbo segura ⇒ **turbo como fallback para material difícil** ✔.

## 4 · O separador: **`htdemucs_6s`**, validado pela letra

Com repetição (7 amostras ✗), julgando **pelo que importa — a letra que o small transcreve** ✗:

| separador | média (conteúdo) | leitura |
|---|---|---|
| **htdemucs_6s** | **~0,052** ✔ | o melhor e o mais estável |
| htdemucs (4 fontes) | ~0,072 | atrás |
| mdx_extra_q | ~0,13 | **instável** (0,077 → 0,183 ✗) — descartado **pela variância**, não pela média |

⇒ **A ADR-0017 estava certa, e agora há número no lugar da razão:** o 6-stem é **menor** (52,4 × 80,2 MB ✗), tem **mais stems** e **entrega a letra melhor** ✔. **Um hash de conteúdo vale mais que uma frase de licença** ✗: os pesos não têm termo separado ✗ e a aceitação ficou registrada com `sha256 34c22ccb…` · **52,4 MB** · release **Demucs v4** · **2026-11-30**.

## 5 · Onde o ruído mora: **a separação, em 1 LSB**

- **O Whisper é determinístico** ✗: 5 rodadas da mesma voz fixa deram `[0.163 ×5]`, **σ = 0,000** ✔;
- **o separador não é** ✗ — nem com threads fixas (`OMP/MKL=1`, `-j 1` ✗) **nem forçando o CPU** ✗ (`-d cpu` ✗): **dois runs diferem**, e as diferenças são de **1 LSB** ✗ (byte 53: `0 vs 1` ✗) = **−96 dB, inaudível**.
⇒ **A separação é a mesma na prática e não é a mesma bit-a-bit** ✗ — e é **isso** que faz a transcrição oscilar (entrada ±1 LSB, saída que pode mudar ✗). **A costura do *overlap-add* é o lugar** ✗ (a ordem das somas no cross-fade ✗); **não** é o corte (fixo ✗) **nem** o dispositivo (testado ✗). **A fonte exata não foi identificada** ✗ — `torch.use_deterministic_algorithms` não é exposto pelo CLI.

## 6 · A previsibilidade do produto

**O produto não precisa de separador determinístico** ✗ — precisa de **stem cacheado** (separa uma vez por faixa ✗) + **versões fixadas com hash** ✗ (modelo, `ort`, whisper ✗). Com o stem fixo, **tudo a jusante é determinístico** ✔. **Pior caso declarado:** reprocessar noutra máquina pode mudar **uma palavra** ✗.

## 7 · Os métodos que fizeram isso possível — e que custaram

1. **Comparar contra a verdade verificada, e verificar a referência** ✗ — a letra do portal é **caso a caso** (na *Incondicional*, 100% aderente ✗; noutra, pode ser reduzida ✗). **Referência é instrumento.**
2. **Repetir para medir viés, não para confirmar** ✗ — foi a repetição que derrubou o meu "1,8× melhor" (uma amostra ✗) e que **descartou o MDX pela instabilidade** ✗.
3. **O piso de ruído antes da conclusão** ✗ — nesta métrica é **~0,015 individual**; diferenças menores não se afirmam.
4. **Imprimir o stderr sempre** ✗ — três rodadas perdidas por capturar e não ler ✗; o diagnóstico do demucs saiu em **uma linha** quando eu parei de esconder a saída ✗.
5. **Verificar o efeito, nunca a aparência** ✗ — `ls -d` diz que existe; `python -m demucs` diz que funciona ✗ (o venv estava **vazio** ✗ e eu jurei que o demucs sobrevivia ✗).
6. **O scratch vive no projeto** ✗ (`tmp/`, gitignored ✗) — o `/tmp` do sistema **levou os pacotes do venv** ✗, e a regra do dono tem o caso concreto que a prova.
7. **A palestra das hipóteses minhas, refutadas com número:** o demucs intacto ✗ · o `.th` como modelo errado ✗ · a separação em ~6 min ✗ · o fallback de temperatura como fonte do ruído ✗ · o MPS como fonte ✗ · o "1,8× melhor" ✗. **Seis**, e todas medidas.
