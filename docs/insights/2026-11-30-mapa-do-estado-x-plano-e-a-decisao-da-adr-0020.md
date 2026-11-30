# Mapa do estado × plano × a decisão da ADR-0020

**Data:** 2026-11-30
**Objetivo:** dar ao dono uma visão de uma página — com diagramas Mermaid — do que o **motor** já faz, do que a **integração** entrega, do que o **plano v2.6** previa e do que a **ADR-0020** decide, para a escolha ser feita com consequência e não por impressão.
**Fontes medidas:** `crates/mir_engine/src/` (24 módulos), `crates/kentron_ffi/src/bridge.rs` (15 funções), `apps/kentron_app/lib/src/stage/` (6 telas + `HomeScreen`), `docs/adr/0020-design-das-telas.md`, `docs/adr/0021-estagios-de-entrega-build-alpha-release.md`, `docs/epics/E-003-design-das-telas.md`, `docs/plans/plano-mestre-v2.6.md`, `docs/PENDING.md`, `docs/ROADMAP.md`, `DESIGN.md`.
**O que este documento não é:** não é ADR (não decide) nem épico (não agenda). É o **mapa de decisão** que faltava entre os dois.

> **Nota sobre o "plano v2.6":** o plano executivo vigente é `docs/plans/plano-mestre-v2.6.md`. Os arquivos `plano_mestre_v2_1...v2_4*.html` e `plano_mestre_de_arquitetura_modular...html` são **histórico de arquitetura** (v2.1–v2.4), não o plano corrente.

---

## 1. O motor: o que existe hoje (Rust)

`crates/mir_engine` tem **24 módulos** e **320 testes passando** (2 ignorados, medido em 2026-11-30). Ele é um **instrumento completo** — roda por CLI — mas **não é um produto** enquanto não atravessa a ponte.

| Módulo | O que faz | Exposto ao app? |
|---|---|---|
| `decode` | lê mp3/m4a/flac/wav **sem ffmpeg** (Symphonia + leitor RIFF próprio) | não |
| `chords` | detecção de acordes por croma, com origem da terça | não (só via cifra pronta) |
| `compasso` | metro, barra em segundos, nível, `grade_confiavel` | não |
| `percussao` / `pecas` | bumbo/caixa/chimbau e peças da bateria | não |
| `baixo` | nota mais grave por trecho e inversão | não |
| `tonality` | centro tonal por perfil e segunda opção | não |
| `structure` | seções da música | não |
| `dynamics` | EBU R128 (LUFS/LRA/pico) | não |
| `spectrum` / `onset` | análise espectral e ataques | não |
| `melody` | F0/classe de altura e dominante | não |
| `motivo` | repetição melódica (contorno invariante) | não |
| `lyrics` / `aderencia` / `fonte` | letra, alinhamento e métrica de cobertura | não |
| `fichas` | identidade de hino e domínio público | não |
| `stems` / `stems_onnx` | separação de fontes (Demucs/ONNX) | não |
| `cauda` | corte de vinheta/prévia no fim do download | não |
| `report` / `sheet` | relatório e montagem da cifra | **sim** (via `read_song`/`transpose_song`) |
| `uso` | relatório de uso do motor | **sim** (`relatorio_de_uso`) |

**O que isso significa:** há muito mais motor do que produto. O app usa a **cifra** (parser/transposição), a **biblioteca**, a **agenda**, o **relatório de uso** e o **portão de publicação** (`pode_publicar`). Todo o resto — áudio, bateria, tom, letra, separação, ASR — vive **fora** do app.

## 2. A integração: o que o app entrega hoje

A ponte `crates/kentron_ffi` expõe **15 funções**:

`parse_song` · `read_song` · `transpose_song` · `parse_musicxml` · `read_musicxml` · `pode_publicar` · `key_choices` · `salvar_na_biblioteca` · `carregar_da_biblioteca` · `listar_biblioteca` · `remover_da_biblioteca` · `listar_agenda` · `salvar_evento_agenda` · `repetir_ultimo_evento` · `relatorio_de_uso`

O app tem **6 telas em `stage/` + a `HomeScreen`** e **103 testes Flutter**; o APK `0.1.0-alpha.1` (arm64-v8a, com `libc++_shared`) instala e abre (medido em 2026-11-30).

| Tela | Fonte na ponte | Estado |
|---|---|---|
| `HomeScreen` | `parse_song` (cifra de exemplo) | funciona; é a tela de prova da ponte |
| `library_page` | `listar`/`salvar`/`carregar`/`remover` | funciona; **adiciona cifra colando ChordPro** (não importa arquivo) |
| `song_reader_page` | `read_song`/`transpose_song`/`key_choices` | funciona; transposição, seções, projeção |
| `projection_page` | bootstrap por URL + `pode_publicar` | funciona; segunda tela por URL |
| `agenda_page` | `listar_agenda` | funciona |
| `agenda_editor_page` | `salvar_evento_agenda`/`repetir_ultimo_evento` | funciona |
| `uso_page` | `relatorio_de_uso` | funciona |

