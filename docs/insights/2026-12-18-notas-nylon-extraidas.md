# Notas de nylon extraídas das gravações existentes (2026-12-18)

**Status:** material extraído e tabelado; o áudio e a tabela completa ficam em
`~/Music/kentron-amostras/nylon_notas/` (**fora do repositório**). Substitui a
insistência em gravar nylon: o material existente é suficiente e foi extraído
nota a nota, com nome de nota no arquivo.

## Fontes (29 gravações + Ilona)

- **14** gravações de `~/Music/kentron-amostras/validacao-violaos/violao_nylon/`
  (Yamaha e outros violões de nylon, cortes de performances);
- **15** cortes ao vivo da Ana Vidovic em `~/Music/kentron-amostras/ana-cortes/nylon_ana_*.wav`;
- **1** take da Ilona (Chopin ao violão) convertido de `amostras_nylon` para WAV
  22,05 kHz mono em `/private/tmp/ilona_nylon.wav` (o `libsndfile` não abriu o
  `.m4a` diretamente).

Não entram as capturas `violao_capturas/Violão_...` nem `Violão_aço_...`: são
**violão de aço** (insight 2026-12-13-violao-baixo-b1-e2-medido), não nylon.

## Método

1. Onsets por `librosa.onset.onset_detect` (backtrack), com pelo menos 0,12 s
   entre eventos.
2. Nota candidata: intervalo até o próximo onset, limitado a 2,5 s; só notas com
   **≥ 0,30 s**.
3. Altura: `librosa.yin` (65,4–1568 Hz), mediana entre 50 e 650 ms após o onset;
   só aceita se a mediana estiver a **≤ 55 cents** de um semitono (nome de nota
   pela tabela de 12 classes, C4 = MIDI 60).
4. Gate harmônico: soma da energia dos 4 primeiros harmônicos (±3%) em relação à
   banda 60–2500 Hz, mediana por quadro **≥ 0,25** (descarta ataque ruidoso e
   regiões não tonais).
