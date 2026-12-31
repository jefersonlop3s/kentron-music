# Instruções para agentes de IA — "Kentron"

> Fonte única das instruções do projeto. `GEMINI.md` é symlink para este arquivo; `CLAUDE.md` carrega apenas
> as instruções do RTK e não duplica este conteúdo;
> o Antigravity o recebe pela regra `always_on` em `.agents/rules/`; Codex e OpenCode o leem nativamente.
> Mantenha curto: o que é verificável vira gate, o que é julgamento vira skill.

## Leitura obrigatória

- Organização: [docs/README.md](docs/README.md).
- Arquitetura: [docs/architecture/README.md](docs/architecture/README.md).
- Pendências: [docs/PENDING.md](docs/PENDING.md) — somente trabalho aberto.
- Direção e sequência: [docs/ROADMAP.md](docs/ROADMAP.md).
- Histórico: [docs/CONCLUSION.md](docs/CONCLUSION.md).
- Quadro de trabalho: `.agents/agents_work.md`; configurar fonte canônica quando houver várias sessões.

## Perfil do projeto

- **Topologia**: repositório único (`topology = "repository"` em `.harness.toml`), sem membros
  independentes — um histórico e um conjunto de hooks. O harness não infere isso do nome das pastas.
- **Fronteiras**: workspace Rust (`crates/kentron_ffi`, o núcleo exposto ao app — ADR-0007/ADR-0008),
  app Flutter (`apps/kentron_app`, alvos Android, iOS e Web), pacote de localização
  (`packages/core_l10n`) e ferramentas Python (`tools/`, `scripts/`).
- **Branch principal e remote**: `main`, protegida no guard contra commit direto; único remote
  `origin` (`github.com/jefersonlop3s/kentron-music`).
- **Stack**: Rust 1.97.1 (pinado em `crates/kentron_ffi/rust-toolchain.toml`), Flutter 3.50.1
  (pinado em `.flutter-version`), JDK 21, NDK 28.2.13676358, Gradle 9.5.0, AGP 9.3.1, KGP 2.4.20,
  compileSdk/targetSdk 36, minSdk 24.
- **Comandos reais de validação**: `./scripts/ci-local.sh` (bateria completa, mesma matriz do
  workflow) e `.githooks/pre-push` (gates por push: gitleaks, trivy, semgrep, clippy, testes,
  rustfmt, shellcheck, cargo-deny, ARBs, Flutter). O contrato `[validation]` do `.harness.toml`
  declara o **gitleaks** como validação de toda invocação do `validation.py`; a bateria completa
  fica no hook, não no contrato (decisão de 2026-11-21).
- **Idiomas e locales**: documentação e comunicação em português (Brasil). Os ARBs são nomeados pelo
  **idioma-base** — `en` (en-US), `es` (es-419), `pt` (pt-BR) — porque o `gen-l10n` exige um arquivo
  base para cada idioma (um `pt_BR` sem `pt` faz o gerador abortar); `es_ES` e `pt_PT` sobrescrevem
  as variantes europeias, sem duplicar texto. O dicionário `tools/variantes.tsv` alimenta duas regras
  do gate `arb` (`tools/check_arb.py`): **bloqueia** forma da variante no arquivo base (é o que
  sustenta `pt` = pt-BR, decisão do dono em 2026-11-21) e **avisa** quando a variante não sobrescreve
  uma chave cuja base carrega forma local — o aviso aparece na saída do `pre-push` mesmo quando o
  gate passa, e é radar (não reprova), porque dicionário conhece palavras, não julga frases. A faixa
  1 da ADR-0002 (pt-BR, en-US, es-419) é atendida por essa correspondência.
- **Autoridades de aprovação**: o dono do projeto aprova decisão estrutural (ADR), remoção de
  branches e release.

## Comunicação

- Idioma: português (Brasil). Técnico e direto, sem bajulação.
- Senso crítico: revise a própria sugestão contra o histórico do projeto antes de propor.

## Segurança e soberania

1. **Nenhum fallback silencioso.** Falhou: logue e estoure o erro (fail-loud).
2. **Credenciais** só por ambiente/cofre; nunca no código, em fixture, commit, PR ou log (skill `manuseio-segredos`).
3. **Dependência de sistema ausente**: reproduza o erro, identifique o pacote e siga as permissões e autorizações vigentes do projeto; nunca contorne o requisito silenciosamente.

## Testes e validação

