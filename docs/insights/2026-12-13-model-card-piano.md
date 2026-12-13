# Model card — piano primeiro: binário piano × corda (2026-12-13)

**Modelo:** `identidade_piano` · **gate:** [ADR-0017](../adr/0017-separacao-de-bateria-por-modelo.md)
· **decisão de produto:** piano como classe principal (dono, 2026-12-13);
o descritor de 4 classes fica como **segundo estágio**
([model card](2026-12-12-model-card-identidade.md)).

## O que é

O **primeiro estágio** da identidade: decide **piano/teclado × corda** (violão
nylon, violão aço, guitarra elétrica) com **abstenção**. É o treino principal
porque é a decisão que o produto precisa acertar sem falso alarme: o modelo
quase nunca chama uma corda de piano; quando não tem certeza, abstém. Se a
resposta for **corda**, o descritor de 4 classes pode subdividir — mas ele é
secundário.

| item | valor |
|---|---|
| classes | `corda` (0) · `piano` (1) |
| features | **50** por nota (as mesmas do descritor) |
| normalização | **global** (mu/sd do treino), dentro do ONNX; a gravação é normalizada **por pico** antes das features |
| modelo | Random Forest **120 árvores**, folha 1, balanceado por `sample_weight` (classe × oitava) |
| artefato | `modelo_piano_preproc.onnx` — **2.811.842 bytes (2,81 MB)** |
| sha256 | `054e49b8cf0f6a830344715669463a6ffdac54905a97fb5095651cc8a51997e9` |
| entrada ONNX | `raw_features` `[n_notas, 50]` float32, cruas da mesma gravação |
| saída ONNX | `probabilities` `[n_notas, 2]` — coluna 0 `corda`, coluna 1 `piano` |
| paridade ONNX × sklearn | **1,5e-7** (máx. abs.) |

## Dados

- **92 gravações / 13.543 notas** — piano **22** (3.468 notas), corda **70**
  (10.075: aço 41, nylon 15, elétrica 14).
- Material **próprio do dono**; treino interno. **Não se publicam dados nem nomes
  de obras.** Rótulo = instrumento.
- Os 17 covers de piano são **piano acústico real** (confirmado pelo dono em
  2026-12-13); os 3 antigos e as 2 capturas completam a classe.

## Métricas (LOOCV por gravação, decisão por arquivo)

