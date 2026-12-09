# O detector de onset, medido: 1 de 6 → 7 de 7, e a identidade em 5/5 (2026-12-09)

**Motivo.** O item **1b** (teclado sustentado) estava bloqueado pelo detector de
onset: a bancada de 6 casos rotulados falhava em **5**. A hipótese registrada era
"precisa de feature nova (padrão espectral do ataque) ou detector treinado".

**O que a bancada mostrou, quando lida em vez de contornada:** os 5 casos
falhavam por **quatro defeitos distintos**, e nenhum deles era falta de feature
nova.

## 1. Os quatro defeitos

| defeito | sintoma medido | causa |
|---|---|---|
| **borda do arquivo** | nota em `0.0` nunca detectada | não existe subida observável na amostra 0 |
| **instante do ataque** | pad de 400 ms reportado em `1.48` (480 ms tarde) | `detectar` devolve o **pico** da novidade, não o **início** da subida |
| **tremolo virando nota** | 21–24 "notas" numa nota só | modulação de amplitude passa por ataque em cada ciclo |
| **ripple do envelope** | pad dava 16 "notas" em 0,01 s e **nenhuma** sobrevivia | vários picos de ripple na mesma subida colidiam no filtro de isolamento |

## 2. A medição que separa (duas dimensões, não uma)

A tentativa anterior usou **uma** dimensão (salto de nível: 35% e depois 25%) e
foi refutada — as distribuições se sobrepunham. Duas dimensões separam:

| caso | **subida** por quadro | **de onde vem** | veredito |
|---|---|---|---|
| pedal (pior ataque real medido) | **23%** | nível alto | ataque |
| decaimento/legato | **75%** | nível alto | ataque |
| percussão | **100%** | silêncio | ataque |
| subida lenta (pad) | 6–11% | **silêncio** | ataque (no início da subida) |
| tremolo 5 Hz | 9–11% | **nível alto** | não é ataque |
| tremolo 2 Hz | 6–8% | nível alto | não é ataque |

Regra implementada (`identidade::instante_do_ataque`):

1. **subida ≥ 18%** num quadro ⇒ ataque instantâneo, instante = pico da novidade;
2. senão, só conta se houver **quadro quieto** (abaixo de 10% do pico) na janela
   de 500 ms antes ⇒ ataque lento, instante = **início da subida**;
3. sem quadro quieto ⇒ **modulação**, não é ataque.

Margem medida: 23% (pior ataque) × 11% (pior modulação) — a fronteira em 18% fica
entre os dois, e a distância é de **2,1×**, não de 5% como na tentativa anterior.

## 3. Nota de borda: convenção, não ataque

Uma nota que já está soando na amostra 0 **não tem subida**: o envelope começa
cheio. Reportá-la exigiria uma convenção que inventa um onset em **todo** arquivo
que começa no meio de uma nota. A bancada passou a **não pedir** essa nota — e o
fato ficou registrado no cabeçalho do exemplo. Quem precisar dela a pede por
nome ("nota de borda"), não disfarçada de ataque.

## 4. Resultado

- **Bancada: 7 de 7** (eram 1 de 6). Casos: decaimento, pedal, percussão, pad,
  tremolo 5 Hz, tremolo 1,25 Hz, silêncio.
- **O pad é reportado em 0,03 s** (esperado 0,00), não mais em 1,48 s.
- A bancada **virou gate**: `ci-local.sh` roda `cargo run --example onset_banco`
  com código de saída como critério. Antes ela não rodava em lugar nenhum.

## 5. A identidade não piorou — melhorou

`familia()` usa `notas_isoladas`, então a régua é o material real. Medido por
`identidade_dump` nos **stems das 5 músicas validadas pelo dono**:

| música | teclado antes | teclado depois |
|---|---|---|
| 05 | `Indefinido` | **`Teclado`** |
| 08 | `Corda` | `Corda` |
| 11 | `Teclado` | `Teclado` |
| 13 | `Corda` | `Corda` |
| 15 | `Teclado` | `Teclado` |

**5 de 5 contra a verdade de escuta** (05, 11 e 15 têm teclado; 08 e 13 não). A
mudança do 05 é **correção**: o teclado dele é `piano + other` e o `piano` lê
`Teclado`; com `Teclado` a presença de +6 dB passa a valer — e o A/B da presença
já tinha melhorado nele. Nas demais 15 stems (piano, guitar, other) **nenhuma**
mudou de família.

Fora do conjunto validado, **duas** famílias mudaram, ambas em material sem
verdade de escuta: `ig_CiakjxsgY3v` (é uma **mix**, onde a família não é portão)
e `yt_dist_soa_od` (`Corda` → `Indefinido`, amostra que o próprio rótulo já
marcava como duvidosa).

## 6. A 1b: medida e **refutada** como "falta de tempo de ataque"

O registro dizia que faltava "o tempo de ataque com janela limitada para separar
1a de 1b". A causa estava certa — `medir_features` media o ataque **amostra a
amostra** (comparava `amostras[antes] > 0,1 × amostras[pico]`, **uma** amostra
com outra) e dava 0 ms em tudo. Corrigido para usar o ataque por quadro da
própria nota, e a busca passou a parar na **planície** (antes, qualquer envelope
plano voltava até o limite e lia 250 ms).

**Corrigido, o número continua 0 ms em todos os arquivos reais** — e agora isso
tem explicação: com quadro de 10 ms o ataque **colapsa na quantização**, e o
órgão de tonewheel (sem *swell*) ataca de uma vez, como o piano. O ataque global
(`ataque::ataque_ms`, o que mediu 579 ms) devolve `None` na maioria dos arquivos
e é ruidoso no resto:

| arquivo | ataque global |
|---|---|
| `orgao_tonewheel_take1` | 884,0 ms |
| `ig_C8ztYqzxbhV` (piano) | 162,5 ms |
| `pad_strings_youtube_120s` | 143,3 ms |
| `captura_piano_extremos_digital` | 46,7 ms |
| `captura_violao_mic` | 29,3 ms |
| `violao_real_escala` | 5,1 ms |
| `ig_Clm` (piano), órgãos, pads, stems | **`None`** |

**Veredito:** o **ataque não separa 1a de 1b** neste material — nem por nota, nem
global. E a distinção é **cosmética**: as duas são **classe 1** (teclado), com o
mesmo portão, o mesmo ganho e a mesma presença. Se algum dia importar, a feature
teria de ser a **curva de decaimento** (exponencial × plana), não o ataque.

## 7. O que isso **não** resolve

- **A 1b continua bloqueada**, e o bloqueio agora tem nome: `medir_features`
  mede o tempo de ataque **amostra a amostra** (`audio.amostras[antes] > 0.1 *
  audio.amostras[pico]`), contra **uma** amostra — dá **0 ms em qualquer nota**,
  inclusive no órgão. A regra `ataque_ms >= ATAQUE_LENTO_MS` nunca dispara. O
  núcleo já tem `ataque::ataque_ms` (envelope por quadro, provado em 6,7 / 9,3 /
  10,0 / **579,3 ms**); o defeito é a reimplementação em `medir_features`.
- **A borda do arquivo** segue sem nota, por decisão declarada.
- O `ataque_ms` das notas (`Nota::ataque_ms`) continua limitado a 250 ms — o
  limite existe para o pedal não voltar segundos, e não muda aqui.
