# Bancada de onset + ataque: release no gate, ataque único por nota (2026-12-18)

**Item 1 da Pesquisa do motor.** O critério já fixado era: (1) release não gera
onset; (2) tremolo não gera onset; (3) ataque real, mesmo lento (~400 ms), gera
onset no início da subida; e uma única implementação de ataque 10%→90% testada
em piano, pad e tonewheel.

## O que estava feito (2026-12-09) e o que faltava

- A bancada `onset_banco` estava em **7/7** e era gate no `ci-local`, mas não
  tinha o caso explícito de **release** do critério (só decaimento/legato e
  piano com pedal).
- `ataque.rs` tinha a implementação 10%→90% (envelope de RMS de 0,67 ms) e um
  teste local das amostras `piano_C4/violao_C4/metal_C4/orgao_C4`; as capturas
  `pad_strings_youtube_120s.wav` e `orgao_tonewheel_longa.wav` não estavam no
  teste.
- `identidade::notas_internas` ainda media o ataque **inline, em quadros de
  10 ms**, partindo do pico e exigindo "ainda subia": numa nota de ataque curto
  o envelope já está decaindo no quadro seguinte, então dava **0 ms em todo
  material real**. Era uma segunda implementação que contradizia a promessa de
  "uma única".

## O que entrou

1. **`onset_banco` ganhou o caso `pad com release`** (duas notas: subida de
   400 ms, 1 s de sustentação, soltura de 200 ms, silêncio): esperados 2 onsets
   no início de cada subida; o release **não** vira onset. Bancada **8/8**,
   ainda gate do `ci-local`.
2. **Ataque único em `identidade`:** `Nota::ataque_ms` virou `Option<f32>` e
   passa a ser medido por `crate::ataque::Envelope::ataque_ate`, limitado ao
   próximo onset (ou 1 s, o teto do spec) — a conta inline foi removida.
   `medir_features` só usa ataques mensuráveis (`None` não vira 0).
   `Envelope::ataque_ate` ganhou limite de **50 ms de pré-rolagem** antes do
   onset (antes ia 1,2 s para trás e lia a cauda da nota anterior/tremolo como
   um "ataque" de 688 ms no pad; `None` é a resposta honesta para nota que já
   soa acima de 10% do pico).
3. **Testes:** `subida_linear_de_400_ms_mede_320` (sintético, 10%→90% = 320 ms);
   `ataque_lento_do_pad_vira_teclado_sustentado` (pad sintético de 400 ms:
   `familia()` mede ~320 ms e devolve `TecladoSustentado`, provando que a 1b
   deixou de ser inalcançável pela função real); `ataque_nas_capturas`
   (ignorado, material local `~/Music/kentron-amostras`, rodado aqui).

## Medição nas capturas (2026-12-18)

| arquivo | notas isoladas | ataque medido (10%→90%) | mediana | veredito `familia()` |
|---|---:|---|---:|---|
| `captura_piano_extremos_digital.wav` | 90 | 62 notas: 5–69 ms (1 outlier 321 ms) | **9,3 ms** | `Indefinido` (modulação 9,9 > 8) |
| `capturas/pad_strings_youtube_120s.wav` | 94 | 0 (notas sobrepostas/swell, sem 10% limpo) | — | `Indefinido` (modulação 17,0) |
| `capturas/orgao_tonewheel_longa.wav` | 16 | 2: 28 e 167 ms (abaixo de 200 ms) | 167 ms | `Indefinido` |
| `capturas/orgao_tonewheel_take1.wav` (extra) | 26 | 3: 115, 436 e 517 ms | 436 ms | **`TecladoSustentado` (1b)** |
| `captura_sampletank_piano.wav` (extra) | 30 | 19: 7–27 ms | 20,7 ms | `Indefinido` |

A ordem qualitativa é a esperada: piano rápido (~9–21 ms), pad/tonewheel
sustentados com notas sobrepostas e tremolo não têm ataque lento limpo no
`longa`; o take1 tem 3 notas que cruzam 200 ms (o envelope de 100 ms mostra
subida imediata na entrada de cada nota — o valor é de notas com tremolo/cauda
sobreposta, por isso fica declarado como **não confiável para a decisão de
1b**; o veredito 1b do take1 coincide com a natureza sustentada do órgão).

**Refutação de 1b pelo ataque segue de pé:** nenhum dos três arquivos do
critério (piano, pad, tonewheel `longa`) tem ataque ≥ 200 ms mensurável; o
sintético de 400 ms prova que a regra dispara quando existe subida lenta real.

## Provas executadas

- `cargo run -q --release -p mir_engine --example onset_banco` → **8/8**, 0 fora
  do esperado.
- `cargo test -p mir_engine` → **267 + integração verdes** (2 ignorados); os
  dois ignorados de material local rodados à parte: `ataque_nas_capturas` e
  `ataque_de_amostras_reais` (6,7 / 9,3 / 10,0 / 579,3 ms) verdes.
- `cargo clippy -p mir_engine --all-targets -- -D warnings` e `cargo fmt
  --check` limpos.
- **Provas no sentido negativo (mutações):** `fluxo_espectral` trocado por
  diferença absoluta → `onset_banco` reprova (release vira onset); `ataque_ms`
  forçado a 0 como na conta inline antiga → `ataque_lento_do_pad_vira_teclado_sustentado`
  reprova; pré-rolagem de volta a 1,2 s → `ataque_nas_capturas` reprova (o pad
  volta a ler 688 ms).

## Limites

- O ataque das notas sobrepostas/tremolo é abstrato (`None` quando não há
  10% limpo); a refutação de 1b por ataque não muda, e a classe 1b continua
  cosmética (1a/1b têm mesmo portão/ganho/presença).
- Sem verdade de escuta para o take1; o número 436 ms não deve ser usar para
  decidir 1b sem essa conferência.

## Referências

- [Medição de 2026-12-09](2026-12-09-detector-de-onset-medido.md) ·
  [Captura SampleTank](2026-12-09-captura-sampletank.md) ·
  [ADR-0017](../adr/0017-separacao-de-bateria-por-modelo.md) ·
  [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) ·
  [CHANGELOG](../../CHANGELOG.md)