5. Faixa física do violão: **D2 (MIDI 38) a C6 (MIDI 84)** — notas detectadas
   abaixo de D2 (C2/C#2) foram descartadas como erro de subharmônico.
6. Recorte: 40 ms antes do onset até o fim da nota, fade de 5 ms e **0,40 s de
   silêncio no fim** (o `notas_isoladas` do app exige 300 ms de cauda e a janela
   de features é de 600 ms; sem isso a nota curta não era reconhecida).
7. Limite de **160 notas por gravação**, WAV mono 22,05 kHz PCM 16 bits, arquivo
   nomeado `nylon_<NOTA>_<seq>.wav` (ex.: `nylon_E2_0410.wav`).

Script de extração: `/private/tmp/extrair_nylon.py` (execução local, depende de
librosa/soundfile do venv do projeto). A tabela completa — uma linha por arquivo,
com nota, MIDI, fonte, tipo de origem, início, duração, f0 e confiança — está em
`~/Music/kentron-amostras/nylon_notas/tabela.tsv` (2.076 linhas + cabeçalho); o
resumo por nota em `resumo_notas.tsv`.

## Resultado

**2.076 notas** em **39 notas distintas**, cromáticas de **D2 a E5** (mais de três
oitavas): Counter({'validacao_violaos_nylon': 1533, 'ana_corte': 383, 'ilona_nylon': 160}). Por origem: `validacao_violaos_nylon` 1533 ·
`ana_corte` 383 · `ilona_nylon` 160.

| nota | MIDI | notas | arquivo (exemplo) |
|---|---:|---:|---|
| nota | MIDI | notas | arquivo (exemplo) |
|---|---:|---:|---|
| D2 | 38 | 94 | `nylon_D2_0586.wav` |
| D#2 | 39 | 35 | `nylon_D#2_0149.wav` |
| E2 | 40 | 280 | `nylon_E2_0021.wav` |
| F2 | 41 | 71 | `nylon_F2_0316.wav` |
| F#2 | 42 | 74 | `nylon_F#2_0064.wav` |
| G2 | 43 | 97 | `nylon_G2_0437.wav` |
| G#2 | 44 | 88 | `nylon_G#2_0152.wav` |
| A2 | 45 | 190 | `nylon_A2_0078.wav` |
| A#2 | 46 | 51 | `nylon_A#2_0415.wav` |
| B2 | 47 | 186 | `nylon_B2_0003.wav` |
| C3 | 48 | 59 | `nylon_C3_0071.wav` |
| C#3 | 49 | 35 | `nylon_C#3_0174.wav` |
| D3 | 50 | 49 | `nylon_D3_0189.wav` |
| D#3 | 51 | 32 | `nylon_D#3_0120.wav` |
| E3 | 52 | 65 | `nylon_E3_0019.wav` |
| F3 | 53 | 25 | `nylon_F3_0068.wav` |
| F#3 | 54 | 71 | `nylon_F#3_0008.wav` |
| G3 | 55 | 42 | `nylon_G3_0096.wav` |
| G#3 | 56 | 41 | `nylon_G#3_0166.wav` |
| A3 | 57 | 62 | `nylon_A3_0066.wav` |
| A#3 | 58 | 17 | `nylon_A#3_0052.wav` |
| B3 | 59 | 79 | `nylon_B3_0006.wav` |
| C4 | 60 | 14 | `nylon_C4_0060.wav` |
| C#4 | 61 | 31 | `nylon_C#4_0018.wav` |
| D4 | 62 | 17 | `nylon_D4_0077.wav` |
| D#4 | 63 | 33 | `nylon_D#4_0014.wav` |
| E4 | 64 | 42 | `nylon_E4_0047.wav` |
| F4 | 65 | 8 | `nylon_F4_0658.wav` |
| F#4 | 66 | 49 | `nylon_F#4_0002.wav` |
| G4 | 67 | 26 | `nylon_G4_0075.wav` |
| G#4 | 68 | 35 | `nylon_G#4_0001.wav` |
| A4 | 69 | 25 | `nylon_A4_0236.wav` |
| A#4 | 70 | 2 | `nylon_A#4_1161.wav` |
| B4 | 71 | 15 | `nylon_B4_0235.wav` |
| C5 | 72 | 10 | `nylon_C5_0067.wav` |
| C#5 | 73 | 11 | `nylon_C#5_0015.wav` |
| D5 | 74 | 6 | `nylon_D5_0233.wav` |
| D#5 | 75 | 2 | `nylon_D#5_0352.wav` |
| E5 | 76 | 7 | `nylon_E5_0351.wav` |

## Limites declarados

- O **nome da nota** é a estimativa automática (YIN + gate harmônico); não foi
  conferido nota a nota por ouvido. As gravações são performances (arpejos,
  acordes, reverb), então parte das notas pode ter oitagem ambígua; o rótulo de
  classe (**nylon**) é da fonte e é o que treina o descritor.
- A extração cobre **D2–E5**; F5–C6 não apareceram com confiança no detector
  (não foram inventadas).
- As notas de uma mesma gravação compartilham a fonte; na validação OOF por
  gravação (grupo = fonte) elas ficam sempre do mesmo lado.

## Uso no descritor: bloco de resíduo/ataque e retreino (2026-12-18)

O bloco de resíduo/ataque foi implementado em Rust
(`crates/mir_engine/src/identidade_descritor.rs`: `residuo_da_nota` e
`features_com_residuo_da_nota`, 50 + 5 = 55 features, sem MIDI) e exposto no
exemplo `tabela_residuo` (onsets do app + 55 features + MIDI do YIN). As
features são: `r_flat_atk` (flatness dos 30 ms de ataque), `r_pre_hi` (fração
acima de 4 kHz nos 50 ms antes do onset), `r_perc_hi` (4–10 kHz em 0–50 ms sobre
a energia total de 0–600 ms), `r_res_hi` (4–10 kHz em 50–600 ms sobre o total) e
`r_cauda` (4–10 kHz em 150–300 ms ÷ 0–50 ms). Teste sintético: ruído no ataque
sobe flatness e `perc_hi`; tudo finito.

**Corpus do experimento (reconstruído, 6.059 notas / 140 grupos):**
`nylon` = as 2.133 notas extraídas das 30 fontes (normalizadas pelo **pico da
fonte**, não pelo pico da nota — é o que o app faz com a gravação inteira);
`aço` 1.456 notas em 57 grupos (41 `validacao-violaos/violao_aco` + 16
`violao_capturas`); `piano` 1.863 notas em 23 grupos (3 `validacao-violaos/piano`
+ 2 capturas + 18 covers de `yt-audio` ≤ 8 MB); `electric` 607 notas em 30
grupos (os 30 takes menores de `guitarra_capturas`; os cinco takes longos
`Guitarra_B1,C2…` de 72 MB ficaram fora do experimento). GroupKFold(5) por
gravação/fonte, RandomForest 80 árvores, `StandardScaler`, peso
`1/(contagem classe × oitava)`; a mesma partição para as duas entradas.

**Resultado OOF por grupo (decisão por arquivo/fonte, não por nota):**

| entrada | 4 classes (grupo) | recall por classe | binário piano×corda (grupo) |
|---|---:|---|---:|
| 50 features (base) | **98,57%** (138/140) | aço 55/57 · electric 30/30 · nylon 30/30 · piano 23/23 | **97,14%** (136/140; piano 21/23, corda 115/117) |
| 50 + resíduo (55) | **98,57%** (138/140) | aço 55/57 · electric 30/30 · nylon 30/30 · piano 23/23 | **97,14%** (136/140; piano 21/23, corda 115/117) |
| app atual (ONNX 50, sem retreino) | 70,71% (99/140) | aço 47/57 · electric 28/30 · **nylon 1/30** · piano 23/23 | 96,43% (piano 23/23, corda 112/117) |

Acurácia por nota: base 92,97% · resíduo 93,20% (acima pelo ruído de 0,23 p.p.).
As features de resíduo **separam individualmente** (mediana por grupo, AUC
piano×aço ~0,98 em flatness/`perc_hi`/`res_hi`; nylon×aço 0,70–0,93), mas
**não movem o OOF por grupo** quando somadas às 50 features neste corpus: os
dois erros são os mesmos 2 aço→piano nas duas entradas e o binário empata.
Conclusão honesta: **o bloco de resíduo não foi adotado nos modelos do app**
(o ganho medido é nulo no grupo; a acurácia de nota sobe 0,23 p.p.). O retreino
com as notas extraídas de nylon mostra que **o corpus de nylon é que move o
número** (nylon 30/30 no retreino × 1/30 do modelo antigo neste corpus), mas a
avaliação foi sobre notas recortadas; **trocar os ONNX do app exige ainda
validar nos arquivos originais** (fora deste experimento). Os modelos e assets
do app não foram alterados. **Validado em 2026-12-18:** o retreino treinado nos
cortes não transfere para os arquivos originais (nylon 4/30 grupos; 80,00%);
o OOF direto sobre features extraídas dos arquivos originais dá 92,14%/93,57%
(50/55 features) — ver [validação nos originais](2026-12-18-validacao-do-retreino-nylon-nos-arquivos-originais.md).
