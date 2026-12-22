# audit

Relatórios de **auditoria de segurança** por entrega, em pt-BR e PDF — o contrato é a skill
[`auditoria-de-seguranca`](../../.agents/skills/auditoria-de-seguranca/SKILL.md). Esta é a **fonte única**
desse escopo; o antigo `docs/security-audit/` fica como ponteiro para cá.

- **Um relatório por entrega de épico** (ou por mudança que toque a ponte FFI, exportação/projeção ou segredos).
- **Nome:** `relatorio-auditoria-seguranca.pdf` (ou `<data>-<escopo>.pdf`).
- **Gerador:** `gerar_relatorio.py` nesta pasta — regenere o PDF com ele (venv isolado: `reportlab` + `matplotlib`).
- **Achados acionáveis** viram issues (seção final do PDF) e, se abertos, entram no [PENDING](../PENDING.md).
- **Sem segredos** no relatório: só evidência (`arquivo:linha`) e método.
- **Relatórios por entrega:** `relatorio-auditoria-seguranca.pdf` (2026-12-01, IDOR da biblioteca),
  `2026-12-11-backup-e-restauracao.pdf` (ADR-0034: ZIP não confiável, contenção e conflito) e
  `2026-12-13-integracao-material.pdf` (FFI `classificar_material`, assets e tela de import) e
  `2026-12-14-pareamento-da-banda.pdf` (núcleo Rust do pareamento por QR, ADR-0037: chaves, handshake,
  sessão cifrada; **refeito depois da emenda 1**, chave por par, com o A-1 corrigido) e
  `2026-12-14-ponte-e-transporte-da-banda.pdf` (fatia B da ADR-0037: a ponte FFI do `band_link`, o pareamento em TCP e a sessão
  cifrada em unicast por par; 0 crítico, alto e médio) e
  `2026-12-14-autoridade-e-sucessao-da-banda.pdf` (fatia C da emenda 2: autoridade, condutor, geração e sucessão no núcleo; 0 crítico e alto; 1 médio corrigido na entrega e **1 médio em aberto**) e
  `2026-12-14-resolucao-dos-gaps-da-banda.pdf` (fatia D: o relé, o condutor e a sucessão no transporte, o envio UDP no Windows e o fechamento dos gaps dos três relatórios anteriores; 0 crítico e alto; **o C-4 decidido e o A-11 mitigado, não fechado**) e
  `2026-12-14-telas-e-cofre-da-banda.pdf` (fatia E: a tela Banda, o cofre do sistema, as permissões e a leitura cifrada; 0 crítico, alto e médio em aberto; **o backup do Android, o limite de bytes dos nomes e o convite vencido achados e corrigidos; o A-11 segue mitigado**) — e
  `2026-12-15-fechamento-dos-gaps-da-banda.pdf` (os três gaps de baixo risco da fatia E: **A-11 fechado** para quem age de um endereço só, **N-9 fechado** com o estado já gravado abrindo como antes e **N-12 retratado** por medição; 0 crítico, alto e médio; resíduos informativos N-13 a N-15) e
  `2026-12-15-historico-de-revisoes-da-cifra.pdf` (ADR-0040, fatia 2: a ponte do histórico de revisões e os cinco escritores de cifra; 0 crítico e alto; **1 médio achado e corrigido na entrega** (restaurar parte de uma obra com histórico deixava a biblioteca sem abrir, N-21); em aberto, dois de baixa que são do Backup (N-22 e N-23, anteriores à entrega) e um informativo para a banda (N-24)) e `2026-12-16-notacao-e-scorepage.pdf` (R4 C: a função `notacao_da_analise` na ponte, os bindings regerados e o renderer nativo na `ScorePage`; 0 crítico, alto e médio; observação informativa N-1: reanálise sem cache) e `2026-12-17-polifonia-e-confianca.pdf` (R4: `notacao_polifonica_da_analise`, `informacoes_peso_polifonico`/`instalar_peso_polifonico`, downloader do peso Basic Pitch e `ScorePage` polifônica; 0 crítico, alto e médio; 1 informativa de contenção de `base_dir`/mensagem local) e
  `2026-12-15-a-banda-pela-ascendencia-e-o-backup.pdf` (ADR-0040, fatias 4 e 5: a cifra da banda recebida como revisão pendente e decidida pela ascendência, com hash, pai e autor que não são de confiança, e o Backup que recria o índice e confere cada obra antes de escrever; 0 crítico, alto e médio; **N-22, N-23 e N-24 fechados**, 1 baixa (N-26) e 2 informativas (N-27, N-28) em aberto) e
  `2026-12-21-stems-revisao-3-e-exclusao.pdf` (estéreo 48 kHz reamostrado, revisão 3 do pipeline, chave do mixdown e `excluir_stems`: 0 crítico, alto, médio ou baixo; **N-32 informativo** — mixdowns antigos ficam no disco local, sem serem servidos nem publicados) e
  `2026-12-21-restauracao-idempotente-e-foco-android.pdf` (relink de todo áudio do manifesto ao reaplicar o backup e `JustAudioEngine.tocar()` sem aguardar o fim no Android; 0 crítico, alto, médio, baixo ou informativo novo; **N-32** segue como único informativo) e `2026-12-21-agenda-pacote-e-tabela.pdf` (E-012 B2 — Compartilhar agenda: pacote `.zip` do evento, importação com conflito e tabela agenda × cifra × playlist; 0 crítico, alto, médio ou baixo; **N-33** — cifras no pacote sem o portão de publicação, decisão de produto do dono — e **N-34** — destino da exportação escolhido pelo app, como `backup_criar` — informativos; **N-32** segue) e `2026-12-21-articulacao-na-cifra.pdf` (E-009 H2 — articulação do acorde na cifra renderizada: campo `ChordMark.articulacao` de enum fechado na ponte e renderização em Dart com as constantes `^`, `>` e `<>`; **0 achado**, nenhuma superfície nova de I/O/permissão/segredo; o parser já guardava a marca) e `2026-12-21-varias-bandas-por-musico.pdf` (ADR-0063 — várias bandas e corais por músico: índice no cofre com `banda_id` validado, estado/migração, um `BandaNoApp`/transporte/caixa por vínculo, limites do coral 96/16/256/32, guarda de id de aparelho de 64 bits; **0 crítico/alto/médio/baixo**, **N-35 informativo** — blobs `estado.*` órfãos ao esquecer um índice ilegível sem listagem de chaves no cofre) — o gerador de cada um está ao lado, com a data no nome.

