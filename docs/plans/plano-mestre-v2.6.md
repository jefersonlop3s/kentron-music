# Plano de execução v2.6 · Kentron Music Hub

**Status:** vigente para execução. Substitui a v2.5 como referência operacional; a v2.5 permanece como histórico de arquitetura e auditoria.

> **Atualização 2026-11-30 (brief de frontend):** o dono entregou o brief de telas e pediu o replanejamento. O que muda no plano: o inventário de telas passa a ser o do brief (**11 famílias**, [ADR-0023](../adr/0023-inventario-de-telas-e-navegacao.md) — **aceita em 2026-12-01**) com a barra de 5 abas; a **prévia navegável em mock** foi implementada e publicada ([ADR-0024](../adr/0024-previa-de-telas-em-mock.md), [E-004](../epics/E-004-previa-navegavel-das-telas.md)); as integrações ganharam épico próprio com mapa por tela ([E-005](../epics/E-005-integracao-do-motor-no-app.md) — motor/áudio no app; [E-006](../epics/E-006-palco-conectado.md) — cues/mesh/FOH). A sequência de referência segue no [ROADMAP](../ROADMAP.md).
>
> **Ordem de execução (2026-12-01):** a fila vigente é a dos **épicos**, não a sequência nominal das releases — **E-005 (motor → app) → E-004 F7/F8 → E-001 → E-006 → E-003 → E-002 (congelado; material existente suficiente, sem pendência de gravação)**. Ver a seção **"🧭 Ordem de execução vigente"** do [ROADMAP](../ROADMAP.md) e o **§5** abaixo.


## 1. Decisões consolidadas

- Nome do produto: **Kentron Music Hub**; identificador técnico provisório `kentron`.
- Licença: **Apache-2.0**, com aviso explícito de uso "como está" no README.
- UI: metodologia **Impeccable**, com [DESIGN.md](../../DESIGN.md) como fonte de verdade visual.
- Engenharia assistida: **Sovereign Harness**, com gates locais de segredo, SCA, SAST, tipos, testes e lint.
- CI: **local-first** (ADR-0004). `scripts/ci-local.sh` é o portão principal; o GitHub Actions permanece como rede de segurança em PRs e semanal.
- Repositório: `https://github.com/jefersonlop3s/kentron-music`.
- Branch principal: `main`. O parser ChordPro e a transposição da R1 foram integrados; o restante da R1 segue em branch por unidade de trabalho, derivada da `main`.
- Escopo da R1: a ADR-0002 vale integralmente (`.cho`, `.musicxml`, `.atex`). A **ordem de execução** é cifra primeiro e MusicXML/ATEX no marco R1.1; a redução de escopo proposta na ADR-0005 foi **rejeitada** (2026-11-20).
- Dados musicais canônicos no Rust; tradução apenas na borda Flutter.
- MIR, Matrix/Iroh e índice global ficam fora do primeiro release público.

## 2. Estado real da fundação (R0)

Concluído e publicado na `main`:

- Workspace Rust com `notation_bundle` e 15 testes passando.
- Nomeação de acordes em quatro sistemas, com testes dourados.
- Workspace Flutter/Melos e scaffold de `kentron_app`.
- ARBs da Faixa 1 e validador `tools/check_arb.py`.
- Pipeline local `scripts/ci-local.sh` verde: Rust, licenças, i18n e Flutter. Actions como rede de segurança, sem gatilho em `push` para `main`.
- App Flutter migrado para `material_ui` 1.11.1.
- `cargo clippy`, `cargo fmt`, `cargo deny` e Semgrep sem achados no código do projeto.

Ressalvas abertas:

- Flutter 3.50.1 instalado em `~/development/flutter`; `flutter analyze`, `flutter test` e `flutter gen-l10n` rodaram localmente com sucesso.
- `core_l10n` ainda não está integrado ao app; o pacote não possui `lib/core_l10n.dart`.
- A ponte `flutter_rust_bridge` é apenas um placeholder; não há chamada real Rust ↔ Flutter.
- Pipeline local executado com sucesso; a validação local de Flutter foi executada com sucesso.

## 3. R1 · Cifra, palco local e projeção

> **Nota de estado (2026-12-01):** os marcadores `Feito/Pendente` desta seção refletem o momento em que o plano foi escrito; a **fonte viva de estado é o [ROADMAP](../ROADMAP.md)** (e o [PENDING](../PENDING.md)). R1-A, R1-B, R1-C e R1-D estão **entregues**, com ressalvas pontuais ainda abertas — a matriz de compatibilidade do Holyrics (R1-B), a revisão nativa dos três idiomas (R1-D) e o ensaio do alpha com o dono (R1-C).

### R1-A · Cifra local utilizável

- Parser ChordPro com modelo canônico e testes dourados. **Feito.**
- Fixtures de parser para acordes invertidos, `6/9` e acidentes duplos. **Pendente** (a nomeação já os cobre; falta provar a preservação na leitura do `.cho`).
- Letras multilíngues (projeção bilíngue). **Pendente** em R1-B.
- Biblioteca local, setlists e Song Bundle versionado com exportação/restauração. **Pendente.**
- Transposição e renderização nos quatro sistemas. **Feito** (29 testes, incluindo acordes invertidos, `6/9` e acidentes duplos).
- Testes: unitários, regressivos, exploratórios e de propriedade. **Parcial.**

### R1-B · Projeção manual

