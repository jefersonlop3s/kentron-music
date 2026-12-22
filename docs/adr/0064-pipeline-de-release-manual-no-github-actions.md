# ADR-0064: Pipeline de release manual no GitHub Actions (workflow_dispatch, runners GitHub-hosted, cinco plataformas)

**Status**: **ACEITA** pelo dono em 2026-12-22 — decisão no chat: *"Análise no container workspace no ProxMox (ssh workspace), seguindo para `/srv/projects/repositories/sp-ui-shell/` a minha pipeline ci/cd para build de artefatos. Veja o que podemos aproveitar de lá, criando um workflow dispatcher para lançamentos manuais de releases para Android, iOS, MacOS, Windows e Linux. Se precisar levantar no Linux, temos o CT `playwright` para testes e build, sem NPU, mas processamento bruto. Comece a atacar R5, começando pela pipeline."* Correção do dono: *"Runner de Build, GitHub .. não usar meus runner locais"*.
**Data**: 2026-12-22
**Repositório afetado**: kentron-music (`.github/workflows/release.yml`, `scripts/release/`, `apps/kentron_app/linux/`, docs)
**Épico**: [E-014 — Rede Global e Lojas (R5)](../epics/E-014-rede-global-e-lojas.md)
**Referências lidas no workspace**: `sp-ui-shell/.github/workflows/release.yml` (E62/ADR-041: dispatch manual, validação de tag na main, matriz de plataformas, rascunho antes dos builds) e `sp-service/.github/workflows/release.yml` (upload direto no Release da tag, sem `upload-artifact`; manifesto de origem).

## Contexto

O R5 (Rede Global e Lojas) tem quatro etapas no [ROADMAP](../ROADMAP.md): índice harmônico, lojas, backup em nuvem e l10n expandida. Antes de qualquer loja, falta um caminho **reprodutível** para gerar artefatos das cinco plataformas do produto — hoje só existem scripts locais (`scripts/build-android-apk.sh`, `scripts/rodar-macos.sh`, `windows/installer/build.ps1`) e nenhum workflow de release; o `.github/workflows/ci.yml` só roda a bateria de validação. O `apps/kentron_app` tem `android/`, `ios/`, `macos/`, `windows/` e `web/`, mas **não tem `linux/`** e o build Linux é feito no host com `flutter build linux`.

A pipeline do dono no CT `workspace` (`/srv/projects/sovereign-pair/sp-ui-shell/.github/workflows/release.yml`) resolve o mesmo problema para um app Tauri: `workflow_dispatch` apenas, tag validada como ancestral de `origin/main`, `platforms` normalizado/reprovado em lista vazia ou desconhecida, release criada **uma vez** em rascunho no job de plano, jobs de build por plataforma e manifesto de origem no corpo. O `sp-service` acrescenta um detalhe útil de custo: os assets sobem **direto no Release** da tag (`gh release upload`), sem `upload-artifact` (o armazenamento de artefatos do Actions conta no plano Free e cresceu 13,1 GB em 2026-09-19).

O dono corrigiu explicitamente uma coisa: **os runners de build são os GitHub-hosted** (`ubuntu-latest`, `macos-latest`, `windows-latest`), não os runners locais/self-hosted do homelab. O CT `playwright` (Linux, sem NPU) pode ser usado para build/teste sob demanda, mas não é runner da pipeline.

## Decisão

1. **Um único workflow manual, `.github/workflows/release.yml`**, gatilhado **somente** por `workflow_dispatch` (sem `push` de tag nem cascata entre repositórios). Entradas:
   - `tag` (obrigatória): tag existente na `main`, no formato `vX.Y.Z[-pre]` (ex.: `v0.1.0-alpha.1`);
   - `platforms` (obrigatória, padrão `all`): `all` ou lista separada por vírgula entre `android,ios,macos,windows,linux`.
   O workflow normaliza caixa/espaços, remove repetidos e **reprova alto** lista vazia, `all` misturado com nomes ou plataforma desconhecida (`scripts/release/matriz.py`), sem descartar em silêncio o que o dono pediu.

