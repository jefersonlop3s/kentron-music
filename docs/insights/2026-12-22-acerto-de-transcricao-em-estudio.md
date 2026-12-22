# Acerto da transcrição e do alinhador em gravações de estúdio — amostra de 10% (2026-12-22)

**Pedido do dono (2026-12-22):** medir o estado real contra letras oficiais, em gravações de **estúdio**, numa amostra de ~10%.

## Método

- **População:** dos 81 arquivos de `~/Music/MP3`, 51 não têm marca de ao vivo no nome; tirando inglês, medleys, DVDs e as 4 músicas já usadas para ajustar os argumentos do Whisper, sobram **18 candidatas** de estúdio em português. **"Estúdio" foi decidido pelo nome do arquivo** (clipe/lyric video/oficial), não por escuta.
- **Amostra:** 5 sorteadas com semente fixa `20261222` (≈10% das 51). A primeira sorteada, *Tu És Santo – Ministério Acima de Tudo*, tem 580 s e o Whisper devolveu 648 palavras para 165 da letra: tem cara de ao vivo/ministração e **saiu da amostra de estúdio**; entrou a próxima da mesma sequência (*Tua Mão*). Amostra final: *A Ele*, *Eu Sou*, *Depois da Guerra (Animação)*, *Continuar* e *Tua Mão* (4 de Oficina G3, rock cristão).
- **Letras oficiais:** `letras.mus.br` (4 faixas, lidas no navegador; **o texto não foi guardado**, só um hash por palavra, conferido por soma de verificação) e o PDF de `~/Music/Letras` (*Tua Mão*). Nenhuma letra de terceiros está no repositório.
- **Pipeline do app:** separador HTDemucs-6s (o do app, `examples/separar_lote.rs`) e `whisper-cli` com `large-v3-turbo-q5_0 -l pt -np -sns -mc 0`, sobre o **mix** e sobre o **stem de voz**.
- **Métricas** (palavras normalizadas, sem acento e pontuação): **cobertura** = palavras da letra oficial encontradas em ordem (LCS/oficial); **precisão** = LCS/palavras do Whisper; **WER** = distância de edição/oficial.

## Resultado — transcrição

| Faixa | Oficial | Mix: cobre · prec · WER | Stem: cobre · prec · WER |
|---|---|---|---|
| A Ele | 140 | 0,964 · 0,754 · 0,329 | 0,964 · 0,776 · 0,293 |
| Continuar | 166 | 0,946 · 0,844 · 0,175 | 0,789 · 0,862 · 0,277 |
| Depois da Guerra | 171 | 0,825 · 0,695 · 0,380 | 0,778 · 0,700 · 0,363 |
| Eu Sou | 143 | 0,895 · 0,601 · 0,608 | 0,895 · 0,643 · 0,510 |
| Tua Mão | ~171 (PDF) | 0,877 · 0,968 · 0,123 | 0,889 · 0,933 · 0,123 |
| **Média (n=5)** | | **0,901 · 0,772 · 0,323** | **0,863 · 0,783 · 0,313** |

**Leitura.**
- O Whisper do app **encontra cerca de 90% das palavras da letra oficial** (de 83% a 96% por faixa). A **precisão é menor (≈77%)**: ele devolve mais palavras que a letra (213 contra 143 em *Eu Sou*), por refrões cantados mais vezes do que a letra do site traz e por trechos repetidos ou inventados.
- O **WER de 31–32% está inflado** pela diferença de repetições entre letra de site e gravação; a cobertura é o número que não sofre disso. Um WER "limpo" exigiria a letra na ordem cantada.
- **O stem de voz não ajuda de forma consistente:** cobertura média 0,863 contra 0,901 no mix (pior em *Continuar* e *Depois da Guerra*); a precisão sobe um pouco. Isso **corrige o adendo 4** do insight de 2026-12-21, que lia o stem como ganho a partir de uma só música (*Essência*, 0,80 → 0,81).

## Resultado — alinhador forçado sobre o stem (faixas inéditas)

Mesma medida de antes (mínimo da varredura de atraso contra 3 controles com intervalos embaralhados) em faixas **que não participaram do ajuste**:

| Faixa | Real (mínimo) | Controles (3 sementes) | Leitura |
|---|---|---|---|
| A Ele | 0,159 (0,167 em zero; na janela de ±50 ms: 0,563 contra 0,382 por acaso) | 0,197–0,210 | concentra |
| Depois da Guerra | 0,163 | 0,200–0,215 | marginal |
| Eu Sou | 0,174 | 0,183–0,209 | marginal |
| Continuar | 0,211 | 0,199–0,222 | acaso |
| Tua Mão | 0,203 | 0,181–0,205 | acaso |

**O efeito do adendo 2 (4 de 4) não se repete nas inéditas: 1 clara, 2 marginais, 2 no acaso.** Aquele resultado foi medido nas mesmas faixas usadas para ajustar o método; o número honesto é este. Três das cinco têm grade rotulada como **não confiável** (e 175,8 bpm em 6/4 e 70,3 bpm em 3/4 são suspeitos), o que também enfraquece a leitura.

## Limites

- n = 5, uma só linha de gênero (4 de Oficina G3); "estúdio" decidido pelo nome; letra de site ≠ ordem cantada; Whisper com um só conjunto de argumentos; sem verdade de início de palavra; controles embaralhados com 3 sementes; a faixa de ministração descartada mostra que o filtro por nome falha.

## Consequências

1. **Estado real da transcrição:** cobre ~90% da letra oficial (83–96%), com ~23% de palavras sobrando; serve como **ponto de partida para o músico conferir**, não como letra final (termo §7.6).
2. **Não usar o stem como ganho de texto** sem prova própria; mix e stem rendem parecido.
3. **Alinhador por sílaba (ADR-0032): não integrar.** A concentração na grade não se sustenta fora da amostra de ajuste.
4. A medição com a letra **na ordem cantada** continua dependendo de marcação do dono.
