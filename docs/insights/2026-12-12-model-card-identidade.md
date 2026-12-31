# Model card — descritor de identidade de material (2026-12-12)

> **Atualização 2026-12-13:** o **modelo principal** passa a ser o binário
> [`identidade_piano`](2026-12-13-model-card-piano.md) (**piano × corda**, AUC
> 0,983; 18/22 piano e 69/70 corda em 0,45). Este descritor de 4 classes fica
> como **segundo estágio**, para subdividir a corda. A projeção pública colapsa
> nylon+aço em **violão**: 3 classes dão **94,6%** (87/92), com violão **56/56**
> e os 5 erros todos → violão (ADR-0019, emenda 2026-12-13).

**Modelo:** `identidade_material` · **gate:** [ADR-0017](../adr/0017-separacao-de-bateria-por-modelo.md)
· **saída/abstenção:** [ADR-0019](../adr/0019-identidade-de-instrumento.md) (emenda 2026-12-12).

## O que é

Descritor de **material** — piano, violão nylon, violão aço e guitarra elétrica —
com **abstenção**. Não é identidade de instrumento no produto: a ADR-0019 mantém
a identidade fora até o par acústico × elétrico limpo passar. O modelo devolve
probabilidades por nota; o chamador agrega por gravação e **abstém** abaixo do
limiar.

| item | valor |
|---|---|
| classes | `aco` (aço) · `electric` (elétrica) · `nylon` · `piano` |
| features | **50** por nota (DCT-II orto de 20 coeficientes do log-power + 5 escalares em média/desvio) |
| normalização | **global** (mu/sd do treino), dentro do ONNX; a gravação é normalizada **por pico** antes das features |
| modelo | Random Forest 80 árvores, profundidade 12, folha 5, `class_weight=balanced` |
| artefato | `modelo_material_preproc.onnx` — **5.361.869 bytes (5,36 MB)** |
| sha256 | `99bc0cf0dcaaad0c36b5c0291232f4be1d91b8db8b71fe9a9424817331a4ab49` |
| entrada ONNX | `raw_features` `[n_notas, 50]` float32, features **cruas** da mesma gravação |
| saída ONNX | `probabilities` `[n_notas, 4]` float32, na ordem `aco, electric, nylon, piano` |

> **Atualização 2026-12-13 (port + onsets do app):** o modelo foi retreinado
> nos **onsets do próprio app** (`notas_isoladas`), não nos do extrator Python.
> Com **global + balance**, a decisão pública de dois estágios dá **97,83%
> OOF (90/92), 1 abstenção e 1 violão→piano** — contra **81,5%** do modelo antigo
> no mesmo pipeline. O treino usa as **notas reais** de violão/guitarra em
> **B1–E2** (10 takes): material novo **9/10 OOF** (DI limpo → piano, aberto) e
> **10/10 in-sample**. **Calibração:** ECE público **0,013** (multinomial), só
> na confiança exibida. O resultado in-sample (100%) não é generalização. Ver
> [port e onsets](2026-12-13-port-invariantes-e-app-onsets.md). A receita v2
> completa (F0/rel_f0/invariantes) fica pendente de um estimador de altura; o
> gate C2/E2 depende dele.

## Dados de treino

- **92 gravações / 13.543 notas**: piano **22**, nylon **15**, aço **41**,
  elétrica **14**.
- Material **próprio do dono**; treino interno. **Não se publicam dados nem nomes
  de obras.** Covers/interpretações, quando houver, ficam com referência só local
  e o nome não sai.
- Fora do treino: a Ana Vidovic (15 cortes + 2 min), os mixes de banda e o
  material de teste. Eles são **validação externa**, não treino.

## Métricas (LOOCV por gravação, decisão por arquivo)

**89,1% de acurácia · 87,5% balanceada.**

| verdade \ previsto | aço | elétrica | nylon | piano |
|---|---|---|---|---|
| **aço** (41) | **39** | 0 | 2 | 0 |
| **elétrica** (14) | 0 | **13** | 1 | 0 |
| **nylon** (15) | 3 | 0 | **12** | 0 |
| **piano** (22) | 2 | 0 | 2 | **18** |

**Confiança × abstenção:**

| limiar | cobertura | acurácia no coberto |
|---|---|---|
| 0,40 | 73,9% | 94,1% |
| **0,45** | **42,4%** | **100%** |
| 0,50 | 12,0% | 100% |

**Validação externa:** Ana (nylon ao vivo, 16 cortes) — **2/16 acima de 0,40**;
com **0,45, todos abstêm**. Mix Little Wing: `maxp` **0,433** — abstém em 0,45.
O gate de mix instrumental continua necessário (a triagem mede voz, não banda).

## Implementação

- **Features em Rust:** `crates/mir_engine/src/identidade_descritor.rs`
  (`features_da_nota`, 50 features; teste dourado sintético em
  `tests/fixtures/identidade50.json`, tolerância **2%** — a diferença medida é
  FFT/janela, não contrato).
- **Inferência ONNX em Rust:** `classificar_notas` via `ort`, mesmo padrão do
  `stems_onnx` (`PreferCPU`, sem arena/memory pattern).
- **Prova de integração:** `cargo run --release --example identidade50 -- <audio.wav> <modelo50_preproc.onnx>`.
- **Integrado como segundo estágio (2026-12-13):** o app usa o binário
  piano-first e, quando a resposta é corda, este 4-class separa **violão ×
  guitarra elétrica**; o detalhe nylon/aço só aparece com evidência forte. A
  chamada é `classificar_material`, no import, com abstenção.

## Licença e distribuição

- **Código:** Apache-2.0 (projeto).
- **Pesos:** modelo próprio, treinado em material do dono; **Apache-2.0** desde
  2026-12-30, antes reservados ([`models/LICENSE`](../../models/LICENSE)).
  A ressalva de que **os dados de treino não são distribuídos** e os nomes de
  obras não são publicados permanece. A **distribuição do peso** (bundle ou
  download) é decisão do dono pela ADR-0027; hoje o artefato é local em
  `~/Music/kentron-amostras/modelo-identidade/`.

## Checklist do gate (ADR-0017)

- [x] licença de código e de pesos declarada (`models/MANIFEST.toml`);
- [x] tamanho declarado (**5.380.580 bytes**);
- [x] entrada/saída e formato (ONNX, `ort`);
- [x] determinismo: mesmo modelo e mesma entrada dão a mesma saída;
- [x] teste de features herméticas (sinal sintético; sem áudio de terceiro);
- [x] abstenção declarada (limiar 0,45; ADR-0019);
- [ ] **distribuição** (bundle/download) — pendente de decisão do dono;
- [ ] integração na tela/motor — pendente da ADR-0019 e do portão.

## O que o modelo não prova

- **Ao vivo/outra sala:** a Ana externa abstém em 0,45; o modelo é de estúdio.
- **Violão × guitarra limpa:** a classe elétrica tem 14 gravações, mas o par
  limpo × acústico ainda não tem validação independente suficiente; a ADR-0019
  manda abster.
- **Piso E2:** o produto não reivindica C2 para violão/guitarra (o 7 cordas é
  manual de partitura); abaixo de E2 é baixo/contrabaixo.
- **C5:** piano, aço e nylon se sobrepõem no C5 (~523 Hz); o aço brilhante pode
  virar elétrica e o piano digital vira nylon no 4-class. Ver
  [C5](2026-12-13-c5-piano-aco-nylon.md).
- **Mix:** o descritor **não** é detector de mix; o gate de mix vem antes.