1. Executar os testes necessários ao comportamento alterado e os gates obrigatórios do projeto. Validar integrações reais quando disponíveis; doubles não certificam um serviço ou ambiente real.
2. Escolher ferramenta E2E conforme a interface. Projeto sem interface não precisa de teste de navegador; registrar a razão. **Emulador/simulador é o alvo padrão do E2E** — o celular/aparelho físico é do uso pessoal do dono, não é dispositivo de desenvolvimento: só se justifica quando o teste exige **ação humana da qual o projeto dependa** ou **compatibilidade específica de hardware/SO** (decisão do dono, 2026-12-24). Função tratável e testável em E2E não obriga a usar dispositivo físico.
3. Todo verificador novo é provado no sentido negativo (skill `disciplina-de-validacao`).
4. Bateria completa antes de qualquer push — aplicada pelo `.githooks/pre-push`.
5. **Auditoria de segurança por entrega** (skill `auditoria-de-seguranca`): toda entrega de épico — e mudança que toque a ponte FFI, exportação/projeção ou segredos — roda a auditoria, e o relatório vai para `docs/audit/`. O gate `tools/auditoria_seguranca.py` (`--entrega` exige o relatório em `docs/audit/`) roda no `ci-local.sh` e no `pre-push` (`gate_seguranca`); a prova nos dois sentidos é `scripts/prova-auditoria-seguranca.sh`.
6. **l10n do app — string de interface nasce no ARB** (padrão do dono, 2026-12-01): código **novo** não hardcoda texto de UI; todo texto vem de `packages/core_l10n/lib/l10n/app_{en,pt,es}.arb` (o `check_arb.py` cuida da paridade, o `verificar_l10n.py` de o texto chegar lá). O gate `tools/verificar_l10n.py` — **escopado ao diff**, para a dívida antiga das telas de `stage/` não virar bloqueio retroativo (quita na fase F7) — roda no `ci-local.sh` e no `pre-push` (`gate_l10n`); prova nos dois sentidos em `scripts/prova-verificar-l10n.sh`. O nome da marca é a única string permitida no código.

## Git, gates e release

1. **Branch por trabalho** conforme política do projeto; configurar ramos protegidos no guard.
2. **Cadência**: alterou, commitou — commits atômicos, mensagem com o quê, o porquê e o objetivo. Mudança indivisível em vários arquivos vai num commit só.
3. **Autoria** segue a identidade Git configurada e a política de contribuição. Não alterar identidade global.
4. **Gates locais**: configurar comandos reais em `.harness.toml` antes de ativar `git config core.hooksPath .githooks` em cada clone. Gate reprovou: corrija o código ou o gate (skill `gate-reprovou`). O runner portátil não oferece bypass por variável; escapes do guard e do perfil legado são mecanismos distintos e não certificam validação.
5. **Merge** pelo mecanismo aprovado pelo projeto, com validação do resultado integrado. Adaptador GitHub só se aplica quando essa for a forge; repositório local não exige PR remoto. Não desativar os checks requeridos.
6. **Release**: as releases alpha saem pelo GitHub — versão **`0.1.0-alpha.6`** em `Cargo.toml` e `apps/kentron_app/pubspec.yaml` (com `+build` no app) e na constante exibida em Ajustes; o vocabulário de estágios é o da ADR-0021 (alpha de testadores × V1 produtiva). A primeira entrega prevista é o piloto da R1 (R1-D em `docs/ROADMAP.md`, depois do alpha da R1-C — ADR-0009); o gate `tools/verificar_versao.py` (no `ci-local` e no pre-push) confere a versão semântica nas três fontes antes de qualquer push de versão.
7. **Remote retido até o primeiro épico entregue (decisão do dono, 2026-12-01)**: a `main` **local** integra o trabalho normalmente (`--ff-only`), mas **não se empurra** para `origin` enquanto o primeiro épico não for entregue — o `origin/main` fica **desincronizado de propósito**. Não abrir PR nem publicar por conta própria; os gates locais e o quadro continuam valendo (só o **push** fica retido). **O push é ato do dono.**

## Documentação viva

- `CHANGELOG.md` registra mudanças; `docs/ROADMAP.md` registra sequência. Respeitar arquivos já existentes e definir uma única fonte por escopo.
- **Toda entrega fecha nos dois registros centrais** (PENDING e CONCLUSION), de qualquer tamanho.
- Decisão estrutural: ADR **antes** de executar; GAP de Código não tem ADR; nunca ADR preventiva (skill `governanca-de-decisao`).
- Pressuposto de produto assumido por uma decisão é nomeado na ADR/CHANGELOG.
- Use `classificar-documentacao` ao criar/mover documentos e `encerrar-documentacao` no fechamento. Épicos e ADRs mantêm vínculos nos dois sentidos; IDs e decisões históricas permanecem estáveis.

## Coexistência multi-agente

1. Antes de tarefa não trivial: `git status`/`git diff` nos repositórios alvo e leitura do quadro, quando adotado pelo projeto.
2. Nunca `git add -A`/`.`; confira `git diff --cached --stat` antes do commit.
3. Worktree deriva da referência atualizada escolhida pelo projeto; conferir remote e branch. Sem remote, a referência local é a fonte.
4. `rm`/`mv`/`npm install` em worktree atravessam symlinks: `readlink -f` antes (skill `estado-compartilhado-multi-agente`).
5. Limpeza de branches segue a política e autorização do projeto, com prova de integração e preservação de trabalho exclusivo.
6. Ao terminar: quadro atualizado, se adotado, branches substituídas apagadas e handover. Nome de branch é unidade de trabalho, não escopo — branch de escopo vira segundo trunk e faz sessões lerem o checkout errado (skill `estado-compartilhado-multi-agente` §1c).

