# WER com a verdade das letras (11 músicas, 2026-12-07)

**Fonte da verdade:** `~/Music/Letras/*.pdf` — **11 letras**, exatamente as 11
faixas com vocal do lote de 15. As outras 4 (03, 06, 07, 09) **não têm letra**:
são as janelas instrumentais onde o Whisper large alucinou (“A CIDADE NO
BRASIL”, “Música”). O `(x2)` do *Quarryman’s Lament* foi **expandido**; o
`******` foi tratado como **curinga** (não penaliza a palavra censurada).

**Método:** o **mix + large** define o trecho cantado da janela de 30 s
(alinhamento semi-global contra a letra completa); os quatro textos são
comparados ao **mesmo trecho** (alinhamento global, WER = edição / palavras do
trecho). O mix é a régua de 0 erro possível; a verdade é o PDF.

| # | música | trecho | mix | Mel | ft | BS |
|---|---|---|---|---|---|---|
| 02 | Há Beleza | 25w | 0,160 | 0,160 | 0,160 | 0,160 |
| 04 | Vem Me Buscar | 31w | 0,000 | 0,000 | 0,000 | 0,000 |
| 05 | The Great Flood | 30w | 0,033 | 0,033 | 0,067 | 0,033 |
| 08 | Quarryman’s Lament | 36w | 0,056 | 0,083 | 0,139 | 0,056 |
| 10 | Ressuscita | 22w | 0,273 | **0,227** | 0,273 | 0,273 |
| 11 | Better | 34w | 0,265 | **0,147** | 0,235 | 0,206 |
| 12 | Meus Passos | 33w | 0,242 | **0,121** | **0,121** | 0,182 |
| 13 | Tua Mão | 15w | 0,067 | 0,067 | 0,133 | 0,067 |
| 15 | Tudo é Teu | 28w | 0,107 | 0,214 | 0,179 | **0,036** |
| **média (9)** | | | **0,134** | **0,117** | **0,145** | **0,113** |

**Excluídas do placar (declaradas):**
- **01 Abraça-me** — o áudio é um **medley** (“⧸ Lindo És + Só Quero Ver
  Você”) e o PDF só tem *Abraça-me*; o trecho caiu na outra música (WER 0,583
  em todos). Verdade incompleta.
- **14 Vem Habitar** — o vocal do separador ficou em −61 dB; Mel/ft/BS deram
  1,0. Falha do separador/janela, não da letra.

**Leitura:**
- O **BS (viperx)** é o melhor e **não perde em nenhuma das 9**: ganha em 11,
  12 e 15. **Passaria no portão de qualidade** — mas **não tem licença**.
- O **Mel-Band (MIT)** chega perto (0,117), mas **perde em 08 e 15** — não
  cumpre “sem perder em nenhuma”.
- O **ft** é o pior (0,145) e perde em 05/08/11/13/15.
- O **mix + large** (0,134) **não é o teto**: o BS mostra que separar pode
  melhorar a letra. O caminho licenciado com esse perfil é o **MIMO BS (Sony,
  MIT)**; o **SCNet (MIT, 12,9 MB)** é o teste barato seguinte.

**Limites:** 9 músicas; o trecho é escolhido pelo mix; WER de uma janela de
30 s (não a música inteira); o português cantado do BS/Mel é o que está em
jogo. Os 4 instrumentais pedem **gate de presença vocal** antes de transcrever.