## 3. A fronteira: motor forte, produto raso

Três lacunas explicam por que a ADR-0020 existe:

1. **O app não analisa áudio.** A ponte não expõe MIR, ASR, stems nem `cauda`. O motor de 24 módulos é um instrumento de linha de comando; o produto não o alcança.
2. **O design não é uma camada.** As cores do `DESIGN.md` estão **repetidas como constantes** em `projection_page.dart`, `song_reader_page.dart` e `projection_bootstrap.dart` (`_slateInk`, `_paperWhite`, `_vibrantGold`); não há tema compartilhado. As strings de `library_page` estão **hardcoded em português** (68–210), enquanto o ARB tem ~69 chaves.
3. **A primeira execução é uma tela de exemplo.** Não há onboarding, não há importador: o usuário novo vê a cifra "Exemplo" e precisa colar ChordPro para ter repertório. O onboarding de 3 telas e o importador das 313 músicas estão **aprovados e não implementados**.

---

## 4. O plano v2.6 × a realidade medida

O plano v2.6 é o **executivo**; o `PENDING`/`CONCLUSION` são o estado. O quadro abaixo mostra onde a realidade já passou o plano e onde o plano ficou devendo.

| Bloco | O que o plano v2.6 dizia | Realidade medida (2026-11-30) | Delta |
|---|---|---|---|
| **R0** | 15 testes Rust; CI local; `core_l10n` não integrado; ponte placeholder | tudo isso resolvido; hoje 320 testes Rust | **plano velho** |
| **R1-A** | biblioteca/setlists/Song Bundle **pendentes** | entregues (`bundle_store`, biblioteca, agenda) | **feito** |
| **R1-B** | OpenLyrics e Browser Source **pendentes** | OpenLyrics entregue; projeção/OBS provados | **feito** |
| **R1.1** | MusicXML/ATEX **depois do S5** | parsers MusicXML/ATEX entregues; **S5 (render) não** | **parcial** |
| **R1-C** | leitor/projeção/setlist **pendentes** | entregues; **alpha assistido não executado** | **código feito, portão aberto** |
| **R1-D** | piloto **pendente** | piloto automatizado entregue; **2 abertos** (transposição no OBS, fechar/reabrir) | **parcial** |
| **MIR** | **fora do primeiro release** | motor entregue como instrumento (24 módulos), **fora do app** | **motor à frente, produto atrás** |
| **Agenda** | não existia no plano | leitura e escrita entregues | **fora do plano** |
| **Onboarding/importador** | não existia no plano | aprovados, **não implementados** | **lacuna** |
| **l10n** | Faixa 1 nos ARBs | ARBs consistentes, mas strings hardcoded nas telas | **lacuna** |
| **Pacote Android** | não existia no plano | `0.1.0-alpha.1` instalável (arm64, `libc++_shared`) | **fora do plano** |

**Leitura:** o plano v2.6 está **desatualizado nos dois sentidos** — não registra o que foi entregue (R1.1, R1-B, agenda, pacote) e não nomeia o que hoje é o gargalo real (onboarding/importador, l10n, camada de design). A ADR-0020 é o primeiro documento que olha para o **produto usável**, não para o motor.

---

## 5. Diagramas

### 5.1 Arquitetura: o que atravessa a ponte e o que fica no CLI

```mermaid
graph TD
  subgraph APP["Flutter app — apps/kentron_app"]
    H["HomeScreen<br/>cifra de exemplo"]
    L["library_page"]
    R["song_reader_page"]
    A["agenda_page"]
    AE["agenda_editor_page"]
    P["projection_page"]
    U["uso_page"]
  end
  subgraph FFI["crates/kentron_ffi — cdylib"]
    B["bridge.rs<br/>15 funções"]
  end
  subgraph NOT["crates/notation_bundle"]
    N["ChordPro · MusicXML · ATEX<br/>OpenLyrics"]
  end
  subgraph MIR["crates/mir_engine — 24 módulos"]
    M1["exposto: sheet (pode_publicar)<br/>uso (relatório)"]
    M2["NÃO exposto: chords · compasso<br/>percussão · baixo · tonalidade<br/>letra · stems · cauda · ASR"]
  end
  H --> B
  L --> B
  R --> B
  A --> B
  AE --> B
  P --> B
  U --> B
  B --> N
  B --> M1
  B -. "só CLI hoje" .-> M2
```

### 5.2 Mapa de features: entregue × motor × lacuna