> **Atualização 2026-12-13 (onsets do app):** o modelo foi retreinado nos onsets
> do `notas_isoladas` e com normalização **global**. No pipeline real do app, o
> OOF por gravação dá **97,83% (90/92)**: piano **22/22**, violão **55/56**
> (1 violão→piano), guitarra **13/14** (1 abstenção). O MIDI do YIN entra **só
> no peso de balanceamento** (classe × oitava); a inferência é pitch-free.
> O treino inclui **aumento por pitch bend descendente** (D#2/D2/C#2/C2): as
> versões desafinadas são reconhecidas como guitarra (8/8 in-sample; 11/12 no
> OOF — a escala de braço em C2 é a exceção). As gravações reais das 4 notas
> ficam para a próxima coleta. **Calibração:** ECE 0,082 por nota / 0,100 por
> gravação; Platt do binário 0,008 e multinomial público 0,010, aplicados só à
> confiança exibida (a decisão de 97,83% não muda). A tabela abaixo é a medição histórica na tabela do extrator Python
> (onsets diferentes), mantida como registro.

**AUC 0,9831** · acurácia 94,6% · balanceada 88,6% (no limiar 0,5).

| limiar | piano (recall) | corda (recall) | precisão do piano |
|---|---|---|---|
| 0,40 | **21/22** | 65/70 | 21/26 |
| **0,45** | **18/22** | **69/70** | **18/19** |
| 0,50 | 17/22 | **70/70** | **17/17** |

**Os 4 pianos que faltam em 0,45** (todos acústicos reais, no limite):

| arquivo | p(piano) |
|---|---|
| `captura_piano_extremos_mic` | 0,374 |
| `piano_16` (cover) | 0,400 |
| `piano_14` (cover) | 0,410 |
| `piano_57` | 0,411 |

**O único falso positivo em 0,45:** `C_Am_Fmaj7_G_Braco_60bpm` (0,467) — a
tomada de captador do braço, a mais escura. Em 0,50, **zero**.

## Por que piano primeiro

- O softmax de 4 classes **dilui** a decisão do piano; o binário devolve
  `p(piano)` contínuo e uma porta limpa.
- O erro perigoso — chamar uma corda de piano — é **1/70** em 0,45 e **0/70** em
  0,50. O erro que sobra é o piano que abstém, que é seguro.
- O estágio de corda **não perde** com a separação: o modelo de 3 classes nas
  cordas dá 90,0%/86,9% (nylon 12/15, aço 39/41, elétrica 12/14); o de 4 classes
  já dava 12/15, 39/41, 13/14. A hierarquia simplifica sem degradar.

## Apresentação — taxonomia pública (2026-12-13)

O dono decidiu que **nylon e aço são "violão"** na tela; a subdivisão fica no
motor ([ADR-0019, emenda 2026-12-13](../adr/0019-identidade-de-instrumento.md)).

- **p(piano) ≥ 0,50** → **piano** (17/22; 5 abstêm).
- Abaixo disso, se a classe de corda tiver confiança **≥ 0,45** → **violão** ou
  **guitarra elétrica**.
- Sem confiança nas duas portas → **Indefinido**.
- A projeção pública de 3 classes dá **94,6%** (87/92): piano 18/22, violão
  **56/56**, guitarra 13/14. Os 5 erros públicos são todos **→ violão**; não há
  violão→piano nem violão→guitarra. As 5 trocas nylon×aço **não aparecem**.
- O top-2/top-3 medido (48/53 e 52/53) vale para **piano × violão × guitarra**;
  não se mostram "nylon" e "aço" como hipóteses concorrentes. As probabilidades
  **não são calibradas** (máx. mediana 0,43), então a tela mostra **nomes**, não
  porcentagens.

## O que o modelo não prova

- **Piano externo:** não há conjunto externo de piano. As 22 gravações são
  covers/capturas do próprio corpus; a Ana é nylon e os mixes são banda. O AUC
  0,983 é **calibração interna**, não prova de domínio.
- **Pedal/região:** os 4 misses são pianos acústicos reais; falta o par
  controlado (damper/una corda/prática × p/mf × 3 registros) para saber qual
  mecanismo move a classe.
- **Corda eletrificada:** o único falso positivo em 0,45 é a elétrica de braço;
  o estágio de corda ainda confunde nylon elétrico/transacoustic com aço.
- **V2/V3 (2026-12-13):** o **v2** (global + F0 + rel_f0 + balance + invariantes) dá **96,7%** público (piano 21/22, violão 55/56, guitarra 0 erro; C2 0,938, C6 0,593); o **v3** (102 features + isotônica por oitava) dá **95,65%** e ONNX de **3,28 MB** (`569cc7c3…`). O **v2** é o candidato; a calibração por cadeia é o próximo gate. Ver [v2/v3](2026-12-13-v2-v3-e-material.md).
- **C2/C6 e o piso E2:** o produto não reivindica **C2** para violão/guitarra
  (piso **E2**; abaixo é baixo/contrabaixo; o 7 cordas é manual de partitura). O
  piano C2 continua piano; o C6 continua aceito (topo do violão de 6 cordas).
- **C5:** o piano no mic e o aço compartilham H2/H3; a captura digital do mesmo
  piano vira nylon no 4-class, mas o binário segura (0,531). Ver
  [C5](2026-12-13-c5-piano-aco-nylon.md).
- **Resíduo de ataque:** separa piano × violão (AUC 0,93–0,98) e nylon × aço
  (0,71–0,75); o C4/C5 é lacuna de feature — o ataque distingue, mas as 50
  features diluem a janela. Ver [resíduo](2026-12-13-residuo-de-ataque.md).
- **Integração (2026-12-13):** os dois ONNX viajam como **assets**
  (`apps/kentron_app/assets/models/`), carregados por `rootBundle`; a ponte
  `classificar_material` decodifica, extrai as 50 features e roda o binário + o
  4-class. No **import**, o botão **Identificar instrumento** mostra piano,
  violão ou guitarra elétrica, com abstenção e candidatos; nylon e aço são
  **violão** (ADR-0019). Limiares: piano **0,50**; corda **0,45**.

## Implementação e licença

- Features em Rust: `crates/mir_engine/src/identidade_descritor.rs` (teste
  dourado sintético, tolerância 2%).
- Inferência ORT: `classificar_notas` (o mesmo padrão do `stems_onnx`); a
  entrada é o lote de notas **da mesma gravação**.
- Artefato local: `~/Music/kentron-amostras/modelo-identidade/modelo_piano_preproc.onnx`
  (+ `modelo_piano.joblib`, `metricas_piano.json`).
- **Licença dos pesos:** **proprietária — todos os direitos reservados**
  ([`models/LICENSE`](../../models/LICENSE)); o **código** é Apache-2.0. Os dados
  de treino **não são distribuídos**. Distribuição (bundle × download)
  **pendente** de decisão do dono (ADR-0027).

## Checklist do gate (ADR-0017)

- [x] licença de código e de pesos declarada (`models/MANIFEST.toml`);
- [x] tamanho declarado (**4.259.265 bytes**);
- [x] entrada/saída e formato (ONNX, `ort`);
- [x] determinismo e paridade ONNX × sklearn (**1,5e-7**);
- [x] teste de features herméticas (sinal sintético; sem áudio de terceiro);
- [x] abstenção declarada (limiar 0,45; ADR-0019);
- [x] **distribuição**: **bundle** no app (decisão do dono, 2026-12-13);
- [x] integração na tela/motor (import, botão **Identificar instrumento**).