2. **Jobs e runners GitHub-hosted:**
   - `plan` (`ubuntu-latest`): baixa `main` com histórico e tags, valida a tag (`git rev-parse` + ancestral de `origin/main`), roda `tools/verificar_versao.py`, exige `tag == "v" + versão` dos manifestos, calcula a matriz e cria (ou reutiliza) o **Release em rascunho** com notas que declaram o que cada artefato é e o limite de assinatura.
   - `build` (matriz): `android` em `ubuntu-latest` (JDK 21 Temurin, `sdkmanager` instala NDK 28.2.13676358/platform 36/build-tools 36.0.0, Rust 1.97.1 + alvos Android, `scripts/build-android-apk.sh`, APK arm64-v8a); `ios` em `macos-latest` arm64 (`flutter build ios --release --no-codesign`, zip de `Runner.app`); `macos` em `macos-latest` arm64 (`flutter build macos --release`, gate `tools/verificar_macho_apple.py`, `.dmg`); `windows` em `windows-latest` (Inno Setup via Chocolatey, `windows/installer/build.ps1`, instalador `.exe`); `linux` em `ubuntu-latest` (dependências GTK 3/libsecret/lzma, `flutter build linux --release`, bundle `.tar.gz`) — com `linux/` criado por `flutter create --platforms=linux .` no app.
   - Cada job de build instala Flutter 3.50.1 (`subosito/flutter-action` fixado por SHA, arquitetura conforme `runner.arch`), Rust 1.97.1 + alvos da plataforma (`dtolnay/rust-toolchain` fixado por SHA) e cache do Rust; envia os arquivos + `.sha256` para o rascunho via `gh release upload --clobber`.

3. **Segurança e custo:** `permissions` de topo é `contents: read`; só `plan` e `build` recebem `contents: write` para criar/upload no Release; todas as actions são fixadas por SHA; entradas vão por `env` (nunca interpoladas em `run`); o checkout do plano não usa a entrada como `ref` — a tag só é usada pelo checkout dos builds depois de validada; `concurrency` por tag impede dois disparos simultâneos da mesma versão. Nenhum segredo novo é exigido para o build básico; o workflow usa só `secrets.GITHUB_TOKEN` (escopo do repositório). Assets vão direto ao rascunho, sem `upload-artifact`.

4. **O que fica explicitamente fora desta fase (P1):** assinatura de produção Android (`key.properties`/upload key), IPA assinado/TestFlight, Developer ID/notarização macOS, Authenticode Windows e publicação automática nas lojas. Enquanto não houver credenciais do dono (E-014 P2 / E-011), o rascunho **declara** que o APK usa a chave de debug do Gradle, que iOS/macOS estão sem assinatura de distribuição e que Windows está sem Authenticode; o release nasce **draft** e o dono revisa antes de publicar. Nenhum artefato é enviado a loja por este workflow.

5. **Manifesto e rascunho:** as notas do Release registram tag, versão, commit da tag e plataformas; cada artefato sobe com um `.sha256` ao lado e o resumo do job lista tamanhos. A matriz de origem e o resultado do build ficam no `GITHUB_STEP_SUMMARY`; um build que falha deixa o rascunho como está para diagnóstico e nova execução (reutiliza o mesmo release).

## Alternativas consideradas

- **`push` de tag** (como antes no sp-ui-shell): cada tag de versão dispararia builds caros (especialmente macOS) sem decisão do dono; rejeitada, mantendo a lição de E62/ADR-041 — tag marca, dispatch executa.
- **Runners self-hosted do homelab**: rejeitada pelo dono — obriga máquina ligada, aumenta a superfície de credenciais e contraria a diretriz de runners GitHub-hosted para build.
- **`upload-artifact` + job de publicação**: exigiria um sétimo job e armazenamento de artefatos no plano Free; o upload direto ao rascunho do Release já resolve a retenção e é o padrão do sp-service.
- **Assinatura já nesta entrega**: exige cofre/chaves do dono (keystore Android já existe fora do repo, certificado Apple e certificado Windows a decidir) e é decisão de loja (E-014 P2/E-011); rejeitada como bloqueio do P1, mas registrada como próximo passo explícito.
- **Build Linux só no CT playwright**: o CT não tem Flutter/GTK/sudo neste ambiente; o `linux/` do app é o alvo do runner `ubuntu-latest`, e o CT fica como apoio de validação quando instalado.

## Consequências

**Ganhos.** Um comando manual (`gh workflow run release.yml -f tag=v... -f platforms=all`) gera artefatos das cinco plataformas em paralelo, com rascunho de Release, checksums, manifesto de origem e validação de tag/versão. A pipeline é idempotente por tag (reutiliza o rascunho; `--clobber` substitui assets), não usa runners locais e mantém o rascunho como trava humana de publicação. O `linux/` passa a existir no app e o `analysis_options.yaml` o exclui da análise do Dart.

**Custos e riscos.** macOS/iOS rodam em runner macOS (custo de minutos maior); a matriz `all` compila Rust/Flutter cinco vezes (mitigado por cache do Flutter/Rust). O primeiro dispatch real ainda não foi executado (depende de push e de possuir a tag no remoto); falhas de toolchain/OS (Xcode do runner, NDK, Inno Setup) só se confirmam no primeiro run. Os artefatos atuais **não são assinados para loja**; publicar o rascunho sem P2 gera pacotes que exigem liberação manual/Gatekeeper ou não entram nas lojas. O `linux/` é scaffold gerado (`flutter create`) e a UI Linux/desktop real ainda depende das validações de plataforma (E-010) e da matriz de distribuição (`.deb`/`.rpm`/Flatpak/AppImage) numa fase posterior.