```mermaid
flowchart LR
  classDef done fill:#1f7a4d,color:#fff,stroke:#1f7a4d
  classDef engine fill:#1f4d7a,color:#fff,stroke:#1f4d7a
  classDef gap fill:#7a1f1f,color:#fff,stroke:#7a1f1f
  classDef partial fill:#b36b00,color:#fff,stroke:#b36b00

  subgraph PROD["Produto (app)"]
    D1["Cifra + transposição"]:::done
    D2["Biblioteca + setlists"]:::done
    D3["Agenda leitura/escrita"]:::done
    D4["Projeção por URL"]:::done
    D5["Relatório de uso"]:::done
    D6["Onboarding 3 telas"]:::gap
    D7["Importador 313 músicas"]:::gap
    D8["l10n das telas"]:::gap
    D9["Camada de design/tema"]:::gap
    D10["Alpha assistido (R1-C)"]:::partial
  end
  subgraph MOT["Motor (Rust, CLI)"]
    M1["MIR: acordes, compasso,<br/>bateria, tom, estrutura"]:::engine
    M2["Letra: alinhamento,<br/>aderência, fichas"]:::engine
    M3["Stems/ONNX, cauda,<br/>decode, ASR"]:::engine
  end
  MOT -. "não integrado ao app" .-> PROD
```

### 5.3 Estágios de entrega (ADR-0021, aceita)

```mermaid
flowchart LR
  DEV["Build de desenvolvimento<br/>0.0.0-dev<br/>adb, sem distribuição"]
  ALPHA["Alpha<br/>0.1.0-alpha.N<br/>instalável para testadores"]
  PILOT["Piloto automatizado<br/>R1-D · VM Windows + OBS"]
  REL["Release<br/>1.0.0 · pública"]
  DEV --> ALPHA --> PILOT --> REL
  ALPHA -. "portão R1-C: ensaio assistido" .-> G1["fluxo completo + falhas com diagnóstico<br/>+ dados sobrevivem a fechar/reabrir"]
  PILOT -. "portão R1-D: duas rodadas" .-> G2["hash de pixel + transposição + fechar/reabrir"]
  REL -. "depois da release" .-> LIVE["uso ao vivo realimenta a próxima release"]
```

### 5.4 A decisão da ADR-0020 (árvore)

```mermaid
flowchart TD
  S["ADR-0020: o contrato das telas"] --> Q1{"Quantas telas no escopo?"}
  Q1 -->|"6 — só stage/"| A1["HomeScreen sai do produto<br/>E-003 cobre 6 + onboarding"]
  Q1 -->|"7 — Home + 6"| A2["E-003 cobre 7 + onboarding<br/>título e custo corrigidos"]
  A1 --> Q2{"HomeScreen fica?"}
  A2 --> Q2
  Q2 -->|"fica"| B1["boas-vindas depois do onboarding"]
  Q2 -->|"sai"| B2["1a execução = onboarding<br/>depois = Biblioteca"]
  B1 --> Q3{"Terceira aba"}
  B2 --> Q3
  Q3 -->|"Uso"| C1["relatório do motor na barra"]
  Q3 -->|"Ajustes"| C2["relatório dentro de Ajustes"]
  C1 --> Q4{"Modo de Uso / Home / agenda_editor"}
  C2 --> Q4
  Q4 -->|"estúdio"| D1["consistente com biblioteca/agenda"]
  Q4 -->|"palco"| D2["palco só no leitor/projeção"]
```

---

## 6. A decisão da ADR-0020: os quatro pontos, com consequência

### 6.1 "Seis" × sete telas

| Opção | O que muda | Consequência |
|---|---|---|
| **A — sete telas** (Home + 6 de `stage/`) | título e custo da ADR passam a "sete telas + onboarding" | o escopo do E-003 cresce uma tela; `HomeScreen` ganha contrato explícito |
| **B — seis telas** (só `stage/`) | `HomeScreen` sai do produto; o E-003 cobre 6 + onboarding | some a tela de prova da ponte; a primeira execução passa a ser o onboarding |

**Recomendação:** **A**. O `HomeScreen` existe e funciona; ignorá-lo no contrato deixa a primeira execução sem decisão. Corrigir o número é barato; descobrir depois que a tela de entrada não tem contrato é caro.

### 6.2 O destino do `HomeScreen`

| Opção | O que acontece | Consequência |
|---|---|---|
| **A — fica como boas-vindas** | onboarding na 1ª execução; com dados, abre a Biblioteca; o `HomeScreen` aparece como "sem dados / pular onboarding" | mantém a prova da ponte e uma saída para quem não quer importar |
| **B — sai** | 1ª execução = onboarding; depois = Biblioteca | menos uma tela, mas o usuário sem repertório cai num vazio até concluir o onboarding |
| **C — vira o onboarding** | o `HomeScreen` é substituído pelas 3 telas | uma tela a menos no E-003, mas perde-se a cifra de exemplo como prova viva da ponte |

