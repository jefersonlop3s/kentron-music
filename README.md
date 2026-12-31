# Kentron Music Hub

App livre e local-first para bandas e equipes de louvor: cifras, tablaturas e partituras,
setlists, agenda e escalas, e o palco conectado pela rede local. Multilíngue (pt-BR, es, en).

*Kentron Music Hub is a free, open-source, local-first app (Rust and Flutter) for bands and church
music teams: chord charts, tabs and scores, setlists, scheduling and a connected stage over the
local network. It analyses recordings on the device (chords, tempo, instrument separation and,
experimentally, lyrics) without sending audio to a server. Everything is Apache-2.0, including the
project's own model weights.*

**Estado: alpha.** A versão atual é a `0.1.0-alpha.4`, em teste. O que está feito e o que falta
está em [Pendências](docs/PENDING.md), [Conclusões](docs/CONCLUSION.md) e [Changelog](CHANGELOG.md).

Repositório: `https://github.com/jefersonlop3s/kentron-music`.

## O que o app faz

- Biblioteca de músicas com cifra no formato ChordPro, transposição e diagramas de acorde.
- Modo palco, com rolagem, metrônomo e a banda seguindo o mesmo ponto pela rede local.
- Agenda de eventos, escalas, formações e exportação para calendário.
- Análise de gravações no aparelho: acordes, andamento, separação de instrumentos, tablatura e partitura.
- Backup e restauração em arquivo, sem conta e sem servidor do desenvolvedor.

## Download

