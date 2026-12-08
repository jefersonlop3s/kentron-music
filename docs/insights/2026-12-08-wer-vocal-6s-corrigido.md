# WER com o vocal do 6-stem **corrigido** (9 letras, 2026-12-08)

**Pergunta:** o vocal isolado do `htdemucs_6s` — agora que o layout da entrada
foi corrigido (paridade 1,0000) — melhora o **texto** em relação ao mix?

**Instrumento (novo, explícito):** o trecho cantado de cada clipe é **dado** —
linha da letra (índice no PDF) e repetição —, não extraído por algoritmo. O
extrator automático "esticava" a referência quando o mix repetia uma linha
(a 05 caía de 0,03 para 0,42). WER = edição de palavra (alinhamento global) /
palavras do trecho; **mesmo ASR** nos dois braços (`large-v3-turbo`, `-tp 0.4`,
`-l auto`).

**Validação do instrumento:** o mix reproduz **4 de 9** valores da tabela de
2026-12-07 **exatamente** (05 0,037 × 0,033 · 11 0,265 × 0,265 · 13 0,067 ×
0,067 · 15 0,107 × 0,107); a média dá **0,162 × 0,134**. A diferença vem de
outra execução de ASR e de trechos que incluem linhas que a tabela anterior
cortava (a 02 "não não", a 04 as quatro linhas). **Absolutos não são
comparáveis** ao registro antigo; a comparação **pareada** é o resultado.

| # | trecho | mix | voz | veredito |
|---|---|---|---|---|
| 02 | Há Beleza | 0,222 | 0,222 | empate |
| 04 | Vem Me Buscar | 0,031 | **0,000** | **voz** (o mix inventou “Amor” no início) |
| 05 | The Great Flood | 0,037 | 0,037 | empate (ambos erram “cared”) |
| 08 | Quarryman's Lament | **0,091** | 0,242 | **mix** (a voz virou “I'm a massive knife”) |
| 10 | Ressuscita | 0,433 | 0,433 | empate (a gravação condensa a letra) |
| 11 | Better | 0,265 | **0,176** | **voz** (“part of my life” × “power”) |
| 12 | Meus Passos | 0,206 | 0,206 | empate |
| 13 | Tua Mão | 0,067 | 0,067 | empate (a diferença “Onde/Quando” fica fora do trecho) |
| 15 | Tudo é Teu | 0,107 | 0,107 | empate |
| **média (9)** | | **0,162** | **0,166** | **voz melhor 2 · pior 1 · 6 empates** |

## Leitura

- **Não há ganho de texto.** O vocal empata com o mix em 6, ganha em 2 e perde
  em 1; a média é indistinguível. Separar a voz **não** melhora a transcrição
  nestas 9 gravações limpas — o que concorda com a nota técnica de 2026-11-30 e
  com a auditoria palavra a palavra da véspera.
- **O que o vocal ganha é a escuta**, não a letra: na escuta cega (A/B, nível
  equalizado, rótulos 3/3) o dono escolheu o **isolado em 6 de 6**.
- **Consequência de produto:** transcrever o **mix** (sem custo de separação) e
  oferecer o **isolado para ouvir/conferir** — a separação só quando o usuário
  pede. É o caminho mais barato e é o que as duas medidas sustentam.
- **Limites:** uma execução de ASR por braço (sem repetição); trecho fixado à
  mão a partir do PDF e do que o mix canta; a 02 e a 10 têm letra condensada no
  PDF (o WER absoluto paga isso, igualmente nos dois braços).