**Recomendação:** **A**. O `HomeScreen` é a única tela que prova a ponte Rust ↔ Flutter de ponta a ponta; mantê-lo como estado vazio é útil e não custa uma tela nova.

### 6.3 O rótulo da terceira aba

| Opção | O que a aba faz | Consequência |
|---|---|---|
| **"Uso"** | abre o relatório do motor | o rótulo descreve o conteúdo, mas "Uso" não é um destino que o músico procura |
| **"Ajustes"** | abre ajustes; o relatório de uso vira uma seção | mais convencional; exige uma tela de ajustes que ainda não existe |
| **"Relatório"** | abre o relatório | direto, mas estreito para uma aba permanente |

**Recomendação:** **"Ajustes"**, com o relatório de uso como seção. É o único destino que cabe numa barra inferior e cresce com o produto (licença, idioma, versão). Se você preferir não criar a tela de ajustes agora, **"Uso"** é aceitável e reversível.

### 6.4 O modo de `Uso`, `HomeScreen` e `agenda_editor`

| Opção | O que muda | Consequência |
|---|---|---|
| **Estúdio** | fundo claro/neutro, como biblioteca e agenda | consistência com as telas de preparação; o palco fica reservado a leitor/projeção |
| **Palco** | alto contraste também nessas telas | mais contraste, mas o modo palco deixa de significar "é aqui que você toca" |

**Recomendação:** **Estúdio** nas três. O modo palco é uma promessa de uso em performance; estendê-lo a telas de preparação dilui o sinal.

---

## 7. O que a decisão destrava (e o que não destrava)

**Destrava:**
- o **E-003** com escopo fechado (6 ou 7 telas + onboarding);
- o **onboarding** e o **importador** deixam de ser adivinhação;
- a **l10n** ganha a lista de telas e estados onde as chaves vivem;
- a **camada de design** (tema compartilhado) ganha um dono.

**Não destrava sozinha:**
- o **alpha assistido (R1-C)** — depende do seu ensaio;
- o **importador** — depende do arquivo de export (313 músicas), que não está no repositório;
- o **gate do app** — o build do APK ainda não está no pipeline;
- o **iOS** — não revalidado nesta rodada;
- a **release** — segue o portão da ADR-0021/R1-D.

---

## 8. O que o agente recomenda (não é decisão)

1. **Fechar a ADR-0020 como "sete telas + onboarding"**, com o `HomeScreen` como estado vazio/boas-vindas.
2. **Aba "Ajustes"** com o relatório de uso dentro; se você não quiser a tela agora, "Uso" fica como paliativo declarado.
3. **Modo estúdio** em `Uso`, `HomeScreen` e `agenda_editor`; palco só no leitor e na projeção.
4. **Abrir o E-003** com a fase 1 (inventário e fluxos) **antes** de tocar no onboarding.
5. **Registrar no `PENDING`** os quatro pontos como decisão do dono, e no `CHANGELOG` o fecho da ADR-0020.

**O que não fazer:** começar o onboarding/importador sem a ADR aceita — é exatamente o erro que o projeto já pagou quando marcou "R1 completa" sem alpha executado (ver §4).

---

## 9. Limites deste documento

- As descrições dos 24 módulos do motor vêm dos nomes e do que o `PENDING`/`ROADMAP` registram; **não** é uma auditoria de cada módulo.
- O número de testes (320 Rust, 103 Flutter) é o medido em 2026-11-30 na `main` `bce1ce8`.
- O `ARB` tem ~69 chaves (o `check_arb` reporta 5 arquivos consistentes); o número exato de chaves não foi recontado aqui.
- O "plano v2.6" é o `.md`; os `.html` são v2.1–v2.4 (histórico).

## 10. Referências

- [ADR-0020 · Design das telas](../adr/0020-design-das-telas.md)
- [ADR-0021 · Estágios de entrega](../adr/0021-estagios-de-entrega-build-alpha-release.md)
- [E-003 · Design das telas](../epics/E-003-design-das-telas.md)
- [Plano de execução v2.6](../plans/plano-mestre-v2.6.md)
- [DESIGN.md](../../DESIGN.md)
- [PENDING](../PENDING.md) · [ROADMAP](../ROADMAP.md) · [CONCLUSION](../CONCLUSION.md)
- `crates/mir_engine/src/lib.rs` (24 módulos) · `crates/kentron_ffi/src/bridge.rs` (15 funções) · `apps/kentron_app/lib/src/stage/` (6 telas)