As versões alpha estão em [Releases](https://github.com/jefersonlop3s/kentron-music/releases).
Os pacotes de Windows, Linux, macOS (Apple Silicon) e iOS (sem assinatura) saíram pela última vez na
[v0.1.0-alpha.2](https://github.com/jefersonlop3s/kentron-music/releases/tag/v0.1.0-alpha.2); a
`v0.1.0-alpha.4` tem só Android, que também está em teste interno na Google Play.

**Code signing policy:** [docs/code-signing-policy.md](docs/code-signing-policy.md). Free code signing
provided by [SignPath.io](https://about.signpath.io/), certificate by
[SignPath Foundation](https://signpath.org/). A aprovação está pendente: o instalador de Windows
publicado hoje **não é assinado**.

---

## ⚠️ Aviso de Uso e Contribuição
Este projeto é distribuído "como está" (*as-is*), sem garantias de qualquer tipo, expressas ou implícitas. Os mantenedores e contribuidores não assumem responsabilidade por qualquer dano, perda de dados ou problemas operacionais decorrentes do uso do software. O uso deste aplicativo é de inteira responsabilidade do usuário.

---

## Documentos

- [Plano de execução v2.6](docs/plans/plano-mestre-v2.6.md): decisões vigentes, estado real e marcos da R1.
- [Plano mestre v2.5](docs/plano-mestre-v2.5.html): arquitetura, auditoria da v2.4 e histórico.
- [Roadmap](docs/ROADMAP.md) · [Pendências](docs/PENDING.md) · [Conclusões](docs/CONCLUSION.md) · [Changelog](CHANGELOG.md).
- [Política de Privacidade](docs/legal/politica-de-privacidade.md) · [Termo de uso (minuta)](docs/legal/termo-de-uso.md).
- [Arquitetura](docs/architecture/README.md) · [Design System](docs/design-system/README.md).
- [ADR-0001](docs/adr/0001-licenca-apache-2-0.md) licença · [ADR-0002](docs/adr/0002-primeira-release-cifra-e-projecao.md) primeira release · [ADR-0003](docs/adr/0003-nome-de-trabalho.md) nome · [ADR-0004](docs/adr/0004-ci-local-first.md) CI local-first.

## Estrutura

| Caminho | O que é |
|---|---|
| `apps/kentron_app` | O app Flutter (Android, iOS, macOS, Windows, Linux). |
| `crates/notation_bundle` | Modelo canônico de acordes, nomeação, ChordPro e persistência das músicas. |
| `crates/mir_engine` | Do áudio à cifra, à estrutura e à dinâmica. |
| `crates/kentron_ffi` | A ponte Rust ↔ Flutter. |
| `crates/band_link` | O elo seguro da banda na rede local. |
| `crates/stage_clock` | Sincronia de tempo entre os aparelhos. |
| `packages/core_l10n` | Textos e traduções (ARB). |
| `models/` | Manifesto obrigatório dos modelos de IA (licença do código **e** dos pesos). |
| `deny.toml` | Lista de licenças permitidas (`cargo-deny`). |
| `tools/` | Verificadores e conversores. |

## Requisitos

- Rust na versão fixada em `rust-toolchain.toml`, com `cargo`, `clippy`, `rustfmt` e `cargo-deny` (`cargo install cargo-deny --locked`).
- Flutter na versão fixada em `.flutter-version` (3.50.1), canal `stable`. O pipeline falha se a versão instalada divergir. Se o SDK não estiver no `PATH`, use `~/development/flutter/bin/flutter`.
- Python 3 para `tools/check_arb.py`.
- Para mexer na ponte Rust ↔ Flutter, `flutter_rust_bridge_codegen` 2.13.0 — **só** para quem muda
  `crates/kentron_ffi/src/bridge.rs`: os bindings gerados são versionados (ver *Ponte Rust ↔ Flutter*).

O hook de pré-push (`.githooks/pre-push`) executa os portões locais; ferramenta ausente **bloqueia** o push em vez de pular a validação.

## Comandos

Pipeline local completo (portão principal, ADR-0004):

```bash
./scripts/ci-local.sh
```

```bash
cargo test --workspace
```

```bash
cargo clippy --workspace --all-targets -- -D warnings
```

```bash
python3 tools/check_arb.py
```

```bash
cargo deny check
```

```bash
cd apps/kentron_app && flutter pub get && flutter analyze && flutter test
```

```bash
cd packages/core_l10n && flutter pub get && flutter gen-l10n
```

## Ponte Rust ↔ Flutter (bindings)

Os bindings de `crates/kentron_ffi/src/bridge.rs` para Dart são **gerados** e **versionados**:

- `crates/kentron_ffi/src/frb_generated.rs` (lado Rust);
- `apps/kentron_app/lib/src/rust/` — `bridge.dart`, `frb_generated.dart`, `frb_generated.io.dart` e `frb_generated.web.dart`.

Eles entram no commit **junto com a mudança que os gerou**, e é isso que faz o **dia a dia não precisar
da ferramenta**: um clone novo compila e testa o app sem instalar nada.

`flutter_rust_bridge_codegen` só é necessária para **quem muda o que a ponte expõe** (função, struct
ou enum em `bridge.rs`):

```bash
cargo install flutter_rust_bridge_codegen --version 2.13.0
flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.yaml
cargo fmt --all
```

O `flutter_rust_bridge.yaml` é a fonte dos caminhos (`rust_input: crate::bridge`,
`rust_root: crates/kentron_ffi`, `dart_output: apps/kentron_app/lib/src/rust`) — os comandos acima
rodam da raiz do repositório.

Três coisas que o gate cobra:

- a versão do gerador é **fixa**: o crate pede `flutter_rust_bridge = "=2.13.0"`, e 2.13.0 do gerador
  produz código casado com o crate 2.13.0;
- o `cargo fmt --all` depois de gerar **não é opcional**: o rustfmt que o gerador usa não segue a
  edição do crate (2024) e o `cargo fmt --check` do pipeline reprova o arquivo como ele sai;
- quem regera, **formata e commita** o gerado no mesmo commit da mudança de `bridge.rs`.

## Code signing policy

Para o instalador Windows, a assinatura de código é feita pelo **SignPath Foundation** quando a release é aprovada no fluxo manual do workflow de release. Enquanto a aprovação estiver pendente, o instalador continua explicitamente sem assinatura nas notas do rascunho.

Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by [SignPath Foundation](https://signpath.org/).

Papéis, processo de build e declaração de privacidade: [docs/code-signing-policy.md](docs/code-signing-policy.md).

## Licença

[Apache-2.0](LICENSE), para o código e para os pesos próprios ([models/LICENSE](models/LICENSE)).
Modelos de terceiros, fontes e bibliotecas: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
