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

| # | música | trecho | mix | Mel | ft | BS | SCNet | MIMO |
|---|---|---|---|---|---|---|
| 02 | Há Beleza | 25w | 0,160 | 0,160 | 0,160 | 0,160 | 0,160 | 0,160 |
| 04 | Vem Me Buscar | 31w | 0,000 | 0,000 | 0,000 | 0,000 | 0,000 | 0,000 |
| 05 | The Great Flood | 30w | 0,033 | 0,033 | 0,067 | 0,033 | 0,033 | 0,033 |
| 08 | Quarryman’s Lament | 36w | **0,056** | 0,083 | 0,139 | **0,056** | 0,111 | 0,111 |
| 10 | Ressuscita | 22w | 0,273 | **0,227** | 0,273 | 0,273 | 0,273 | 0,273 |
| 11 | Better | 34w | 0,265 | **0,147** | 0,235 | 0,206 | 0,235 | **0,147** |
| 12 | Meus Passos | 33w | 0,242 | **0,121** | **0,121** | 0,182 | 0,152 | 0,182 |
| 13 | Tua Mão | 15w | 0,067 | 0,067 | 0,133 | 0,067 | 0,067 | 0,067 |
| 15 | Tudo é Teu | 28w | 0,107 | 0,214 | 0,179 | **0,036** | 0,214 | 0,071 |
| **média (9)** | | | **0,134** | **0,117** | **0,145** | **0,113** | **0,138** | **0,116** |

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
- O **MIMO BS Large (Sony, MIT, 71,4M)** é **0,116** — praticamente o Mel
  (0,117) e a **0,003 do BS**, mas **com licença**. Em palavras: **29 erros em
  254** contra **28 do BS** — **uma palavra** de diferença. O MIMO ganha 2 na
  11 (“A part” × “A power”), perde 2 na 08 (“Restless” virou “Rest of”) e 1 na
  15 (“livres” virou “vivos”); nas outras 6 empata. O portão “sem perder em
  nenhuma” reprova por causa de **uma frase** na 08, não por qualidade média. Ganha do mix em 11 (0,147 ×
  0,265), 12 (0,182 × 0,242) e 15 (0,071 × 0,107); **perde só em 08**
  (0,111 × 0,056) e empata na 10. Na 14 falha como Mel/BS (1,0). Custo:
  **50 s/30 s em MPS** (1140 s em CPU; o código oficial é CUDA-only, mas o
  MPS roda com `ACCELERATE_USE_MPS_DEVICE=1` e o vocal correlaciona 0,9996
  com o CPU).
- O **SCNet (MIT, 12,9 MB)** é **4,7 s/30 s** (15 faixas em 70 s): **não melhora**
  a letra nas 9 (0,138 × 0,134 do mix), mas é **o único que não falha na 14**
  (0,222 × 1,0 dos outros) — é o candidato da **feature “só voz”**, não do WER.
- O **mix + large** (0,134) **não é o teto**: o BS mostra que separar pode
  melhorar a letra. O **MIMO BS (MIT)** reproduz o perfil do BS **com licença**
  (0,116) e é o candidato ao texto; o **SCNet** serve à escuta (4,7 s, 12,9 MB,
  não falha na 14), não ao WER.

## ASR: Whisper large vence os Qwen3-ASR testados

Os dois Qwen3-ASR (Apache) foram medidos na faixa 15 com o mesmo trecho e
`language="Portuguese"`:

| ASR | WER (15) | texto | peso |
|---|---|---|---|
| **Whisper large v3 turbo** | **0,107** | mix | 1,6 GB |
| **Qwen3-ASR-1.7B** | 0,250 | “benditos”, “Levante a cruz”, “morre se vivos” | 3,4 GB |
| **Qwen3-ASR-0.6B** | 0,393 | “vendidos”, “nenhuma sofror”, “meninos”, “levatia” | 1,2 GB |

O 1.7B melhora sobre o 0.6B, mas **ainda perde para o mix** e fica **3,5× atrás
do MIMO** (0,071) e **7× do BS** (0,036). Nenhum dos dois serve para substituir
o Whisper large em português cantado neste material. A inferência é rápida
(2,7 s para 30 s em MPS), mas o **runtime é outro** (Transformers, não
`whisper.cpp`) e o ganho não aparece.

**Limites:** 9 músicas; o trecho é escolhido pelo mix; WER de uma janela de
30 s (não a música inteira); o português cantado do BS/Mel é o que está em
jogo. Os 4 instrumentais pedem **gate de presença vocal** antes de transcrever.
O MIMO BS foi medido nas **11 faixas** (coluna da tabela); a 14 falha (1,0) e a
01 é medley, então a média usa as mesmas 9 do restante. A 15 saiu do run em
**CPU** e as outras 14 do run em **MPS**; na 15 os dois vocais correlacionam
**0,9996** e o WER fica em 0,071 nos dois.