## Skills do projeto

**Onde ficam**: skills se criam e se editam só em `.agents/skills/<nome>/SKILL.md`. `.claude/skills` é symlink para `../.agents/skills` (o Claude Code só descobre esse caminho); nunca o transforme em diretório real.

Transversais (carregar sempre): `vies-de-plausibilidade`, `disciplina-de-validacao`, `manuseio-segredos`.

| Skill | Quando ler |
|---|---|
| `empacotamento-rust-flutter` | ao mexer em `crate-type`, toolchain, `hook/build.dart`, ao regerar bindings, ou quando o build falhar com "Unable to find bundle for dynamic library" |
| `higiene-de-dispositivos` | ao terminar prova em emulador/simulador/celular físico (desconectar adb Wi‑Fi/proxy, restaurar tela, APK regular) e ao liberar máquina |
| `e2e-android-fisico` | ao rodar `integration_test` no **emulador** Android (AVD `kentron`, padrão) ou, só quando exige ação humana/compatibilidade, no celular Android físico (proxy Wi‑Fi, tela/moto_freezer, `--no-uninstall`, `just_audio.play()` que não se aguarda) |
| `lote-nao-e-sequencia` | antes de agrupar comandos dependentes num mesmo lote |
| `toolchain-unica` | ao ver aviso de duplicata no doctor ou gate que reprova só num contexto |
| `hinario-e-dominio-publico` | ao ingerir ficha de hinário, ao decidir se um hino pode ter letra no app e ao avaliar a camada de tradução brasileira |
| `captura-e-extracao-de-instrumentos` | ao gravar/separar baixo, guitarra, violão, samplers (IK) e ao interpretar a nota do baixo |
| `modelo-no-pipeline-do-app` | ao treinar/integrar modelo que o app calcula: onsets do app, calibração da confiança, gates (mix, DI, C2/E2), OOF por gravação |
| `teste-cego-de-audio` | ao decidir qualidade de áudio (separador, “só voz”) e antes de escolher modelo por WER/SDR |
| `gate-vocal-e-instrumental` | quando o ASR alucinar em instrumental, janela sem PDF, e antes de cortar/mascarar a cauda |
| `padrao-de-ux` | antes de criar ou mexer em tela, componente, texto, aviso, navegação ou mock do app, e em toda entrega do E-016 |
| `cifra-acorde-por-silaba` | ao mexer na cifra/renderer e quando o acorde aparecer fora da sílaba |
| `separador-onnx-em-rust` | ao exportar separador de áudio para ONNX/ORT, ao lidar com a borda do chunk, e ao investigar stems fora de tempo/cache (estéreo 48 kHz precisa da mesma reamostragem; revisão no cache/mixdown) |
| `ocr-em-digitalizacao` | quando o dado só existe em PDF escaneado (sem camada de texto) |
| `relatorio-de-status` | quando o usuário perguntar "qual o status do projeto", "status", "como está o projeto", "progresso", ou qualquer variação |
| `alfa-assistido-em-flutter-web` | ao planejar teste E2E de Flutter web — o canvas esconde seletores DOM; prefira `flutter test` nativo ou coordenadas de clique |
| `ssh-no-windows` | ao configurar SSH por chave para uma VM Windows, ao depurar "Permission denied (publickey)" com a chave certa no lugar, e antes de escrever `authorized_keys` por PowerShell |
| `guarda-de-transacao-de-ref` | ao escrever ou depurar hook `reference-transaction`; ao ver "APAGARIA a branch main" sem nada apagado; ao ver `error: task 'pack-refs' failed` |
| `auditoria-de-seguranca` | em **toda entrega de épico** e ao mexer na ponte FFI, exportação/projeção ou segredos — as 5 categorias adaptadas à stack (local-first), com relatório em `docs/audit/` |
| `dado-derivado-e-regeneracao` | ao regerar cifra/relatório a partir de resumo, ao transpor, ao mexer em cache derivado (revisão/limpeza) e ao aplicar backup (relink idempotente) |
| `medicao-sem-autoengano` | antes de rodar ou interpretar bench/placar: referência fora do mesmo relógio, fixture podre, agregado que esconde classe, calibração e poder estatístico |
| `release-com-novidades` | ao gerar/lançar/publicar uma release ou pedir as novidades/notas da versão — carrega o CHANGELOG desde a tag anterior na descrição do Release e entrega o resumo curto (≤500 caracteres) para o campo "Novidades" da Google Play |
| `harmonia-tom-e-terca` | ao mexer no tom, no maior/menor ou na cifra por compasso, quando um acorde sair errado, e antes de criar regra harmônica (blue note, IV/V do tom menor, medição antes × depois) |

Toda lição que custou uma sessão vira skill (julgamento) ou gate (mecanismo) — skill `prosa-vira-gate`.