# MIMO no desktop: export ONNX e a correção da borda (2026-12-08)

**Status:** receita medida. O MIMO é **desktop-only** por decisão do dono
(2026-12-08); a **hospedagem fica para depois da R1**. Este documento preserva o
que custou a sessão: como exportar, como rodar e como a borda final foi
corrigida.

## Por que o small, e por que não o large

O **small** (16,3 M, janela de 4 s) com **2 iterações** empata com o large 3 nas
9 faixas (**0,114 × 0,116**) e custa 1/4,5 do tempo. No desktop, o small2 é o
candidato: **22,7 s/30 s** e **3,7 GiB** no ONNX Runtime CPU. O large é fallback
de qualidade (0,116), mas **155 s/30 s** e **9,4 GiB** — não é padrão.

## Export ONNX (o que o exporter aceita e o que não)

O checkpoint oficial é PyTorch/CUDA-only e o TorchScript exporter **não** tem
`view_as_complex` nem `istft`. A saída que funcionou:

1. `torch.stft(..., return_complex=False)` no backbone (o exporter tem `STFT`,
   mas não STFT complexo).
2. Multiplicação da máscara em **real/imag** (sem `view_as_complex`).
3. `return_spec=True` no `BSRoformer.forward`: devolve o **STFT mascarado**
   `(b, n_src, n_ch, f, t, 2)` em vez de fazer o iSTFT.
4. O **iSTFT fica no Rust** (`rustfft` já é dependência do `mir_engine`):
   Hann 2048/512, `center=True`, janela periódica, overlap-add e divisão pela
   soma dos quadrados da janela.
5. `flash_attn=False` na config (atenção por `einsum`, exportável).
6. O export é do **backbone**; o wrapper MIMO (normalização, 2 iterações com
   `t=0,0,5`, consistência de mistura) fica no host.

## O wrapper (domínio da onda)

- Normaliza cada chunk por `1/max|chunk|`; entrada `(1, 2, 2, L)` =
  `(mix/2)` repetido nas 2 fontes.
- Por iteração: `y = backbone(x, t)`; consistência
  `x = y + (sum(x) − sum(y))/2`; `t = 0` e `0,5`.
- Re-escala por `1/scale`; fonte 0 = vocais.

## Chunking e a correção da borda

- Janela de **4 s**, **50%** de overlap; grade oficial
  `ceil(max(N−overlap,0)/shift)+1`.
- **A correção:** o **último chunk começa em `N − 2,3 s`** (27,7 s num clipe de
  30 s), com padding de zeros até 4 s — **não** no chunk padding da grade
  oficial (28 s). As palavras finais ficam no **meio** da janela.
- Cross-fade **bartlett oficial** (rampa de 2 s nas sobreposições; o último
  chunk não é atenuado no fim).

### Evidência da borda (small2, ONNX CPU)

| faixa | grade oficial (28 s) | 27,5 s | **27,7 s** |
|---|---|---|---|
| 12 | 0,152 (“Jesus!”) | 0,182 (“E aí”) | **0,152 (“Jesus!”)** |
| 13 | 0,267 (repete a 1ª linha) | 0,067 (“Quantos”) | **0,067 (“Quanto”)** |
| 15 | 0,071 (“Mandaste Jesus”) | 0,071 | **0,071** |

Nas 9 faixas, **27,7 s** dá **0,114 (29 erros em 254)** — idêntico ao PyTorch
small2 e sem regressão. 27,8 e 27,9 já falham (12/15). 27,5 conserta a 13 e
quebra a 12. O ponto é sensível; 27,7 é o medido.

## Custo e limites

- **Small2 ONNX:** 22,7 s/30 s, 3,7 GiB, 68 MB fp32.
- **int8** (20,4 MB): 27 s — mais lento. **25% overlap:** sem ganho.
- **CoreML EP:** travou >30 min para 30 s — inviável neste grafo.
- **Large3 ONNX:** 155 s/30 s e 9,4 GiB; fallback, não padrão.
- A regra `N − 2,3 s` foi medida em clipes de 30 s; para música inteira, o
  chunk final cobre os últimos 2,3 s e o restante vem da grade.

## O que falta (pós-R1)

- Implementar o iSTFT/wrapper/chunking em Rust e provar o WER do caminho Rust
  contra este (0,114).
- Hospedagem do ONNX (decisão pós-R1; ADR-0027 exige URL e sha256).
- Teste nos dois sentidos (com e sem o peso) no desktop.

## Limite estatístico (2026-12-08): 27,7 s é ponto, não regra

- As 9 faixas são amostra de conveniência; WER 0,114, **sd 0,078, SEM 0,026,
  IC95 ≈ [0,054; 0,174]**. BS 0,112 × MIMO 0,116 × Mel 0,117 é ruído; a
  ordenação não é estatisticamente robusta. O catálogo total não foi medido.
- O **27,7 s** foi escolhido nas mesmas faixas que medi (12/13/15) e é sensível
  a 0,2 s; o ótimo varia por conteúdo. Não é regra de produto.
- **Verdade das caudas:** a 12 termina em “eu não quero ir” (o “Jesus!” é
  inserção); a 13 em “mim” (o “Quanto” é inserção). O 27,7 troca 4 palavras
  alucinadas por 1, mas não recupera a letra. O fix é o **gate/trim vocal**.
- A seleção por **p_min** do último segmento escolhe 27,8 na 13 (0,748 × 0,221
  do 28 s) e evita a repetição, mas ainda insere — é fallback.
- Para generalizar: holdout com mais músicas anotadas e o gate vocal primeiro;
  a média só vale com amostra que represente o catálogo.
