# Beat This! contra o motor: andamento, compasso e conversão para ONNX (2026-12-28)

Medição pedida pelo dono para a [ADR-0075](../adr/0075-batidas-e-primeiro-tempo-por-rastreador-treinado.md).
Modelo: [CPJKU/beat_this](https://github.com/CPJKU/beat_this) 1.1.0, código e
pesos declarados MIT pelo projeto. PyTorch 2.16 em ambiente temporário.

| Arquivo | Bytes | SHA-256 |
|---|---|---|
| `small0.ckpt` | 8.451.101 | `6074be2c4d490c5f6101fcc374a1ec72ae93456e23bb6019783b849f5dc7d47b` |
| `final0.ckpt` | 81.058.141 | `8c328b45f59d8dd3dff219253ff6a8d6482be57d0133a29140e2febbf8eb8331` |
| `small0` convertido (ONNX) | ~9,5 MB | `c6c97ac085ff6d681685edb8ad3068c2d7325d8526669d108eaf1a22b76237a1` |

## Andamento (certo = até 4% do anotado)

Gabarito fora do treino do modelo: Apple Loops do dono (BPM = batidas gravadas no
arquivo ÷ duração; trechos repetidos até 40 s) e gravações de guitarra a 60 BPM.
O motor é o já corrigido nesta data.

| Conjunto | n | Motor | `small0` | `final0` |
|---|---|---|---|---|
| loops de bateria | 177 | 47% | 77% | 76% |
| loops de outros instrumentos | 354 | 44% | 49% | 53% |
| loops abaixo de 75 BPM | 131 | 26% | 19% | 24% |
| loops de 75 a 100 | 223 | 43% | 52% | 59% |
| loops de 100 a 130 | 160 | 64% | 93% | 92% |
| loops de 130 para cima | 17 | 41% | 100% | 82% |
| gravações a 60 BPM | 16 | 0 | 1 | 2 |

Abaixo de 75 o erro dos três é quase sempre o dobro. O Harmonix Set ficou fora:
está no treino do modelo.

Nas seis músicas do teste (sem BPM confirmado):

| Música | Motor | `small0` | `final0` |
|---|---|---|---|
| Pai nosso | 67 | 67 | 67 |
| Filho do Deus vivo | 135 | 135 | 135 |
| Infinitamente Mais | 97 | 97 | 97 |
| Em Teus Braços | 88 | 88 | 88 |
| Eu Navegarei | 140 | 140 | 70 |
| Quebrantado | 95 | 94 | 94 |

Os dois modelos leem 4 tempos por compasso nas seis, que o dono confirmou `4/4`.

## Compasso fora do `4/4`

17 faixas do [gabarito do dono](2026-12-19-compasso-gabarito-do-dono.tsv) achadas
no disco (46 não estão). São clássicos: algumas podem estar no treino do modelo.
`6/8` conta como certo com 2 ou 6 tempos.

| Grupo | n | Motor | `small0` | `final0` |
|---|---|---|---|---|
| `3/4` | 7 | 6 | 6 | 6 |
| `6/8` | 6 | 0 | 3 | 3 |
| `3/4` ou `6/8` | 1 | 0 | 1 | 1 |
| `4/4` | 3 | 3 | 3 | 3 |

## Conversão

`torch.onnx.export(..., opset_version=17, dynamo=False)`, entrada `spect`
`[1, 1500, 128]`, saídas `beat` e `downbeat`. O exportador novo do PyTorch falha
neste ambiente (Python 3.15). Só operadores padrão.

- **No runtime do motor (`ort`), só na CPU:** logits iguais aos do PyTorch (até
  `1e-4`) e as mesmas batidas e primeiros tempos nas seis músicas.
- **Sem fixar a CPU**, o `ort` no macOS entrega partes do grafo ao CoreML: os
  logits mudam, a carga leva 5 s e cada bloco fica cerca de 10 vezes mais lento.
- **Do arquivo às batidas em Rust** (decodificador e reamostrador do motor): BPM
  igual; batidas coincidem de 0,91 a 1,00 (F, ±70 ms) e primeiros tempos de 0,88
  a 1,00. O menor é Eu Navegarei. Espectrograma (diferença até `2e-4`) e
  decodificação (mesmo tamanho, sem atraso) batem; resta a reamostragem.
- **Tempo:** 3 a 6 s de modelo por música, 2 threads, neste Mac, mais até 1 s de
  preparo. Celular não medido.
- **Áudio menor que um bloco** completado com zeros muda os logits; no trecho de
  20 s testado as batidas continuaram iguais às do original.

## Preparo e leitura (a portar)

- 22.050 Hz mono; FFT 1024, salto 441 (50 quadros/s), janela de Hann periódica,
  borda refletida, módulo dividido por √1024.
- 128 bandas mel, escala Slaney sem normalizar a área, 30 a 11.000 Hz;
  `ln(1 + 1000·x)`.
- Blocos de 1500 quadros com 6 de borda em cada lado; o último encosta no fim; na
  sobreposição vale o primeiro.
- Batida: máximo em ±3 quadros com logit > 0; picos vizinhos viram a média; cada
  primeiro tempo vai para a batida mais próxima.

## Depois de portado (mesmo dia)

A medida no motor não é a da tabela acima (lá, a moda das contagens em Python):
o período é a média dos intervalos regulares, cada batida ganha um número (a
pulada é preenchida, o meio tempo a mais sai) e a concordância é a fração dos
compassos com a contagem mais frequente.

Um primeiro ajuste por mínimos quadrados na música inteira foi descartado: onde
o modelo alterna pulso e subdivisão ele entortava o BPM (My Favorite Things a
224) e, numa faixa estável, um trecho final inclinava a reta até 1,9 s.

| Música | BPM | Concordância (4 tempos) |
|---|---|---|
| Pai nosso | 67,3 | 0,72 |
| Filho do Deus vivo | 135,1 | 0,95 |
| Infinitamente Mais | 96,8 | 0,99 |
| Em Teus Braços | 87,7 | 0,86 |
| Eu Navegarei | 139,9 | 0,53 (pergunta) |
| Quebrantado | 94,1 | 0,83 |

No gabarito: `3/4` afirmado certo em 6 de 7 (Binky pergunta); `6/8`, 3 certos,
1 lido como 3, Say Something pergunta e Since I've Been Loving You fica com o
DSP; `4/4`, 3 de 3.

## Nas partituras (mesmo dia)

Fração das notas de caixa que caem no 2º e no 4º tempo, na partitura gerada
antes e depois. Serve de indício do primeiro tempo, não de gabarito.

| Música | Antes | Depois |
|---|---|---|
| Pai nosso | 50% | 51% |
| Filho do Deus vivo | 49% | 52% |
| Infinitamente Mais | 68% | 70% |
| Em Teus Braços | 80% | 88% |
| Eu Navegarei | 16% | 17% |
| Quebrantado | 12% | 47% (60 a 85% do compasso 49 ao 112) |

Em Eu Navegarei a caixa cai espalhada pelas 16 posições antes e depois: a grade
dela segue sem confirmação.
