# E-014 · R5 — Rede Global e Lojas: pipeline de release, distribuição e índice

**Aberto em 2026-12-22** por decisão do dono ao iniciar o R5: *"Comece a atacar R5, começando pela pipeline."* Repositório: `kentron-music` (`.github/workflows/release.yml`, `scripts/release/`, `apps/kentron_app`, docs). Responsável: engenharia (pipeline, build e validação) + dono (credenciais, contas, assinatura, lojas e aprovação de publicação).

## Resultado e escopo

**Problema:** o produto já tem os cinco alvos de app (Android, iOS, macOS, Windows e Linux) e scripts locais de build, mas não tem um caminho manual e reproduzível para gerar e reter artefatos de uma versão; também não há `linux/` no app. O R5 (Rede Global e Lojas) do [ROADMAP](../ROADMAP.md) prevê índice harmônico, lojas, backup em nuvem e l10n expandida; sem pipeline não há como entregar builds às lojas/testadores.

**Resultado observável:** um `workflow_dispatch` no GitHub Actions, com runners GitHub-hosted e tag na `main`, gera artefatos por plataforma com checksums em um Release em rascunho, sem usar runners locais e sem publicar sozinho; assinatura e lojas são fases seguintes com credenciais/decisões do dono.

**Inclusões:** workflow de release manual, scripts de matriz/versão, scaffold Linux, documentação (ADR-0064), assinatura Windows via SignPath Foundation e Android via secrets (ADR-0065), limites de assinatura e próximos passos de publicação.
**Exclusões:** credenciais/certificados (dono), envio automático a Google Play/App Store/F-Droid, backend do índice global (spike S6), backup em nuvem e l10n expandida (faixas 2/3).

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **P1 · Pipeline de release manual** | `.github/workflows/release.yml`: `workflow_dispatch` (tag + platforms), validação de tag ancestral da `main` e de versão nos três manifestos, matriz estrita `all,android,ios,macos,windows,linux`, runners GitHub-hosted, build/empacotamento das cinco plataformas, rascunho de Release com manifesto e `.sha256`; `scripts/release/{matriz,versao}.py`; `apps/kentron_app/linux/`; ADR-0064 | decisão do dono (2026-12-22) | **entregue e validado no GitHub Actions em 2026-12-22** — tag `v0.1.0-alpha.1` (`ef92e70f`), rascunho com 5 artefatos + 5 `.sha256` conferidos (runs `51067581940`, `51071257941`, `51074706348`, `51077764089`); correções de runner limpo em `acab1226`/`ef92e70f`/`8fb547aa`; ver [CONCLUSION](../CONCLUSION.md) |
| **P2 · Assinatura e notarização** | Windows via **SignPath Foundation** (política em [`docs/code-signing-policy.md`](../code-signing-policy.md), workflow preparado e desligado por `SIGNPATH_ENABLED`; aplicação/aprovação do dono e release pública exigida); Android via secrets `ANDROID_*` no repositório (Gradle + APK/AAB assinados); Apple (Mac/iOS) adiada por decisão do dono | cofre/chaves e contas do dono; aprovação SignPath Foundation; secrets Android no repositório | **em andamento** — código e runbooks prontos (ADR-0065; Android `ANDROID_KEYSTORE_BASE64`/`ANDROID_KEYSTORE_PASSWORD`/`ANDROID_KEY_ALIAS`/`ANDROID_KEY_PASSWORD`; Windows `SIGNPATH_*`); Windows sem assinatura validado no run `51108067261` (tag `58958195`); secrets Android recriados pelo script `scripts/configurar-release.sh android` (dispatch `51184098776` verde; APK + AAB assinados no rascunho com `.sha256` conferidos); faltam aplicar/aprovar no SignPath e publicar release que cumpra “Released” |
| **P3 · Publicação nas lojas** | Google Play Console (AAB/upload), App Store/TestFlight, F-Droid/Flatpak e instaladores desktop; dossiê de privacidade/criptografia e termo de aceite | P2 + E-011 (termo, privacidade, revisão nativa) + E-006 F5.15 | **em andamento** — **Google Play realizado** (confirmado pelo dono em 2026-12-24); WIF configurado em `kentron-music` pelo script `scripts/configurar-release.sh google-wif` (pool `github-actions`, provider `github`, `roles/iam.workloadIdentityUser`, variáveis `GOOGLE_PLAY_*`; sem chave JSON; runbook [configurar-wif-google-play.md](../runbooks/configurar-wif-google-play.md)); conta de serviço ativada no Play Console com permissão de release; **upload manual implementado** em `.github/workflows/play-publish.yml` + `scripts/release/publicar_google_play.py` (padrão `internal`/`draft`, `production`+`completed` exige `PUBLICAR`, sem JSON; runbook [publicar-google-play.md](../runbooks/publicar-google-play.md)); upload manual executado no run `51196023580` (verde; rascunho `versionCode 1` na faixa `internal`); run `51488610379` verde liberou o `versionCode 2` na faixa `internal` (`completed`); o dono confirmou em 2026-12-24 que **Google Play / registro já foram realizados** (declarações, liberação e registro final na verificação de desenvolvedor do Android). Restam App Store/TestFlight (adiado pelo dono), F-Droid/Flatpak e termo de aceite (E-011 C3) |
| **P4 · Índice harmônico e rede global** | Backend do Índice Harmônico (spike S6), contas/sincronização opcional e l10n expandida (faixas 2/3) | spike S6, ADR-0018/0022, decisões do dono | aberto (R5.1/R5.3/R5.4) |

## Aceites

- **(a)** `workflow_dispatch` com `tag` e `platforms` válidos gera os artefatos das plataformas pedidas em rascunho de Release, com checksum por arquivo e manifesto de origem; `platforms` inválido/vazio ou tag fora da `main`/divergente da versão reprova antes de qualquer build.
- **(b)** O workflow usa **somente runners GitHub-hosted** e actions fixadas por SHA, com `permissions` mínimas (`contents: read` no topo; `contents: write` apenas em `plan` e `build`) e nenhum segredo além de `GITHUB_TOKEN` na fase P1.
- **(c)** `flutter analyze`/`flutter test` e `scripts/ci-local.sh` seguem verdes; `actionlint` e o gate de segurança aceitam o workflow.
- **(d)** P2/P3 só fecham com credenciais e evidências do dono; nenhum artefato não assinado é apresentado como pronto para loja.

## Encerramento

Cada fase fecha com registro em [CONCLUSION](../CONCLUSION.md) e `CHANGELOG.md`; P1 foi executada em runners GitHub-hosted e está registrada com limites declarados (artefatos sem assinatura de loja). P2/P3/P4 ficam em [PENDING](../PENDING.md) com os gates do dono.