`2026-12-22-entregas-palco-acervo.pdf` (entregas recentes de palco, acervo e agenda: E-006 F1/F3.2/F3.3/F4, E-007 A2, E-012 B1 e S2/F3.1; 0 achados em aberto, com o endurecimento N-36 — metadados em linha única — aplicado na entrega).

`2026-12-22-talkback-de-palco.pdf` (E-006 F3.4 — talkback em texto no protocolo da sessão e no leitor; 0 achados crítico/alto/médio/baixo, **N-37 informativo** — origem do `device` continua no transporte pareado/cifrado da banda; validação de texto 1–160 sem controles no envio e na decodificação, botão só no líder e `Text` simples).

`2026-12-22-pipeline-de-release-manual.pdf` (R5/E-014 P1 — workflow `workflow_dispatch` em runners GitHub-hosted para Android, iOS, macOS, Windows e Linux; 0 achados; validação de tag/versão/matriz, permissões mínimas, actions por SHA, rascunho de Release e artefatos sem assinatura declarados nas notas; executado em 2026-12-22 com 5 artefatos + `.sha256` conferidos no rascunho `v0.1.0-alpha.1`; P2 de assinatura e P3 de lojas ficam com o dono).

`2026-12-22-assinatura-android-e-signpath.pdf` (R5/E-014 P2 — assinatura Android por secrets e Windows pelo SignPath Foundation; 0 achados; keystore temporário chmod 600 com trap/unset, Gradle fail-loud e APK+AAB verificados; artifact temporário SignPath, action v3 por SHA, `actions: read`, `SIGNPATH_ENABLED` explícito, aprovação manual e `Get-AuthenticodeSignature` obrigatório; pendente só de secrets Android e aplicação/aprovação do dono).

`2026-12-22-script-configuracao-release.pdf` (R5/E-014 — `scripts/configurar-release.sh` para secrets Android via STDIN/`keytool` e Workload Identity Federation do Google Play; 0 achados; segredo nunca em argv/temp, validação antes de gravar, provider OIDC restrito a `jefersonlop3s/kentron-music`/`refs/heads/main`, `roles/iam.workloadIdentityUser` para o `principalSet`, sem chave JSON e sem o secret legado; teste hermético com `gh` falso e execuções reais idempotentes; restam convite manual no Play Console e o job de upload P3).

`2026-12-22-publicacao-google-play.pdf` (R5/E-014 P3 — workflow manual `play-publish.yml` e script `publicar_google_play.py` para envio do AAB à Google Play via WIF, sem chave JSON; 0 achados; token OIDC com escopo `androidpublisher` só em ambiente, jobs separados (`preparar` com `contents: write` só para Release em rascunho; `publicar` com `contents: read`/`id-token: write`), checksum + `jarsigner` exigindo `jar verified.`, tag/versão/pacote validados, padrão `internal`/`draft` e `confirm=PUBLICAR` para produção; corrigido o `jarsigner -verify` que retornava 0 para AAB não assinado em `release.yml`/`play-publish.yml`; teste com API falsa e provas negativas verdes; execução real no run `51196023580` verde, com rascunho `versionCode 1` na faixa `internal`; revisão/liberação no Play Console fica com o dono).

O **gate** `tools/auditoria_seguranca.py` roda no `ci-local.sh` e no `pre-push` (`gate_seguranca`); com
`--entrega` ele exige que o relatório exista.

Consulte a [organização documental](../README.md).
