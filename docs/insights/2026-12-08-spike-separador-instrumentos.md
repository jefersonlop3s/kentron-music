# Spike do separador de instrumentos — SDR no MUSDB18 (2026-12-08)

**Status:** braço 1 medido (o que existe). As famílias (teclado/sopro/cordas) seguem
como pesquisa.

## O que foi medido

**SCNet 4** (int8, 12,9 MB, MIT) no **MUSDB18 7 s sample** (50 faixas, 4 stems com
referência isolada: drums/bass/other/vocals). SDR via `mir_eval`, mono, 3 faixas:

| faixa | drums | bass | other | vocals |
|---|---|---|---|---|
| AM Contra | 7,17 | **3,59** | −1,24 | 9,26 |
| Al James | 5,74 | **8,51** | 3,00 | 8,66 |
| Angels | 6,74 | **6,83** | 4,98 | 8,94 |

**Leitura:** o **vocal** é o forte (8,7–9,3); o **baixo** é **variável**
(3,6–8,5); o **other** (onde caem teclado/sopro/cordas) é o fraco (−1,2–5,0). O
`other` é exatamente a família que o dono quer separar — e é o pior stem.

## O que ainda falta (e é o ponto)

- **Demucs 6** (o app) no mesmo teste: comparar drums/bass/other/vocals; o
  guitar/piano do Demucs não têm referência no MUSDB18 (caem no `other`).
- **SI-SDR** além do SDR (o `mir_eval` dá SDR; o SI-SDR é o número do paper).
- **Famílias** (órgão/pads/lead, sopro, cordas): **não há stem aberto**; o
  `other` do SCNet/Demucs é um saco. O caminho é um **multi-target** (o
  `MultiSourceBSRoformer`/`n_src` do MIMO, ou o Mel-Band multi-target) treinado
  nas famílias, com pesos de licença limpa — **spike de pesquisa**, não entrega.
- **Licença**: o MUSDB18 é **research**; o uso aqui é medição local, não
  distribuição. O mesmo rigor da ADR-0031 para os pesos.

## O que já se sabe (2026-12-02)

- Os stems **não isolam instrumento**: piano −48,7 LUFS, voz no baixo,
  guitarra↔piano no Demucs 6. Medir a precondição no stem antes de concluir.
- O baixo é **classe + afinação**; a oitava é livre.

## Próximo

1. Rodar o **Demucs 6** no mesmo MUSDB 7 s e comparar o SDR por stem.
2. Se o `other` for o gargalo, o spike das **famílias** (multi-target) é o único
   caminho — sem promessa de modelo aberto.