- Exportação OpenLyrics com validação XML e arquivos dourados. **Pendente.**
- Matriz de compatibilidade com versões fixadas de Holyrics e outros consumidores. **Pendente.**
- Browser Source para OBS, sem `obs-websocket` neste marco. **Pendente.**
- Testes de paginação, acentos, pseudolocalização e projeção bilíngue. **Pendente.**

### R1-C · Alpha utilizável (portão inicial, ADR-0009)

- Leitor de cifras (Modo Palco) com transposição e setlist. **Pendente.**
- Projeção manual em tela secundária ou janela do OBS. **Pendente.**
- Alpha assistido em um ensaio, com falhas registradas e diagnosticadas. **Pendente.**
- Dados sobrevivem a fechar e reabrir o app. **Pendente.**

### R1-D · Piloto automatizado e release (portão, ADR-0010)

- Piloto automatizado na VM Windows + OBS (Browser Source): abrir, transpor, projetar e navegar. **Pendente.**
- Duas rodadas consecutivas simuladas (substituem os "dois cultos" como espera). **Pendente.**
- Nenhuma perda de dados, crash bloqueante ou falha de projeção. **Pendente.**
- pt-BR, en-US e es-419 revisados por falantes nativos — em paralelo. **Pendente.**
- MusicXML e ATEX ficam para **R1.1**, depois do spike S5 — ordem de execução, não redução de escopo (ADR-0005 rejeitada; ADR-0002 integral).

## 4. Riscos e mitigações

| Risco | Mitigação |
|---|---|
| R1 grande demais | Entregar R1-A, R1-B, R1-C e R1-D como marcos separados. |
| S5 não cobre interoperabilidade | Separar spike de renderização de teste com Holyrics/OpenLyrics/OBS. |
| Sem portão de persistência | Song Bundle v1, migrações e backup por arquivo antes do piloto. |
| Sem spike de relógio/LAN | Spike específico antes da R3. |
| MIR sem métrica de aceite | Dataset lícito, métricas e limiares antes dos spikes. |
| Decisões D1–D9 bloqueando R0 | Apenas decisões imediatas bloqueiam; D3–D8 ficam para as releases afetadas. |
| `cargo-deny` não cobre Dart | Inventário e verificação de licenças Dart no pipeline local. |
| Matriz duplicada (script + workflow) | **Resolvido (2026-11-20):** o workflow não repete a matriz — instala as ferramentas e chama `scripts/ci-local.sh`, que é a fonte de verdade. |
| Política de runners de terceiros | Pipeline local como portão principal; Actions apenas como rede de segurança. |
| Versão do Flutter não fixada | Resolvido: `.flutter-version` (3.50.1) verificado pelo script e espelhado no workflow. |
| `core_l10n` sem verificação | Resolvido: `gen-l10n` + `analyze --no-fatal-infos` na cópia temporária. |
| Depreciação em `core_l10n` | Migrar de `flutter_localizations` para `material_ui` (registrado em `PENDING`). |

## 5. Ordem de execução vigente

**As releases são o mapa do produto; a fila é a dos épicos.** O replanejamento de 2026-11-30/12-01 fixou a ordem abaixo — a lacuna medida *"motor forte, produto raso"* passou **à frente** da sequência nominal `R2 → R3 → R4`.

0. Rodar `./scripts/ci-local.sh` antes de cada push; é o portão principal (ADR-0004).
1. **Já entregue** (registrado para não repetir): `flutter analyze`/`flutter test` no pipeline; `core_l10n` integrado; chamada real Rust ↔ Flutter (`parse_song`, ADR-0007); parser ChordPro; Song Bundle/persistência (ADR-0006); OpenLyrics; projeção por URL e Browser Source do OBS; alpha (R1-C) e piloto automatizado (R1-D). O que resta da R1 é **operacional**: o ensaio do alpha com o dono.
2. **A fila, na ordem:**
   1. **[E-005](../epics/E-005-integracao-do-motor-no-app.md)** — integração do motor no app (áudio → análise → stems → estudo → cifra). A maior lacuna medida; **sem bloqueio externo**.
   2. **[E-004](../epics/E-004-previa-navegavel-das-telas.md) · F7 (l10n) e F8** — a l10n é o **portão para qualquer tela virar produto**; F8 é a revisão/remoção do dono.
   3. **[E-001](../epics/E-001-registro-do-evento-e-alinhamento-metrico.md)** — registro do evento e alinhamento métrico (F3–F5 abertos); alimenta a cifra de E-005.
   4. **[E-006](../epics/E-006-palco-conectado.md)** — palco conectado (R2/R3); depende da **ADR-0022 aceita**, do spike S4 e do crate `band_mesh` (a criar).
   5. **[E-003](../epics/E-003-design-das-telas.md)** — absorvido pela E-004 no escopo de telas.
   6. **[E-002](../epics/E-002-identidade-de-instrumento.md)** — **congelado** (material existente suficiente desde 2026-12-18; sem pendência de gravação).
3. **Sem mudança de alvo:** a ADR-0002 e o escopo das releases permanecem integrais — mudou a **sequência**, não o escopo. A ordem viva está no [ROADMAP](../ROADMAP.md).

> **Nota de 2026-12-19 ([ADR-0061](../adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)):** o que restou de OpenLyrics/OpenLP/Holyrics + OBS (matrizes de compatibilidade, pacote de exportação, túneis de mídia, integração OBS/`obs-websocket` e dependentes como a família Projeção & FOH da E-004 F8.2) sai da V1 e vai para a [E-013](../epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md), **pending, depois da V1**; R3 (Palco ao Vivo) e fases relacionadas ficam à frente. A fila viva é o [ROADMAP](../ROADMAP.md).
