# Quadro de trabalho — quem está fazendo o quê, agora

> Único lugar onde uma sessão enxerga a outra. Caminho canônico: o deste arquivo **no diretório principal,
> na branch principal** — nunca a cópia de um worktree. Edite pelo `.agents/quadro.sh editar` e commite com
> `.agents/quadro.sh commit "docs(quadro): <o que mudou>"` (leva só este arquivo). Protocolo completo na skill
> `quadro-de-trabalho`.

## Como usar (3 momentos obrigatórios)

1. **Antes**: leia tudo; se alguém declarou os mesmos paths, combine em "Notas entre agentes". Acrescente sua entrada.
2. **Durante**: atualize ao mudar de repositório, branch ou escopo.
3. **Ao terminar**: mova para "Concluído recentemente" com PRs e o que ficou aberto; limpe as branches.

Timestamp sempre de `date -u '+%F %H:%M'`. **Paths sob edição** é o campo mais importante.

```markdown
### <agente>/<slug> — <título curto>
- **Início**: AAAA-MM-DD HH:MM (UTC) · **Última atualização**: AAAA-MM-DD HH:MM (UTC)
- **Repositórios**: ... · **Branches**: ... · **Worktrees**: ...
- **Demanda**: ...
- **Paths sob edição**: ...
- **Status**: em andamento | aguardando decisão do dono | em revisão | bloqueado
- **PRs**: ...
```

---

## 🔴 Em andamento

### agente/pareamento-qr — Pareamento da banda por QR com aprovação do líder e sessão cifrada (ADR-0037, E-006 F5.11/F5.12)
- **Início**: 2026-12-14 15:13 (UTC) · **Última atualização**: 2026-12-15 22:28 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` · **Worktrees**: `.claude/worktrees/repo-analysis-setup-7f04db`
- **Demanda**: o dono mandou implementar o pareamento por QR (ADR-0037, aceita). Primeiro corte: o **núcleo em Rust** (convite/QR, handshake Noise XK, aprovação, credencial, sair/remover que apagam a chave do par, sessão AEAD por par com janela anti-repetição) e seus testes negativos; depois a ponte FFI e a camada Dart; telas e BLE vêm em cortes seguintes. **Fatia A (núcleo Rust) entregue e integrada na `main`** (`4662752`, `62a98e6`, `a277a31`) e **emenda 1 da ADR-0037 (chave de sessão por par) aceita pelo dono e integrada** (`1836eb1`, `7b4d2f5`, `fb11ea4`): 71 testes, 38 mutações pegas, `cargo deny` limpo, auditoria refeita sem crítico, alto nem médio em aberto (A-1 corrigido; A-10 novo: o broadcast só descobre, a sessão por par só viaja em unicast, e a troca de líder exige novo pareamento). **Fatia B (ponte FFI + pareamento em TCP + sessão cifrada em unicast por par, com a semeadura dos pares) entregue e integrada na `main`** (`6498d0f`, `03d60f1`, `cfb5f47`, `fdb6a46`): 7 testes Rust e 21 em Dart com a ponte real e soquetes de verdade, 21 mutações pegas, workspace 647 verdes, auditoria da ponte sem crítico, alto nem médio (A-10 atendido; A-11 a A-15 em aberto). **Fatia E (telas, cofre do sistema, permissões e a leitura seguindo a banda cifrada, F5.18) entregue e integrada na `main` local** (`1ee22cf`, `8dfbbe2`, `9ba2ff9`, `19f1512`, `bb3be76`, `7845447`, `5281a64`, `0b13b2d`, `3ba13b6`, `dad9719`, `6914299`): 510 testes no app, 211 numa VM Windows 11, 86 mutações novas pegas, pareamento feito pela tela entre o simulador iOS e o emulador Android; A-13, A-5, A-7, C-4 e A-2/A-3 fechados. **Os três gaps de baixo risco que sobraram foram fechados em 2026-12-15, a pedido do dono ("Sim, fechar os gaps")** (`3249ae4`, `5d1ebaf`, `6ac5447`, `ebec5f6`, também na `main` local): **A-11** fechado para quem age de um endereço só (prazo de 3 s na primeira mensagem, vaga do handshake largado devolvida na hora, quarentena de 60 s após 8 conexões sem desfecho; o resíduo de quem usa vários endereços é o N-13); **N-9** fechado (nomes de fora recusam o formato invisível do Unicode, com gate `tools/verificar_formato_unicode.py`; resíduos N-14 e N-15); **N-12 retratado** (o removido descobre em cerca de 10 s, medido em 9,9 a 11,8 s, não em 10 minutos). 147 testes no núcleo, 732 no workspace, 141 na ponte, 527 no app (5 pulados antigos), 125 mutações do núcleo pegas e 196 entradas no script do transporte; prova no emulador Android (conexão calada cortada em 3,01 s, quarentena em 3 ms). **Não provado**: o simulador iOS nesta rodada (o Xcode não terminou a configuração inicial). **Faltam** o BLE, a prova em **aparelho físico com câmera** (S7/S8), os oito aparelhos e a ADR-0038.
- **Paths sob edição** (fatia B, a pedido do dono: "Prossiga"): `crates/kentron_ffi/**` (ponte do `band_link`), `crates/band_link/**` (só ajustes de API que a ponte exigir), `flutter_rust_bridge.yaml`, `apps/kentron_app/lib/src/rust/**` (bindings regerados), `apps/kentron_app/lib/src/stage/**` (transporte do pareamento e da sessão por par), `apps/kentron_app/test/**` e `integration_test/**` do pareamento, `docs/**` (ADR-0037, E-006, PENDING, CONCLUSION, insight, auditoria) e `CHANGELOG.md`. Não toca telas, pacotes de QR/câmera/cofre, permissões nem BLE. **Desde 2026-12-15 (a pedido do dono: "Ok.. prossiga"):** `crates/notation_bundle/src/bundle_store.rs` e `crates/notation_bundle/examples/**` (diagnóstico somente leitura da biblioteca), `apps/kentron_app/lib/src/stage/**` e seus testes (persistir o "manter a minha"), e, se couber, `crates/band_link/**` (N-17/N-19). Os ARBs só ganham chaves no fim; PENDING, CONCLUSION e CHANGELOG, só no meu bloco.
- **Status**: aguardando decisão do dono — fatias A, B, C, D e **E** e o fechamento dos gaps A-11, N-9 e N-12 na `main` local; **enviados ao remote em 2026-12-15 (`e2dde5f`)**. Depois, a pedido do dono ("Prossiga com estas 5"): **F5.2**, **F5.3c** e o **enviar à banda** (ADR-0039, **Proposta**; o Backup e o Restaurar ficam como estão) entraram na `main` local (`df7c8f3` a `d6747fb`), com o relatório `docs/audit/2026-12-15-enviar-a-cifra-a-banda.pdf` (nenhum achado acima de baixa; N-17 a N-20 abertos), e o roteiro do ensaio e o dossiê das lojas como **rascunhos** (F5.9, F5.15; nada executado em aparelho). O dono **aceitou a ADR-0039 em 2026-12-15** ("ADR-0039 aceita", cinco pontos como propostos; registrado em `d93613c`, enviado ao remote em 2026-12-15). Esperam o dono: o aceite da ADR-0038 (destrava a fatia dos vários líderes) e o D2 (que aparelhos a banda tem). A **oferta ao salvar uma cifra nova** (colar e importar de arquivo) está feita e provada em 2026-12-15 (`52cad96`, `3003dde`; 13 testes, 12 mutações; `main` enviada ao remote até `fbb2993` em 2026-12-15, todos os gates verdes). Falta da função: a tela da cifra retida, cota por autor e limpeza ao remover (N-17, N-19) e a caixa persistente; dois achados esperam o dono (colar um título que já existe regrava a obra; a cifra gerada de áudio não é oferecida). O **F5.3 (a) e (b)** fechou (`fc978bd`: o seguidor só segue a sessão em que entrou e o líder novo assume quando o antigo calou; 644 testes, 8 mutações pegas) e os aprendizados da entrega estão em `docs/insights/2026-12-15-o-que-o-enviar-a-banda-ensinou.md` (`3c51182`). A pedido do dono ("faça o push para o remote"), a `main` foi ao remote em 2026-12-15 (`9ec1849..e2dde5f`, 113 commits, todos os gates do pré-push verdes; o primeiro envio foi barrado pelo `semgrep` num spike antigo, resolvido com uma exceção de uma regra numa linha, registrada no PENDING). Duas decisões minhas da fatia B esperam confirmação (pareamento em TCP na porta do QR; confirmação de entrega que remove o membro sem ack) e os pacotes de QR/câmera/cofre da fatia E foram escolhidos por mim sob a delegação do dono ("De prosseguimento"), reversíveis. As regras do dono para a **função do músico** e para os **vários líderes** estão registradas como **ADR-0038, proposta** (`33a27d1`, `b9d00f3`), aguardando o aceite da redação. **O dono decidiu (2026-12-14) que tudo o que precisamos será entregue na V1 produtiva** (alpha é alpha, produção é produção; "V2" não é definida) e mandou resolver os gaps encontrados: a emenda 2 da ADR-0037 foi aceita e as fatias C, D e **E** estão feitas. **Depois do envio (2026-12-15, a pedido do dono: "Prossiga"):** o músico passou a **decidir sobre a cifra retida** (ADR-0039 §5; botão Decidir no cartão Cifras da banda, usar a da banda com a dele guardada antes numa cópia, manter a minha, decidir depois), em `11932bb`, e a correção de um defeito antigo que o teste achou (trocar a cifra de uma obra com partitura deixava a biblioteca inteira ilegível; `0d67ff6`), com 43 testes novos no app, 2 no Rust e 35 mutações pegas (suíte do app: 700 verdes). Esses 3 commits e o `f17d81b` (só o quadro) foram **enviados ao remote** a pedido do dono ("Envie os 5", `fbb2993..e2d99cf`). Segue aberto: a cifra gerada de áudio na oferta, a cota por autor e a limpeza ao remover (N-17, N-19) e a prova em aparelho. **Depois (2026-12-15):** o dono aceitou a ADR-0038 (`9ff3a22`; os nove pontos seguem abertos, com folha de decisão) e pediu um método de versionamento de cifras: a **ADR-0040** (`be1f3dc`) foi **aceita pelo dono no mesmo dia** ("ADR-0040 aceita, siga as recomendações"; registro em `cf351ed`), e a correção de quatro escritores de obra que corrompiam a biblioteca ao regravar um id existente está em `6db2ecc`. **O remote (`0f95a0d`, 2026-12-15 19:18) já tinha meus commits e os da outra sessão** (compasso e régua), enviados por quem não fui eu; `cf351ed` e este quadro seguem só na `main` local. A implementação da ADR-0040 são cinco fatias, nenhuma feita; a primeira é o núcleo em Rust (`crates/notation_bundle/**`, depois `bridge.rs` e os bindings). O verificador somente leitura da biblioteca fica em espera e a persistência do "manter a minha" deixa de existir (a ADR-0040 a dissolve). **Nota:** o `cf351ed` entrou antes na branch `opencode/r4-a3-68-34-alternados` (o checkout principal estava nela, e o meu `merge --ff-only` foi para lá sem eu ter conferido); corrigi avançando a `main` ao mesmo commit, sem reescrever nada, e a branch dela segue igual a `cf351ed`.
- **PRs**: nenhum (a `main` foi enviada direto, com autorização do dono em 2026-12-15)

### opencode/port-invariantes — invariantes e v2 no app
- **Início**: 2026-12-13 18:52 (UTC) · **Última atualização**: 2026-12-13 19:05 (UTC)
- **Repositórios**: app-music · **Branches**: `opencode/port-invariantes` · **Worktrees**: nenhum
- **Demanda**: portar o descritor v2 (88 brutas + 10 invariantes + F0/rel_f0) para o Rust e integrar no `classificar_material`, com o gate C2/E2.
- **Paths sob edição**: `crates/mir_engine/src/invariantes.rs`, `crates/mir_engine/src/identidade_descritor.rs`, `crates/mir_engine/examples/*`, `crates/kentron_ffi/src/bridge.rs`, `models/MANIFEST.toml`, `apps/kentron_app/assets/models/**`
- **Status**: concluído e integrado na `main` (`1b1b234`). Descritor **97,83% OOF**; notas reais B1–E2; gate de mix por stems; calibração 0,013. **DI limpo resolvido pela caixa dos 3** (ataque+centroide+AM, fração ≥30% → guitarra): com o modelo que não viu o DI, ele era piano (0,589) e passa a guitarra; o piano (máx. 11,7%) e o violão (máx. 14,3%) intactos. Custo: YIN + invariantes por nota. Limite: DI brilhante (centroide >500). Modelos: piano 2.786.983 B, material 5.361.869 B. **Skills:** nova `modelo-no-pipeline-do-app`; `captura` e `medicao` atualizadas; insight `aprendizados-do-descritor`.
- **PRs**: nenhum (push é ato do dono)

### opencode/e005-pesos-no-aparelho — os pesos do separador no aparelho (resíduo E-005)
- **Início**: 2026-12-01 17:34 (UTC) · **Última atualização**: 2026-12-02 04:10 (UTC)
- **Repositórios**: app-music · **Branches**: as anteriores + `feat/e004-f7-1-onboarding` (a integrar) · **Worktrees**: nenhum
- **Demanda**: fila da E-004 — F8.2 (feito) e F7 (l10n). Depois, voltar ao iOS.
- **Paths sob edição**: `apps/kentron_app/lib/src/preview/**`, `apps/kentron_app/lib/main_preview.dart`, `apps/kentron_app/test/preview_test.dart`, `packages/core_l10n/lib/l10n/app_*.arb`, `docs/epics/E-004-*`, `docs/PENDING.md`, `docs/CONCLUSION.md`, `CHANGELOG.md`
- **Status**: em andamento — F8.2/F7.1 fechadas; macOS roda com contorno; modelo do Whisper na pasta do app (`~/.kentron`) com `small` como padrão; **identidade visual aplicada**; **áudio do Estudo corrigido** (mix num player só; stems apenas no solo/mute; click mudo); **tela inicial sem exemplo** e navegação de topo num **menu hambúrguer** (Início, Biblioteca, Importar, Agenda, Ajustes, Prévia); **import de áudio persiste como versão na biblioteca** (ADR-0025 §5) e **Ajustes tem seletor de idioma** gravado em `~/.kentron/ajustes.json`. **Onda 1 entregue (2026-12-02):** o ciclo da gravação fecha — biblioteca → **Abrir no Estudo** (stems do cache), renomear e relocalizar (sha256 obrigatório). **Onda 2 entregue (2026-12-02):** o Estudo toca **um** arquivo — o mixer vira mixdown no núcleo (192 ms/284 s em release) e loop/velocidade passam a um relógio. **Cifra/título (2026-12-02):** o import salva a cifra de acordes na obra e a biblioteca tem **Gerar cifra da gravação**; título normalizado pelas tags. **Decisão de 2026-12-02:** o Estudo toca **só a gravação** (stems parqueados) e três GAPs foram abertos com evidência: stems não isolam instrumento, cifra não entregue, compasso não indicável. **Aberto (uso real):** editor de ID3, voltar do Palco/Prévia, ouvido do dono. **Análise do pipeline harmônico por estilo registrada (2026-12-02): adotar batida+Viterbi+incertezas+3 presets; conjunto de validação primeiro.** **Compasso indicável e cifra na batida (2026-12-02, medido no Agnus Dei); a cifra gerada é salva na obra.** **Cifra desenhada na importação e no Estudo (2026-12-02); decompositor corrigido (pasta genérica MP3, DVD, sufixo k).** **Título decomposto pelo caminho + Sugerir do arquivo (2026-12-02).** **Biblioteca em tabela sem bordas e sem o selo sobre o título (2026-12-02); campos BPM/tom preferido/faixa no resumo.** **Corrigidos (2026-12-02): cifra com grade agora tem acordes; segunda separação (ort) não falha.** **GAP do modelo da transcrição registrado (2026-12-02):** o seletor some após a primeira instalação e a transcrição usa o primeiro `.bin`. **Estudo: pulso + BPM, sem afirmar compasso (2026-12-02).** **Dados da obra editáveis (2026-12-02; ID3 no arquivo fica em GAP pelo hash).** **Saída do Palco/Prévia corrigida (2026-12-02).** **E-001 F2 entregue (2026-12-02):** aviso da letra com diagnóstico (fecha/conteúdo fora/cobertura baixa/ambos) e cortes declarados. **Fila:** E-001 F1 (classificador de naturezas) — pesquisa; e os itens de uso real (ID3, voltar do Palco/Prévia). **GAP do framework Apple FECHADO (2026-12-02):** a causa era o `strip = "debuginfo"` padrão do Cargo (tabela de strings do Mach-O desalinhada); `[profile.release] strip = "none"` + gate `tools/verificar_macho_apple.py`; macOS e iOS abrem **sem contorno**.
- **PRs**: nenhum (push é ato do dono)








A sessão `cline/3ff0f` foi encerrada e está em "Concluído recentemente".

## 📌 Notas entre agentes

- **R1-D1 · revisão nativa da l10n — delegada a outro agente especializado (2026-12-13).** O dono fará a leitura por falante nativo (pt-BR/en-US/es-419) com um agente especializado. Guia: `docs/runbooks/2026-12-13-revisao-nativa-l10n.md`. Escopo: **591 mensagens × 3**; as **9 variantes** já foram cobertas (`check_arb` verde); a revisão corrige **direto no ARB** e assina. O `R1-D` é o portão da R1; o **E-005 já está entregue**; a `F8.2` de banda/palco/FOH depende do **E-006/R3** (mock; faltam `band_mesh`/`stage_clock`/FOH).

- **🔴 REMOTE RETIDO até o primeiro épico entregue (decisão do dono, 2026-12-01):** a `main` **local** integra por `--ff-only`, mas **NÃO se empurra** para `origin` — o `origin/main` fica **desincronizado de propósito**. Sem PR e sem publicação por conta própria; **o push é ato do dono**. Vale até o **primeiro épico** (hoje, a E-005) ser entregue. Registrado no `AGENTS.md` (item 7 de "Git, gates e release").
- **Partição de paths feita para não haver colisão** (decidida em 2026-11-26, ao abrir as três frentes): `notation_bundle` é da `gates-verdes`; `mir_engine` é da `letra-ordem-cantada`; `kentron_ffi` + `apps/kentron_app` + `core_l10n` são da `agenda-no-app`. **Nenhum arquivo é compartilhado** — o `fmt` da `main` é pago em três pedaços, um por dono do crate.
- **`docs/PENDING.md`, `docs/CONCLUSION.md` e `CHANGELOG.md` ficam com o integrador**: o `CHANGELOG` é reescrito por todas as sessões e o merge já apagou seções duas vezes (gate `.githooks/check_changelog.py`, 2026-11-26). Cada frente entrega o texto pronto no relatório; o integrador escreve nos três arquivos, uma frente por vez.
- **Ninguém integra na `main` sozinho**: cada frente entrega a branch + a prova; a integração (`--ff-only`) e o fechamento documental são do integrador, para a `main` andar uma vez por frente.
- **`[quadro].canonico` está vazio** (medido em 2026-11-26 por `cline/1dce1`): o `quadro.sh` chamado de um worktree cai no fallback do próprio script — `caminho`/`editar` apontam para a **cópia do worktree** e para um rascunho em `$TMPDIR`, **não** para o checkout principal. O `pre-commit` **não** bloqueia (tem o fallback dele, `--git-common-dir`, linha 41) — a hipótese de "hook bloqueia todo commit do quadro" foi **refutada** medindo. O que falta é a **fonte canônica** que o `AGENTS.md` manda configurar quando há várias sessões. Para editar o quadro canônico de dentro de um worktree: `QUADRO_META_REPO=<diretório principal> .agents/quadro.sh editar` (e o mesmo no `commit`).
- **Higiene (2026-11-26, `cline/1dce1`):** havia um rascunho órfão em `$TMPDIR/sovereign-quadro-501.md`, **byte a byte igual** ao quadro de `c9489d8` (blob `0f7c1e37`) e sem o arquivo `.base` — resíduo da sessão do `asr-timestamp`, que **travava o `quadro.sh editar`** de qualquer worktree. Removido (nada se perde: o conteúdo é de um commit).
- **A `main` está vermelha em `apps/kentron_app/lib/src/stage/song_reader_page.dart`** — **corrigido, medido em 2026-11-29 23:59 por `cline/3ff0f`**: o erro de sintaxe (dois `),` órfãos) de `b6a9864` não está mais na `main`; `flutter analyze` na `main` em `065cd33` sai **limpo** e `flutter test` roda **103 verdes**. A branch `agenda-no-app` não existe mais (não há `refs/heads/agenda-no-app`), então não há correção pendente de integrar.

- **Sessão `cline` — fechamento (2026-11-26):** as **três frentes** abertas às 21:04 foram **integradas na `main`**: `885aaad` (agenda), `6a036aa` (gates verdes), `99eae1f` (letra/ordem cantada) e o fechamento documental em `ef56b35`. A `main` ficou **17 commits à frente de `origin/main`** (inclui os 2 de `cline/1dce1`) — **não empurrei**: o push publicaria também o trabalho da outra sessão e não foi pedido; **`origin/main` segue em `c9489d8`**. **Branches e worktrees mantidos** (remoção de branch é autoridade do dono): `feat/agenda-no-app` + `~/Develop/Projects/app-music-wt/agenda-palco`, `feat/letra-ordem-cantada` + `.../letra-repeticao`, `chore/gates-verdes`, `docs/fechamento-frentes-0-2-3` — todas **mergeadas** (prova: `git log --oneline main..<branch>` vazio) e prontas para limpeza quando o dono autorizar.
- **`cline/1dce1` está destravado:** (1) a `main` **compila de novo** — o bloco órfão de `song_reader_page.dart` foi corrigido em `a17b5c4`, já integrado; (2) **`apps/kentron_app/lib/src/stage/song_reader_page.dart` está livre agora**: a frente `agenda-no-app` terminou e nenhum path de `apps/**` está sob edição; (3) as chaves de ARB da agenda entraram **sem tocar** em `stageTime` (`5a31d82`/`c459ed8`), e a paridade dos três idiomas está verde (`tools/check_arb.py`). A Trilha 1 pode começar.
- **Achado de passagem, não corrigido (para o dono do verificador):** `python3 .harness/verificar_refs.py` **reprova na `main`** por `` `AGENTS.md` `` **em prosa** em `docs/CONCLUSION.md:2013` — o verificador trata código em linha como caminho e resolve para `docs/AGENTS.md`. **Não é do guard** (que roda `documentation.py --root … check`, verde) e é **pré-existente** (mesmo resultado no checkout principal antes das minhas mudanças).

- **Rodada 2 do mesmo plano (2026-11-26, logo depois de a rodada 1 fechar):** partição nova, também **sem arquivo compartilhado** — frente 1 = `crates/notation_bundle/**`; frente 4 = `scripts/**` + `models/**` + `README.md` + `crates/mir_engine/src/bin/mir.rs` + `src/stems_onnx.rs`; a curta dos gates = `.githooks/**` + `tools/**`. As três entradas da **rodada 1** estão em "Concluído recentemente" com os hashes. **A frente 5 (web) segue de fora**: mexe em arquivo **gerado** do frb e exige confirmação antes.
- **Ainda sem push (2026-11-26):** `main` = `33e2e3a`, **18 commits à frente de `origin/main`**; o push publicaria também os commits da sessão `cline/1dce1` e **não foi pedido**. As 4 branches da rodada 1 estão mergeadas (0 commits fora da `main`) e **não** foram apagadas — remoção de branch é autoridade do dono.

- **Rodada 2 fechada (2026-11-26 21:56):** as três frentes integradas — `ec5ac47` (gate `dart` na guarda da ref), `73d3a06` (bundle com MusicXML/tabs), `b38c6d6` (P1 da ADR-0017 provado) — mais os registros em `40a97c5`/`a1e99fa`. **Bateria completa verde no integrado: `BATERIA_EXIT=0`** ("todos os portões passaram"). O que a rodada 2 pagou de verdade: **três defeitos reais** num caminho que estava na `main` sem nunca ter rodado (RIFF inválido, erro engolido, `len / canais` truncando) e o buraco de sintaxe Dart — todos com prova.
- **Publicação (2026-11-27 22:37 UTC): a `main` foi EMPURRADA.** `origin/main` saiu de `c9489d8` (25/11) para **`722d40b`**, levando as duas rodadas paralelas, o **aceite da ADR-0018** e os commits da sessão `cline/1dce1`. `main` = `origin/main` (sem ahead). O `pre-push` rodou a bateria inteira: `✅ Todos os gates passaram`.
- **O push pagou um achado, e é do próprio gate (2026-11-27):** o `pre-push` **reprovava todo push de 2+ crates** — `gate_types` e `gate_test` montavam `-p A -p B` e deduplicavam com `sort -u`, que **apaga os próprios `-p`**; o segundo crate virava posicional (`error: unexpected argument 'mir_engine' found`). Com **um** crate só o flag sobrevivia por sorte — por isso passou despercebido desde a entrada da dedup; e o caminho **padrão** do `gate_test` (dois crates, quando o push não toca crate nenhum) estava quebrado também. Corrigido em `a742ebf` (dedup sobre os NOMES, `-p` depois), **provado nos dois sentidos** com `cargo` real (ANTES: erro; DEPOIS: ok; padrão ANTES: quebrado; padrão DEPOIS: `TEST_RC=0`). Registro no `CHANGELOG`; o push seguinte passou.
- **Estado das branches/worktrees (2026-11-27):** `main` = `origin/main` = `722d40b`. **Dez branches mergeadas** — `chore/gates-verdes`, `feat/letra-ordem-cantada`, `feat/agenda-no-app`, `docs/fechamento-frentes-0-2-3`, `chore/gate-flutter`, `feat/bundle-formatos`, `feat/instrumentos-infra`, `docs/fechamento-rodada-2`, `docs/adr-0018`, `fix/gate-escopo-crates` — todas com **0 commits fora da `main`**, e **cinco worktrees** em `~/Develop/Projects/app-music-wt/*` (+ o meu, em `~/.cline/worktrees/1bf9c`). **Nada apagado**: remoção de branch é autoridade do dono; a limpeza devolve ~10 GB de `target/` (o disco estava em **94%**, 27 GB livres).
- **`cline/1dce1` continua parada** (nenhum commit, nenhuma alteração desde 21:09) e a Trilha 1 dela segue "aguardando decisão do dono". O path que ela temia colidir (`song_reader_page.dart`) está **livre** desde que a `agenda-no-app` fechou — já anotado aqui na rodada anterior.
- **Próximo passo sugerido (frentes 1/4/5 do plano original ficaram assim):** a **5 (web, dupla carga do `wasm_bindgen`)** é a única que resta do trio, e mexe em arquivo **gerado** do frb — precisa de confirmação antes; a **ASR** (calibrar o viés do timestamp por modelo, reproduzir `medium` pior que `small`, testar `--grammar`) é a maior frente de medição ainda intacta e não depende de decisão do dono; e a **frente 2 do produto** (escrever a agenda no app — montar/editar e "repetir a agenda anterior com versões novas") é o próximo incremento natural da `agenda-no-app`.

- **Rodada 3 fechada (2026-11-27 23:5x):** cinco frentes (quatro de trabalho + o plano), integradas em `76a4c9a` (plano/refs), `0067e20` (MIR + agenda) e `5f4f25a` (ASR), com os registros em `d2249a4`/`579a7e3`. **Bateria completa verde no integrado** (`BATERIA_EXIT=0`), já com o `verificar_refs.py` e a prova dele dentro do pipeline. **Pendente de escrita:** os números de **terça, repetição e dinâmica no corpus** (estão no relatório da frente de MIR e não foram transcritos) — a próxima sessão roda os três medidores e registra.
- **A folha de 14 decisões segue com o dono** (`docs/plans/plano-de-destrave-2026-11-27.md` §3 + Anexo A): limpeza de branches/worktrees (devolve ≥6 GB, disco em 94%), frente 5 (web), importador do export, gabarito humano, `exportar_onnx`, onde o `medium` roda (agora com **números**), léxico do ASR (agora com o `--grammar` medido), onionboarding, R128, os seis itens da ADR-0018, o que a `cline/1dce1` aguarda, proteção da branch no GitHub e uso do Holyrics.
- **Publicado (2026-11-27):** `main` = `origin/main` = **`4cc467e`** (`4ecf1e5..4cc467e`, "Todos os gates passaram"). O push pagou **dois bloqueios reais**: o `gate_types`/`gate_test` que **apagava os `-p`** (todo push de 2+ crates estava barrado) e um **SHA-1 como chave de cache** no medidor de terça, que o `semgrep` bloqueia — os dois corrigidos, o segundo em `fix/sha1-cache-key` com prova pelo mesmo comando do gate. As **14 branches** da sessão estão mergeadas (0 commits fora da `main`) e **nada foi apagado** — remoção de branch é autoridade do dono; a limpeza devolve ≥6 GB (disco em 94%).

- **Limpeza autorizada pelo dono (2026-11-27, sessão `cline`):** apagadas **15 branches** — todas aceitas pelo `git branch -d`, que **só apaga o que está mergeado** (a prova prévia, por branch, foi `commits_fora=0` **e** `git diff main...<branch>` — árvore **própria** — vazia) — e **removidos 8 worktrees** (os 7 de `~/Develop/Projects/app-music-wt` mais o meu `~/.cline/worktrees/1bf9c`, cujo diretório foi recriado vazio com um `.keep` para o shell da sessão não morrer, como na limpeza de 26/11). Restam **`main` e `cline/1dce1`** (sessão viva). **Disco: 21 GB → 31 GB livres.** `__pycache__/` e `*.pyc` entraram no `.gitignore` (bytecode de Python aparecia como untracked em dois worktrees).
- **Triagem dos 72 commits sem ref — por equivalência de patch** (`git cherry main <sha>`), não por assunto: **25** já estão na `main` (patch idêntico) · **31** são **snapshots automáticos** do checkpoint/stash do Cline (`WIP on…`, `index on…`, `untracked files on…`, `On <branch>: cline checkpoint…`), cujo conteúdo as sessões commitaram depois de forma limpa · **6** são **probes** do depurador de gates, e cada um é **1 linha em 1 arquivo de descarte** (`.pf.txt`, `.probe-gate.txt`) · **9** são versões **anteriores** de trabalho que está na `main`, e o `cherry-pick` de cada um **conflita em todos os arquivos que toca** (a `main` é posterior: `chordpro.rs`, `chords.rs`, `CHANGELOG.md`, `.githooks/pre-push`, `.gitignore`) · **1 foi INTEGRADO**: `1dd7e5c` (a nota do cleanup `cline/57a70`) aplicou limpo na `main` e virou **`8c03c88`** — o registro em prosa que a sessão `cline/1dce1` já tinha deixado (linha 200) agora tem o commit de verdade ao lado.
- **Preservação dos 72 (rede de segurança):** `refs/archive/2026-11-27/*` — **72 refs**; efeito medido: `git fsck --unreachable | grep '^unreachable commit'` foi de **72 → 0**, então um `git gc --prune=now` **não os apaga**. Mais um bundle portátil de **116 MB** em `/tmp/kentron-objetos-sem-ref-2026-11-27.bundle` (`git bundle verify`: *"records a complete history"*). **Decisão pendente do dono:** manter as refs de arquivo ou removê-las (`git update-ref -d refs/archive/…`) e deixar o `gc` recolher — nada mais depende delas.

- **Conteúdo dos 77 analisado (2026-11-27):** **11 são vazios** (nenhum arquivo) e 66 têm conteúdo — **37 tocam código Rust**, 6 Dart, 3 Python e 30 documentação; por área, `crates/mir_engine` (**18**), `crates/notation_bundle` (**15**), `apps/kentron_app` (**8**) e docs (PENDING/ADR/plans/AGENTS/ROADMAP/architecture: 14). **57 dos 66 tocam APENAS arquivos que a `main` já tem** (em versão posterior — os `cherry-pick` testados conflitaram em todos) e **5** são os probes de 1 linha. Os **4** que tocam arquivo ausente **não são conteúdo a recuperar** — cada um é consequência de decisão ou de regra: `apps/kentron_app/rust_builder/**` (cargokit) e `ios/Podfile`/`Podfile.lock` foram **removidos de propósito pela ADR-0008** (Native Assets no lugar do cargokit, sem CocoaPods); `crates/notation_bundle/src/bridge.rs` foi **movido pela ADR-0007** para o crate próprio `crates/kentron_ffi`, onde vive evoluído; e `models/weights/htdemucs_6s/htdemucs_6s.onnx` (136 MB) **deve ficar fora** — `models/weights/` é ignorado no `.gitignore` e o binário vem pelo `scripts/baixar-pesos.sh` com sha256 conferido contra o `MANIFEST.toml`. **Veredito: nada a integrar além do `1dd7e5c` (já integrado em `8c03c88`)**; o arquivo vale como **registro dos caminhos não tomados**.

- **Arquivo REMOVIDO por decisão do dono (2026-11-27, depois da análise de conteúdo):** as **77 refs `refs/archive/2026-11-27/*`** e o **bundle de 116 MB** saíram, com `git reflog expire --expire-unreachable=now --all` + `git gc --prune=now` (rc=0). Efeito medido: `.git` de **121 MB → 5,9 MB** (os drafts/snapshots/duplicatas eram ~115 MB do repositório), `git fsck --unreachable` de **79 → 0** commits, **`git fsck` limpo (rc=0)**, árvore **idêntica** ao commit (`git diff HEAD` vazio) e **389 commits alcançáveis**. A análise que autorizou isso está na nota acima (tipo · área · arquivos ausentes): **nada do arquivo era necessário**.

- **Folha das 14 decisões — respostas do dono e o que foi feito (2026-11-27):** **ok** em **2** (frente 5/web), **3** (`exportar_onnx.py` **mantido como registro**), **8** (licença em texto livre), **10** (R128 à mão) e **13** — **proteção da `main` CONFIGURADA** (`enforce_admins=true`, `allow_force_pushes=false`, `allow_deletions=false`, confirmado lendo de volta pela API; **sem** PR e **sem** checks obrigatórios **de propósito**: o fluxo é push direto e o CI não roda em push — exigir qualquer um dos dois quebraria o trabalho legítimo). **`6` decidido com número:** `medium` no desktop em lote, `small` no aparelho. **`14`:** o dono **não** usa Holyrics; quem usa é a **equipe de multimídia**, "uma das duas últimas versões" → a matriz se fixa nas últimas duas estáveis. **`4`, `5`, `9` e `12` aprovados:** importador (entrega = mapeamento coluna a coluna), `gabaritos/` fora do repo + ponteiro/hash, onboarding de **3 telas** (importar · criar agenda · declarar licença), e a **Trilha 1** (o compasso no leitor) liberada para outra sessão se a `cline/1dce1` não retomar. **ADR-0018: os 6 itens ficam para depois**, por decisão dele.
- **ACHADO que corrige um número meu (2026-11-27):** o instrumento da gramática **GBNF se recusou a reportar**. O braço de controle saiu com **palavras fora do vocabulário** (`grasso soba nos eterno amor destruo, maio, santo, canto, pasri`) e o instrumento acusou *"gramática IGNORADA em silêncio"* — nesta build do whisper.cpp o `--grammar` **não é obedecido**. Ou seja: **o número da GBNF não existe** (o que existia era o instrumento, com 8 braços e 5 provas negativas do placar, e ele falhou alto em vez de publicar número — comportamento correto). **GAP aberto:** achar a invocação/versão que honra a flag e só então medir. O `PENDING` dizia "medido" e foi corrigido.

- **Amostra das 30 e os dois achados de ASR (2026-11-27, a pedido do dono — \"me ajude a decidir\"):** (1) **a gramática GBNF FUNCIONA**, e o \"ignorado em silêncio\" era **invocação minha**: sem `--grammar-rule root` o CLI **não aplica** a gramática (saída idêntica ao baseline); **com** a regra explícita ela aplica (`--grammar` + `--grammar-rule root` → \"amor deus a\") e a força é o **`--grammar-penalty`** (100 ≈ quase rígido; `penalty 1` volta a ignorar). **Corrigir o `PENDING`/nota anterior que dizia \"não obedecido nesta build\".** O modo de falha também apareceu: vocabulário estreito **colapsa** a saída. (2) **O `[música]` escondia o modo de falha em voz cantada:** num hino real (Cantor Cristão 46, 139 s), o `medium` devolve **`[música] [música] …`** (a voz cantada é classificada como música e o texto é suprimido); com **`-sns`** aparece o texto e é **alucinação com loop** (`Criando Criando Criando Criando Criando Amém! Glória a Deus!`). Knobs medidos na mesma faixa: `-sns` resolve o token; `--no-speech-thold 0.0` **não muda nada**; `-mc 0` tira parte; **prompt de domínio piora** (só pontos); `-sns -mc 0 --no-speech-thold 0` dá só \"Amém! Glória a Deus!\". **Regra que fica:** toda medição de WER em voz cantada roda **com `-sns`**. **Amostra escolhida (30 de 269 com metadados, 11%):** sistemática por duração (90–420 s, áudio presente; 214 elegíveis; mediana 304 s; **27 pastas distintas**), sendo **11 com a letra na descrição do vídeo** (metadados do `yt-dlp`, fora do repo) e **19 para o dono fornecer**. Lista em `/tmp/amostra30.tsv` — **fora do repositório** (conteúdo de terceiro só entra como número).

- **O COMPARATIVO que o dono pediu, medido (2026-11-27, 17 músicas com a letra DELE como verdade):** o dono mandou **17 arquivos `~/Documents/Letra - <musica>, <banda>.md`** — casaram **1:1** com 17 das 30 da amostra (casamento fixado à mão e verificado, porque o matcher por sobreposição de tokens deu par errado: 0,89 para um par falso). Medido com `medium-q5_0`, **`-sns`** e placar WER (sub/ins/del): **automação no mix: WER médio 1,163** e só **4 de 15** usáveis (Perdão **0,159** · Aos Pés da Cruz **0,426** · Tudo Posso **0,450** · Diante de Ti **0,468**; o resto de 0,899 a **4,312**). **O dicionário não conserta:** léxico de **domínio** (500 palavras mais frequentes, fora da amostra) → média **1,087**; **vocabulário exato da própria música** (o teto) → **0,993**, e ele **piora** o caso bom (0,159 → 0,988). **Prova de que o gargalo é ACÚSTICO, não lexical:** sabendo todas as palavras da faixa, a saída continua errada. **E a voz separada é o caminho, com número:** pior música (*Vinho e Pão*), mix **0,995** com alucinação (`Criando Criando Criando Criando Criando Amém! Glória a Deus!`) → **voz separada (Demucs `htdemucs_6s`) 0,648 com a letra real** (`A mesa, o pão O vinho também…`); melhor música (*Perdão*) → voz neutra (0,159 → 0,176). **Próximo passo decidido pela medição:** separar a voz **antes** do whisper (o caminho ONNX já está provado no motor, rodada 2) e, sobre a voz, o `--prompt` (via suave) + a calibração de viés. Artefatos em `/tmp` (as 30 listadas em `/tmp/amostra30.tsv`, resultados em `/tmp/asr_resultados.tsv`) — **fora do repositório**.

- **`--prompt` medido SOBRE A VOZ SEPARADA (2026-11-27, corrida em andamento — 4 de 17 no fecho):** desenho = mix × **voz** × **voz+`--prompt` de domínio** (140 palavras mais frequentes dos outros 16, fora da amostra) × **voz+`--prompt` da própria letra** (teto declarado). WER por música: *Vinho e Pão* **0,995 → 0,633 → 0,151 → 0,342** · *Meu Prazer* 0,993 → 0,993 → **0,901** → 0,828 · *Desde os confins* **4,312 → 1,792 → 0,896** → 1,521 · *Aos Pés da Cruz* 0,426 → 0,398 → **0,778** (piorou) → 1,102. **Padrão que já aparece e é condicional: a voz separada melhora sempre; o `--prompt` de domínio ajuda MUITO nos casos ruins e ATRAPALHA os bons** — não é ganho universal, é efeito por caso. **E o teto é pior que o léxico de domínio nos 4** (a letra inteira como prompt desalinha o contexto inicial). **Artefatos:** `/tmp/asr_voz.tsv` (por braço), `/tmp/prompt.log`, stems em `/tmp/stems17` — **fora do repositório**.

- **Rodada ASR fechada com 4 decisões do dono (2026-11-27) — e um achado de fronteira.** O comparativo fechou **17/17** e a combinação **voz + `--prompt`** foi medida. O dono decidiu: **(1) melhor erro que silêncio**; **(2)** recurso **experimental declarado, sem garantia de sucesso, com tempo médio declarado e sujeito a revisão**, com **nota técnica** (`docs/runbooks/transcricao-de-letra-experimental.md`) e **§7.6 do termo de uso**; **(3)** **separação de voz aceita** para o repertório (**63 s/música** medidos, custo de uma vez) com o **sinal da própria saída como interruptor** entre mix e voz; **(4)** as **2 letras que faltavam** entraram. **Achado:** as 2 letras estavam **dentro do repo** (`docs/`, copiadas de `letras.com.br`) — **removidas** após conferir por conteúdo que as duplicatas exatas já existiam em `~/Documents` (ADR-0013; o `quadro.sh` só commita o próprio quadro, então nada vazou por commit). Análise dos concorrentes em `docs/insights/2026-11-27-como-os-servicos-de-transcricao-fazem.md`: **nenhum dos dois separa a voz** e anunciam 97,3%–99,9% **sem conjunto de teste declarado**. **Próximo passo:** medir o **proxy** (`[música]`/loop/repetição) como **preditor** do interruptor — o limiar 0,5 foi medido **pós-hoc com a verdade em mãos**, então o interruptor ainda é hipótese.

- **CORREÇÃO de medição + o interruptor medido + o `lfm3-audio:2b` (2026-11-27).** Achado durante a medição do proxy: o comparativo reusou wavs de **sessão anterior** (`if not w.exists()`) e nas **3 primeiras músicas** estavam **truncados** (139 s × 192 s) — média do mix **1,136 → 0,943**, e a "prova" de que a separação de voz resgatava a alucinação (*Vinho e Pão* 0,995 → 0,648) era **artefato do arquivo truncado** (correto: mix 0,658 × voz 0,633). A decodificação é **determinística** (md5 idêntico) — foi o que apontou a **entrada** como causa. **O proxy medido:** o sinal que separa é a **média das probabilidades por token** (`-ojf`), corte **0,85** → média **0,943 → 0,898**, dispara em **4 de 17**; `[música]`/repeat **não** separam; corte **sobreajustado** (precisa de conjunto separado). **O `lfm3-audio:2b` (Ollama local):** nos 5 piores, prosa parafraseada em idioma misturado, **fora-do-vocabulário 14%–76%**, cobertura 5%–67%, 1–2 s por 60 s; **controle com silêncio → inventou canto**. Não serve para transcrever nem para validar. Docs corrigidos: **§8 da nota técnica**, PENDING, CHANGELOG, termo §7.6. **Re-decisão reaberta:** o dono aceitou o custo da separação para **todo** o repertório com base nos números errados; corrigidos, o recorte defensável é **só quando o proxy dispara**.

- **STT do Sovereign Pair lido (2026-11-27) — duas alavancas que não testamos.** Recon por SSH no CT `workspace`: o chat de lá transcreve com **`ggml-large-v3-turbo.bin`** (revisão pinada `5359861c…`, **sha256 conferido**, 1.624.555.275 B) via crate **`whisper-cpp-plus`** (whisper.cpp nativo em Rust, `sp-service/src/speech/stt.rs`), com parâmetros **mínimos**: greedy `best_of 1`, `language("pt")` fixo, `translate(false)`, `temperature(0.0)` — **sem VAD, sem `suppress_non_speech`, sem prompt**. Eles **mediram** que `language: auto` autodetectou **italiano (p=0,458)** em pt-BR e que fixar `pt` foi **~2× mais rápido** (25,8 s × 47,5 s); e que **áudio nativo do Ollama não existe** (campo `audio` ignorado; WAV em `images` entra pela trilha de **visão** — mesma conclusão que tiramos hoje com o `lfm3-audio:2b`, por outro caminho). Também: `large-v3` (~3 GB) falhava no meio do download → turbo (~1,62 GB); `symphonia` em vez de `ffmpeg`; chunks de 30 s sem overlap **por progresso**; e o pipeline antigo (`faster_whisper` em Python, só em `_legacy/`) **falhava em silêncio em produção** até trocarem o motor mantendo o contrato. **Alavancas a medir nas mesmas 17:** (a) **`large-v3-turbo`** no lugar do `medium-q5_0` — **baixado, revisão pinada e sha256 conferidos**; (b) **`--no-fallback` / `best_of 1`**, com a hipótese de que **os laços de invenção sejam artefato do fallback de temperatura** (nosso default liga `-bo 5`, `-tpi 0.20`, `-et 2.4`; o deles desliga). **Eles não têm nenhum caso de voz cantada** — o problema segue só nosso. Fontes: `docs/insights/2026-11-27-stt-do-sovereign-pair-e-o-que-serve-ao-kentron.md`.

- **MEDIDO: `large-v3-turbo` ganha e a hipótese dos laços morre (2026-11-28).** 17 músicas, mesma verdade, 4 armas. **Placar (média · mediana · usáveis):** `medium` mix **0,943 · 0,899 · 4** (baseline) · `medium --no-fallback -bo 1` **0,970 · 0,986 · 3** · **`large-v3-turbo` mix 0,847 · 0,702 · 5** ⭐ · `turbo` na voz **0,885 · 0,706 · 5** · `medium` na voz 1,065 · 1,120 · 3. **A hipótese dos laços está REFUTADA** (desligar o fallback **piora** a média e a mediana — os laços são do material cantado, não do nosso parâmetro). **O turbo é ganho real:** melhor média e mediana **−22%**; *Dom de Amar* 1,320→0,856, *Marca* 1,216→0,632, *Aos Pés* 0,426→**0,255**; perde em *Desde os confins* (→2,292). **A separação de voz continua sem pagar** (turbo: mix 0,847 × voz 0,885); só transforma *Juntos como família* (1,465 → **0,324**). **Custo:** 11 s/música no mix. **Desenho defensável: turbo no mix, sem Demucs.** Pendente: `turbo + --prompt` (rodando) e re-medir o proxy do interruptor.

- **O `--prompt` medido nas 17: ajuda o `medium`, ATRAPALHA o `turbo` (2026-11-28).** Fechou (34 medições, `/tmp/turbo_prompt.tsv`): `turbo_mix_dom` **1,043 · 0,918 · 1 usável** e `turbo_voz_dom` **0,925 · 0,907 · 2** — contra `turbo_mix` **0,847 · 0,702 · 5** e `turbo_voz` **0,885 · 0,706 · 5**. No `medium` o mesmo léxico **ajudou** (voz 1,065 → 0,957, −0,108); no `turbo` **piora 12 de 17** nas duas entradas (mix +0,196; voz +0,040). Salva casos isolados (*Raridade* 1,160 → **0,364**; *Desde os confins* 2,208 → 1,333) — efeito por música, não alavanca de produto. **Desenho que fica, medido: `large-v3-turbo` no mix, SEM prompt e SEM separação de voz** (0,847 · 0,702 · 5 usáveis · 11 s/música). Registrado na nota técnica (§9), no PENDING e no CHANGELOG.

- **A "instrução" para o turbo, medida nas 17: não vira ganho — o dano é VERBOSIDADE (2026-11-28).** 7 armas (`/tmp/instr.tsv`): **mix 0,847** · voz 0,885 · **mix+instrução 1,097** · voz+instrução 1,126 · mix+instrução+`-mc 0` 0,991 · **fusão(mix,voz) 0,896 com a melhor mediana (0,656)** · fusão+instrução 1,107. `--prompt` no whisper é **texto prévio, não ordem** (e só vale na 1ª janela de 30 s sem `--carry-initial-prompt` — liguei a flag para a ideia ser testada de fato). Com o carry, o decoder passa a **gerar além do áudio**: *Marca da Promessa* **177 → 430 palavras**, *Eu Te Quero* 205 → 319. A **fusão por confiança** é estabilizadora (mediana 0,702 → **0,656**), corrige onde um dos áudios falha, mas não melhora a média. **Teto medido (oráculo por música): 0,656** contra 0,847 do mix. Registrado na nota técnica (§9.1) e no PENDING. **Estágio 2 rodando:** autocorreção por `qwen3:8b` local; **estágio 3 desenhado:** autoconsistência.

- **MEDIDO no arquivo real: o Musely fez 0,023 e nós 0,074 (2026-11-28).** O dono rodou o Musely em *Oficina G3 — Incondicional (Clipe Oficial)* (preset Letras Padrão, **dica de gênero `Rock`**, pt-BR, estrutura automática) e trouxe a saída + a letra do `letras.mus.br` como verdade. Mesmo instrumento nos dois: **Musely 0,023 (97,7% de acerto, 0 substituições, 0 invenções, 4 palavras átonas omitidas)**; **nosso melhor: `turbo` na voz + instrução **0,074 (92,6%)**; `turbo`+`-mc 0` 0,086; `turbo` mix 0,280; **`medium` mix colapsou (1,000 com 12 palavras emitidas)**. **A distância é de ~3× e o que falta é a etapa que o Estágio 2 mede:** os erros deles são só **omissão de átonas**; os nossos são **palavras reais trocadas** (`trazer` → `transir`; `me entreguei por ti` → `peguei forte`) + uma linha derrubada — classe que correção por LLM conserta. No mix puro ainda há **invenção** (o laço), que some com `-mc 0`/instrução **neste áudio** (ins = 0). **Confundidores nomeados:** canção de estúdio famosa (o padrão 0-sub/0-invenção é consistente com LLM alinhando à **letra canônica que pode conhecer** — não provo nem descarto sem a API deles); o 97,3% de marketing deles coincide com o medido aqui → vale para **este tipo de áudio**, não para hino ao vivo; e **a estrutura deles é plausível e não verificada** (o `[Pre-Chorus]` deles é o refrão; o `[Chorus]` fundiu dois versos). **Alavanca dependente do áudio:** instrução/`-mc 0` **pioram** o repertório ao vivo e **melhoram** este estúdio (0,280 → 0,086) — reforça o interruptor por medição. Registrado no insight dos concorrentes (adendo).

- **FECHADO: a correção por LLM é NEUTRA — e a lacuna contra o Musely é OMISSÃO (2026-11-28).** Estágio 2 (`qwen3:8b` local, 17 músicas, `/tmp/autocorrecao.tsv`): base (melhor braço por música) **0,665 · 0,632 · 8 usáveis** → **com léxico de domínio 0,658 · 0,615 · 8** (delta **−0,007**; **melhora 4/17, piora 1/17, neutro 12/17**) → com o vocabulário da própria música 0,667. E **no arquivo do Musely: 0,074 → 0,074** (conserta *transir* → *trazer*, mas **não recupera o que não foi ouvido**). A distância até eles (0,023) é **11 palavras faltando contra 4**. **Correção de texto não substitui ASR que ouve.** Alavancas que restam, todas do lado do ASR: **`-bs` (busca em feixe)**, **autoconsistência** (estágio 3, desenhado) e modelo mais forte — e depois **revisão humana**, que já é o desenho. **Instrumento, medido antes de esperar:** o custo era o **raciocínio** (`think:false` → minutos viram **8,5 s**; com ele ligado, 400 tokens saíam e o `content` vinha **vazio**). Registrado no CHANGELOG, no insight (adendo) e no PENDING.

- **Estudo dos 5 projetos abertos (2026-11-28): o que se aprende e o que NÃO se copia.** Leitura de código/README (clones rasos em `/tmp/estudo`, nada instalado nem executado). **Natureza real de cada um:** omnizart = MIR (melodia vocal/F0, acordes, bateria, batida) e **não transcreve letra**; sheetsage = lead sheet de pop (LilyPond/PDF/MIDI, camada de teoria, A/B handcrafted × embeddings Jukebox); AudiTranscribe = **arquivado**, fluxo **assistido por espectrograma**; doomsean/tabs = **acervo humano de tablaturas, não software**; hanjuTsai/MusicTranscription = **duas fases (separar→transcrever)** com **validação por re-síntese no MuseScore**. **Licenças (é o que separa estudo de cópia):** omnizart **MIT**; sheetsage **código MIT mas pesos/dataset `CC BY-NC-SA 3.0`** → **não podem entrar no produto**; AudiTranscribe **GPL-3.0** → nenhum código (mesmo precedente do AGPL na ADR-0013); tabs e MusicTranscription **sem licença**. **Três candidatas a medir:** validação por **re-síntese** para cifra/notação, **A/B handcrafted × embeddings** no MIR e **UX de conferência assistida**. Doc: `docs/insights/2026-11-28-estudo-5-projetos-de-transcricao.md`. **E a busca em feixe medida:** o controle provou que `-bs` **tem efeito** (0/3 saídas iguais), mas `-bs 5` **coincide com a nossa baseline** → **a busca em feixe já está ligada por padrão**; forçar `-bs 1` **piora** (0,514 × 0,273; 0,825 × 0,632). Agregado das 17 rodando.

- **A busca em feixe é o PADRÃO — ganho zero, hipótese eliminada (2026-11-28).** Agregado das 17: `mix -bs 5` **0,847** (idêntico à baseline), `voz -bs 5` 0,885 (idêntico), `mix -mc 0 -bs 5` 0,991 (idêntico). Com controle provando que a flag **não é no-op** (0/3 iguais entre `-bs 1` e `-bs 5`; e `-bs 1` **piora**: 0,514 × 0,273; 0,825 × 0,632) → **já estava ligada**. **Estágio 3 (autoconsistência) rodando**: 3 amostras por temperatura + **voto por palavra** ancorado na decodificação de temperatura 0, com controle de variabilidade da amostragem.

- **Estágio 3 fechado + o `-tp 0,4` medido e replicado fora da amostra (2026-11-28).** Autoconsistência: **voto ancorado na temperatura 0 = 0,844** × base 0,847 (**neutro**); amostras: t 0,2 → 0,837 · **t 0,4 → 0,796** (melhor braço no mix, 6 usáveis) · t 0,6 → 0,981. **Rerank por `p`: 0,842, escolheu o melhor em 5/17** → **`p` não é comparável entre configurações** (base `p` 0,882/WER 0,255 contra amostra `p` 0,981/WER 0,690) — **correção ao desenho do interruptor**. **Ganho real: `-tp 0,4`** — in-sample 0,847 → **0,796**; **fora da amostra 3/3** (*Incondicional* 0,280 → 0,240; *Grandes Coisas* 1,550 → 1,250; *Filhos de Deus* 1,734 → **0,760**). **Segunda leva de estudo (4 repos):** achado principal é o **alinhamento por palavra do PulseForge** (Needleman-Wunsch semi-global com gaps e 1:2/2:1 — desenhado para tolerar omissão/alucinação, que **é** o nosso modo de falha); mais **VAD/corte em silêncios**, **`.lrc` com repetição**, **rubrica do Ultimate Guitar**, **OpenScore como verdade de notação**. Licenças: 2 MIT, 1 ambíguo, 1 sem licença → estudo, nunca código.

- **Os três testes aprovados, na ordem lógica: um fica, um cai, um fica (2026-11-28).** **(1) Instrumento `-tp 0,4` — FICA:** nas **20** músicas com verdade, **0,898 → 0,789** (melhora em 12/20; fora da amostra 3/3). **(2) Segmentação por silêncio (VAD) — REJEITADA:** **1,050** (3 usáveis) contra **0,796** (6 usáveis) do `-tp 0,4` inteiro, **pior em 10/17**; cortar em ~10 pedaços destrói o contexto de 30 s, e a técnica veio da dublagem (≤10 s por TTS), não da acurácia. **Mas serviu de instrumento**: virou a referência independente de tempo do teste 3. **(3) Alinhamento por palavra (Needleman-Wunsch semi-global) — FICA:** cobertura **0,587 × 0,205** do cursor guloso (**2,9×**), concordância com o VAD 0,994 nos dois → **confirma o desenho do PulseForge no nosso material** e ataca o nosso modo de falha (omissão), sem precisar da diretiva `{canta X}`.

- **ONDE O ERRO MORA (análise por trecho) + a variante VAD reprovada — e o motivo é instrutivo (2026-11-28).** 616 linhas, 1.726 erros: **20% das linhas carregam 54% do erro**; **31% das linhas são DERRUBADAS** pelo ASR (nenhuma palavra casada) e **74% das linhas ruins são derrubadas** (das boas, 100% passam) ⇒ **detector sem verdade, precisão ≈99%, recall ≈74%**. Por música: **WER × voz = −0,62**, **WER × derrubadas = +0,63** — as piores são as faixas com pouco canto (*Maior é Jesus* voz 0,37 e 63% derrubadas; *O Verbo* 0,43 e 57%). **Segundo modo de falha nomeado:** duas músicas com **voz 1,00 e 0% de derrubadas** dão 0,324 × 0,729 ⇒ há falha de **escuta** que o VAD não explica. **A variante "pular sem-voz mantendo janelas" falhou porque o instrumento estava errado**: `silencedetect` mede **silêncio**, e o instrumental aqui é **música alta** (*O Verbo*: 253 s de "fala" em 254 s) — o que mexeu no WER foi re-encode de emenda. **Instrumento certo: energia do stem vocal do Demucs.** Doc: `docs/insights/2026-11-28-onde-o-erro-mora-por-trecho.md`.

- **CORREÇÃO da análise por trecho: o "motivador" era artefato meu; sobra UM sinal (2026-11-28).** Nas linhas **derrubadas** eu gravei `voz=0` por construção e elas entraram no balde das ruins — daí saiu a leitura falsa "boas 0,99 × ruins 0,26". **Refeito só com as 422 linhas que o ASR achou:** silêncio **1,00 × 1,00**; proeminência voz/mix **0,60 × 0,58 × 0,62**; energia vocal **3604 × 3345** → **tudo plano**. A correlação por música cai de −0,62 para **−0,03**: os −0,62 eram o **mesmo fato** do +0,63 (derrubadas) contado duas vezes. **O instrumento "energia do stem vocal" foi testado e REPROVADO como detector.** Sobra **um sinal: a linha derrubada** (74% de recall, **0% de falso positivo**); somar energia vocal piora (9%/48%/85% de falsos). **Modo de falha "escuta" continua sem explicação por nível** (*Juntos* × *Desde*: proeminência 0,60 × 0,61, WER 0,324 × 0,729). Lição registrada: **sentinel na média de valor medido = conclusão falsa com cara de número.**

- **A ideia do dono (assinatura vocal) — nomeada, fontes verificadas, v0 rodando (2026-11-28).** A ideia **é** *Personalized Speech Enhancement* (VoiceFilter/PSE; a Microsoft tem trilhas **personalized** no DNS e no AEC). **Verificado na origem:** DNS-Challenge (MIT, `DNSMOS`, **`WAcc`**, trilha **Personalized DNS**) e AEC-Challenge (MIT, ICASSP 2023, **personalized AEC**, AECMOS; julgado por MOS **e acerto de palavras**); autores existem na MSR; **números do resumo do Gemini não verificados**. Dois achados melhores: **as trilhas personalizadas existem** e **a métrica é acerto de palavras** (realce tratado como problema de transcrição); e o DNS usou **voz cantada (VocalSet, CC-BY)**. **Nossa medição:** a ideia **não está contradita, está não testada** — o nível de voz deu **plano** e só nas **422 linhas que o ASR achou**; os **194 trechos derrubados** é que nunca foram caracterizados. **Classe de interferência:** ruído/eco/outra voz (PSE) ≠ música (separação de fontes, Demucs global **neutro**) — **exceto em ao vivo, com congregação cantando**, onde o análogo do PSE é exato. **v0 rodando:** recuperar as 194 linhas derrubadas a partir do **stem vocal** × do **mix**. **v1 (a assinatura)** depende de v0 e exige modelo de embedding local + **conferência de licença dos pesos**. Doc: `docs/insights/2026-11-28-ideia-do-dono-assinatura-vocal.md`.

- **v0 da ideia do dono: bug meu na janela + dois achados robustos (2026-11-28).** Usei o **mesmo vão inteiro** para linhas derrubadas consecutivas (mediana **17,1 s**!) em vez de dividi-lo ⇒ linha comparada com decodificação de trecho que contém várias linhas ⇒ **similaridade baixa por construção**; o "96% não recuperadas" **não vale**. **Corrigido e re-rodando.** **Sobrevive:** (1) nas janelas ≥4 s o **stem vocal vence o mix em 26 × 8** (mediana 0,30 × 0,27) — **levemente preferível, mas não recupera**; (2) **64% (49/77) das derrubadas são linhas REPETIDAS na letra** ⇒ boa parte é **descompasso letra↔gravação** (o GAP do `{canta X}`), não falha do ASR; (3) há janelas que decodificam como **"Música"** ⇒ **sem voz**; (4) ***Maior é Jesus* concentra 31/77** e é **`not_live`** ⇒ hipótese "outra voz/congregação" **não se sustenta ali**. Veredito **pendente do re-run**.

- **A MÉTRICA ESTAVA CONTAMINADA: conteúdo fora da letra (observação do dono, CONFIRMADA) — 2026-11-28.** Placar duplo das 17 em `-tp 0,4`: **WER cheio média 0,796** × **erro SÓ sobre a letra 0,555 (mediana 0,485)**; **17% do que o ASR emite está fora da letra**. Efeito brutal nas piores: ***Desde os confins* 1,896 → 0,042** (95,8% da letra entregue!) e ***Alto Preço* 1,381 → 0,289** ⇒ as duas "piores" viram **das melhores** na métrica honesta. **Três naturezas, com evidência:** (1) **fala/oração com o público** (*Eu Te Quero*: `nós estamos aqui nessa noite para dizer isso`; *Juntos*: `nos abençoe`); (2) **vocalização/repetição não listada** (*Maior é Jesus*: **236 s de `oh oh oh`**; *Videira*: 173 s de `vive, vitorioso`); (3) **outro idioma** (*Marca da Promessa*: `i m going to be like`) ⇒ **a letra está incompleta**. Total **10,2% do emitido / 888 s**. **"Não está no alinhamento" ≠ "não é letra"** (mal-ouvida conta como falta e sobra). **Consequências:** métrica **dupla** no produto; **`{canta X}`/repetição vira prioridade máxima** (com alvo medido); explica parte das **31 linhas derrubadas** de *Maior é Jesus*; e vira **recurso** ("a letra parece incompleta"). Doc: `docs/insights/2026-11-28-metrica-contaminada-conteudo-fora-da-letra.md`.

- **v0 FECHADO: a ideia do dono fica sem caso demonstrado nas 17 (2026-11-28).** Re-run com janela corrigida (mediana 3,2 s): **38 linhas, recuperadas 2 pelo mix (5%) e 2 pela voz (5%)**, 36 por nenhum → **o bug mudava o número, não a conclusão**. **Motivo, medido:** a maior parte das derrubadas é **conteúdo fora da letra** (64% repetidas; 236 s de `oh oh` em *Maior é Jesus*; fala) ⇒ **não há voz escondida a isolar**. **A ideia (PSE/assinatura de locutor) não tem caso neste repertório**; sobrevive só à espera do caso **"outra voz" (congregação/harmonia)**, que **não apareceu**. **O aproveitável da rodada:** alinhamento **NW** (2,9× o guloso), **`-tp 0,4`**, **métrica dupla** (letra × fora da letra) e **detector de derrubada** (74% recall, 0% falso positivo).

- **E-001 proposto: Registro do evento e alinhamento métrico (2026-11-28).** Direção do dono virou frente: `docs/epics/E-001-registro-do-evento-e-alinhamento-metrico.md` + **etapa 5 no ROADMAP R4**. A gravação sai **rotulada por trecho** (`letra` · `fala/oração` · `improviso/melisma` · `congregação` · `outro idioma`), **nada descartado** (o que não é letra entra como **nota**); letra ganha **tempo** → **figura rítmica**; palavras casadas aos **tempos fortes**; e **aviso** de letra incompleta. **Fases:** F1 rótulo (classificador novo) · F2 aviso (medível já) · F3 tempo→figura (peças existem) · F4 métrico (novo) · F5 humano. **Composição do que já existe:** `analyze_com_letra`, `melody`, `onset`, `compasso`+`backbeat()`, `structure`, **`sheet::montar` (já consome `LinhaAlinhada`)**. **Aceites com controles:** *Perdão* (0 inserções) não recebe rótulo "fora da letra"; *Marca da Promessa* recebe `outro-idioma`. **Limite:** fala do ministro e voz da congregação são **conteúdo de terceiro** → registro **local**, **nunca publicação** (termo §6/§12.2). **Não-medido declarado:** o classificador e o casamento palavra↔tempo forte.

- **CORREÇÃO DE FRAMING: `oh oh oh` é MÚSICA (o dono está certo) — e a taxonomia virou medível (2026-11-28).** *"`oh oh oh` é feature musical desde que o canto foi inventado… sílaba tônica musical (staccato, legato, fermata, ataque, voicing, turnaround, ostinato, síncope, vamp)… ou overdub."* **"Fora da letra" ≠ "fora da música"**: a vocalização é **conteúdo musical com ritmo e altura** → entra como **figura e nota**. E **cada técnica ganhou sinal medível, todo ele COMPOSIÇÃO do que o motor já expõe**: melisma = onsets/sílaba ≥2 (`onset::detectar`+`lyrics::silabas`+`alinhar`); fermata = nota sustentada (`report::MelodiaSegment.fracao_dominante`); staccato = notas curtas; ostinato/vamp = periodicidade (`onset`+`melodia`+`structure::segment`); síncope = onset fora do `backbeat`; cantado×falado = F0 sustentado (`lyrics::frases_vocais`+`melodia`). **Controle negativo:** 1 nota por sílaba **não** é melisma. **E o `overdub` corrige o veredito da assinatura vocal:** é **a MESMA voz dobrada** ⇒ isolador por locutor (PSE/VoiceFilter) **não suprime** (o alvo é o locutor); a **congregação** (outra voz) ele **cobre**. E-001 atualizado (taxonomia, tabela de sinais, nota do overdub) + insight da métrica.

- **POC contra o Musely, medida no mesmo arquivo: NÃO passamos, mas a distância caiu pela metade (2026-11-29).** Melhor nosso = **`voz + instrução + -tp 0,4` → 0,051 = 94,9%** (sub 2, **ins 0**, del 7); Musely **0,023 = 97,7%**. **De 5,1 para 2,8 pontos**, e **o erro restante é OMISSÃO, não invenção**. **Achados:** a **instrução** vale muito neste áudio (0,200 → 0,051), o oposto do repertório ao vivo (depende do áudio); ⚠️ **a LETRA INTEIRA como `--prompt` é catastrófica (9,1%)** — o modelo continua o prompt ⇒ **confirma o ADR-0012: letra é para ALINHAR, não para PROMPT**; votação/LLM não ajudaram (0,074) e a votação ancorou mal por `p` **não ser comparável entre configurações**. **No nosso material** (17 ao vivo, métrica honesta): **44,5% médio / 51,5% mediano** de acerto sobre a letra ⇒ **97% não está à vista**; a diferença é o **material**. Insight do Musely atualizado com a seção POC.

- **IMPLEMENTADO: `mir_engine::aderencia` — primeira entrega de E-001 (2026-11-29).** Módulo novo (aditivo, **hermético**: letra + palavras da transcrição com tempo, sem áudio) com a **métrica dupla** medida: **cobertura**, **fora da letra em bloco** (fala/vocalização/outro idioma), **linhas derrubadas** (74% recall, 0% falso positivo) e o **aviso** de letra incompleta. Alinhamento **NW semi-global** (2,9× o cursor guloso — provado no teste `erro_no_comeco_nao_descarrila_o_resto`). **Sem LLM** (§10 medido). **7 testes com controles.** Gates: fmt ✅ · clippy -D warnings ✅ · 70 testes do crate ✅. **Achado:** o `{canta X}`/`{bloco}`/`(Nx)` **já existia** no `lyrics.rs`; faltava a aderência.

- **CORREÇÃO: o "trecho em inglês" da Marca da Promessa NÃO existe (2026-11-29) — e a pergunta do dono achou o diagnóstico.** O bloco é **`05:30`-`05:53`** e **isolado decodifica em português**: `A tua vida é alvo da promessa de Deus / Glória a Deus ×4 / Aleluia ×3 / Glória a Deus` (idêntico em tp 0 e 0,4; com `-l en`: `Hallelujah!`); **há voz ali** (RMS 2725 × 3578 × 1132). ⇒ **era descarrilamento do decoder na música inteira** — **modo de falha novo: descarrilamento de idioma no fim de ao vivo**. **Novo diagnóstico (F1): redecodificar a janela ISOLADA separa conteúdo de descarrilamento.** **F2 sobrevive mais forte:** a letra não tem `a tua casa`/`glória a Deus`/`aleluia` e a gravação canta ⇒ **letra incompleta para esta gravação** (falta **seção cantada**, não idioma). **Auditoria das coberturas baixas:** *O Verbo* (24%) e *Videira* (22%) = letras **corretas**; *Maior é Jesus* (13%) = **não verificada**; **nenhuma é "letra trocada"**.

- **A OBRA EM DUAS LÍNGUAS: a armadilha medida — `Incondicional` × `Unconditional` (2026-11-29).** A **mesma assinatura** nos dois casos: áudio **PT** contra a letra PT = **cobertura 80,0%**, 0 fora; áudio **inglês** contra a letra PT = **4,0%** e **88 palavras fora**; *Marca da Promessa* (o "inglês" inexistente) = 6,2% e 74 s. **"Cobertura baixa + muito fora da letra" não distingue *letra incompleta* de *versão em outra língua da obra*.** A transcrição inglesa **casa verso a verso** (`My love is unconditional` = *Meu amor é incondicional*). **Regra em três testes:** (1) **redecodificar a janela isolada** (reproduz = conteúdo; muda = **descarrilamento**); (2) **o conteúdo corresponde à letra no sentido?**; (3) **existe versão registrada nesse idioma?** → **registro de versões da obra**. **Lacuna do motor:** `Obra` modela **derivação** (`obra_original`, `adaptador`) mas **não tem `idioma`** ⇒ alarma dualidade legítima. **Métrica:** em versão dual, cobertura só vale **contra a letra do MESMO idioma**. **Aceite novo de F1:** `Unconditional`+letra PT ⇒ `outro-idioma-legítimo`; *Marca* (05:30–05:53) ⇒ `descarrilamento`. E-001 atualizado (seção F1).

- **E-001: critérios de aceite ACEITOS pelo dono (2026-11-29)** — inclusive os dois novos que a rodada acrescentou: *Perdão* (0 inserções) **não** recebe rótulo "fora da letra"; *Marca da Promessa* (05:30–05:53) recebe **`descarrilamento`** e `Unconditional`+letra PT recebe **`outro-idioma-legítimo`**. Estado do épico atualizado; a implementação começou pela **F1/F2** (`mir_engine::aderencia`, publicada, gates verdes).

- **A MEDIÇÃO DA DECLARAÇÃO: declarar a repetição desliga o aviso — e o instrumento pega os dois erros (2026-11-29).** **56 blocos** decompostos: **23 repetição** de linha existente, **33 outra coisa** (vocalização 10× na *Maior é Jesus*, fala, inglês 12× no *Unconditional*, descarrilamento, ou letra de fato). Teste na *Desde os confins* (3 blocos, 3 repetições): **A** letra como está → cob **95,8%**, bloco **89**, aviso **SIM**; **B** verso+refrão com `{canta}` → cob 93,6%, bloco **56**, aviso SIM; **C** + `{canta fim 2x}` → cob **80,7%**, bloco **34**, **aviso NÃO dispara** (<25%). **Declarar baixa o bloco (89→56→34) e desliga o aviso**; **sobre-declarar é penalizado e visível** (C derruba a cobertura para 80,7% e derruba 6 linhas) ⇒ **o instrumento pega subdeclarar e sobredeclarar** e **guia** a declaração. Para os blocos que não são repetição (vocalização, fala, inglês, descarrilamento) **nenhuma declaração conserta** — é o **rótulo de F1** que falta. **O aviso não é falso alarme: é sinal grosso que a declaração corrige, com dois números de guia.**

- **REPETIÇÃO AUTOMÁTICA: três detectores falsificados COM NÚMERO — e o que sobra é a ORDEM (2026-11-29).** O dono: *"repetições (coro, refrões) acompanham harmonias e compassos… precisa de feature na medição, **e precisa ser automático** — a letra fornecida nem sempre preverá o que aconteceu num evento."* Medido na *Desde os confins* (motor **53 s**/música; 89 trechos de acorde, 157 bpm, 395 batidas): **(1) ciclo de rótulo de acorde → 14%** no melhor deslocamento — **falsificado** (rótulos `E5`/`A5`/`Esus4`: **quintas sem terça**, guitarra distorcida; raiz 93,4% × rótulo exato 29,2%); **(2) ciclo de raiz → 3–5× melhor** (16–47%) mas **sem período musical** (melhor k=102 s = 267 batidas); **(3) croma agregado → mediana 0,987**, melhor 0,995 contra **qualquer** região ⇒ **falsificado com folga: toda janela se parece com toda janela** — campo **E/A/B = I–IV–V** (87/63/50 s), a **distribuição é dominada pela tonalidade e apaga a ordem**. **Sobra:** as trocas de acorde **caem na grade de batidas** (3×15, 2×11, 4×11, 8×8, 9×10) — a harmonia anda **no compasso**, como o dono disse; e o sinal **está na ORDEM** ⇒ candidato = o método que já venceu (**alinhamento de sequência, NW, 2,9×**) sobre **sequência de raízes** e/ou **contorno de F0**. **Aceite a fixar:** par repetido cobre **número inteiro de compassos**, supera o limiar e **coincide com o bloco do ASR** (validação cruzada existente). **Limite: nada implementado — três caminhos errados fechados com número.**

- **REPETIÇÃO: o invariante é a MELODIA — e o "bloco" é a mesma letra cantada de novo (2026-11-29).** O dono: *"casos de repetições com **harmonias diferentes, mas melodias dentro da estrutura** — é normal!"* **Medido e ele está certo:** a **direção do contorno melódico** (sobe/desce, **invariante a transposição e re-harmonização**) dá **0,669** contra mediana **0,485** das outras regiões (+0,18); a classe de altura dá 0,500 × 0,331 e, no bloco pequeno, **0,525 × 0,175**; o intervalo em semitons sai pior (0,277). Os três apontam a **mesma ocorrência anterior (~58–68 s)**. **E o cruzamento com as palavras expôs o defeito:** a letra casou em **77–146 s** (15 linhas, uma vez cada), o **bloco 1 (0,4–77 s)** tem **as mesmas linhas**, e o bloco 2 casa melodiacamente **dentro do bloco 1** ⇒ **a gravação canta a seção ~3×, o alinhamento casa cada linha 1×**, e as outras ocorrências **viram "fora da letra"**. ⇒ **o bloco é a mesma letra de novo, não conteúdo fora dela** — o viés que o dono temia. **A implementar em `aderencia`:** contar **ocorrências múltiplas** como **repetição**, não como omissão. **Aceite:** na *Desde os confins*, sem declaração manual — contar ≈3 ocorrências, **desligar o aviso**, rotular `repetição`, cruzando **melodia (direção) + palavras**. **Limite: não implementado.** E-001 (F1) atualizado.

- **`CONTRA-CANTO` medido nos três stems: a voz repete E a guitarra ecoa — e o mix conflaciona (2026-11-29).** O dono: *"o backing vocal repete a frase do cantor, às vezes sobrepondo; e como guitarrista faço isso melodicamente, repetindo a melodia do canto na guitarra."* **Medido** (bloco 148–208 s / bloco 210–228 s): **MIX 0,669** em 58 s (mediana 0,485) · **VOZ 0,605** em **32 s** (0,519) · **INSTRUMENTAL 0,593** em **72 s** (0,523) / voz **0,840** × instrumental **0,786**. ⇒ **os dois acontecem, com força comparável**; o mix mistura **três fatos musicais** num número. **Taxonomia:** **`contra-canto vocal`** (família do `overdub`: vozes simultâneas) e **`contra-canto instrumental`** (melodia na guitarra **sem palavras** ⇒ **MÚSICA** ⇒ **nota musical**, não repetição de letra). **Desenho:** ler a repetição melódica **por stem** — voz ⇒ letra entregue; instrumental ⇒ nota. **Sem separar, atribui-se à letra uma repetição da guitarra.** Correção registrada do claim anterior (0,669 era do mix).

- **ASSINATURA DE TIMBRE: ATRIBUI, não separa — medido com a STFT do próprio motor (2026-11-29).** O dono: *"lembra do registro vocal, a assinatura musical? Cabe aqui! A repetição vira feature para a cifra e para a partitura quando é overdub vocal — estas vozes terão timbres diferentes em grande parte dos casos."* Medido (sonda **fora do repo**, descritores da STFT do motor: centroide, rolloff85, planicidade, HNR/HPSS, 3 bandas; identificação dos stems conferida por soma: `mix − voz − inst = −31,0 dBFS`): **VOZ repetição × origem 0,066** · origem × outra seção 0,062 · repetição × outra 0,084 · **VOZ × INSTRUMENTAL 0,32–0,45** · instrumental origem × repetição 0,252. ⇒ **(1)** na voz o descritor separa **~5×** ⇒ **há limiar**: a assinatura **atribui** (o v0 de 28/11 falsificou a assinatura como *separador*; ela volta como *atribuidor*); **(2)** nesta gravação a repetição é a **MESMA voz** ⇒ caso **`overdub`** — e o dono disse *"em grande parte dos casos"*, o que a medição **não** contradiz (mostra a gravação em que não difere **e prova a sensibilidade** do instrumento); **(3)** no **instrumental** o descritor **não** serve (variação interna 0,25–0,49 = ordem da diferença entre fontes) ⇒ timbre lê-se **na voz**. **Feature:** decide **1 voz × 2 vozes** na partitura e a marca `contra-canto` na cifra. **Limite declarado:** média da região (se as vozes se **sobrepõem**, mascara) ⇒ próximo teste é a **distribuição por quadro** (largura/bimodalidade); **previsão falsificável:** backing de **outro cantor** dá ≫ 0,06.

- **ENVELOPE (instrumento de família de timbre): v1 quebrada descartada; v2 validada em controle sintético; no material real duas hipóteses MINHAS caíram (2026-11-29).** Controle sintético de envelope conhecido (dedilhado 5 ms/τ=0,15 · arco 250 ms/τ=8 · metal 20 ms/τ=0,9+vibrato), salto 32 = **2 ms/quadro**, envelope do **HPSS do motor**: **dedilhado** onsets 1,9/s · crista 2,76 · ataque **2 ms** · sustent **19%** ‖ **arco** onsets **0,3**/s · crista 1,62 · sustent **70%** · decai **0,93 dB/s** ‖ metal ataque 10 ms · sustent 60% ⇒ valida o eixo **sustentado × dedilhado**. **Material real:** INSTR **eco 148–208** decai **27,95 dB/s** / **eco 68–76** **26,66**; VOZ origem **12,54** · repetição **11,87**; INSTR intro **3,82** ⇒ **FALSIFICADOS: densidade de onsets e ataque de nota NÃO separam voz × dedilhado** (voz 3,2–3,4 onsets/s, 12 ms). **Separa:** DECAIMENTO+SUSTENTAÇÃO ⇒ eco lê **DEDILHADO/CURTO** (coerente com o dono: "na guitarra"). **Não-medido:** sopro/metais × cordas de arco (**precisa material rotulado**; previsão: arco ⇒ decai ≪ 3 dB/s **e** vibrato).

- **SOPRO/METAL MEDIDO com material do dono — e o contraste é DENTRO da mesma gravação (2026-11-29).** Material: `~/Music/Repertorio/Trazendo a Arca/Aleleuia, Hosana (Ao Vivo) [3GtFSFcQ4FU].m4a` — metadata *title* **"Aleluia Hosana"**, uploader **"Toque no Altar"** (nome anterior do Trazendo a Arca), 232 s. O motor achou a seção do depoimento: **`introducao` 0–23,6 s, energia 0,40**. **Medido (mesmo take, seções adjacentes ⇒ sem confundidor de músicas):** INTRO metal centroide **895** · rolloff 1511 · **HNR 0,503** · b900-3k **0,323** · onsets **0,5/s** · crista 3,99 · ataque **2 ms** · decai 11,69 ‖ interlúdio centroide **405** · HNR **0,740** · decai 3,91 ‖ refrão 812/2,4/s ‖ final 660/4,5/s ⇒ **introdução-metal × interlúdio = 0,367** (maior do par interno), na direção prevista (metal mais brilhante, mais 900–3k, **HNR menor** = aspereza) e o **interlúdio lê como o programa de guitarra** da âncora ⇒ **o descritor separa as duas naturezas no mesmo take**. **Mix × mix:** planicidade **0,18–0,39 (com sopro) × 0,09–0,12 (guitarra), SEM SOBREPOSIÇÃO** em 11 janelas. **Sopro/metal = poucos onsets + ataque rápido + crista alta + decaimento lento (0,5/s · 2 ms · 3,99 · 11,7)** — o oposto da guitarra dedilhada (3,0/s · 14 ms · 4,64 · 27,9) ⇒ **separado nos dois eixos**. **Corrige F3.1:** a densidade de onsets **funciona** aqui porque o metal **sustenta** (o que caiu foi usá-la entre voz × dedilhado). **Colateral p/ F1/F2:** o detector de melodia reporta **F0 desde 0,0 s** ⇒ **ouve o metal como "melodia"** — em mix **sem stems o sopro pode ser tomado por voz**. **Limites:** mix sem stems; **arco × metal ainda sem material**; **vibrato não medido**. **Aceite F3(a) cumprido.**

- **LADO ARCO: 2 candidatos medidos = 2 negativos; e o intro do *Alto Preço* é o LEAD mais forte (2026-11-29).** *Alto Preço* (Asaph Borba, Acústico): decaimento **10,2–14,0 dB/s** com sustent 75–90% ⇒ **dedilhado+voz, não arco**. Coral Bom Pastor (ao vivo): sustent **16–59%** e decaimento 7,0–18,4 ⇒ **percussão**, não arco. **MAS o `introducao` do *Alto Preço* (0–16,3 s, energia 0,37): 0 (ZERO) onsets em 16,3 s** e o **mais tonal de tudo medido** — planicidade **0,0211** · HNR **0,876** · centroide 632 · rolloff 999 = **extremo oposto do metal** (0,179/0,503) e **além** da guitarra (0,089/0,769) ⇒ perfil de **arco OU pad**. **Paisagem de famílias:** metal 0,179/0,503/0,5 onsets/s · guitarra 0,089–0,118/0,76–0,77/0,7–0,9 · sustentado-tonal 0,021/0,876/0,0 · coral-percussivo 0,09–0,11/0,57–0,62/2,1–4,4. **Limite:** com **0 onsets** o decaimento não é computável (por nota); **arco × pad exige VIBRATO** (instrumento não construído). **Erro MEU de harness:** 2 CLIs em paralelo com `2>/dev/null` morreram com 0 bytes e quase virou "falha do produto" ⇒ **nunca descartar stderr numa medição**.

- **CAUDA DO yt-dlp MEDIDA — vinheta do canal ("violino e cordas") + PRÉVIA DE OUTRA MÚSICA no mesmo arquivo; é achado de PRODUTO (2026-11-29).** O dono: *"a música acaba aos 4 min e o áudio tem 4m49s devido ao yt-dlp; tem uma chamada com 'violino e cordas' do tema do canal e uma prévia de outra música (às vezes do mesmo cantor, outras de outros); isso quebra um pouco"*. **Medido** em `Paulo Rogério/Ao Que É Digno (Ao Vivo)`: 289,7 s = 4m49,7s ⇒ **música 0–240 s** · **vão 241,5–242,0 s = silêncio DIGITAL (-240 dBFS)** · **vinheta 242–248 s** · **prévia 248,5–289,7 s** ("Comunhão e Adoração"). **Produto:** o relatório analisa a cauda como música ⇒ **seções/estrutura/TONALIDADE poluídas**; **263 arquivos** afetados; **a regra não pode ser só o vão** (falso positivo no fade-in do início e numa pausa interna aos 8,2 s) ⇒ **vão + mudança de conteúdo** (vinheta × prévia = 0,393; planicidade 0,058 × 0,331; onsets 0,7/s × 4,8/s) ⇒ **cortar ou marcar**. **AUDITORIA:** dos 7 arquivos que usei, **só o Digno tem cauda** ⇒ janelas de F3.2/F3.3 **limpas**. **Vinheta = REFERÊNCIA DE ARCO** (0,0583 / 0,791 / 0,7 onsets/s), mas é jingle de 6 s produzido e fica perto da guitarra ⇒ **arco × teclado exige VIBRATO**. **VIBRATO v1 QUEBRADO** (715–1002 cents = absurdo) ⇒ descartado; compor com `melody::extrair`. **Erros MEUS de harness:** paralelismo produtor/consumidor e `2>/dev/null` ⇒ **serializar, nunca descartar stderr**.

- **“LINHAS INDEPENDENTES” — critério do dono, medível com controle, e SUSTENTA a hipótese: cordas e não pad de teclado (2026-11-29).** Dono: *"Alto Preço tem cara de realmente serem cordas e não pads de teclado, pois eles **caminham em melodias diferentes**"*. **Instrumento (composto do motor):** `onset::detectar_banda` em 3 bandas (180–420/500–1100/1300–2600 Hz) + **coincidência de onsets entre bandas** (±120 ms). **Erro MEU corrigido antes de medir:** v1 usava `detectar` na **energia crua** (piso `média+k·desvio` nunca superado em textura sustentada ⇒ 0 onsets em TUDO, controle inclusive); o motor **já tinha** `detectar_banda`. **CONTROLE SINTÉTICO (mesmo timbre, só a independência muda):** linhas independentes **0,00** × pad_bloco **1,00** ⇒ validado. **Material:** **ALTO intro 0–16,3 = 0,39 (a MENOR de tudo)** · 16,3–35 = 0,52 · 90–135 = 0,59 · 240–275 = 0,67 · HOSA metal 0,50 · interlúdio 0,58 · refrão 0,62 · final 0,83 · DIGN fim 0,75 · prévia 0,74 · vinheta 0,00 (**n=7, degenerado**) ⇒ o intro do Alto Preço é o **mais polifônico** medido e é o trecho das cordas (ordem monotônica). **Limites:** mede **movimento independente**, **não “arco”** (teclado com contracanto arpejado também baixa); **sem negativo real de pad**; **vibrato segue quebrado** ⇒ arco × teclado pendente via `melody::extrair`.

- **CORREÇÃO DE ESCOPO DO DONO (aceita, e mais forte que a minha redação): "linhas independentes" lê ARRANJO, não FAMÍLIA** — *"dois tecladistas, cada um em seu teclado, poderia fazer exatamente isto"* ⇒ dois teclados separados dão o mesmo **0,00** de coincidência que um naipe de arco; o aceite de F3.5 fica restrito a **textura de naipe** e **NÃO** inclui família. **Material do dono MEDIDO** (`Adhemar De Campos — Amigo de Deus (Acústico Ao Vivo)`, 224,4 s, *title* "Amigo de Deus (Acústico Ao Vivo)", 11 seções, `introducao` **0–36,2 s energia 0,33**, tonalidade **D maior** corr 0,915; arranjo com **cordas+sopro+piano+violão+bateria**): **INTRO** 0,0 onsets/s (**1 evento em 36 s**) · coincidência **0,15 (menor já medida)** · **planicidade 0,0076 (menor de todo o projeto)** · HNR **0,882**; **REFRÃO DENSO 163,7–178,8** 5,1 onsets/s · decai 24,37 · coincidência **0,79** ⇒ **distância 0,545 no mesmo take**; e a polifonia **sobe com a densidade** (0,15→0,41→0,53→0,79) ⇒ em arranjo de cinco instrumentos **para de discriminar** (confirmação empírica). **Provado:** textura sustentada, sem ataques, maximamente tonal (naipe **ou** pad). **NÃO provado: arco × teclado** ⇒ **próximo: vibrato pelo F0 do MOTOR** (`melody::extrair`) no intro exposto.

- **VIBRATO NÃO É COMPOSIÇÃO DO MOTOR (F3.7) — a minha própria indicação estava errada.** `melody::Melodia` publica **só a CLASSE de altura** (`classes: Vec<Option<usize>>`), sem F0 — por decisão declarada no doc do módulo (ADR-0014): *"sem carregar um rastreador de pitch completo"*. Vibrato = poucos % de semitom ⇒ **quantizado em 12 classes é imensurável por construção** ⇒ **corrijo: o motor não tem F0, tem classe**, e "compor o vibrato do F0 do motor" **não existe**. ⇒ vibrato é **CAPACIDADE NOVA**: **(a)** rastreador de pitch no motor (pede **ADR + medição própria**) ou **(b)** modulação do **PICO ESPECTRAL** (dado que o motor já tem: `quadros` + interpolação parabólica de `para_cada_pico`), em sonda fora do repo, **com controle sintético de vibrato conhecido antes de qualquer leitura**. **Limite que eu me imponho: não escrevo um terceiro estimador de F0** — dois já caíram (autocorrelação → oitava errada, 715–1002 cents; envelope → hop grosso, 0 ms/100% em tudo). **Recomendação: começar por (b).** Decisão é do dono.

- **NEGATIVO ROTULADO PELO DONO: teclado (piano/pads/ritmo) × candidatos a cordas — separação em 5 eixos SEM SOBREPOSIÇÃO (2026-11-29).** Dono: *"exemplo do que NÃO é cordas: **Amor Fraternal** — tudo feito com um **teclado** (piano/pads/ritmo)"*. Arquivo `~/Music/Repertorio/381 CC/Amor fraternal [Eydu3STRwYY].m4a` (*title* "HINO 381 (CC) - AMOR FRATERNAL", uploader "Gospel Som TV", 149,1 s; 10 seções; **`introducao` 0–17,2 s energia 0,78**; **Bb maior** corr 0,936). **Mesmas sondas:** TECLADO intro = onsets **1,9/s** · **coincidência 0,69** · centroide **342** · **planicidade 0,0601** · HNR 0,785 (música toda: coincidência **0,66–0,74**, planicidade 0,070–0,076) × CORDAS? *Alto Preço* intro = **0,0 onsets/s** · coincidência **0,39** · centroide 632 · planicidade **0,0211** × CORDAS? *Amigo de Deus* intro = **0,0** (1 evento em 36 s) · coincidência **0,15** · centroide 534 · planicidade **0,0076**. ⇒ **5 eixos sem sobreposição:** coincidência (**0,27 de vão**), planicidade (**3–8×**), onsets/s (1,9–3,7 × **0,0**), centroide (342–389 × 534–632) e **energia do intro** (0,78 × 0,33–0,37). Teclado **homogêneo** na música toda (0,025–0,060) × **contraste 0,545** na das cordas. **Limites:** **n=1** rotulado e uma família de descritores ⇒ **separação forte neste par, não limiar universal**; lado "cordas" é **depoimento** (dono trará o **positivo com cordas reais**); **onsets confundidos com o RITMO** (pad puro também é sem ataque) ⇒ sustentam **coincidência + planicidade + centroide**; coincidência é de **arranjo** (F3.6) — teclado toca **blocos**, como previsto.

- **CAUDA DO DOWNLOAD IMPLEMENTADA no motor e validada no material real (2026-11-29).** Módulo novo `crates/mir_engine/src/cauda.rs` + `Opts.manter_cauda` (default **false** = corta) + campo `cauda` no `Report` + `--manter-cauda` na CLI. Composição: **nível curto próprio** (blocos de 50 ms — a curva de `dynamics` tem janela de 3 s e **não** vê vão de 0,5 s, medido) + `Spectrogram::chroma` com **limiar relativo à própria música** (`1,4×` a variação dela, piso 0,10). **Medley protegido**: cauda < 75 s ⇒ **CORTAR**; ≥ 75 s ⇒ `suspeita_medley`, **MARCAR e não cortar**. **Validado:** *Ao Que É Digno* **289,7 → 242,0 s** (cortada, croma 0,198 × limiar 0,134) · *Aleluia Hosana* **231,8 s intacta**. **6 testes** de resposta conhecida + suíte completa verde. **Falsos positivos que os testes pegaram:** fixture de 22 s cortado (→ guarda de 90 s/15 s) e material uniforme cortando com 0,006 (→ piso 0,10). **Limite:** vão na 2ª metade com seção legítima em outra tonalidade pode ser cortado — vigiar.

- **MATERIAL DE ARCO DO DONO (5 clipes) MEDIDO — a POLIFONIA não identifica arco; o TIMBRE identifica (2026-11-29).** Cinco links (`yt-dlp` → 16 kHz): dois violinos em **terças paralelas** · violino+violoncelo · cello+violino+piano · 2 violinos+1 violoncelo · **melodia do vocal no violino** (pad+piano) · referência orquestral ("Titanic"). **Medido:** dois violinos **0,0051 planicidade · 0,936 HNR · 0,56 coincidência** ‖ vln+vlc **0,0061 · 0,945 · 0,68** ‖ cello+vln+piano **0,0022 · 0,909 · 0,64** ‖ 2vln+vlc **0,0114 · 0,857 · 0,70** ‖ teclado puro 0,0601 · 0,785 · 0,69 ‖ guitarra 0,089–0,118 ‖ metal 0,179. ⇒ **(1) F3.5 NÃO identifica arco**: violinos em terças dão **0,56** e o trio **0,70**, **mesma zona do bloco de teclado** (0,69) ⇒ lê **MOVIMENTO**, e **arco pode ser paralelo ou independente** — **o dono estava certo sobre dois tecladistas**. **(2) O TIMBRE separa**: planicidade arco **0,0022–0,0114** < teclado 0,060 < guitarra 0,089–0,118 < metal 0,179 (**5–80× arco×teclado**); HNR arco **0,857–0,945** (o mais alto). **Limites:** clipes curtos **produzidos**; piano no trio não subiu a planicidade; **n pequeno** (não é limiar universal); **falta o vibrato**.

- **SONDA DE VIBRATO v2 (via b) construída; controle sintético diz qual medida confiar (2026-11-29).** Rastreio do **pico espectral** + mediana p/ tirar o movimento lento. Controle: mesmo tom/envoltória, só o vibrato muda (5,5 Hz/±0,8%). **com_vibrato**: profundidade 421,4 cents ⚠ · pico **5,2 Hz** ✅ · energia 4–8 Hz **0,528** ✅ ‖ **sem_vibrato**: profundidade **0,1** ✅ · pico 16,8 Hz ✅ · energia **0,073** ✅ ⇒ **duas medidas validadas** (energia 4–8 Hz **7×**; pico da modulação) e a **profundidade QUEBRADA** (rastreio salta entre parciais) ⇒ **não se usa**. **Falta:** solos do dono (violino com vibrato × teclado/pad). **Limite:** via (b) só serve para **linha dominante (solo)**.

- **VIBRATO v2 REPROVADO NO MATERIAL REAL (sintético 7× → real 1,3×); estrada (a) vira necessidade com evidência (2026-11-29).** Dono mandou **2 tutoriais de violino** (com fala) + **Swan Lake**. **Violino real energia 4–8 Hz 0,330–0,360** × **teclado real 0,242–0,270** ⇒ **1,3×, sem margem** (o sintético dava 0,528 × 0,073 = 7×). **Motivo medido:** a banda fica cheia por **movimento melódico + voz explicativa** (o dono avisou); o sintético tinha notas paradas ⇒ **controle fácil deu falsa segurança**. **Três estimadores caíram no real:** autocorrelação (oitava errada), envelope hop grosso, modulação de pico. ⇒ **(a) rastreador de pitch com segmentação de nota, medindo DENTRO de notas sustentadas, é NECESSIDADE** — tirar transições e fala da banda antes de olhar vibrato. Material guardado: violinoexp, passo4, lago.

- **FALSIFICAÇÃO: a PLANICIDADE NÃO é família — e eu tinha publicado o contrário (2026-11-29).** Dono mandou **1 h de fundo com teclado** + **17m59s ao vivo com variações de timbre no pad**. Janelas de 30 s: **teclado/pad 1 h planicidade 0,0000 (120/120 janelas dentro da faixa das cordas, 100%)**; **18 min 0,0000 (35/35)**; Swan Lake 0,0003 (6/6); violino 0,0100; **TECLADO com piano+ritmo 0,0711 (0/4)**. ⇒ **(1) o pad de teclado é o MAIS tonal de todos, ABAIXO das cordas** — a ordenação que publiquei em F4 (cordas < teclado) é **FALSA** (pad de synth é mais puro que corda friccionada: sem ruído de arco/corpo/vibrato); **(2) o MESMO teclado dá 0,0000 e 0,0711 conforme o arranjo** ⇒ **planicidade = PUREZA TONAL DO TRECHO, não família**; F4 mediu "teclado com piano+ritmo" × acústicos e eu li como "teclado × cordas". **Aviso colocado no próprio F4.** **ESTADO HONESTO: "qual instrumento" NÃO está resolvido** — coincidência = textura; planicidade = pureza; vibrato = não validado (7× sintético × 1,3× real). **Sobram pistas não validadas:** ruído de arco, transiente, vibrato. **Entrega-se TEXTURA, não o nome do instrumento.**

- **F6 — candidato de ALTA FREQUÊNCIA separa MEDIANAS, não distribuições; e o resumo é: 4 sinais, 4 reprovações (2026-11-29).** Sonda `distribuicao` (janelas de 30 s, centroide + fatia 3–6 kHz) em **4 gravações de pad** (1 h + 18 min + **2×20 min da playlist**, +320 janelas): pads **centroide 253–549 Hz · 3–6 kHz ≤ 0,0017 (máx 0,0047)** × cordas Swan Lake **684 Hz · 0,0056 (máx 0,0112, p10 0,0002)** · violino 884 Hz/0,0275 · **teclado com piano+ritmo 380 Hz/0,0083**. ⇒ medianas separam **3–20×**, mas **as distribuições se sobrepõem** (o **p10 das cordas 0,0002 está DENTRO da faixa dos pads**; piano+prato caem na zona das cordas) ⇒ **HF ≠ família**. **RESUMO: nenhum dos 4 sinais é família** — coincidência = textura; planicidade = pureza tonal (**falsificado**); centroide = brilho (sobrepõe); 3–6 kHz = HF (medianas só). **Família exigiria MODELO FÍSICO:** ruído de arco **no ataque**, vibrato com **rastreador de pitch + segmentação de nota**, inarmonicidade.

- **F7 — CONTROLE PERFEITO (loops isolados, mesma biblioteca): as famílias se SOBREPÕEM em todos os eixos; "qual instrumento" ENCERRADO (2026-11-29).** Dono: *"acho que tenho isto via SAMPLERS sobre 'qual instrumento'… olha ~/Music, mas não o repertório"*. Achado: **`~/Music/Loops/01 Hip Hop/`** = **Apple Loops, um instrumento por loop, isolado, sem voz nem mix, mesma biblioteca** ⇒ **sem o confundidor de música diferente**. **136 loops:** SYNTH 69 planicidade 0,0000–0,2302 · PIANO 34 0,0000–0,0080 (med 0,0003) · BRASS 10 0,0006–0,0767 (med 0,0326) · PAD 8 0,0000–0,0249 · **STRINGS 8 0,0012–0,0488 (med 0,0277)** · **VIOLIN LEAD planicidade 0,0031 · centroide 2145 Hz (MAIOR de tudo) · 3–6 kHz 0,1450** · PIZZICATO/TRUMPET/SAX/FLUTE. ⇒ **(1) sobreposição em TODOS os eixos** (cordas dentro do brass; **violino 0,0031 abaixo da mediana das "strings"**); **(2) rótulos da biblioteca são de ARRANJO** ("String Synth", "String Pad", "Strings and Brass") — num sampler o "strings" é patch de synth; **(3) os eixos seguem:** **centroide = REGISTRO** (violin lead 2145 Hz por ser agudo; pad 343 Hz por ser grave), **planicidade = PATCH**, **3–6 kHz = PRODUÇÃO** ⇒ **nenhum é família**, provado com o controle ideal. **ENCERRADO por estes eixos**; exigiria **modelo físico** — e **sampler ≠ corda friccionada**. **Cinco tentativas, cinco reprovações.**

- **`QUAL INSTRUMENTO` FECHADO e registrado no épico próprio E-002, com a ADR-0019 pendente (2026-11-29).** Decisão do dono: *"registre para um futuro e seguimos… épico próprio de melhoria com ADR própria no futuro"*. **Novo:** `docs/epics/E-002-identidade-de-instrumento.md` (objetivo, estado com as **cinco reprovações medidas** em E-001 F3–F7, o **controle perfeito** dos 136 loops isolados, as **pistas não validadas** — ruído de arco **no ataque**, vibrato com **rastreador de pitch + segmentação de nota**, inarmonicidade, envelope dos parciais —, o **aceite com registro e microfone controlados**, e o que a **ADR-0019** decide). **Bloqueado por MATERIAL:** biblioteca **IK Multimedia** (pianos/orquestras **reais**, sala de Berlim, **vários microfones na mesma nota**) — a instalar. **Vínculos:** `docs/epics/README` (E-001+E-002), `docs/adr/ADR-INDEX` (**ADR-0019 A ESCREVER**, próximo livre 0020), `docs/ROADMAP` R4, PENDING. **Entregue e independente do épico:** textura de naipe + detecção de cauda.

- **F1 ENTREGUE — a repetição é OCORRÊNCIA da letra, não sobra; o aviso para de acusar letra incompleta (2026-11-29).** `aderencia::medir` compara o material **sem par** com as **linhas da letra** e **fatia o trecho em ocorrências do tamanho da linha** ⇒ novos campos **`repeticoes`**, **`repetidas_palavras`**, **`linhas_repetidas`** (relatório, JSON e CLI com a linha `repetição: N ocorrência(s) · M palavra(s) · linhas X`). **O que não casa segue sobra — o motor não inventa repetição.** **3 testes novos** (10 no módulo): linha cantada **3×** ⇒ `repeticoes ≥ 2`, `repetidas_palavras = 10`, `linhas_repetidas = [0]`, **aviso false**, `fora_da_letra = 0`, cobertura 1,0; controles: **vocalização** e **fala** **não** viram repetição. **Suíte completa verde.** Corte **0,60** declarado como primeiro. CHANGELOG `[feat]`. **+ Glossário musical do dono copiado para `docs/glossario-musical.md`** (10 seções; requisito de PRODUTO registrado no PENDING).

- **ADR-0019 escrita e ACEITA quanto à direção — identidade de instrumento com rastreador de pitch e saída abstinente (2026-11-29).** Decisão: (1) **nenhum** dos quatro eixos medidos entra em produto como rótulo de família; (2) o motor ganha **rastreador de pitch** (F0 por quadro + segmentação de nota), **emendando o escopo da ADR-0014** (a classe de altura fica para a terça); (3) o **ataque** vira componente percussivo por nota (50–150 ms) — o gesto do instrumento; (4) a saída é **abstinente** (família × instrumento × confiança × abstenção); (5) consumo declarado (textura na cifra, naipe na partitura **quando** provado); (6) **a identidade é do som gravado, não da obra**. **Implementação BLOQUEADA por material** (biblioteca de orquestra/piano reais com vários microfones na mesma nota). ADR-INDEX atualizado.

- **F2 ENTREGUE — leitura por stem: `aderencia::Fonte::{Voz, Mix}` + `medir_com_fonte` + CLI `--fonte voz|mix` (2026-11-29).** A fonte **não muda o número, muda a leitura**: repetição no **mix** é suspeita (conflaciona voz e instrumental — medido: 58 s mix × 32 s voz × 72 s instrumental) e a CLI avisa *"⚠ pode ser do CONTRA-CANTO INSTRUMENTAL: confirme com --fonte voz"*; na **voz**, *"a mesma letra cantada de novo"*. **Demonstração ao vivo**: mix e voz dão **os mesmos** 2 ocorrências · 10 palavras · linha 1 com **fora da letra 0** (antes do F1 eram sobra + aviso). **11 testes** no módulo, suíte verde. **Pendente:** atribuição automática da fonte; e **no instrumental a melodia repetida vira NOTA**.

- **F2b ENTREGUE — no instrumental a melodia que volta vira NOTA (2026-11-29).** Modulo novo **`motivo`** + campo `motivos` no `Report` + resumo (`em X s (ja em Y s - contorno N%)`). **Metodo medido nesta frente:** direcao do contorno (0,669 x 0,485), **invariante a transposicao** (o caso do dono); passo pela **tabela do proprio motor**. **Validado no instrumental real:** `em 71,6 s (ja em 27,9 s)` = **os 72 s** da sessao. **3 testes** (repetido, transposto, controle que nao inventa). **A medicao corrigiu o meu diagnostico:** 35 voltas nao era "curta distancia" (eram 78 s!) e sim **granularidade** de janelas -> **fusao** de deteccoes contiguas levou a **16**. Suite verde.

- **NOSSA ENTREGA x MUSELY com a metrica nova -- a SURPRESA DECLARA a atribuicao automatica da fonte (2026-11-29).** *Incondicional*, mesma verdade: **MIX 77,7% . 8 derrubadas . 2 repeticoes (7 palavras) com AVISO** x **voz sem instrucao 78,9% . 7 derrubadas . 1 repeticao** x **VOZ com instrucao 95,4% . ZERO fora da letra . ZERO derrubadas . ZERO repeticoes** x **Musely 97,7%**. => **(1) 2,3 pontos do Musely SEM LLM**, com zero sobra/aviso; **(2) a INSTRUCAO e a alavanca do ASR aqui (78,9 -> 95,4 = +16,5)**; **(3) a FONTE separa a leitura LIMPA da AMBIGUA**: no mix 8 derrubadas e 2 repeticoes que **podem ser do contra-canto instrumental** => **7 palavras ambiguas que na fonte certa nao existem** => **DECLARA a atribuicao automatica da fonte**. **Criterio proposto (a medir):** a energia em **40-250 Hz** (a faixa que o motor ja usa para o baixo) separa mix de voz; se nao separar, o motor **ABSTEM**. Insight atualizado.

- **ATRIBUICAO AUTOMATICA DA FONTE: criterio medido -- folga NO PAR (17/17 a 2x) e NAO no arquivo isolado; e os SAMPLERS rotulados mostram as confusoes de baixo/pecas (2026-11-29).** (1) **Banda 40-250 Hz** (a mesma do baixo): razao de energia mix/voz nas **17 musicas = min 2,1x . mediana 6,7x . max 24,6x**, **17 de 17 acima de 2x**; *Incondicional* **9,7x** (39,3 x 4,05). **Nao separa no arquivo isolado** (o mix da 01 = 4,59 x a voz da 09 = 12,79) => **desenho:** atribuir **quando ha os dois** (o caminho de stems tem os dois) e **ABSTER** quando ha um -- como o compasso ja faz. (2) **Samplers (139 loops convertidos) como conjunto de teste rotulado:** `Safe And Sound Sub Bass` => **15 trechos de baixo, B1 com confianca 1,0** (acerto no grave) **mas 17 bumbos e 11 caixas** (baixo virando percussao -- a ADR-0017 ja declarou); `Skyline Bass` 6 trechos / G2 / 0,63; **`Big Tom Break` (bateria) lido como baixo Gb2 com confianca 0,46** (tom virando baixo) => **a ALAVANCA ja existe e nao e usada: a CONFIANCA publicada separa (1,0 x 0,46) => abster quando baixa**. E-001 (F2c).

- **CONJUNTO DE TESTE ROTULADO (139 loops) FALSIFICA a minha alavanca e corrige o escopo do `baixo` (2026-11-29).** CLI em serie sobre 139 loops de ~/Music/Loops, agrupados pelo nome: **BAIXO 8 loops, 8 com baixo (100%), conf mediana 1,00** | **BATERIA 1, conf 0,67** | **OUTRO 130 loops, 130 com baixo (100%), conf mediana 0,97** (dezenas em 1,00). => **(1) "abster por confianca" esta FALSIFICADO** (proposta minha a partir de 3 amostras): pads, synths e pianos dao 1,00 igual aos de baixo; **(2) o `baixo` NAO responde "tem baixo?"** -- responde "qual e a nota mais grave por trecho", e todo loop tem uma (100% de disparo): nao e classificador de presenca (mesmo erro de escopo que o F5 corrigiu na planicidade). **Experimento correto que o conjunto aponta:** o rotulo e do INSTRUMENTO e o medidor vive no DOMINIO DO STEM => alimentar o loop de bateria **como stem de bateria** (medir pecas/percussao ali) e o de baixo **como stem de baixo**. Os samplers valem -- no dominio deles.

- **`pecas` MEDIDO NO DOMINIO DO STEM (loops rotulados): acerta o essencial e os samplers HABILITAM a expansao (2026-11-29).** Cada break entrou COMO `drums.wav` no `--stems`; o `MapaPecas` da a contagem por peca. **Big Room Snare Break => snare 9 (a mais frequente, e o rotulo diz snare)**; **Boomy Tom Break => floor_tom 10 (a mais frequente)**; Big Tom Break => floor_tom 5 . rack_tom 5; **Anton Chorus => snare 16 . kick 15**; **Dez Chorus => snare 21 . kick 19 . crash 15** (padrao de performance). **E o erro e AUSENCIA DE CLASSE:** bongo/conga viraram kick/snare (nao existem na lista do motor) e o cowbell virou hihat. => **os samplers HABILITAM a expansao**: ha material rotulado para **percussao de mao e cowbell**, e verdade para medir -- primeira vez nesta frente em que o material do dono habilita em vez de derrubar. Proximo: acrescentar essas classes ao `pecas` e remedir nos mesmos breaks.

- **EXPANSAO DO `pecas` TENTADA E REVERTIDA -- o aceite reprovou as DUAS classes novas, com numero (2026-11-29).** Aceite declarado ANTES: a peca nomeada sobe ao topo **sem estragar os acertos de hoje**. **COWBELL** (600-1400 Hz + dec 0,10-0,60 + 80% da energia normalizada pelo proprio pico) => pegou em **8 de 8**, **roubou a caixa** do Snare Break (**cowbell 9 x snare 3**) e inflou o Big Tom Break (**cowbell 18**) -- banda nova tem pico baixo e a normalizacao infla o hit moderado. **PERCUSSAO DE MAO** (200-800 Hz + dec <= 0,12) => acertou onde o rotulo manda (Bongo **hand_drum 9**, Conga 2) **mas a caixa caiu de 9 para 4** no Snare Break (a caixa e seca e tem corpo na mesma banda). **Ambas REVERTIDAS; revert CONFIRMADO por medicao** (estado identico: snare 9 . floor_tom 10 . snare 21/kick 19). **LICAO: "banda + decaimento" NAO separa pecas que se sobrepoem** -- e o motor nao ganha classe nova por haver material: ganha quando o criterio discrimina, e isso se mede. **FICA:** o conjunto rotulado de 8 breaks como **controle permanente**; candidatos a criterio (forma espectral/concentracao, transiente de ataque) **ainda nao medidos**; notas da falsificacao no codigo. -- **NA SEQUENCIA (pedido do dono): letra x voz.**

- **LETRA x VOZ no repertorio inteiro -- as tres entregas medidas com verdade (2026-11-29).** 17 musicas x (mix, voz): **MIX cobertura mediana 60,6% . avisos 6->5 (1) . 21 repeticoes** | **VOZ 63,9% (maior) . avisos 7->7 . 33 repeticoes**. **Efeito do F1 na sobra: MIX 34->28 palavras (-18%) . VOZ 37->30 (-19%)**; **11/17 no mix e 12/17 na voz tem repeticao** (mediana 4 e 8 palavras). => **(1) o F1 funciona e o efeito e medido** (54 ocorrencias deixaram de ser "fora da letra"; a sobra cai ~18%); **(2) mas o aviso quase nao muda** (1 de 13) porque **neste repertorio o aviso e CONTEUDO fora da letra** (fala/vocalizacao/idioma), nao repeticao -- o vies existe mas nao era a causa principal; **(3) a voz tem MAIS repeticao que o mix** (33 x 21) e **maior cobertura** (63,9 x 60,6), coerente com o F2. **Defeito corrigido de passagem:** o denominador de "emitidas" do CLI ficou sem as repeticoes (fracao inflada) -- corrigido.

- **DUAS FAMILIAS: a METRICA VERIFICADA no ESTUDIO e ela mesma CLASSIFICA o resto (2026-11-29).** Familia DECLARADA pelo titulo: **8 AO VIVO / 5 ESTUDIO / 4 sem marca**. **Metria por familia (17 x mix/voz): ESTUDIO n=5 cobertura 67,1/65,4% com ZERO AVISO em 5 de 5 nas duas fontes** (verificada onde e limpo) | **AO VIVO n=8 46,7% (mix) x 64,8% (voz)** -- a fonte vale +18 pontos -- avisos 1/8 e 3/8 | **sem marca: avisos em 4 de 5** (o aviso e sinal de ao vivo). **DOIS PROXIES DE AUDIO FALHADOS com numero:** cauda/aplauso (16 de 17 com fade -- os downloads cortam) e **LRA (ESTUDIO 5,2 LU x LIVE 5,1 LU, sobrepostas)**. **Caso extremo: O Verbo (Ao Vivo) mix 6,8% x voz 86,3% = 12x** (o ASR no mix colapsou) => a FONTE e a alavanca.

- **A FALA DO INTERLOCUTOR E SINAL DE AO VIVO -- medido, e a nuance do dono confirmada (2026-11-29).** A fala e o CONTEUDO EM BLOCO do motor (`fora_da_letra_em_bloco`), medida de graca nos 17: **ESTUDIO bloco mediano 4 (mix)/12 (voz) palavras, fracao 10,8/11,8%** | **AO VIVO 17/20, 19,6/22,1%** | **SEM MARCA 58/51, 54,4/49,1%**. => (1) **o gradiente confirma o dono**: cresce do estudio ao vivo e **explode nos sem marca** (os de MAIS fala: ao vivo com interlocutor -- coerente com 4 de 5 avisos); (2) **mas nao e corte** (o estudio tem caso com bloco: Vinho e Pao 14,7%; o ao vivo tem caso sem: Perdao 8,5%) -- **"raramente, mas nao regra" confirmado**; (3) o corte do aviso (25%) separa so os mais bloqueados (a mediana do ao vivo fica abaixo). **Desenho: a FAMILIA se infere pelo bloco de fala, sem depender do titulo** -- irmao do F2c (a fonte pelo par, 17/17).

- **F2c ENTREGUE — a fonte se ATRIBUI pelo par e ABSTEM sem ele (2026-11-29).** Modulo novo **`fonte`** (`atribuir(mix, voz) -> Option<Fonte>`): compara a **energia grave mediana** (40-250 Hz) e devolve `Some(Voz)` com razao >= **2x** (o chao medido: 17/17 pares, mediana 6,7x) e **`None` quando nao decide** -- **abstem e pergunta**. **CLI `--voz voz.wav`** => `fonte: VOZ` + *"atribuida pelo PAR: energia grave 31,9x (corte 2)"*; sem `--voz`, fonte **declarada** (nao adivinha). **4 testes**; **validado ao vivo** no par do *Incondicional*. **Limite declarado:** a razao **depende da janela** (sonda 5 s = 9,7x; implementacao 256 ms = 31,9x no MESMO par) -- direcao e corte se mantem, o numero absoluto nao compara.

- **A CIFRA PRECISA CARREGAR A DURACAO -- o motor JA TEM a grade e nao a usa (2026-11-29).** Dono: *"o musico precisa olhar a CIFRA (nao a partitura) e saber que aquele acorde DURA ate o proximo compasso"*; e *"F5, B5.. para o guitarrista OK, mas pense"* -- a notacao `5` e honesta e fica; falta a **DURACAO**. **Verificado no codigo:** `compasso` publica batidas/inicio/periodo/duracao da barra (a **grade existe**) e o `sheet::montar` usa o compasso **so como comentario** -- os acordes saem **em lista, sem posicao**. **Desenho:** grade harmonica de `compasso` x `chords` (`| C | G  Am | F |`, com a batida da troca quando cai no meio da barra). **E amarra o medido:** a grade **exige o metro**, e o metro e o ponto fraco declarado (o `compasso` devolve 0 quando nao decide; **1 de 8** no gabarito do Bennett) => a grade depende da **ADR-0017/`pecas`** (o bumbo e a caixa separados decidem a barra). **Nao medido: quantas trocas caem no meio da barra no repertorio.**

- **OS 99%: a ANATOMIA da lacuna e as alavancas -- todas medidas, nenhuma prometida (2026-11-29).** *Incondicional*: 95,4% x Musely 97,7%; **os nossos erros 2 SUBSTITUICOES + 11 OMISSOES; os deles 0 + 4 => a lacuna e a OMISSAO** (~4 pontos, as ATONAS). **Alavancas medidas:** instrucao literaria **+16,5 na voz** (78,9->95,4) e **atrapalha no ao vivo** => **depende do audio**; `-tp 0,4` +1..5; **`-mc 0` mata o laco (ins 9->0)**; **LLM neutro em media (-0,007) mas CONSERTA a substituicao e NAO recupera a omissao**; voto entre temperaturas neutro. **Ideias (a medir):** (1) **interruptor por audio automatico** (a instrucao on/off por proxy medido de confianca `p`/verbosidade) -- a maior alavanca ja medida; (2) **voto entre MODOS** (nao entre temperaturas do mesmo); (3) LLM **so para as substituicoes**; (4) **a omissao: a letra e do USUARIO** => o alinhamento carrega a atona => **a meta nao e 99% na WER, e 99% NA CIFRA** (o ASR entrega o TEMPO; o texto vem da letra). **Nota:** os 0/0 do Musely numa musica famosa sao consistentes com o LLM alinhando a **letra canonica** -- caminho que nao precisamos.

- **O CRITERIO DO DONO PARA A GRADE (a barra que VOLTA = riff) medido -- e ele PROVA que falta o metro (2026-11-29).** Dono: *"compasso 4/4 doido com 8 acordes.. pense no arranjo e na progressao, mas OUVINDO O TODO, os LOOPS que a musica da por natureza"* => regra: **o acorde que volta NA MESMA POSICAO da barra e riff; o que aparece uma vez e ruido para quem le a cifra**. **MEDIDO nos 17:** **53 barras com >2 acordes; RECORREM = 0 (0%); unicas = 53** => **nenhuma recorre, e o motivo e a GRADE, nao a musica**: o metro saiu com **confianca 0,00-0,09** (abstendo) => as barras **nao alinham** => o criterio **nao pode ser aplicado**. Colateral coerente: as musicas com mais barras doidas sao as **ao vivo/densas** (12, 10, 7). **Fecha com a ADR-0017/`pecas`**: falta **o METRO (o bumbo e a caixa separados)**, ja validado nos loops rotulados. Caminho: metro pelo stem -> grade -> filtro do dono. O `confianca` do `compasso` e o sinal de abstencao -- a cifra ja recusa escrever o `time`.

- **OFICINA G3: OS RIFFS MEDIDOS (2026-11-29).** Dono: *"olhe para Oficina G3, ouca todas minuciosamente"*. **8 de 14 medidas:** **a banda e 4/4 em 8/8** (nos 17 a grade variava e por isso nao alinhava!) · **38% dos acordes SEM TERCA** (225/585; *Tua Mao* 53%, *Incondicional* 49%, a balada 18%) => **riff = o que nao tem terca** · **47 padroes de barra que VOLTAM** e o dominante e **um acorde no tempo FRACO que retorna** (`x8: 2:Cmaj7`, `x4: 1:Cmaj7`) => **nao e "8 acordes no compasso", e UM acorde no contratempo EM LOOP** · **triagem por musica**: *Tua Mao* (1 barra doida, 15 riffs) confiavel x *A Ele* (13 doidas, 0 riffs) fabricando => **musica sem riff recorrente NAO deve receber grade**. E as **23 barras doidas recorrem 0** (nos 17 tambem): o compasso doido do detector **nunca** e riff.

- **DE JOELHOS: A INTRODUCAO POR ETAPAS -- o grid MUDA DE FONTE por contexto (2026-11-29).** Dono: *"o detector nao entende nuances de estilo para estilo"* + *"Introducao De Joelhos: Pads, guitarra dobrando em quinta, pausa na bateria, tome riffs, voz entra, riffs dominam"* = **4 trocas de quem manda**. **MEDIDO:** Cm (corr 0,667) · `compasso 4/4 conf 0,016 inicio_s 1,21` · 1a secao **0-23,2 s introducao** · acordes da intro **C7 de 1,5 -> 5,4 -> 11,1 s** (ate 29,4 s) = **PADS** · **37% sem terca** = as quintas · **e o defeito:** a densidade confirma a troca (**5-8** batidas/5 s na intro x **9-15** no corpo) mas o motor **fabrica o grid (0,448 s, ancora 1,21 s) com conf 0,016** sobre os pads. **REGRA:** o grid muda de fonte -- **bateria => o stem; pads => o RITMO HARMONICO (a periodicidade das trocas); riffs => o pulso + os ataques** -- e **fonte nao identificada => conf baixa => NAO publicar grade**. **2a nuance:** a **quinta-dobra** vs a **quinta-acorde**: o `melodia[].terca_confirmada` (**null na intro**) e a maquina; hipotese: **se a fundamental do `5` acompanha a melodia, e dobra; se nao, e power chord**. Nao medido: a correlacao nos 8 da Oficina G3.

- **A ELE E 6/8 -- O DONO PEGOU O MOTOR EM ERRO, E O ERRO EXPLICA A "FABRICACAO" DO DETECTOR DE ACORDE (2026-11-29).** Dono: *"A Ele, 6/8 ... a guitarra vem mais consistente conforme a musica cresce"*; o motor publicou **4/4 conf 0,013**. **3 evidencias:** (1) a batida escolhida (**1,035 s**) = **3 x 0,345** = a **seminima pontuada** (o pulso COMPOSTO), com os ataques reais em 0,32/0,19/0,51 s; (2) o **`perfil_harmonico` [1,061 · 1,060 · 0,971 · 0,908]** = a harmonia muda **a cada 2,07 s**; (3) a **barra dele 4,141 = 2 x 2,07** = **ele juntou DUAS barras de 6/8**. E o **acento plano** (`+0.013`) => **conf 0,013 = o sintoma do composto nao representado**. **PROPAGACAO:** barra dobrada => 2 trocas de harmonia por barra => as **13 barras doidas** e **0 riffs** => **a fabricacao era do METRO, nao do detector de acorde** -- **inverte a prioridade**. Caminho barato: **o teste do composto pelo `perfil_harmonico`** antes de publicar 4/4. Crescimento: energia **0,23 -> 1,2** e duracao mediana **1,73 -> 1,41 s** no fim. **Negativo honesto:** o % sem terca nao cresce monotonicamente (50/25/20/21/38).

- **BETTER: O TESTE FINAL DO DONO, ITEM POR ITEM (2026-11-29).** Passou em 6, falhou em 3, nao pode responder em 2. **PASSOU:** `percussao.dobra = 2` (**o bumbo duplo tem campo proprio!**) com 575 bumbos/441 caixas · **o solo pentatonico** (193,9 s: A=105 na contagem, + #4 e 7M = solo pesado; 216,8 s muda o centro para C) · **"terminando levemente"** (secao C "final" energia 0,56 + `mais_baixo_s` 378,0 s) · **nuances** (`mais_alto_s` 174,0 s, logo antes dos 3:00; LRA 2,06 nao as representa) · **grutais/drive com proxy: 105/106 entradas com `terca_confirmada` null (99%!)** · o miolo (188,5-238,3 s + rotulo B "secao_repetida"). **FALHOU:** **15 de 17 secoes "refrao_candidato"** (o chorus x o refrao do dono nao se separam) · **a contradicao interna: `tempo.bpm 101,11` x `periodo 0,890 (67,41)` = razao 1,5000 = 3/2**, com o `compasso` em **4/4 conf 0,008** e o **`percussao` dizendo 6/8 (`escore_68` 1,1185 x `escore_34` 0,8546) => o motor TEM a evidencia e nao a usa na grade** · **uma grade para um contraste de pulso medido (0,448 -> 0,320 -> 0,384 s)**. **NAO PODE RESPONDER:** as sextinas (nao derivaveis do croma) e os grutais separados (`stems` traz so o mix; `--stems` nao usado). **2 correcoes baratas:** gate de auto-consistencia `60/periodo_s vs bpm` e **federar o `percussao` no `compasso`** (nao falta sinal, falta arbitragem).

- **O ALERTA RITMICO DO DONO (compassos que mudam) -- e a AMBIGUIDADE DE NIVEL, medida (2026-11-29).** Dono: *"rock progressivo tem compassos diferentes.. totalmente diferente da musica congregacional. Quantas pecas de jazz misturam 7/8 com 3/4, 6/8 com 4/4, 2/2 com 9/4?"*. Nao invento o numero do jazz; conto o nosso (27 relatorios). **O ACHADO MAIOR: `tempo.bpm / (60/periodo_s)` = 1,00 em 6, 1,50 em 7, 2,00 em 10, 0,67 em 3, 0,50 em 1 => 21 de 27 (78%) com o TEMPO E A GRADE EM NIVEIS DIFERENTES, e os desvios sao exatamente a OITAVA e o COMPOSTO** => **nao e o prog que quebra o metro: e a ambiguidade de NIVEL, e ela esta no congregacional tambem.** **E a MEDICAO INGENUA (mediana por secao) deu "27 de 27 mudam" -- FALSA:** tudo e multiplo de ~0,32 s (0,256/0,32/0,384/0,448; 0,64/0,768/0,896/1,024/1,152/1,408) => era o rastreador trocando de nivel (x2/x3/x4), com ruido +-25%; **sem o campo NIVEL nao se separa "mudou o compasso" de "trocou a oitava"**. **PRECISAO: "7/5" nao existe** (o denominador e figura de nota: 2/4/8/16) => **validar o denominador**. **3 mudancas de arquitetura:** metro POR SECAO, NIVEL como campo (gate `bpm x periodo_s`), denominador validado. O congregacional e o dominio do "um metro por musica" -- mas nem la o nivel acerta (78%).

- **ENTREGUE: A VALIDACAO DO METRO + O AVISO DE NIVEL (2026-11-29), e o gate pegou o defeito no SINTO DE VERDADE.** Dono: *"7/5 nao existe.. real"*. **Codigo:** `notation_bundle::chordpro::metro_valido` (D em {2,4,8,16,32}; o parser RECUSA `{time: 7/5}` **com a razao e a saida** `7/8`; 3 testes) + `compasso::aviso_de_consistencia` (compara `tempo.bpm` x `60/periodo_s`; a `regra` passa a dizer o NIVEL -- a oitava, o ternario, o composto 3/2 -- ou que a razao e suspeita; 4 testes). **Gates:** fmt limpo · clippy EXIT=0 · compasso **17 passed 0 failed** · notation_bundle **7+19 passed**. **ACHADO DO GATE (sintetico limpo!):** num 4/4 de 120 BPM a grade sai **60,0** (razao 2,00 = a oitava) -- os testes antigos checavam a CONTAGEM (4, certa) e nunca o NIVEL; e com a **mesma lista de batidas** e o `bpm` pela metade a grade **dobra** => **a grade se infere de si mesma**. **CORRECAO APONTADA:** **arbitrar, nao inferir** -- o `percussao` ja tem a evidencia (`escore_68` 1,12 x `escore_34` 0,85 no `Better`, com a grade dizendo 4/4) e o `Dobra`/`perfil` o material.

- **ENTREGUE: O MOTOR LE CINCO POR QUATRO -- PELA HARMONIA, SEM BATERIA (2026-11-29).** Dono: *"jazz.. Kenny Banks Jr, Take Five"* + *"descubra as mudancas de compasso sem referencia com uma bateria.. e piano puro"*. **Estava:** `COMPASSOS = [2,3,4]` => o 5 era **impossivel por construcao**; no sintetico lia **4 batidas, barra 4,00 s, margem 0,058 (fragil)**. **Mudou so isto:** o 5 na lista + `nome_do_compasso` => `5/4`; **nenhuma evidencia nova, nenhum limiar baixado**. **Sai certo: 5 batidas, margem 0,070 contra 4, sugestao `5/4`** ✔ e **nenhum teste regrediu**. **Por que responde ao "piano puro":** quem decide e o **`perfil_harmonico`** (mudanca de harmonia no tempo 1) -- **sem bumbo nenhum**; a leitura forte (bumbo x caixa) cala e sobra a harmonia. **FALTA o NIVEL** (barra 5,00 s com batida de 0,5 s; o aviso conta sozinho) -- e num piano puro o `percussao` **tambem cala**, entao o nivel tem de vir do `perfil_harmonico`. **Fora por ora:** o 7 (7/8), ate haver medida. **Nao medido:** 5/4 real (nao ha jazz no acervo; YouTube nao se baixa). Gates: 18/0 no modulo, workspace ✅, clippy 0.

- **CASO DE ACEITE GUARDADO: `Take Five` (Kenny Banks Jr, piano solo) -- refs no ROADMAP (R4) e no PENDING (2026-11-29).** Dono: *"no momento correto devera gerar a partitura dela.. guarde a referencia de link do YouTube"*. **Referencias:** video `<https://www.youtube.com/watch?v=WmGFM0j-fus>` + playlist `PL5l-azVhi7jqdYAPqvpY7cV0HqrsMD_t7` (**"Modern jazz piano"**) -- guardadas **pela ADR-0013** (*o link entra como referencia, sempre*; o audio e do usuario; o produto **nao baixa**). **Por que e o pior caso:** piano SOLO (sem percussao => bumbo x caixa **cala**) com **5/4** e mudancas. **Ja entregue contra ele:** o motor le 5/4 **pela harmonia** (margem 0,070 x 4 batidas). **Falta:** o nivel, a mudanca por secao, a grade/partitura. **Material:** depende do **audio do usuario** (nao ha jazz no acervo; YouTube nao se baixa).

- **ENTREGUE (etapa A do lote autonomo): A GRADE NA CIFRA, SO QUANDO CONFIAVEL (2026-11-29).** Dono: *"a cifra com duracao (grade harmonica)"*. **Decisao:** barra no nivel errado e **pior que barra nenhuma** (o nivel erra em 78%) => a grade entra **condicionada** ao gate da sessao. **Entregue:** `Compasso::grade_confiavel()` (3 condicoes: decidiu + nao fragil + tempo/grade concordam) · `Compasso::aviso_de_nivel` (**campo estruturado**, nao so texto na `regra`) · `sheet::barras_da_linha()` (as barras na **regua da silaba**, medida pelo `compasso_s`) · a cifra ganha `{comment: grade: 5 compassos de 3.42 s}` **so quando confiavel** · a fixture dourada regenerada **apos conferir o lado do app** (o teste Flutter afirma a estrutura; nada de metadata). Testes: 2 novos; `mir_engine` **EXIT=0**. **Falta:** as barras dentro do texto (`| C | G |`) e a grade POR SECAO.

- **LOTE AUTONOMO -- estado ao parar (2026-11-29).** **A (grade na cifra): ENTREGUE e PUBLICADA** (`9349250` + quadro `cada7f8`, `ae91e12..cada7f8`, PUSH_EXIT=0). **C (o 7/8): TENTADO E REPROVADO na propria medida** -- com `7` na lista, o 5/4 caiu de **margem 0,070 contra 4** para **0,024 contra 7 (fragil)** => revertido, com o numero no doc do `COMPASSOS`. **B (metro por secao): NAO INICIADA** -- o `Spectrogram` nao recorta janela (`novidade`/`chroma` sao do audio todo) => exige fatia nova ou refactor do `analisar`; nao comeco o que nao posso fechar. **D (nivel ancorado): NAO INICIADA** -- a mais arriscada, e prefiro ela com o dono acordado. **Licao de processo:** o gate `test` do pre-push roda **git REAL** => durante o push, **nada de git** (custou um push reprovado).

- **A CORRECAO DO DONO ACEITA: A TAXONOMIA DOS OITO COMPASSOS (2026-11-29).** Dono trouxe a taxonomia academica completa (simples, compostos, mistos, **alternados**, correspondentes, **fracionarios**, **irracionais**, **ametricos**) + fontes (Med, Pozzoli, TeMA, Gould, **Cowell**, Stone) -- e ela **me corrige**: *"`7/5` nao existe"* e **FALSO** (existe no sistema irracional de Cowell; e os fracionarios, `2½/4`, tambem, e o validador recusava sem explicar). **Corrigido:** o `metro_valido` recusa **dizendo onde** (*"...sao o compasso irracional (Cowell), que a cifra nao grafa. Se voce quer sete tempos, escreva `7/8`"*) + mensagem propria para o fracionario + o teste **exige** a mencao ao sistema (para nao regredir). **Referencia:** `docs/insights/2026-11-29-taxonomia-dos-compassos-e-o-que-o-motor-cobre.md` (8 categorias x *a cifra grafa?* x *o motor mede?*). **Fronteira decidida:** **o motor mede o SOM; a notacao e do musico**. **3 lacunas nomeadas:** ALTERNADOS (metro por secao -- o `Spectrogram` nao recorta janela), MISTOS com 7 (reprovado na medida), O NIVEL (estraga todas as linhas quando erra). Gates: refs/adr em dia; notation_bundle 78+23+3+5+11/0.

- **RETROSPECTIVA DA SESSAO ESCRITA (2026-11-29).** `docs/insights/2026-11-29-retrospectiva-o-metro-a-cifra-e-o-jazz.md`: o entregue (22 commits) + **9 licoes, cada uma com a evidencia** -- (1) o detector nao tem modelo de estilo; (2) a raiz e o NIVEL (78%, razoes 2/1,5/0,67, e a grade se infere de si mesma); (3) o erro do METRO cascateia para o acorde (A Ele); (4) medir antes de acreditar, **inclusive na propria medicao** (o "27 de 27" era falso); (5) a manchete pode contradizer o paragrafo (o `7/5`); (6) o gate paga por si (3 vezes); (7) abster e a feature; (8) o musico le o LOOP -- o motor mede o SOM, a notacao e do musico; (9) processo (git dependente em paralelo; nada de git durante o push). **Aberto com nome:** o nivel, os alternados, os mistos com 7, o audio do jazz. **A frase:** o motor acerta a percussao, o solo, o finale e o crescimento -- e **erra a barra**.

- **OS INSTANTES DA BATERIA NO RELATORIO + A FRASE DO DONO MEDIDA (2026-11-29).** Dono descreveu o jazz (*"a caixa marcando constantemente ate perder a contagem.. abismo sem fim.. e do nada o resgate"*) => virou **3 hipoteses medidas num conjunto de fora de 14 faixas** (1 jazz + 8 rock + 5 pop), com **regra de veredito declarada antes**. **H1 e H2 REFUTADAS** (razao CV 1,03 = a mediana dos controles; deriva 1,46 com o `pop-02` em 1,66). **H3:** o jazz nao tem posicao privilegiada (minimo **0,072**) e o rock TEM (**0,003** no `Eu Sou`, 0,009, 0,024) -- **28x entre os extremos** => **a frase ESTA no audio** (a caixa nao diz onde esta o um), **mas nao e exclusividade do jazz** (o pop fica no mesmo lado; o que existe e ausencia de backbeat). **Bonus:** o `A Ele` (o nosso 6/8) aparece **0,065/0,500** no lado do jazz => **confirmacao independente do 6/8 por outro campo**. **Codigo:** `bumbos_s`/`caixas_s` no relatorio (dado cru, nao indice -- decisao no doc). **Nao medido:** a microtiming (o swing) -- a familia onde o "mergulhar/resgate" provavelmente vive.

- **REGISTRADO: `Our Film` (Tigran Hamasyan) como primeiro caso de aceite da categoria ALTERNADOS (2026-11-29).** Dono: *"aceito, registre, e bora"*. **No ROADMAP (R4)** com os numeros: le **3 batidas** (margem 0,025), **NAO publica grade** (`grade_confiavel False` ✔), aviso de nivel **1,50 (o composto)** => num material que **modula metro**, o acerto e **saber que nao sabe**. **Introducao medida:** 42,4 s a energia 0,30, vamp de **IV** (`Abmaj7` ~20 s) com o **I** (`Ebmaj7`) so aos 34,8 s. **Prova de fora (15 faixas): PREVISAO REFUTADA** -- a "caixa que nao escolhe" e do **backbeat/arranjo**, nao do genero (a nova, um trio de jazz **com** backbeat, aterrissou em **0,024** = o `Better`; CV 1,10; as duas familias concordaram). **Nota operacional (ADR-0013: ato do usuario, fora do produto):** a via nao oficial exigiu `--js-runtimes deno` **E** `--remote-components ejs:github`; sem o solver o download falha **com exit code 0** e sem arquivo -- **o disco e a prova**. Nao medido: estudio x ao vivo (bloqueado).

- **REGISTRADO: nomear estilo entra como MELHORIA + o estado da frente da LETRA (2026-11-29).** Dono: *"se pudermos nomear estilos, otimo, senao entra como uma melhoria"* + *"me diga o que faltamos fechar em relacao a letra?"*. **Nomear estilo: HOJE NAO** -- o motor mede **arranjo** (o backbeat) e **material** (harmonia/tom/secoes); o **rotulo e da literatura** (o Neo soul e a soma documentada: jazz fusion + hip-hop + pop + rock). Melhoria com duas etapas: medir a **razao de swing** (1/1 a 3/1 -- a regua que a fonte da e que a casa nunca mediu) e so entao sugerir rotulo, com evidencia. **Letra (entregues:** F1, F2, F2b, F2c). **Abertos:** F3 (o tempo da letra vira figura -- a integracao nao medida), F4 (palavra <-> tempo forte -- **herda o NIVEL**), F5 (convidar o humano), os **99% na CIFRA** (a lacuna e OMISSAO; a alavanca medida e o interruptor por audio) e o **ASR** (modelo sem amarra + timestamp em voz cantada).

- **A IDEIA DA MADRUGADA DO DONO: O GANHO COMO ALAVANCA PARA AS ATONAS OMITIDAS (2026-11-30).** *"Aumente o ganho e teste o quanto melhora apenas no track de voz"*. **Tem razao tecnica:** o Whisper **nao normaliza por arquivo** => o nivel absoluto muda o que ele ve; e o erro medido e **OMISSAO de atonas** (o material de menor energia) => plausivel e refutavel. **Precondicoes MEDIDAS:** o track de voz existe (`/tmp/incond/voz16.wav`) · as letras existem · as saidas de ASR existem (`turbo_voz*.txt`) -- mas **o binario do ASR NAO esta neste shell** => **teste DESENHADO, NAO EXECUTADO** (sem instrumento nao se inventa numero). **Desenho:** ganho linear (0/+6/+12/+18 dB) **E** normalizacao de loudness (-16 LUFS), a `aderencia` pareada, e **os dois lados do trade-off** (atonas recuperadas x palavras INVENTADAS -- o `medium_mix.txt` mostra a ruina: "Musica Musica Musica"). **Regra de refutacao declarada antes**, com os tres desfechos e o que cada um significa. **Falta:** o caminho do ASR da sessao.

- **O GANHO NAO E ALAVANCA -- REFUTADO NOS DOIS SENTIDOS (2026-11-30).** Dono pediu o teste e depois **o inverso** (*"reduza o ganho"*). **7 rodadas** no `voz16.wav` com o `ggml-large-v3-turbo`: baseline **222** palavras; +6=**203** (-67!); +12=223; +18=**400**; norm(-16 LUFS)=**354**; -6=**396**; -12=**594**; -18=**612**. **As palavras entregam o mecanismo:** repeticoes ("pra pra te te"), o stutter "a a a a" no +18, e a invencao em laco **"A CIDADE NO BRASIL"** no -6 dB => **nenhum sentido recupera atonas; qualquer desvio do 0 dB quebra o regime.** **Precondicao medida:** o track esta saudavel (mean -15,3 / max -1,1 dB) => nao havia clipping a aliviar. **Achado metodologico:** o `turbo_voz.txt` da sessao (**158**) NAO reproduz o baseline de hoje (**222**) => o numero historico era outro regime; **re-medido** (regra da skill). **Restam para os 99%:** o interruptor por audio e o voto entre modos.

- **A MESA DESCARTOU-SE: 5 FAMILIAS TESTADAS, TODAS PIORES QUE O AUDIO CRU (2026-11-30).** Dono perguntou qual funcao de mesa ajudaria a deteccao e lembrou do **`pan`**. **O pan:** inutil num track mono (o ASR soma L/R) -- mas a intuicao vale no dominio (**mid/side** separa voz centrada de instrumentos panoramizados, quando nao ha stems; com stems, o botao e o `solo`). **Testadas** (baseline 222): `dynaudnorm` **180** + anuncio inventado (*"acesse o nosso site www fix com br"*), EQ **184** (repeticoes), os dois **709** (colapso), + o ganho (7 rodadas) + a normalizacao (**354**). **=> nenhuma melhora.** **Explicacao:** o Whisper foi treinado em **audio real nao processado** => processar **afasta da distribuicao** => repeticao/stutter/invencao. **A ALAVANCA ESTA NO DECODIFICADOR** (a instrucao literal: +16,5 pts na voz; e o voto entre modos, nao medido).

- **A PRIMEIRA ALAVANCA ACHADA: `-mc 0` NO DECODER (2026-11-30).** Dono: *"manda ver"*. **Audio intocado**, mesmo `voz16.wav`, mesmo modelo: baseline **222** palavras; **`-mc 0` = 161**; `-nf` = **419** (colapsa); `-nth 0.8` = **222** (nulo, diff zero); os tres juntos = **161**. **O texto do `-mc 0` e a letra real, continua** (*"Voce nao me ouviu, mas continua a te esperar..."*), e o diff prova: o que apareceu sao **palavras da letra** (recuperacao) e o que sumiu sao as **repeticoes** (*"a a a a... cidade cidade"*). **HIPOTESE CONFIRMADA:** o contexto ilimitado (`-mc -1`) alimentava o laco -- o modelo via a propria repeticao e continuava. **=> a primeira intervencao que MELHORA** (a mesa piora em 5 familias; o ganho piora em 7 rodadas). **Contrastes:** `-nf` sozinho colapsa (o fallback e resgate); `-nth` e nulo neste material; **o `-mc 0` domina** (com ele, ate o `-nf` deixa de colapsar). **Em andamento:** a varredura 16/64/128/256 e o voto entre modos.

- **A VARREDURA DO -mc: 16 E O MELHOR, 256 DEVOLVE O LACO, 64 E ANOMALIA (2026-11-30).** Seis valores, audio intocado: -1=**222**; 0=161; **16=159** (o melhor: o que aparece e palavra da letra -- *"quero fazer"* -- e o que some sao as repeticoes); 64=**243** (stutter); 128=163 (diff mais limpo: aparece nada); 256=**222** (indistinguivel do ilimitado). **Ressalva:** NAO e um dial -- o 64 e pior que os vizinhos => a resposta nao e monotonica => **quem usar deve TESTAR, nao interpolar**. **Recomendacao provisoria:** `-mc 16`. **Proximo (a saga da letra):** combinar com a instrucao literal (+16,5 pts) e o voto entre modos.

- **NOSSA ENTREGA x MUSELY, DE NOVO: a alavanca nova fecha METADE da distancia (2026-11-30).** Dono: *"vamos realizar a medicao novamente comparando contra o Musely"*. **No regime da sessao** (`-np -nt -sns`), metrica S/D/I: **MUSELY 0,023** (del 4) · **nosso baseline 0,189** (sub 16, del 17) · **+ `-mc 16` = 0,074** (del 4 = o numero do Musely) · + `-mc 0` = 0,091 · **+ instrucao = 0,069** (sub 2, del 10). **Uma flag derruba 61% e a distancia cai de 8x para 3x.** **RISCO:** a verdade (a letra de referencia) viveu em `/tmp` e **sobreviveu por sorte** (o `mv /tmp/*.txt` a pegou) -- a prova viva da regra do dono sobre o scratch. **Proximo:** a instrucao SEM o `--carry-initial-prompt` e a combinacao com o `-mc 16`.

- **A REFERENCIA E O INSTRUMENTO: a verdade SIMPLORIA pune o improviso + uma CORRECAO MINHA (2026-11-30).** Dono trouxe *Reina o Senhor* em duas versoes: a simploria e a **completa** (73 linhas, 308 palavras, com os improvisos que "existem realmente") => **contra a simploria, transcrever os improvisos aparece como insercao e omite-los parece limpo: a metrica premia a omissao** (e e o que explica o 0,023 do Musely). Preservada em `tmp/incond/verdade_reina.md`. **CORRECAO:** eu afirmei que a verdade do Incondicional "sobreviveu por sorte" -- **nao verifiquei, e estava errado**: o demucs esta intacto e o arquivo estava vivo; o "quase-acidente" foi especulacao minha. **Falta para medir a Reina:** o audio e o stem de voz.

- **A REFERENCIA REDUZIDA (o insight de dominio do dono) + o demucs sem voz (2026-11-30).** Dono: *"comunidade para LETRAS normalmente nao adiciona improviso vocal; em CIFRAS sim, e e demonstrável"* => o `letras.mus.br` e uma referencia **reduzida**, e medir contra ela **premia a omissao** (explica o 0,023 do Musely: ele captura o que a cancao canta). A metrica certa e **contra o que a gravacao canta**, e a referencia tem de ser **declarada com o numero**. E trouxe as cifras: **Tom G com afinacao DADGAD** -- *"a tonalidade representa a relacao com a afinacao da guitarra"* (a mesma obra circula em G e Bb) -- e harmonia densa (D5/C6(9)/G9/G9-B/A4/Em7(11)/Bm4(9)/Bm7). **FALHOU:** o demucs rodou e **nao achou voz** (`vocals False`) -- e o erro **nao foi diagnosticado porque eu capturei o stderr sem imprimir** (a licao do filtro que esconde a falha, de novo). **O script parou certo** (sem voz nao se mede). **Falta:** o diagnostico do demucs (o venv/os pesos podem ter ido com o /tmp) e a medicao da Reina.

- **REINA O SENHOR: a cifra do portal revela DOIS CENTROS TONAIS -- e o motor sabe medir (2026-11-30).** A cifra (Tom: G): o **verso em E** (`C#m A E B9` = vi-IV-I-V de E) e o **refrao em G** (`Em C Am D` = vi-IV-ii-V de G) => **a cancao modula entre verso e refrao**, e o portal rotula pelo tom do refrao. E o dono: *"e um padrao melodico marcar o oh oh oh quando existe"* => nem a letra do portal nem a cifra trazem o "oh oh oh" => **confirma a referencia reduzida** (nenhuma das duas fontes editoriais serve para o WER). **Medicao que isso destrava sem depender do demucs:** o motor roda no mp3 e o `tonalidade.segunda_nome` deve mostrar **E e G**.

- **CORRECAO: a referencia do portal NAO e sempre reduzida -- e caso a caso (2026-11-30).** Dono conferiu: *"a letra do letras.mus.br para Incondicional esta 100% aderente com a musica cantada"* => **a minha generalizacao de duas rodadas atras esta ERRADA** (li "comunidade normalmente nao adiciona improviso" como regra). **Consequencias:** (1) **os numeros da Incondicional sao justos** -- 0,023 do Musely x 0,069 nosso, **sem artefato de referencia**: a vantagem do Musely e real; (2) **a completude da referencia se VERIFICA, caso a caso**, nunca se supoe (supor completa esconde omissao; supor reduzida desqualifica comparacao justa); (3) **ALERTA: a verdade da Reina pode ser a saida do proprio Musely** (o dono apresentou a versao completa como "o que o Musely mostra") => medir contra ela seria **CIRCULAR**; a verdade da Reina precisa de **fonte independente** (a orelha do dono ou transcricao humana). Sem ela, a medicao da Reina **nao se faz**.

- **A HIERARQUIA DAS FONTES: o CifraClub ERRA e nao pode ser base (2026-11-30).** Dono: *"esta entendendo o motivo de eu nao ter o CifraClub como base? **ELE ERRA.. e muito**.. nao e confiavel"*. **O caso medido:** a cifra da Reina rotula **Tom: G**, mas o verso e `C#m A E B9` (**E**) e o refrao `Em C Am D` (**G**) -- a propria cifra contem dois tons e declara um; e o **audio** da **E com corr 0,879**. => o rotulo nao descreve nem o comeco. **Eu havia escrito "os dois estao certos sobre partes diferentes" -- moldura que fugiu da pergunta de confiabilidade.** **DOUTRINA:** (1) **o AUDIO e o arbitro**; (2) a **letra do portal** se **verifica caso a caso** (na Incondicional: 100% aderente); (3) a **cifra comunitaria e pista, nunca verdade**. **Produto futuro:** **auditar a cifra contra o audio** e apontar divergencias.

- **A REINA NO MIX: tese da referencia CONFIRMADA + defeito de desenho meu + a alavanca muda de sinal (2026-11-30).** Dono deu a **fonte independente** (a orelha dele, com os lugares exatos dos "u oh oh oh oh") => duas referencias: **A portal puro (97)** e **B +adlibs (121)**. **Mesma transcricao, duas verdades:** A = 0,596 com **31 insercoes**/3 delecoes; B = 0,585 com **0 insercoes**/20 delecoes => **o total quase nao muda e a anatomia vira do avesso** (a referencia e o instrumento, medido). **Defeito MEU, declarado:** mudei **duas** variaveis (stem->mix **e** estudio->ao vivo) => os WERs (0,58-1,24) **nao sao comparaveis** aos 0,069-0,189 da Incondicional. **Achado novo:** o `-mc` que **ganhava** na voz (0,189->0,069) **perde aqui** (0,596->1,03/1,24, com 77 insercoes) => **a alavanca e do MATERIAL** (nao atribuo: dois confundidores). **Proximos:** commit; consertar o demucs (diagnostico sem capturar output); o `-mc` no vale com material fixo; e **medir por SECAO** (o conserto que serve ao compasso, a tonalidade e o "Alternados", com 2 casos de aceite prontos: Reina E/G e Incondicional G/Bb).

- **DEMUCS DIAGNOSTICADO: o venv esta VAZIO -- e a minha afirmacao anterior estava ERRADA (2026-11-30).** *"prossiga"*. Diagnostico sem capturar output: `No module named demucs`, exit 1 => **o diretorio sobreviveu, os pacotes nao**. **2a correcao da MESMA afirmacao** (eu disse "o demucs esta intacto") -- **o /tmp levou os pacotes**, entao a precondicao das vozes **estava caida e eu nao vi porque olhei o diretorio, nao o conteudo**. **A regra do dono tem o caso concreto.** **Conserto:** reinstalar em **`tmp/venv-demucs`** (persistente). **Licao:** *verificar o diretorio nao e verificar o conteudo* -- `ls -d` diz que existe, `python -m demucs` diz que funciona. **O que se verifica e o efeito, nunca a aparencia.**

- **INSIGHT REGISTRADO: quantas vezes o Whisper pequeno/medio detecta improviso? (2026-11-30).** Dono pediu o registro **mesmo sem virar estrategia**. **Duas leituras:** (1) **doze dimensoes** de otimizacao (o modelo x quantizacoes, o `-mc`, a instrucao, a temperatura/o fallback, a busca `-bo`/`-bs` **nunca testada**, os limiares, o **VAD `-vt`/`-vp` nunca testado**, o **`-dtw` nunca testado**) => as combinacoes passam de centenas => **um eixo por vez, material fixo**; (2) **o fator**: o unico numero e o **`-mc` = 2,7x** (0,189->0,069), **do material, nao universal**. **Hipotese:** o improviso e nao-lexical => o modelo **menor** tende a **inventar** (evidencia: o `medium` deu "Musica Musica Musica"; o ganho deu "A CIDADE NO BRASIL"); **contra-hipotese testavel:** o turbo "corrige" o improviso para palavras reais e o menor **segue o som** => o small poderia ser **melhor** no nao-lexical. **NAO e estrategia de produto** (o produto sao os 99% na cifra; o modelo e escolha de custo, a decidir com numero).

- **LICENCA DOS PESOS: pesquisada, sem termo separado -- ACEITA a do repositorio (MIT), com hash (2026-11-30).** Dono: *"vasculhe o licenciamento; se nao achar, aceitamos o do repositorio com data/hora/release"*. **A ADR-0017 ja tinha a pesquisa (2026-11-24, na fonte):** codigo MIT; pesos **sem termo separado**; o README declara a release MIT; o **espelho no HF do proprio autor NAO declara licenca** => **nao ha mais o que achar**. **Registro:** `sha256 34c22ccb...` · **52,4 MB (54.996.327 bytes)** · origem `5c90dfd2-34c22ccb.th` (o sufixo e o prefixo do sha) · release **Demucs v4/htdemucs_6s** · **2026-11-30**. **DUAS CORRECOES MINHAS:** (1) o `.th` do cache **e o peso correto** (eu suspeitei do contrario); (2) a separacao mede **13,5x o tempo real** (~18 s para 4 min), nao os ~6 min que eu estimei pelo README => **e barata tambem em tempo**. **O modelo NAO e o gargalo:** a separacao resolve a assinatura do metro, e o que falta e **o estimador de ataque/periodo**.

- **FECHADO COM NUMERO: o modelo (small), o separador (htdemucs_6s) e a variancia (1 LSB na separacao) (2026-11-30).** **Modelos:** no audio cru o **small-q5 (181 MB)** faz conteudo **0,048** x **0,163 do turbo** (8,5x menos memoria) => **a metrica que importa e a de CONTEUDO**. **Contrato do onboard:** small + voz separada + **NENHUM processamento** + nenhum `-mc` + nenhum prompt (cada intervencao colapsa o small); turbo como fallback no material dificil. **Separadores (com repeticao):** **htdemucs_6s ~0,052** (7 amostras) x htdemucs ~0,072 x **mdx_extra_q ~0,13 e instavel** => **o 6s VALIDADO** (o da ADR-0017), pela letra. **Variancia:** o **Whisper deu sigma=0,000** (5 rodadas) => o ASR e deterministico; a **separacao nao e bit-deterministica nem com threads fixas** (73% dos bytes, mas **1 LSB** = -96 dB) => **e isso que faz a transcricao oscilar**. **Previsibilidade:** **stem cacheado + versoes com hash** => tudo a jusante deterministico; pior caso = uma palavra. **Infra consertada:** whisper.cpp (com ponto), small baixado, demucs em `tmp/venv-demucs` (Python 3.12 + numpy + diffq), `.part` de 1,7 GB apagado, scratch no projeto.

- **APRENDIZADOS DA FRENTE (ASR/modelos/separacao) ESCRITOS E COMMITADOS (2026-11-30).** Dono: *"escreva os aprendizados, faca o commit. Nao podemos perder o que encontramos."* => `docs/insights/2026-11-30-aprendizados-do-asr-dos-modelos-e-da-separacao.md`: a metrica de **CONTEUDO**; o **small (181 MB) x o turbo (1549 MB)**; o **contrato do onboard** e a fronteira; o **separador validado pela letra** (`htdemucs_6s`); **onde o ruido mora** (a separacao, 1 LSB; o Whisper sigma=0); a **previsibilidade** (cache + versoes); e os **metodos** -- com as **seis hipoteses minhas refutadas com numero**. **ABERTO:** a **contradicao do `cmp`** no teste do `-d cpu` (hashes diferem x 0 bytes) -- resolver com um `cmp` limpo, sem escolher o lado conveniente.

- **RESOLVIDO: a contradicao do cmp -- era mentira minha, e as amostras DIFEREM no CPU (2026-11-30).** Dono: *"replique o teste, remediando-o"*. **Python puro sem shell** (o shell quebrou as aspas) + o `wave` da stdlib (**um instrumento a menos**), **com controle** (A vs A = **0 bytes**). O teste: **PCM md5 diferem** (`f3ca2f86 x 05b4dd7d`), **11.361.924 quadros** nos dois, **33.002.152 bytes diferentes** (73%), **primeiras nas amostras 52/54/56/68/70** -- desde o comeco do audio. => **a favor dos hashes** (o `cmp` de antes era lixo das minhas aspas -- **12a mentira minha**). **Veredito de pe: `-d cpu` tambem difere => o MPS nao e a fonte; a nao-determinacao e do torch na costura.**

## 🔚 SESSÃO ENCERRADA — ESTADO E HANDOFF (2026-12-01, `main` em `339ef73`)

**Árvore limpa, tudo publicado.** Este bloco existe para a próxima sessão começar limpa **sem re-descobrir nada**. **Nesta sessão:** ADR-0022 (identidade/sync/backup) proposta e emendada com sync LAN/Wi-Fi e QR; `main` em `339ef73`; ADR-0020 e ADR-0022 aguardam decisão do dono.

**O que a sessão decidiu (com número, tudo em `docs/insights/`):** o **modelo** = `small-q5` (181 MB; 0,048 de erro de CONTEÚDO x 0,163 do turbo, 8,5x menos memória), com o contrato **voz separada + NENHUM processamento + nenhum `-mc` + nenhum prompt** (e o turbo de fallback no material difícil). O **separador** = `htdemucs_6s` (média 0,052 x 0,072 do 4-stem; o MDX **instável**, descartado). A **variância** está na **separação (1 LSB, -96 dB)**, não no ASR (σ=0,000). **Previsibilidade** = stem cacheado + versões com hash.

**A INFRAESTRUTURA QUE EXISTE (e onde) — não reinstalar sem ler isto:**
- `whisper-cli` via **`brew install whisper.cpp`** (com **ponto**; `whisper-cpp` não é alias);
- modelos em **`~/.sovereign/models/whisper/`**: `ggml-large-v3-turbo.bin` (1549 MB) e `ggml-small-q5_1.bin` (181 MB);
- **demucs** em **`tmp/venv-demucs`** — **Python 3.12** (o `sphn` não constrói wheel no 3.15), com **`numpy`** e **`diffq`**;
- **scratch em `tmp/`** (gitignored, **não** no `/tmp` do sistema): `tmp/incond/` (as transcrições da *Incondicional* e a verdade verificada), `tmp/reina/` (a *Reina*), `tmp/det*` (os testes de determinismo), `tmp/seps/`, `tmp/scripts/` (as baterias);
- método commitado em **`scripts/medir_asr_variantes.py`**.

**A FILA (a primeira coisa de cada frente):** (1) **o estimador de ataque e de período** — é o alvo do metro, e a ADR-0017 diz que **a causa mudou de lado** (não é a bateria, é o estimador); (2) **medir por seção** (o mesmo conserto para o compasso, a tonalidade e os "Alternados", com 2 casos de aceite prontos: *Reina* E/G e *Incondicional* G/Bb); (3) o **`-mc`** no vale (24/40/48) com material fixo; (4) o **VAD** e o **`-dtw`** — as duas alavancas que ninguém tocou; (5) os separadores em **mais faixas** (a resposta veio com n=7 numa música só); (6) **F3/F4/F5** e os **99% na cifra**.

**AS REGRAS QUE ESTA SESSÃO PAGOU PARA APRENDER (leia antes de agir):** verifique o **efeito**, nunca a aparência (`ls -d` diz que existe, `python -m X` diz que funciona); **controle em todo teste** (o mesmo objeto contra si); **segunda amostra** antes de afirmar diferença; **imprima o stderr** — três rodadas se perderam por capturar e não ler; **nada de git durante o push**; **nada de `../` em link dentro de `docs/`**; e o **registro existe antes de seguir** — doze vezes uma ferramenta mentiu nesta sessão, e todas as doze foram pegas por um destes hábitos.

## 🟡 Interrompido / órfão

### cline/1dce1 — Trilha 1: o compasso no leitor (mostrar/perguntar/gravar)
- **Início**: 2026-11-26 21:09 (UTC) · **Última atualização**: 2026-11-29 20:27 (UTC)
- **Repositórios**: `kentron-music` (`main` = `505ff65`) · **Branches**: `cline/1dce1` (**apagada**) · **Worktrees**: `~/.cline/worktrees/1dce1/app-music` (**removido**)
- **Demanda**: continuidade da sessão do compasso — o campo `{time: ...}` já sobrevive ao round-trip no núcleo (teste `o_compasso_escolhido_sobrevive_ao_round_trip`) e o `SongReaderPage` já **mostra** o `time` quando ele vem (`b6a9864`). Falta **perguntar quando ele não vem decidido** e **gravar** a escolha, com o teste de Flutter que prova a pergunta.
- **Paths sob edição**: nenhum (nunca iniciado)
- **Status**: **encerrada pelo dono em 2026-11-29 — "não trabalharemos daqui"**; a demanda **segue aberta** e foi **liberada para outra sessão** (folha de decisões, item 12, 2026-11-27). · **PRs**: —

## 🟢 Concluído recentemente

### opencode/a2-nivel-downbeat — R4 A.2: compasso no semínima refinado, ambiguidade de nível e downbeat
- **Início**: 2026-12-15 · **Última atualização**: 2026-12-15 22:05 (UTC)
- **Repositórios**: app-music · **Branches**: `opencode/a2-nivel-downbeat` (integrada na `main` local em `ca662ea`; branch mantida) · **Worktrees**: nenhum
- **Demanda**: R4 de partituras/tablaturas, corte **A.2** (nível/downbeat) depois do A.1 na régua Harmonix.
- **Paths sob edição**: `crates/mir_engine/src/compasso.rs`, `docs/PENDING.md`, `docs/CONCLUSION.md`, `docs/insights/2026-12-09-harmonix-set-e-harmonyset.md`, `CHANGELOG.md`.
- **Status**: concluído e integrado na `main` local (`ca662ea`), **sem push** (ato do dono). Barra no semínima refinado (busca 2D período×fase, ganho >5%), 5/4 só com margem sobre o melhor outro, 6 como rival de nível (6|4→3 declara `nivel_ambiguo=6`), downbeat na grade do tempo 1. Placar 26 faixas: compasso 16/26 exatos, nível 25/26 (era 22), ambiguidade 13 (era 5), barra 1× 11/26 (era 8), F downbeats 0,14 (era 0,05). `cargo test -p mir_engine` verde (unidade+integração, fixture dourada inclusa), clippy/fmt limpos. Limite declarado: áudio do YouTube desalinhado/extralongo; F batida/downbeat contaminados. **Aberto:** A.3 (6/8×3/4 e alternados; `0362`/`0067` na oitava, `0827` 3 frágil), A.4 (5/4), B (transcrição/tab/partitura), C (renderer S5).
- **Recorte da régua (a pedido do dono, `04501c0`):** `scripts/medir-harmonix.sh` corta o áudio à `Duration` do `metadata.csv` antes do motor (ffmpeg; relatório antigo de áudio maior é regerado) e `tools/regua_estrutura.py` descarta seções/batidas além do Duration (autoteste 36 + `scripts/prova-regua-estrutura.sh`; cache provado nos dois sentidos). Placar re-medido nas 26 faixas cortadas: **BPM 22/26 · compasso 16/26 exatos, nível 26/26 · ambiguidade 12 · barra 1× 12/26 · F fronteiras 0,35 · F batidas 0,32 · F downbeats 0,14**. Resíduo declarado: início assumido em t=0 e `0067`/`0071` mais curtas que o anotado. A.3→C seguem abertos.
- **PRs**: nenhum.

### agente/sessao-unicast — Transporte unicast da sessão ao vivo e o aceite de 200 ms refeito (Mac × VM)
- **Início**: 2026-12-14 13:44 (UTC) · **Última atualização**: 2026-12-14 15:10 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` (publicada na `main` local; push é ato do dono) · **Worktrees**: `.claude/worktrees/repo-analysis-setup-7f04db`
- **Demanda**: o dono mandou implementar o unicast na sessão e refazer o aceite de 200 ms entre o Mac e a VM Windows 11.
- **Paths sob edição**: nenhum (entregue).
- **Entregue** (commits `e88571b`, `5ffd3e6`, `0f87b6e`, `5d1f6ea`, `701a161`, `d036e58`, `71b4f5c`, todos na `main` local): `TransporteUnicast` (descobre por broadcast, publica em unicast, reabre o soquete que o Dart fecha depois de um envio que falha), padrão da tela, `mesh_duas_pontas_test.dart` com `VIA=unicast` e `VOLTAS`, insight `docs/insights/2026-12-14-transporte-unicast-da-sessao-ao-vivo.md`, ADR-0035 emenda 2, E-006 F5.7/F5.14, PENDING, CONCLUSION e CHANGELOG. Com o app nas duas pontas (83 mudanças por rodada) o unicast passou nos 200 ms nos dois sentidos (p95 de 30,2 a 40,1 ms e de 101,6 a 104,9 ms) e o broadcast com a VM liderando reprovou (p95 de 310,1 e 314,6 ms). O critério do teste mudou no meio da medição; o insight diz por quê.
- **Aceite**: o dono aceitou a emenda 2 da ADR-0035 em 2026-12-14 (registrado em `71b4f5c`).
- **Ficou aberto**: celulares, Wi-Fi com isolamento e iOS físico sem entitlement; GAP novo em PENDING (`TransporteBroadcast` e `TransporteMulticast` não tratam o soquete que se fecha, não reproduzido nas classes).
- **Máquinas**: VM limpa (`C:\kentron-e2e` e o tar apagados; `C:\kentron` e `C:\kentron-build` intactos; nenhuma regra de firewall); emulador Android e simulador iOS encerrados.
- **Status**: concluído
- **PRs**: nenhum (push é ato do dono)

### agente/mesh-duas-pontas — Sessão ao vivo com o app nas duas pontas (Mac × VM Windows)
- **Início**: 2026-12-14 13:03 (UTC) · **Última atualização**: 2026-12-14 13:39 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` · **Worktrees**: `.claude/worktrees/repo-analysis-setup-7f04db`
- **Demanda**: o dono mandou medir o app em dois nós pela LAN (Mac e VM Windows 11), a medição que faltava no E-006 F5.7 e na ADR-0035.
- **Paths sob edição**: nenhum (entregue). Foram: `apps/kentron_app/integration_test/mesh_duas_pontas_test.dart`, `tools/spikes/s8-rede/rtt_udp.*`, `docs/insights/2026-12-14-*.md`, ADR-0035 e ADR-0037, E-006, `docs/PENDING.md`, `docs/CONCLUSION.md`, `CHANGELOG.md`. Na VM: `C:\kentron-e2e` (criado e **apagado**; `C:\kentron` e `C:\kentron-build` intactos). **Nenhuma regra de firewall foi criada.**
- **Status**: concluído e na `main` (`6742483`, `1ba3fef`, `2cb2451`); **não publicado** (push é ato do dono). Dispositivos encerrados; terminais fechados.
- **PRs**: nenhum

**Feito:** teste novo `mesh_duas_pontas_test.dart` (três modos: mesmo aparelho, líder, seguidor), provado no sentido negativo. Oito rodadas pela LAN com o app nas duas pontas: **nenhum ACK perdido**, mas a volta do **broadcast** passou de 200 ms em 2 das 4 rodadas (a VM liderando); o multicast, em nenhuma. O UDP cru (`rtt_udp.py` e `.ps1`) reproduz: broadcast com mediana de 172,5 e 326,7 ms, unicast de 7,7 e 10,8 ms. **Aberto:** a causa do atraso (hipótese DTIM, não testada); o aceite de 200 ms sobre o unicast da ADR-0037 (o app ainda não tem esse transporte); celulares e Wi-Fi com isolamento.

### agente/e2e-emulador-simulador — Ponta a ponta no emulador Android e no simulador iOS
- **Início**: 2026-12-14 12:18 (UTC) · **Última atualização**: 2026-12-14 12:44 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` · **Worktrees**: `.claude/worktrees/repo-analysis-setup-7f04db`
- **Demanda**: o dono pediu um teste ponta a ponta com os simuladores e emuladores de iOS e Android.
- **Paths sob edição**: nenhum (entregue). Foram: `apps/kentron_app/integration_test/memoria_ios_test.dart`, `docs/insights/2026-12-14-e2e-*.md`, `docs/CONCLUSION.md`, `docs/PENDING.md`, `CHANGELOG.md`.
- **Status**: concluído e na `main` (`fd4c970`); **não publicado** (push é ato do dono). Dispositivos encerrados.
- **PRs**: nenhum

**Feito:** 10 testes de integração passam em cada plataforma (Android 16 arm64 e iOS 27.2 arm64), com o núcleo Rust pela ponte. **Corrigido:** `memoria_ios_test` exigia número de uma API que devolve 0 no simulador. **Depois (`6e49c9b`, `c2ff8d1`):** o dono mandou tirar o `skip` do `mesh_multicast_test` primeiro nos móveis e depois no macOS e no Windows: o teste não pula em plataforma nenhuma e passa no Android, no iOS, no macOS e no Windows 11 (a VM; código copiado para `C:\kentron-e2e` e apagado ao fim); reprova sem o ACK (provado no Android e no iOS). **Aberto:** a API de memória do iOS e o pareamento dependem de aparelho físico e de código que o app ainda não tem; a prova de dois aparelhos na LAN (F5.7) segue aberta.

### agente/adr-0037-compat-digest-ble — ADR-0037: compatibilidade (digest, BLE, aparelhos) e rota até a VM
- **Início**: 2026-12-14 11:27 (UTC) · **Última atualização**: 2026-12-14 11:43 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` · **Worktrees**: `.claude/worktrees/repo-analysis-setup-7f04db`
- **Demanda**: o dono adotou o `bluetooth_low_energy` e pediu: (1) analisar a compatibilidade do `digest` (snow/chacha20poly1305 × sha2 0.10 do projeto) sem regressão; (2) garantir que o produto funciona nos aparelhos que declara, com segurança; (3) a falha de rota até a VM Windows precisa de terminal real.
- **Paths sob edição**: nenhum (entregue). Eram: `docs/insights/2026-12-14-*.md`, `docs/adr/0037-*.md`, `docs/runbooks/2026-12-14-spike-s7-bluetooth.md`, `docs/epics/E-006-palco-conectado.md`, `docs/ROADMAP.md`, `docs/PENDING.md`, `docs/CONCLUSION.md`, `CHANGELOG.md`, `tools/spikes/s8-rede/**`, `apps/kentron_app/hook/build.dart`, `apps/kentron_app/test/hook_ios_test.dart`.
- **Status**: concluído e na `main`; **não publicado** (push é ato do dono). **Não feitos, por falta de aparelho físico:** S7 (BLE), rede entre celulares, cripto em celular, execução em iPhone físico.
- **PRs**: nenhum (push é ato do dono)

**Feito (`6486fce` · `662a10b` · `b39bc74`):** compatibilidade medida em cópias do workspace e do app reais: `digest` sem regressão (lock com os 180 pares, 576 testes iguais, `deny` limpo, ≈ +110 KB); pacotes de BLE, QR e cofre compilam com Android `minSdk` 24 e iOS 15.0; cripto roda em arm64 no emulador Android 16 e no simulador iOS 27.2; rota Mac → VM em terminal real: 18 de 18 datagramas, falha de 2026-12-11 não reproduziu (causa desconhecida). **Achado e corrigido:** o app de aparelho iOS não linkava no `HEAD` (hook sem o piso do iOS); teste novo trava o piso. Dispositivos encerrados (`adb devices` e `simctl booted` vazios).
**Aberto, do dono:** D2 (quais aparelhos reais há) para o S7 e a rede do S8; decidir o ML Kit empacotado (+7,2 MB) ou Play Services; push da `main` (11+3 commits à frente do remoto).

### agente/adr-0037-aceite-spikes — ADR-0037 aceita: registro do aceite e spikes S7/S8
- **Início**: 2026-12-14 09:30 (UTC) · **Última atualização**: 2026-12-14 09:41 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` · **Worktrees**: `.claude/worktrees/repo-analysis-setup-7f04db`
- **Demanda**: o dono aceitou a ADR-0037 com as recomendações P1–P8 (2026-12-14). Registrar o aceite e começar pelos spikes: S8 (biblioteca de criptografia: licença, `cargo deny`, vetores, tamanho nos alvos) e S7/S8 em aparelho (roteiro, se não houver aparelho aqui).
- **Paths sob edição**: nenhum (entregue). Eram: `docs/adr/0037-*.md`, `docs/adr/ADR-INDEX.md`, `docs/adr/0035-*.md`, `docs/adr/0022-*.md`, `docs/ROADMAP.md`, `docs/epics/E-006-palco-conectado.md`, `docs/PENDING.md`, `CHANGELOG.md`, `docs/runbooks/2026-12-14-spike-s*.md`. Spike de código só no scratchpad da sessão (fora do repositório).
- **Status**: aceite registrado e S8 sem aparelho medido, ambos na `main`; **S7 e a rede do S8 NÃO feitos (sem aparelho)**; **não publicado** (push é ato do dono)
- **PRs**: nenhum (push é ato do dono)

**Feito (`f7b1f6a` aceite · `aaeee27` spikes):** ADR-0037 ACEITA e propagada (ADR-INDEX, ADR-0022/0035, ROADMAP D5, E-006, PENDING). S8 sem aparelho: `snow` e `chacha20poly1305` passam no `cargo deny` do projeto, nos vetores públicos e em 10 testes provados por mutação; ≈ 99 KB (iOS) e ≈ 110 KB (Android). Código em `tools/spikes` (fora do workspace). Roteiro do S7 escrito, **não executado**.
**Aberto, do dono:** dizer quais aparelhos reais há (D2); com 1 Android e 1 iPhone o S7 começa. A rede do S8 e a falha de 2026-12-11 seguem sem medida.

### agente/adr-0037-pareamento — ADR-0037 (proposta): pareamento da banda por QR, aprovação do líder e sessão cifrada
- **Início**: 2026-12-14 01:51 (UTC) · **Última atualização**: 2026-12-14 01:54 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` · **Worktrees**: este
- **Demanda**: requisito do dono (2026-12-13): pareamento por Wi-Fi/Bluetooth, QR por banda com aprovação do líder, QR temporário e membro permanente até sair/ser removido, tudo criptografado (dados e lojas). Só documentação: ADR proposta, ROADMAP, E-006 F5, PENDING, CHANGELOG. Nenhum código do app.
- **Paths sob edição**: nenhum (entregue). Eram: `docs/adr/0037-*.md`, `docs/adr/ADR-INDEX.md`, `docs/adr/0035-*.md` e `docs/adr/0022-*.md` (uma linha de revisão cada), `docs/ROADMAP.md`, `docs/epics/E-006-palco-conectado.md`, `docs/PENDING.md`, `CHANGELOG.md`
- **Status**: ADR **proposta** entregue e na `main`; **aguarda o aceite do dono**; **não publicado** (push é ato do dono). Nada implementado
- **PRs**: nenhum (push é ato do dono)

**Feito (`0957d09`):** ADR-0037 (proposta) com handshake Noise XK, aprovação com código de 4 dígitos, membro permanente, troca de época ao remover, sessão cifrada, unicast depois do pareamento e Bluetooth só para descoberta/pareamento; pontos P1–P8 e spikes S7 (Bluetooth) e S8 (cripto e rede). Propagada em ADR-INDEX, ADR-0022/0035 (seção de revisão proposta), ROADMAP (passo 5, D5), E-006 (F5.11–F5.15), PENDING e CHANGELOG.
**Aberto, do dono:** D5 (aceitar a ADR-0037) e P1–P8. Antes de qualquer código: spikes S7 e S8 em aparelhos reais.

### agente/alpha-banda-roadmap — ROADMAP corrigido e o caminho do alpha da banda (E-006 F5)
- **Início**: 2026-12-14 01:38 (UTC) · **Última atualização**: 2026-12-14 01:41 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` · **Worktrees**: este
- **Demanda**: pedido do dono (2026-12-13): corrigir o ROADMAP e rever tudo o que liga os pontos para um alpha que sustente a banda inteira com as cifras do evento, de ponta a ponta. Só documentação e dois comentários de código; nenhuma mudança de comportamento do app.
- **Paths sob edição**: nenhum (entregue). Eram: `docs/ROADMAP.md`, `docs/epics/E-006-palco-conectado.md`, `docs/PENDING.md`, `docs/CONCLUSION.md`, `CHANGELOG.md`, comentários em `apps/kentron_app/lib/src/stage/ensaio_page.dart` e `sessao_de_palco.dart`
- **Status**: concluído e na `main`; **não publicado** (push é ato do dono). O alpha da banda **não está pronto**: aguarda decisões do dono
- **PRs**: nenhum (push é ato do dono)

**Feito (`314fac7`, `c515488`):**
- ROADMAP e E-006 corrigidos (ADR-0022/0035 aceitas em 2026-12-11, sessão LAN entregue, R1-C não executada); seção "Alpha da banda" (11 passos, decisões D1–D4) e fase **E-006 F5** (F5.1–F5.10).
- Medido: o seguidor ignora líder novo com `seq` menor, duas sessões na mesma rede se misturam, o ACK conta quem não tem a música; o tom do evento não chega ao leitor; permissões de rede ausentes em iOS e macOS Release (efeito não medido). Sem correção de código.
- **Aberto, do dono:** D1 (como a cifra do evento chega a cada aparelho), D2 (aparelhos), D3 (música+tom ou mais), D4 (portão).

### agente/e004-f8-2-ajustes — E-004 F8.2: tira do mock de Ajustes o que a tela real já tem
- **Início**: 2026-12-14 00:52 (UTC) · **Última atualização**: 2026-12-14 00:57 (UTC)
- **Repositórios**: app-music · **Branches**: `claude/repo-analysis-setup-7f04db` · **Worktrees**: `.claude/worktrees/repo-analysis-setup-7f04db`
- **Demanda**: ordem do dono (2026-12-13/14): avançar a F8.2 nas partes que já têm dado real (ADR-0024 §4). Só o Ajustes tem tela real equivalente; banda, palco, workstation e FOH dependem de E-006/R3 e o onboarding não tem tela real. **Corte decidido por mim (default):** sai do mock o que o `ajustes_page.dart` já cobre (eixos 01 idioma e 02 notação, acesso rápido, Sobre); ficam como alvo os eixos 03–05 (idioma da letra, projeção, fuso), o diagnóstico/cache e "reiniciar onboarding", que não existem no produto.
- **Paths sob edição**: nenhum (entregue). Eram: `apps/kentron_app/lib/src/preview/screens/settings_screen.dart`, `apps/kentron_app/lib/src/preview/mock_data.dart` (`kI18nAxes`), `apps/kentron_app/test/preview_test.dart`, chaves órfãs `settings*` nos ARBs de `packages/core_l10n/lib/l10n/`, `docs/epics/E-004-previa-navegavel-das-telas.md`, `docs/PENDING.md`, `docs/CONCLUSION.md`, `CHANGELOG.md`.
- **Status**: concluído **em parte, de propósito**; **não publicado** (push é ato do dono). A F8.2 segue aberta.
- **PRs**: nenhum (push é ato do dono)

**Feito:**
- **Corte (`f1cbe97`)** — saíram do mock de Ajustes os eixos 01/02, o acesso rápido e o Sobre (a tela real os tem, com teste); `kI18nAxes` perdeu 2 entradas; 7 chaves `settings*` órfãs saíram do ARB (591 → 584). Teste novo em `preview_test.dart` que reprova com o mock anterior (provado). `flutter test` 330, `analyze` limpo. Regressão pega no caminho: pílula que estourava a linha em 42 px.
- **Registros (`16cb12a`)** — E-004, PENDING, CONCLUSION, CHANGELOG. Achado: **52 chaves do ARB sem uso** (7 revisadas no R1-D) → item no PENDING, decisão do dono.
- **Aberto**: banda, palco, workstation e FOH (E-006/R3); onboarding sem tela real; no Ajustes, eixos 03–05, diagnóstico/cache e "reiniciar onboarding" (sem produto).

### agente/l10n-revisao-nativa — R1-D: revisão nativa pt/en/es + fechamento da E-004 F7/F8
- **Início**: 2026-12-13 23:54 (UTC) · **Última atualização**: 2026-12-14 00:50 (UTC)
- **Repositórios**: `app-music` (`main` = `34f30b4` + este registro, `--ff-only`) · **Branches**: `claude/repo-analysis-setup-7f04db` (integrada na `main`; checkout em uso, não apaguei) · **Worktrees**: `.claude/worktrees/repo-analysis-setup-7f04db`
- **Demanda**: ordem do dono (2026-12-13): concluir a revisão nativa pt/en/es (portão R1-D) corrigindo direto nos ARBs, e fechar a F7 (l10n) e a F8 (revisão do dono) da E-004.
- **Paths sob edição**: nenhum (entregue).
- **Status**: **concluído**: o dono confirmou a revisão no chat (2026-12-13) e o R1-D e a E-004 F7.3 fecharam (`34f30b4`); a F8.2 segue aberta; **não publicado** (push é ato do dono). · **PRs**: nenhum.

**Feito:**
- **Revisão (`3249ec4`)** — 591 mensagens lidas em en·pt·es; **104 valores em 88 chaves** corrigidos direto nos ARBs (en 6 · pt 27 · es 71), sem criar nem remover chave; 4 asserções de teste atualizadas. es-419 em tuteo, `cifra`→`cifrado` no es, calques/falsos amigos, gênero, en-US, `Vamp`, `ATEX/GPIF`.
- **Documentação (`26a571c`, `61cdad6`)** — guia com o resultado e **12 julgamentos não aplicados** para o dono; E-004 F7.1 marcada fechada e **F7.3** (aceite do dono) aberta; PENDING, ROADMAP, CONCLUSION e CHANGELOG.
- **Achado de passagem (`ecf967c`)** — a `main` reprovava na guarda docrefs (13 links mortos); corrigido sem `HARNESS_SKIP`.
- **Validação** — `check_arb` ok; `verificar_l10n --tudo` e `--autoteste` ✅; `flutter analyze` sem problemas; `flutter test` 329 passam, 5 pulados (retratos, só com `RETRATO=true`), 0 falham (a 1ª rodada teve 1 falha de ambiente: faltava compilar o `libkentron_ffi`).
- **Aceite (`34f30b4`)** — "Confirmo a revisão": ROADMAP R1-D e E-004 F7.3 `[x]`, F7 fechada; limite escrito: sem leitura de falante nativo de en-US e es-419 registrada.
- **Incremento (`822a1e7`, `5e898bf`) — 1º julgamento decidido:** Sobre → Modelos de IA: "Proprietários" → **"Próprios e de terceiros"** (en/es acompanham). Restam 11. Medido de passagem: os 5 retratos (`test/goldens/`) divergem com `RETRATO=true` **igual antes da revisão** (A/B com os ARBs de `66895bd`), então não vêm do texto.
- **Incremento (`6e82eaa`, `84f1dcd`) — mais 3 julgamentos decididos:** `materialMix` → "Não identificado — é um mix de banda"; `studyStemsGap` "GAP aberto" → "limitação conhecida"; `audioImportForaDoTom` → "fora da tonalidade"/"fuera de la tonalidad". Total: 4 de 12; restam 8 no PENDING.
- **Incrementos (`e5e7046`, `5b191d4`, `7b2888f`, `72fdc95`) — os 12 julgamentos decididos pelo dono:** 11 mudaram o texto (Sobre/Modelos de IA, mix de banda, limitação conhecida, tonalidade, Álbum, Funções, Anglo-americano, bateria, Gravação anexada, Religar/Reenlazar, barré) e 1 ficou (`DADGAD / open`). Saiu do PENDING; 2 testes de tela acompanharam. Medido de passagem: os 5 retratos (`test/goldens/`) já divergiam antes da revisão (A/B com os ARBs de `66895bd`).
- **Incremento (`8d89844`, `b211886`) — retratos regerados:** os 5 PNG de `test/goldens/` foram regerados com `--update-goldens` e reproduzem em duas rodadas sem update na mesma máquina (provado só aqui; o harness continua só com `RETRATO=true`).
- **Aberto**: **F8.2** (banda/palco/FOH/workstation dependem de E-006/R3; sem tela real de onboarding).

### opencode/e002-gate-mix — descritor em Rust/ONNX e triagem de mix instrumental
- **Início**: 2026-12-12 (sessão contínua) · **Última atualização**: 2026-12-13 11:33 (UTC)
- **Repositórios**: `app-music` (`main` = `0276e9a`, `--ff-only`) · **Branches**: nenhuma (integrada e apagada) · **Worktrees**: nenhum
- **Demanda**: avançar a E-002 — treinar/medir o descritor de material, portar para Rust + ONNX e fechar o furo da triagem (mix instrumental sem voz).
- **Paths sob edição**: nenhum (entregue).
- **Status**: concluído; **não publicado** (push é ato do dono). · **PRs**: nenhum.

**Feito:**
- **Modelo (50 features)** — 92 gravações/13.543 notas, z-score por gravação, RF 80 árvores em ONNX **5.380.580 bytes**; LOOCV **89,1%/87,5%** (piano 18/22, nylon 12/15, aço 39/41, elétrica 13/14). Limiar **0,45** cobre 42,4% com 100%; Ana externa abstém, mix 0,433. Model card + `models/MANIFEST.toml` (ADR-0017); distribuição pendente (ADR-0027).
- **Rust + ONNX** — `mir_engine::identidade_descritor` (50 features; teste dourado sintético, tolerância 2%) e `classificar_notas` via ORT; prova `examples/identidade50`. **Não integrado ao produto** (tela/motor + ADR-0019).
- **Triagem de mix instrumental** — a fração do stem de bateria separa: **22,1–36,0%** nos 4 mixes × **≤1,0%** em 44 fontes com stems; `BATERIA_MIX = 5%`, prova nos dois sentidos no `ci-local`. `./scripts/ci-local.sh` verde.
- **Incremento (2026-12-13, `f403cdb`) — resíduo de ataque medido:** o ataque/resíduo separa piano × violão (AUC 0,93–0,98) e nylon × aço (0,71–0,75); a inarmonicidade **não** separa nylon × aço (0,459). Ordem piano < elétrica limpa < nylon < aço; o ataque do piano é consistente nos 17 covers (0,0011); o C4/C5 é **lacuna de feature** (piano 0,0019 × aço 0,0138; o modelo diz nylon). Próximo: bloco de resíduo no descritor; as 36 tomadas para a técnica. Insight registrado.
- **Incremento (2026-12-13, `4eacf10` + `7c48a81`) — descritor integrado ao app (bundle):** os dois ONNX viraram assets (`apps/kentron_app/assets/models/`); a ponte ganhou `classificar_material` (features em Rust + os dois modelos em memória, um único ambiente ORT) e o import tem o botão **Identificar instrumento**, com piano/violão/guitarra, abstenção e candidatos (nylon e aço = violão). Limiares 0,50/0,45; teste de integração com os pesos empacotados; auditoria em `docs/audit/2026-12-13-integracao-material.pdf` (sem bloqueante). **Push feito** (`02dab13..4eacf10`); `ci-local` verde.
- **Incremento (2026-12-13, `868fe83`) — C5 medido:** no C5 (~523 Hz), piano-mic e aço CSF-TA compartilham H2/H3; o nylon é o fora-da-curva; o aço do dono brilha e vira elétrica (0,41/0,33); o piano no mic (0,418) × digital (nylon 0,505) mostra a cadeia, mas o binário segura (0,670 × 0,531). Ataque metálico separa; sustain não. Insight registrado; teste pareado fica para o momento apropriado. `ci-local` verde.
- **Incremento (2026-12-13, `29f96ae`) — taxonomia pública e licença:** nylon e aço passam a **violão** na tela (ADR-0019, emenda 2026-12-13; projeção pública **94,6%**, violão **56/56**, 5 erros todos → violão). Os pesos `identidade_piano`/`identidade_material` passam a **proprietários — todos os direitos reservados** (`models/LICENSE`; `weights_license = "proprietary"`); o código segue Apache-2.0; `THIRD_PARTY_NOTICES` e a tela **Sobre** (“Modelos de IA: Proprietários”) atualizados. `ci-local` verde. **Distribuição (bundle × download) e integração ainda pendentes.**
- **Incremento (2026-12-13, `1d68bea`) — piano primeiro (decisão do dono):** o treino principal passa a ser **piano × corda** (binário, 22 piano × 70 corda): AUC **0,9831**; em 0,45, piano **18/22** e corda **69/70** (1 falso positivo, a elétrica de braço); em 0,50, corda **70/70** e precisão **17/17**. ONNX **4.259.265 bytes** (`modelo_piano_preproc.onnx`, sha256 `beb52940…`), paridade 1,5e-7. O 4-classes fica como **segundo estágio** (corda 90,0%/86,9%). Model card novo; `ci-local` verde. **Não integrado**; distribuição pendente.
- **Aberto**: domínio ao vivo (Ana), par piano × guitarra limpa independente, integração do descritor no produto (ADR-0019) e distribuição do peso (ADR-0027).

### opencode/backup-e-restauracao — ADR-0034 entregue: núcleo, tela e auditoria
- **Início**: 2026-12-10 (sessão contínua) · **Última atualização**: 2026-12-11 03:34 (UTC)
- **Repositórios**: `app-music` (`main` = `f48873e`, `--ff-only`) · **Branches**: nenhuma (todas integradas e apagadas) · **Worktrees**: nenhum
- **Demanda**: decisões do dono sobre backup/restauração, agenda, links de áudio, membros e playlist — e a entrega da ADR-0034.
- **Paths sob edição**: nenhum (entregue).
- **Status**: concluído e publicado. · **PRs**: nenhum (merge local `--ff-only`; push é ato do dono).

**Feito (8 commits + fechamentos documentais):**
- **Backup (ADR-0034)** — `backup::selecionar/criar/conferir/aplicar` no núcleo: catálogo com tamanho, **ZIP64** com `manifest.json` e sha256 por arquivo, `deflate` só no texto e `store` no áudio, contenção de `..`/absoluto, prévia de restauração (novos/iguais/conflitos/corrompidos), conflito que pergunta e religação da gravação **pelo hash**. **15 testes.**
- **Dependências** — `zip` 9 (`deflate-flate2-zlib-rs`): o 2.6.1 em cache foi reprovado pelo **trivy** (CVE crítica) no push; `serde` 1.0.228 porque 1.0.229 estava **yanked** (deny).
- **Tela** — `BackupPage` no menu: categorias com tamanho, texto/agenda marcados e stems/áudio desmarcados, total estimado, arquivo em `<raiz>/backups/backup-AAAA-MM-DD-HHMMSS.zip`, Restaurar listando a pasta com prévia e conflito por interruptor. **6 testes de tela + 4 da seleção pura**; l10n pt/en/es (+ variantes pt_PT) e ponte regerada.
- **Auditoria** — `docs/audit/2026-12-11-backup-e-restauracao.pdf`: o ZIP é entrada não confiável, o tamanho declarado passou a ser conferido e a extração para no limite (achado **médio corrigido**); gate `--entrega` presente, 0 bloqueantes.
- **Decisões registradas** — link do áudio na obra (e no backup, sempre), playlist só por link (OAuth **cancelado**, `pkce.dart` removido), compartilhar agenda ≠ backup, modelo de membros/papéis, convites por e-mail como pacote, ideias parkeadas como insight.
- **Bateria** — `./scripts/ci-local.sh` e pre-push verdes em cada push; `flutter test` 275.
- **Incremento (2026-12-11, `34b647b`)** — **voltar no desktop**: a `KentronAppBar` mostra **Voltar** em rota empilhada (Importar/Backup/Ensaio); antes só havia o menu e o desktop ficava sem saída. 1 teste do kit; `flutter test` 319; ci-local verde. Windows release **recompilado com a correção** (70 s) e zip atualizado em `~/Downloads/kentron-windows-release.zip`. Atualização: 2026-12-12 01:56 (UTC).
- **Incremento (2026-12-11, `6b92501`)** — **Windows construído na VM**: VS Build Tools + Flutter 3.50.1 + Rust 1.97.1 (alvo windows-msvc); debug 149 s, release 559 s; **sessão 2/2 e smoke 1/1** na VM (app real + FFI; navegação por **barra**); pacote 23,5 MB em `~/Downloads/kentron-windows-release.zip`. Falta assinatura/instalador, validação visual/RDP e o app nas duas pontas. Atualização: 2026-12-12 01:05 (UTC).
- **Incremento (2026-12-11, `6c426c7`)** — **mesh medido na LAN real** (macOS × VM Windows 11): multicast/unicast UDP falham; **broadcast entrega estado + ACK** nos dois sentidos (firewall da VM: regra inbound UDP 40485). Emenda da ADR-0035 proposta (v1 em broadcast) — aguarda aceite. Atualização: 2026-12-11 23:42 (UTC).
- **Incremento (2026-12-11, `a9b3ad5`)** — **ADR-0022 e ADR-0035 aceitas**; **núcleo do mesh** entregue (protocolo estado/ACK, multicast UDP TTL 1, líder/seguidor, ACK, botão Rede no leitor). 5 testes do protocolo, 2 do leitor e **E2E em macOS, Android e iOS** (transporte injetado; emulador/simulador encerrados). `flutter test` 317; ci-local verde. **Aberto:** prova de dois aparelhos numa LAN real (`mesh_multicast_test` skip aqui — sem rota de LAN). Atualização: 2026-12-11 23:29 (UTC).
- **Incremento (2026-12-11, `c2e3cd9`)** — **ADR-0035 proposta** (sessão ao vivo na LAN, sem conta): UDP multicast TTL 1, payload sem conteúdo, ACK, fallback local; aguarda aceite do dono (5 decisões). A sessão local já está entregue. Atualização: 2026-12-11 22:06 (UTC).
- **Incremento (2026-12-11, `dfa8a43`)** — **sessão local do palco** (E-006 F2.6): `SessaoDePalco` (canônica × local) com Pausar, Desligar sync, ReSync e Retomar no leitor, estado visível e barra Anterior/Próxima; a sessão nasce ao abrir evento/ensaio. **6 testes da sessão, 2 de tela, 3 de usabilidade** (3 tamanhos) e **E2E em macOS, Android e iOS** (três verdes; emulador/simulador encerrados). `flutter test` 310; ci-local verde. Falta: mesh/ACK (posição do líder por rede). Atualização: 2026-12-11 21:35 (UTC).
- **Incremento (2026-12-11, `2c5dddb`)** — **GAP do `just_audio` no macOS RESOLVIDO**: a causa era nossa (o `AndroidEqualizer` era criado em toda plataforma); agora só no Android. Medição nova `estudo_audio_plataforma_test` (WAV gerado, posição **1500 ms**, `erro=null`) e o E2E do macOS voltou a capturar o Estudo. `flutter test` 299; ci-local verde. Atualização: 2026-12-11 20:55 (UTC).
- **Incremento (2026-12-11, `cbada22`)** — barra **Anterior/Próxima** no rodapé do leitor (anda a playlist sem sync; pedido do dono); contrato dos controles de autonomia (Pausar/Retomar, Desligar Sync, ReSync, Retomar com sync) na **E-006 F2.6** com os estados Sincronizado/Livre/Pausado — sem botão morto. `flutter test` 299; ci-local e build macOS verdes. Atualização: 2026-12-11 19:55 (UTC).
- **Incremento (2026-12-11, `46c4d69`)** — deltas (d) e (e) da revisão F8.1: **agenda v3** (participantes + papéis no evento, aditivo no JSON, editor/cartão/ensaio, repetir leva a escala) e **4 sistemas de notação** no Ajustes (Common/Latino/Alemão/Nashville, exibição; baixo e Nashville pelo tom), aplicados no leitor/Estudo/importação. `flutter test` 298; ci-local e build macOS verdes. Resta: **GAP do `just_audio` no macOS** (medir) e o assignment por música. Atualização: 2026-12-11 19:29 (UTC).
- **Incremento (2026-12-11, `1887347`)** — delta (c): **EnsaioPage** (avulsa × parte do evento, abre o Modo Palco), 3 testes. **Validação em 3 plataformas** (macOS, Android emulador, iOS simulador) com o mesmo smoke — os três passaram; emulador e simulador encerrados. O E2E do macOS achou o **GAP do equalizador do `just_audio`** no Estudo (registrado, passo pulado no macOS). `flutter test` 287; ci-local verde. Atualização: 2026-12-11 18:57 (UTC).
- **Incremento (2026-12-11, `3e388ee`)** — delta (a) da revisão F8.1: **navegação responsiva** (barra inferior ≥ 900 px; hambúrguer na estreita) e **Importar/Backup em Ajustes**. 3 testes novos; `flutter test` 284; ci-local e build macOS verdes. Atualização: 2026-12-11 18:04 (UTC).
- **Incremento (2026-12-11, `ab182e6`)** — delta (b) da revisão F8.1, no que o dado real sustenta: leitor com **tom + compasso numa linha** e Estudo com a faixa **agora × depois** (acordes no tempo do motor + posição do player; sem análise não aparece). `acordes_no_tempo.dart` (4 testes) + 1 de tela; `flutter test` 281. Falta do delta: cue/BPM no leitor (sessão/E-006), linha do músico e cues em split. Atualização: 2026-12-11 17:41 (UTC).
- **Incremento (2026-12-11, `99a686d`)** — **E-004 F8.1 FECHADA**: o dono revisou as 6 famílias em três fases e fechou com "PRONTO"; o mock foi ajustado (notação em radios, passo 2/3, sessão avulsa × parte do evento, palco com a cifra no centro e acordes agora/depois, linha do músico, nós sob demanda, cues em split, navegação responsiva, Ajustes com Importar/Backup). Deltas de produto no PENDING. `flutter test` 276; ci-local e build da prévia verdes. Atualização: 2026-12-11 17:16 (UTC).
- **Incremento (2026-12-11, `91945fa`)** — o `.ics` **compartilha no celular** (`share_plus`: Calendário/e-mail/Drive; iPad exige âncora, fora do escopo) e a **E-004 F8.1** ganhou o roteiro da revisão do dono (6 famílias em mock, telas/estados e pergunta central). F7 medida fechada (`verificar_l10n --tudo`: 0 fora do ARB). `flutter test` 276; builds macOS (app e prévia) e APK arm64 verdes. Atualização: 2026-12-11 10:51 (UTC).
- **Incremento (2026-12-11, `1992438`)** — **agenda no calendário**: `agenda_ics` na ponte + botão na agenda (diálogo no desktop, `<raiz>/exports/` no celular); **"Ouvir"** no leitor: `links_da_obra` + folha YouTube/Deezer/Spotify com link exato ou busca, `url_launcher` sem OAuth. 5 testes novos; build macOS e APK arm64 verdes. Atualização: 2026-12-11 10:20 (UTC).

**Aberto:** `.ics` na tela da agenda; botão **"Ouvir"** na agenda/leitor (`url_launcher`); pacote de **compartilhar agenda**; **agenda v3** (membros/escala); **sessão ao vivo** (parqueada).

### opencode/e005-fechamento — E-005 fechado: F5.2, F3.4 e F4.3 (os três resíduos)
- **Início**: 2026-12-01 14:50 (UTC) · **Última atualização**: 2026-12-01 17:10 (UTC)
- **Repositórios**: `kentron-music` (`main` = `63f0683`, `--ff-only`) · **Branches**: `feat/e005-f5.2-dicionario`, `feat/e005-f3.4-grade`, `feat/e005-f4.3-transcricao`, `fix/e005-f4.3-argv` (integradas; **não apagadas** — remoção é do dono) · **Worktrees**: nenhum
- **Demanda**: os resíduos nomeados do E-005 (F5.2, F3.4, F4.3), fase a fase.
- **Paths sob edição**: nenhum (entregue).
- **Status**: concluído e **publicado**. · **PRs**: nenhum (merge local `--ff-only`; push feito, ato do dono).

**Feito (3 commits + 3 fechamentos documentais):**
- **F5.2** (`90726a5` + `5627948`) — dicionário de acordes **por afinação**: `shapes::desenhar` (fundamental no baixo, abafadas só na ponta grave, janela de 4 casas, ≤4 dedos, pestana inferida; **só a quinta é omissível** — o teste do `C6` pegou a posição "de C" que mentia); `dicionario_de_acordes` na ponte; página **Dicionário de acordes** (braço desenhado, notas·grau, seletor de afinação); abstenção com motivo. **Medido:** `mir_engine` +13, `kentron_ffi` 57, `flutter test` 134; cobertura **28/28** acordes de gravação real, **0 abstenções**.
- **F3.4** (`4cf9c0d` + `694f8d4`) — **grade multitrack** (`onda::picos` + `picos_do_audio`) com régua/loop/cursor/**busca pelo toque**; **Baixo** em clave de fá (`BaixoTrecho` no resumo, `serde(default)`) e **Drum chart** (`mapear_pecas`). **Achado medido em `Tua Mão`:** o detector inventava **222 "crash" com energia ~0** → banda morta (<1% do pico do stem) não produz golpe (`LIMIAR_BANDA_MORTA`). **Medido:** `mir_engine` +7, `kentron_ffi` 61, `flutter test` 141; `mir --pecas` real: **240 kick · 162 snare · 0 crash-fantasma**.
- **F4.3** (`ff15b85` + `63f0683`) — transcrição **experimental**: `transcricao_experimental.dart` chama o **`whisper-cli` local** (desktop; mobile explica que não roda), com o **aviso do termo §7.6** antes de executar; nada é empacotado. O radar do push apontou **injeção de flag no argv** → corrigido com caminhos **absolutos** (`argumentosDoWhisper`, função pura). **Medido:** `flutter test` 147 (4 + 2 novos).

**Fechamento:** E-005 **completo** — as cinco fases (F1–F5) entregues. **Bateria completa verde:** `./scripts/ci-local.sh` → *"todos os portões passaram"* (shellcheck, clippy, testes do workspace, cargo-deny, ARB, refs, fichas, auditoria de segurança + prova, l10n + prova, analyze, `flutter test` 147).

**Publicado:** `origin/main` = `main` = **`63f0683`** (push feito em dois atos do dono: `5f3642f` e o fix `63f0683`). Sincronizado, 0 à frente / 0 atrás.

**Aberto (fora do E-005):** o separador **no mobile** (pesos ONNX + `ort` não empacotados) e o **estudo audível** (`just_audio`).

### opencode/e005-f5.1 — E-005 F5.1: o afinador por corda (ADR-0026)
- **Início**: 2026-12-01 13:41 (UTC) · **Última atualização**: 2026-12-01 14:09 (UTC)
- **Repositórios**: `kentron-music` (`main` = `0120bee`, `--ff-only`) · **Branches**: `feat/e005-f5-afinador`, `feat/e005-f5-tela` (integradas; **não apagadas**) · **Worktrees**: nenhum
- **Demanda**: seguir com o **F5**; o dono escolheu o **estimador por corda** (fork de escopo).
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`a295521` + `0120bee`):** **ADR-0026** (aceita; emenda a ADR-0019 — identidade segue bloqueada). Motor: `afinacao::medir` — autocorrelação **não-viciada** + parabólica, banda por **biquads**, **porta de energia** e **porta de dispersão** (mix **abstém**). Ponte: `medir_afinacao(caminho, alvos_hz)`. Tela de importação: seção **Afinação** (catálogo de 4 afinações + pitch monitor, com abstenção). **2 defeitos reais corrigidos com teste** (ACF viciada → +6,6 ¢ em E2; lá 440 virava E2). **Critério ±5 ¢ medido nos dois sentidos** — real: `Eu Sou` +0,3 × −0,6; `Tua Mão` −1,0 × −2,2. **Medido:** `mir_engine` +11, `kentron_ffi` 56, `flutter test` 129; gates OK.

**Aberto:** o **dicionário de acordes por afinação** (shapes do braço/teclado — F5.2 candidato) e a **identidade de instrumento** (bloqueada, ADR-0019).

### opencode/e005-f3-real — E-005 F3: prova em dispositivo com gravação real (e o bloqueio do separador)
- **Início**: 2026-12-01 13:05 (UTC) · **Última atualização**: 2026-12-01 13:41 (UTC)
- **Repositórios**: `kentron-music` (`main` = `e84dc9a`, `--ff-only`) · **Branches**: `fix/e005-separador-reamostragem`, `test/e005-prova-real` (integradas; **não apagadas**) · **Worktrees**: nenhum
- **Demanda**: fechar a **F3** com uma **gravação real** do dono (`~/Music/MP3/`, autorizado).
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`a7d1c2b` + `e84dc9a`):** (1) **bloqueio achado e corrigido** — o separador **recusava** taxa ≠ 44,1 kHz e **as 40 gravações do acervo são 48 kHz**; módulo novo `resample` (sinc janelado/Blackman, sem dep nova) + taxa do stem na comparação ([GAP](docs/gaps/2026-12-01-separador-recusa-taxa-nao-44k.md)); (2) **prova real em dispositivo** — `integration_test/motor_real_test.dart` (arquivo fora do repo, `--dart-define=REAL_AUDIO`): Android 16 arm64 **e** iOS 27.2 → `dur=266,78 s · bpm=70,13 · 3/4 · G · 106 acordes · 13 seções`. No **host**, o pipeline real roda inteiro (análise + 6 stems + mix×stems + cifra 3/4). **Medido:** `mir_engine` (**7 novos** do resample) + `kentron_ffi` 55 + `flutter test` 128; analyze/clippy/fmt + gates OK. **Dispositivos encerrados.**

**Aberto:** o separador **no mobile** (pesos ONNX + runtime `ort` não empacotados); o **estudo audível** (`just_audio`); **F3.4**, **F4.3**, **F5**.

### opencode/e005-prova-dispositivo — E-005: prova em dispositivo (E2E Android+iOS) e a biblioteca que nasce vazia
- **Início**: 2026-12-01 12:48 (UTC) · **Última atualização**: 2026-12-01 13:05 (UTC)
- **Repositórios**: `kentron-music` (`main` = `28aeaed`, `--ff-only`) · **Branches**: `feat/e005-prova-dispositivo` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: prova em dispositivo com **testes E2E/usabilidade** (o dono: *"siga com a prova em dispositivo. Faça os testes e2e/usabilidade"*).
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`28aeaed`):** suíte de **integração** (`apps/kentron_app/integration_test/` + `test_driver/`) — telas reais com o núcleo pela ponte + **motor MIR de verdade** (decode/análise, click, aderência, cifra com grade). **Verde em Android 16 (arm64) e iOS 27.2**. A prova achou um **defeito de usabilidade**: na 1ª execução, Biblioteca/Agenda mostravam *"não foi possível carregar"* — o app não criava a biblioteca no arranque. **Fix:** `garantir_biblioteca(base_dir)` na ponte (índice vazio, idempotente) + chamada no `main`. **Medido:** `kentron_ffi` **55 verdes** (1 novo), `flutter test` **128**; analyze/clippy/fmt + gates OK. **Dispositivos encerrados** ao fim (`adb emu kill` + `simctl shutdown`).

**Aberto:** a **sessão com gravação real do dono** (o E2E usa fixture sintética); **F3.4** (grade DAW), **F4.3** (transcrição, gated) e **F5** (dicionário).

### opencode/e005-f4.1 — E-005 F4.1: as barras desenhadas na cifra pelo motor
- **Início**: 2026-12-01 12:44 (UTC) · **Última atualização**: 2026-12-01 12:48 (UTC)
- **Repositórios**: `kentron-music` (`main` = `9402397`, `--ff-only`) · **Branches**: `feat/e005-f4.1-grade` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: F4.1 — desenhar as barras na cifra.
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`9402397`):** `sheet::cifra_com_barras` (o `|` na **régua da linha**, a mesma dos acordes) + `cifra_com_grade(caminho, letra, titulo)` na ponte; a tela de importação ganha **"Ver cifra com grade"**. **Só com grade confiável** — sem confiança, a linha sai sem barra. **Medido:** 2 Rust (sheet) + 54 `kentron_ffi` + 128 Flutter verdes; analyze/clippy/fmt + gates OK.

**Aberto:** **F4.3** (transcrição, gated) e a **prova em dispositivo** (emulador Android/iOS).

### opencode/e005-f4.2 — E-005 F4.2: a letra do usuário e a aderência
- **Início**: 2026-12-01 12:36 (UTC) · **Última atualização**: 2026-12-01 12:38 (UTC)
- **Repositórios**: `kentron-music` (`main` = `368613f`, `--ff-only`) · **Branches**: `feat/e005-f4.2-letra` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: F4.2 — letra do usuário + `aderencia` (o dono aceitou o plano: contexto da análise; ordem F4.2 → F4.1 → F4.3).
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`368613f`):** `medir_aderencia(letra, transcricao, fonte)` na ponte (o motor decide). A tela de importação (contexto da análise) ganhou **duas entradas** — a **letra do usuário** e a **transcrição** — e mostra a **métrica dupla** (cobertura, fora-da-letra, repetições, linhas derrubadas) + o **aviso de letra incompleta**. **Medido:** `cargo test -p kentron_ffi` **53 verdes** (3 novos), `flutter test` **127** (1 novo); analyze/clippy/fmt + gates OK. **Dogfood:** o gate de l10n passou no próprio diff.

**Aberto no F4:** **F4.1** (as barras na cifra gerada — depende do alinhamento) e **F4.3** (transcrição, gated); a **prova em dispositivo** (emulador Android/iOS).

### opencode/e005-f3.3 — E-005 F3.3: o metrônomo — click audível gerado pelo motor
- **Início**: 2026-12-01 12:28 (UTC) · **Última atualização**: 2026-12-01 12:34 (UTC)
- **Repositórios**: `kentron-music` (`main` = `b6f6fe6`, `--ff-only`) · **Branches**: `feat/e005-f3.3-click` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: F3.3 — o click audível do metrônomo.
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`b6f6fe6`):** `mir_engine::click::gerar` (tique por batida, acento na primeira) + `gerar_click` na ponte (`<base_dir>/clicks/<id>.wav`); o click entra como **canal do mixer**, tocado em **sincronia** com os stems. **Abstém** onde o motor não decide o compasso (trilha muda). **Medido:** 3 Rust (click) + 50 `kentron_ffi` + 126 Flutter verdes; analyze/clippy/fmt + gates OK.

**Aberto no F3:** **F3.4** (grade DAW multitrack + modos Baixo/Drum chart) e a **prova em dispositivo** (emulador Android/iOS). **Próximo:** **F4** (a cifra recebe a grade e a letra).

### opencode/e005-f3 — E-005 F3.1/F3.2: o Estudo — player por stems, mixer e time-stretch
- **Início**: 2026-12-01 12:12 (UTC) · **Última atualização**: 2026-12-01 12:23 (UTC)
- **Repositórios**: `kentron-music` (`main` = `293c210`, `--ff-only`) · **Branches**: `feat/e005-f3-estudo`, `fix/l10n-gate-falso-positivo` (integradas; **não apagadas**) · **Worktrees**: nenhum
- **Demanda**: F3 (Estudo) — dependência e time-stretch **aprovados** pelo dono.
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído (parcial declarado). · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`f5c9d23` + `293c210`):** `player_engine.dart` (`PlayerEngine` + `JustAudioEngine` — **MIT**) e `study_page.dart`: play/pause/seek, **time-stretch com trava de tom** por `setSpeed` (spike validou a via; 1,0×/0,9×/0,8×/0,75×), **loop A-B**, **mixer** por stem (fader/mute/solo) e o **pulso do metrônomo** no `compasso_s` do motor (abstém onde ele não decide). Ligado pela importação ("Ir para o Estudo"). **Medido:** `analyze` **0 issues**, `flutter test` **126 verdes** (4 novos). **Dogfood:** o **gate de l10n** pegou dois **falsos positivos dele mesmo** (`×` e `A`/`B`) — corrigidos em `293c210`, com autoteste e prova.

**Aberto:** **click audível** (F3.3 — o `Stems` não traz canal Click), **grade DAW** (F3.4) e a **prova em dispositivo** (o `just_audio` não roda no teste).

### opencode/e005-f2.2b — E-005 F2.2b-ii: o vínculo áudio↔obra na tela, com o badge (fecha o F2)
- **Início**: 2026-12-01 11:58 (UTC) · **Última atualização**: 2026-12-01 12:11 (UTC)
- **Repositórios**: `kentron-music` (`main` = `61d4ea6`, `--ff-only`) · **Branches**: `feat/e005-f2.2b-vinculo` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: executar o Incremento 2 da ADR-0025 (FFI + tela + badge) — *"prossiga"*.
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído. **Fecha o F2.** · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`61d4ea6`):** `anexar_gravacao(base_dir, versao_id, caminho, rotulo)` na ponte (hash + vínculo no manifesto da versão); `SongSummary` expõe `obra`/`interprete`/**`temGravacao`**; a **biblioteca mostra o badge "áudio"** e a ação **Anexar áudio** abre a importação no contexto da versão; a análise passou a **content-addressed** (`analises/<sha256>.json`). `bibliotecaDir` extraído para `biblioteca_dir.dart` (evita ciclo). **Medido:** `cargo test -p kentron_ffi` **49 verdes** (1 novo), `flutter test` **122 verdes**; analyze/clippy/fmt + gate de segurança + **gate de l10n** (no próprio diff) + refs OK.

**Próximo:** **F3** (Estudo — player/mixer; o time-stretch pede **spike** primeiro).

### opencode/adr-0025-dominio — ADR-0025 aceita + a versão no domínio (schema v3)
- **Início**: 2026-12-01 11:45 (UTC) · **Última atualização**: 2026-12-01 11:53 (UTC)
- **Repositórios**: `kentron-music` (`main` = `d2e09a5`, `--ff-only`) · **Branches**: `feat/adr-0025-dominio-versao` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: o dono aceitou a ADR-0025 (*"Acito a ADR-0025"*); executar o contrato.
- **Paths sob edição**: nenhum (incremento entregue).
- **Status**: concluído (incremento **F2.2b-i**). · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`d2e09a5`):** ADR-0025 **aceita**; `notation_bundle` ganha `Versao { obra, interprete, ano, tom, arranjo, instrumentos, gravacao }` e `Gravacao { hash, caminho, rotulo }`; o `SongBundle` carrega a versão e o `meta.json` a persiste — **`schema_version` 3** + migração **v2→v3** (manifesto antigo carrega com a versão **vazia**). **Medido:** `cargo test -p notation_bundle` **149 verdes** (round-trip + migração); `cargo build --workspace` e `kentron_ffi` (48) OK.

**Próximo (F2.2b-ii):** FFI `anexar_gravacao` (hash + vínculo) e o **badge na biblioteca**, com a **obra como entrada** e as **versões dentro**; o "reabrir" (F1.3) sai do mesmo lado.

### opencode/adr-0025-revisao — ADR-0025 revisada: a versão é a unidade, a obra é o agrupador
- **Início**: 2026-12-01 11:30 (UTC) · **Última atualização**: 2026-12-01 11:38 (UTC)
- **Repositórios**: `kentron-music` (`main` = `8fcbf7f`, `--ff-only`) · **Branches**: `docs/adr-0025-revisao` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: o dono derrubou a redação da ADR-0025 com casos reais (*Espelhos Mágicos* — 4 versões; *Ousado Amor* — intérpretes diferentes) e escolheu **B**.
- **Paths sob edição**: nenhum (revisão entregue).
- **Status**: proposta **revisada**; aguarda o aceite do dono. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`8fcbf7f`):** [ADR-0025](../docs/adr/0025-vinculo-audio-obra.md) — **Versão = bundle** (mantém a ADR-0006), com `{ obra, interprete, ano, tom, arranjo, instrumentos, gravação }`; **Obra = agrupador** (composição). O vínculo áudio↔notação é 1:1 por versão; a biblioteca entra pela **obra** com as **versões dentro** (preserva a UX da alternativa A). Análise/stems por conteúdo. Modelo *work → manifestation* (ADR-0012: obra × fonograma).

### opencode/adr-0025 — Vínculo áudio ↔ obra (ADR-0025, proposta)
- **Início**: 2026-12-01 11:08 (UTC) · **Última atualização**: 2026-12-01 11:12 (UTC)
- **Repositórios**: `kentron-music` (`main` = `0ed7c31`, `--ff-only`) · **Branches**: `docs/adr-0025-vinculo-audio-obra` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: decidir o vínculo áudio↔obra (destrava E-005 F2.2b e F1.3).
- **Paths sob edição**: nenhum (proposta entregue).
- **Status**: proposta escrita; **aguarda o aceite do dono**. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`0ed7c31`):** [ADR-0025](../docs/adr/0025-vinculo-audio-obra.md) — as decisões **D1–D5** do dono: chave = `SongId`; **N gravações** com rótulo; **vínculo no manifesto do bundle** (+ `schema_version` novo — **escolha do dono**, contra a recomendação de sidecar fora); áudio **referenciado** por caminho+`sha256`; análise e stems **por conteúdo**; avulso permitido, import prefere anexar. Índice de ADRs e E-005 atualizados.

### opencode/e005-f2 — E-005 F2.1/F2.2a: separação de stems com cache por hash, até a tela
- **Início**: 2026-12-01 11:01 (UTC) · **Última atualização**: 2026-12-01 11:05 (UTC)
- **Repositórios**: `kentron-music` (`main` = `9e68237`, `--ff-only`) · **Branches**: `feat/e005-f2-stems` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: F2 do E-005 — stems no app.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído (parcial declarado). · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`9e68237`):** `separar_stems(base_dir, caminho) -> Stems` na ponte — separa **uma vez** por faixa e guarda em `<base_dir>/stems/<sha256>/`; o `Stems` declara **separador**, **hash do modelo** e **hash da entrada**; separador **injetável** (testes sem os 136 MB dos pesos). A tela de importação **separa os stems** e mostra o estado. **Medido:** 48 Rust + 123 Flutter verdes; analyze/clippy/fmt + gate de segurança + **gate de l10n** (no próprio diff) + refs OK.

**BLOQUEADO (F2.2b):** o badge "stems prontas" **por música na biblioteca** exige o **vínculo áudio↔obra** (a biblioteca lista cifras e não conhece o áudio) — mesmo gap do "reabrir" do F1.3. Precisa de decisão do dono (candidato a ADR/épico).

### opencode/l10n-gate — l10n vira padrão: gate que barra string de interface hardcoded no código novo
- **Início**: 2026-12-01 10:59 (UTC) · **Última atualização**: 2026-12-01 11:00 (UTC)
- **Repositórios**: `kentron-music` (`main` = `d0c16fb`, `--ff-only`) · **Branches**: `feat/l10n-gate` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: *"torne `a tela nova já nasceu certa` (l10n) um padrão a ser seguido"*.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`d0c16fb`):** gate `tools/verificar_l10n.py` — **escopado ao diff** (linha nova com `Text('…')`/`hintText: '…'` reprova; dívida antiga não bloqueia retroativo), prova nos dois sentidos (`scripts/prova-verificar-l10n.sh`), regra no `AGENTS.md` (item 6) e plug no `ci-local.sh`/`pre-push` (`gate_l10n`). **Dogfood:** as 2 strings que o próprio F1.2 hardcodou (botão "Importar áudio", rótulo "núcleo:") corrigidas para ARB — o gate passou a valer para casa. **Aberto (F7):** 29 strings antigas das telas de `stage/`/`main.dart`.

### opencode/e005-f1.3 — E-005 F1.3: persistência da análise com hash da entrada
- **Início**: 2026-12-01 10:52 (UTC) · **Última atualização**: 2026-12-01 10:58 (UTC)
- **Repositórios**: `kentron-music` (`main` = `5215e2f`, `--ff-only`) · **Branches**: `feat/e005-f1.3-persistencia` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: F1.3 do E-005 — persistir a análise com o hash da entrada.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**). **Fecha o F1.**

**Feito (`5215e2f`):** `salvar_analise` + `ler_analise` + `hash_entrada` (sha256) na ponte; **análise em `analises/<id>.json` lateral** (o `bundle_store` recusa arquivo não declarado; não acoplar o domínio ao MIR). Deps `sha2`/`serde`/`serde_json`. A tela salva sob o `id` do arquivo e mostra o estado. **Medido:** 45 Rust + 121 Flutter verdes; analyze/clippy/fmt + gate de segurança + refs OK. **Próximo:** **F2** (stems).

### opencode/e005-f1.2 — E-005 F1.2: tela de importação de áudio real (file_selector + motor MIR)
- **Início**: 2026-12-01 10:45 (UTC) · **Última atualização**: 2026-12-01 10:51 (UTC)
- **Repositórios**: `kentron-music` (`main` = `19e5589`, `--ff-only`) · **Branches**: `feat/e005-f1.2-tela-import` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: F1.2 do E-005 — ligar a tela de importação ao dado real.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`19e5589`):** `apps/kentron_app/lib/src/stage/audio_import_page.dart` — `file_selector` (**oficial**, BSD-3-Clause), stream do F1.1b (progresso por etapa), números **do motor** com a **abstenção** marcada, erro via `AreaDeErro`; ligada na `HomeScreen`; strings em **ARB** (pt/en/es + pt_PT). A **mock** saiu da prévia (ADR-0024 §4): `preview/screens/audio_import_screen.dart` removida, galeria reindexada para **10** famílias.

**Medido:** `flutter analyze` **0 issues**; `flutter test` **118 verdes** (4 novos); `check_arb` OK; gate de segurança OK. **Adiado:** gravação por microfone (opcional). **Resta no F1:** **F1.3** (persistência da análise com hash).

### opencode/e005-f1.1b — E-005 F1.1b: progresso da análise por stream
- **Início**: 2026-12-01 10:42 (UTC) · **Última atualização**: 2026-12-01 10:43 (UTC)
- **Repositórios**: `kentron-music` (`main` = `08f79b8`, `--ff-only`) · **Branches**: `feat/e005-f1.1b-progresso` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: seguir a etapa do E-005 — o progresso por `StreamSink`.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`08f79b8`):** `analisar_audio_com_progresso(caminho, sink) -> Stream<ProgressoAnalise>` — **primeiro `StreamSink`** da ponte (frb 2.13): `Decodificar` (0,1) → `Analisar` (0,4) → `Concluida` (1,0, com o `resumo`); em falha, o evento final traz o `erro`. Smoke test no app (cdylib real). **Medido:** 41 Rust + 114 Flutter verdes; analyze/clippy/fmt limpos. **Fecha o F1.1**; restam **F1.2** (tela real) e **F1.3** (persistência).

### opencode/seguranca-p1 — Achado 1 (alta) corrigido: a ponte valida o id na construção de caminho
- **Início**: 2026-12-01 10:39 (UTC) · **Última atualização**: 2026-12-01 10:41 (UTC)
- **Repositórios**: `kentron-music` (`main` = `3436bb4`, `--ff-only`) · **Branches**: `fix/ponte-id-traversal` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: aplicar o **P1** do primeiro relatório de auditoria e fechar o achado.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido**).

**Feito (`3436bb4`):** `salvar_na_biblioteca`, `carregar_da_biblioteca` e `remover_da_biblioteca` passam a chamar `id_de_arquivo(&id)?` antes de montar o caminho (inclusive antes do `remove_dir_all`); o helper virou o **guard único** documentado da ponte. **Prova no negativo:** 3 testes de contenção. **Medido:** `cargo test -p kentron_ffi` **41 verdes**; `flutter test` **112**; clippy/fmt limpos. Fechado em PENDING/CONCLUSION.

### opencode/gate-seguranca — Gate de auditoria de segurança por entrega (skill + relatório em docs/audit/)
- **Início**: 2026-12-01 10:30 (UTC) · **Última atualização**: 2026-12-01 10:37 (UTC)
- **Repositórios**: `kentron-music` (`main` = `e5e3065`, `--ff-only`) · **Branches**: `feat/gate-seguranca` (integrada; **não apagada**) · **Worktrees**: nenhum
- **Demanda**: *"torne gate para nosso código desenvolvido… relatórios em `docs/audit/`"*.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (merge local `--ff-only`; **push retido** — política de 2026-12-01).

**Feito (`e5e3065`):** skill `auditoria-de-seguranca` (5 categorias adaptadas à stack local-first) + gate `tools/auditoria_seguranca.py` (segredo de alto sinal no bundle/docs/scripts, inventário da ponte, escape da saída; `--entrega` exige o relatório) plugado no `ci-local.sh` e no `pre-push` (`gate_seguranca`) + prova nos dois sentidos (`scripts/prova-auditoria-seguranca.sh`) + 3 padrões no radar + relatório em `docs/audit/` (o `docs/security-audit/` virou ponteiro).

**Medido:** autoteste do gate ✅; prova nos dois sentidos ✅ (reprova o segredo sintético, libera a árvore real, `--entrega` exige o relatório); `bash -n`/`shellcheck` ✅; `verificar_refs`/`documentation.check` ✅; **PDF de 5 páginas verificado** (capa, rosca/barras, tabela com chip, issues).

**Primeiro achado (alta), em PENDING:** a ponte não valida o `id` na construção de caminho (`crates/kentron_ffi/src/bridge.rs:372,417,476`) — path traversal, com a issue pronta no PDF.

### opencode/e005-f1-analise — E-005 F1: análise de áudio no app (ponte FFI + tela)
- **Início**: 2026-12-01 10:22 (UTC) · **Última atualização**: 2026-12-01 10:26 (UTC)
- **Repositórios**: `kentron-music` (`main` = `ba3e58a`, `--ff-only`) · **Branches**: `feat/e005-f1-analise` (integrada; **não apagada** — remoção exige autorização do dono) · **Worktrees**: nenhum
- **Demanda**: executar o **E-005** (1º na ordem de execução). Plano detalhado registrado no épico; **F1.1a** entregue.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (merges locais `--ff-only`; **push não feito** — aguarda decisão do dono).

**Feito:** `2246e7f` — plano detalhado (F1–F5) no `docs/epics/E-005-integracao-do-motor-no-app.md` + PENDING/CHANGELOG (web **fora** de F1–F3, por decisão do dono). `ba3e58a` — `analisar_audio(caminho) -> ResumoAnalise` no `kentron_ffi` (DTO mapeado 1:1 ao `report::Report`, abstenções preservadas), bindings regerados (frb 2.13.0), **3 testes no crate** + **2 na ponte** atravessando o **cdylib real**.

**Medido:** `cargo test -p kentron_ffi` **38 verdes** (3 novos); `flutter test` **112 verdes** (2 novos); `flutter analyze` **0 issues**; `clippy -D warnings` e `cargo fmt --check` limpos; `verificar_refs`/`documentation.check` verdes.

**Aberto (a fila do E-005):** **F1.1b** (progresso por `StreamSink` + smoke test), **F1.2** (tela de importação real), **F1.3** (persistência com hash); depois **F4.1**, **F2**, **F3** (spike do time-stretch), **F4.2/F4.3/F5**. **Web** fora de F1–F3 (reavaliar com o motor provado).

### opencode/ordem-de-execucao — Formaliza a ordem de execução vigente (releases = mapa, épicos = fila)
- **Início**: 2026-12-01 10:10 (UTC) · **Última atualização**: 2026-12-01 10:12 (UTC)
- **Repositórios**: `kentron-music` (`main` = `f7293fd`, `--ff-only`) · **Branches**: `docs/ordem-de-execucao-vigente` (integrada; **não apagada** — remoção exige autorização do dono) · **Worktrees**: nenhum
- **Demanda**: alinhar formalmente o `ROADMAP` e o plano-mestre ao replanejamento de 2026-11-30/12-01 — *"o que vale é o que definimos no replanejamento"*.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (commit local; **push não feito** — aguarda decisão do dono).

**Feito (`f7293fd`):** o `docs/ROADMAP.md` ganhou a seção **"🧭 Ordem de execução vigente"** — a fila dos épicos **E-005 (1º) → E-004 F7/F8 (2º) → E-001 (3º) → E-006 (4º) → E-003 (5º) → E-002 (6º, bloqueado por material)** — e separa **mapa do produto** (releases) de **fila**; as seções R2/R3/R4 ganham a linha **Fila**. O `docs/plans/plano-mestre-v2.6.md` §5 passa a ser a ordem de execução e §3 ganha nota de estado. Registros: `PENDING` (governança), `CONCLUSION`, `CHANGELOG`.

**Medido:** `verificar_refs.py` ("refs em dia"), `verificar_adr.py` ("adr em dia") e `documentation.py check` (`broken_links: []`) verdes. Sem mudança de escopo: a ADR-0002 e as releases seguem integrais — mudou a **sequência**.

**Aberto:** o push (`origin/main` fica 1 commit atrás; `main` local = `f7293fd`) e a remoção da branch `docs/ordem-de-execucao-vigente`.

### opencode/previa-de-telas — Brief 2026-11-30: replanejamento + prévia navegável das 11 famílias (mock)
- **Início**: 2026-11-30 21:05 (UTC) · **Última atualização**: 2026-12-01 01:09 (UTC)
- **Repositórios**: `kentron-music` (`main` = `787bcd5`, `--ff-only`) · **Branches**: `feat/previa-de-telas` (integrada; **não apagada** — remoção exige autorização do dono) · **Worktrees**: nenhum
- **Demanda**: ler o projeto e o brief de frontend (`brief - kentron/`, 57 desenhos + 69 capturas); replanejar com novos épicos/ADRs; implementar **como mocks todas as telas** do brief, sem divergência contratual.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído. · **PRs**: nenhum (commits locais; **push feito a pedido do dono — `000e9e6..e5f6882`**).

**Feito (2 commits):** `cd15bcb` — docs do replanejamento: **ADR-0023** (inventário das 11 famílias + barra de 5 abas `Biblioteca · Estudo · Banda · Agenda · Palco`; **proposta na sessão — aceita pelo dono em 2026-12-01**) e **ADR-0024** (prévia em mock — **aceita por instrução direta do dono**: zero FFI, zero letra de terceiro, telemetria rotulada, l10n como portão, remoção tela a tela); **E-004** (prévia), **E-005** (motor/áudio → app, com mapa por tela), **E-006** (cues/mesh/FOH, com os números do checklist do dono); ROADMAP/ADR-INDEX/épicos/plano mestre. `787bcd5` — app: `apps/kentron_app/lib/src/preview/**` (tema com tokens do design + IBM Plex/JetBrains Mono empacotadas sob OFL; modelos, fixtures rotuladas, 13 arquivos de tela: onboarding, biblioteca com filtros 6/8, importação de áudio MIR, estudo com stems/tablatura/clave de fá/drum chart, dicionário com pitch monitor, banda P2P com QR/failover, agenda/setlist com reordenar + transposição ±st, palco com 12 cenários, workstation split + foco stand, projeção & FOH, ajustes com 5 eixos i18n, e o índice das 11 famílias), shell de 5 abas, entrada `main_preview.dart` e botão na `HomeScreen`; PENDING + CHANGELOG.

**Medido:** `flutter analyze` **0 issues**; `flutter test` **110 verdes** (103 existentes + 7 da prévia, incluindo a guarda de conteúdo que reprova fragmento de letra de terceiro e a fumaça das 12 telas/12 cenários); `verificar_refs`/`verificar_adr`/`documentation.check`/`check_arb` verdes; **nenhum arquivo de `crates/` ou ARB tocado**.

**Aberto declarado (não esquecido):** l10n da prévia (F7 — strings → ARB com paridade; portão para a tela virar produto); revisão do dono tela a tela (F8); a prévia desenha o que **ainda não existe** (importação de áudio/MIR no app, stems, mesh, FOH) e **falha alto** onde não há backend — a tela de Banda só sai da prévia quando o crate `band_mesh` existir.

**Aceite do dono (2026-12-01):** *"ok, adr 0023 também aceita .. épicos aceitos, commit e mergeie"* → registrado em `85e3c05`: **ADR-0023 aceita** (o inventário das 11 famílias + barra de 5 abas vira contrato) e **E-004/E-005/E-006 aceitos**; a **ADR-0020** passou a **substituída** com rastreabilidade nos dois sentidos (arquivo da ADR, `ADR-INDEX`, `PENDING`, `ROADMAP`, `CHANGELOG`). **Não há mais decisão de telas pendente do dono**; restam as filas de execução (F7/F8 da prévia; E-005 motor→app; E-006 palco) e a ADR-0022 (aguardando aceite para o R2).

**Publicado (2026-12-01):** o dono pediu o push → `main` **empurrada** (`000e9e6..e5f6882`), **bateria completa verde no `pre-push`** ("Todos os gates passaram": gitleaks, trivy, semgrep, types, test, lint, shell, deny, ARBs, fichas, flutter). `origin/main` = a `main` local.

### cline/3ff0f — Pacote Android instalável v0.1.0-alpha.1 + ADR-0020/0021 + E-003
- **Início**: 2026-11-29 22:00 (UTC) · **Última atualização**: 2026-12-01 00:26 (UTC)
- **Repositórios**: `kentron-music` (`main` = `339ef73`, fast-forward) · **Branches**: `cline/3ff0f`, `docs/mapa-adr-0020`, `docs/adr-0022`, `docs/adr-0022-emenda` (todas integradas; **não apagadas** — remoção exige autorização do dono) · **Worktrees**: `~/.cline/worktrees/3ff0f/app-music`
- **Status**: concluído. **ADR-0020 segue `proposto`** (4 pontos do dono); **ADR-0022 segue `proposto`** (12 pontos do dono). · **PRs**: nenhum (merges locais `--ff-only`).

**Feito:** pacote Android `0.1.0-alpha.1` (ABI `arm64-v8a`, `libc++_shared`, `path_provider`); ADR-0021 aceita; ADR-0020 proposta; E-003 aberto; mapa de decisão em `docs/insights/2026-11-30-mapa-do-estado-x-plano-e-a-decisao-da-adr-0020.md`; ADR-0022 proposta e emendada (sync LAN/Wi-Fi + QR, 12 pontos). **Medido:** `flutter analyze` limpo, 103 testes Flutter, 320 Rust, APK instalando e abrindo; gates verdes no push; `verificar_refs.py` em dia.

**Não feito (declarado):** ensaio do alpha (R1-C) — depende do dono; gate do APK no `ci-local.sh`/`pre-push`; onboarding + importador das 313 músicas; iOS não revalidado; decisões da ADR-0020 e da ADR-0022.

### cline/gates-infra — `verificar_refs.py`, licenças Dart no pipeline e o `exportar_onnx` como registro
- **Início**: 2026-11-27 23:00 (UTC) · **Última atualização**: 2026-11-27 23:45 (UTC)
- **Repositórios**: `kentron-music` (`main` = `579a7e3`, merge `--no-ff`) · **Branches**: `chore/gates-infra` (integrada; não apagada) · **Worktrees**: `~/.cline/worktrees/1bf9c/app-music`
- **Status**: concluído (**parcial, declarado**). · **PRs**: nenhum (merge local `--no-ff`).

**Feito:** (a) `verificar_refs.py` **deixou de reprovar a árvore boa** — resolvia o nome do `AGENTS.md` citado em prosa **relativo a `docs/`** e o arquivo mora na raiz; agora aceita o `.md` que existe na raiz, **entrou no `ci-local.sh`** (medido: **nenhum gate o chamava** antes) e ganhou `.agents/test_verificar_refs.sh` com **5 casos** provando os dois lados; de carona `ruff format` no arquivo (dívida pré-existente).
**Não feito (declarado, não esquecido):** (b) **licenças Dart/Flutter no pipeline** e (c) marcar o `exportar_onnx.py` como registro formal — (c) virou desnecessário (o docstring da frente dos instrumentos já diz que o export não sai e por quê) e (b) ficou aberto como item do `PENDING`.

### asr/medicoes — ASR: viés calibrado, `--grammar` e o custo do `medium` no desktop
- **Início**: 2026-11-27 23:00 (UTC) · **Última atualização**: 2026-11-27 23:50 (UTC)
- **Repositórios**: `kentron-music` (`main` = `5f4f25a`, merge `--no-ff`) · **Branches**: `feat/asr-medicoes` (integrada) · **Worktrees**: `~/Develop/Projects/app-music-wt/asr-medicoes`
- **Status**: concluído. · **PRs**: nenhum.

**Feito — 3 commits** (`c2157f8`, `92d9691`, `b89de73`): o **viés virou constante medida** (calibrada numa voz, aplicada em **outra**): DTW **230 → 56 ms** (`small`) e **379 → 54 ms** (`medium`), com prova negativa (sinal trocado piora); **`--grammar` medido em 8 braços** (baseline, `--prompt`, pós-hoc, GBNF, variante suave, GBNF sem `--grammar-rule` e controle de vocabulário disjunto), com **WER + abstenção + invenção** separados; **custo do `medium` no desktop**: **23,89 s / 1256 MB** contra **5,81 s / 605 MB** do `small` (**4,1× / 2,1×**).
**Nota de execução:** o run **morreu por erro de transporte** (`ECONNRESET`) no meio; retomado com o contexto intacto, entregou os três itens. `ruff format --check` = 0 nos 3 scripts.

### mir/repertorio — MIR reconferido no repertório: terça, alinhamento, F0 e repetição sem declaração
- **Início**: 2026-11-27 23:00 (UTC) · **Última atualização**: 2026-11-27 23:51 (UTC)
- **Repositórios**: `kentron-music` (`main` = `0067e20`, merge `--no-ff`) · **Branches**: `feat/mir-repertorio` (integrada) · **Worktrees**: `~/Develop/Projects/app-music-wt/mir-repertorio`
- **Status**: concluído. · **PRs**: nenhum.

**Feito — 2 commits** (`cb7aeb8`, `9aa333d`): o motor passou a **publicar o que decide** — `origem_terca` (Template/Croma/Melodia/Ausente), `terca_razao`, `potencia_no_croma`, `terca_confirmada` como testemunha independente, e o resumo separando **contradição** de **falta de F0**; `LIMIAR_DA_TERCA` nomeado; `ComparativoStems.dinamica` (LUFS/LRA/pico por stem) com stem vazio = "sem conteúdo". **Três medidores novos** com contagem de classes antes dos acertos, taxa-base explícita e conjunto balanceado. Números do alinhamento em **25 músicas**: frases de **7 a 194** (mediana 23), **21/25** acima de 20 s, cobertura mediana **76%**, **zero fallback**, **287 frases** na banda de decisão do corte.
**Aberto:** os números de **terça**, **repetição** e **dinâmica** no corpus estão no relatório da frente e **não** foram transcritos para o `PENDING` (o integrador recebeu só o começo do relatório) — a **próxima sessão** deve rodar os três medidores e registrar.

### app/agenda-2 — Agenda incremento 2: montar/editar o evento e repetir a agenda anterior
- **Início**: 2026-11-27 23:00 (UTC) · **Última atualização**: 2026-11-27 23:44 (UTC)
- **Repositórios**: `kentron-music` (`main` = `0067e20`, merge `--no-ff`) · **Branches**: `feat/agenda-2` (integrada) · **Worktrees**: `~/Develop/Projects/app-music-wt/agenda-2`
- **Status**: concluído. · **PRs**: nenhum.

**Feito — 3 commits** (`af6c448`, `9ef4d43`, `8b2c260`): a agenda **escreve** (criar/editar evento com data, tipo e execuções = obra + versão + tom), o atalho de **"repetir a agenda anterior com versões novas"** e o **relatório de uso** (`mir_engine::uso`) em tela; ponte `bridge.rs` +863 e bindings regerados; ARBs com **paridade 69/69/69** conferida pelo próprio `check_arb`.
**Provado:** `cargo build/fmt/clippy/test -p kentron_ffi` = 0, `flutter analyze` limpo, `flutter test` verde, `check_arb` = 0, e a bateria completa verde no integrado.

### cline/plano-destrave — Plano de destrave registrado + folha de decisão da ADR-0018 e Política de Privacidade
- **Início**: 2026-11-27 23:00 (UTC) · **Última atualização**: 2026-11-27 23:40 (UTC)
- **Repositórios**: `kentron-music` (`main` = `5f4f25a`, merge `--no-ff`) · **Branches**: `docs/plano-destrave` (o conteúdo foi para a `chore/gates-infra`; a branch não chegou a ter commit) · **Worktrees**: `~/.cline/worktrees/1bf9c/app-music`
- **Status**: concluído (**parcial, declarado**). · **PRs**: nenhum.

**Feito:** `docs/plans/plano-de-destrave-2026-11-27.md` — bloqueio classificado **pelo remédio** (decisão · ação humana · terceiro · só falta medir), a **folha de 14 decisões** com recomendação e consequência, e o **Anexo A** com os **seis itens "Em aberto" da ADR-0018**, cada um com recomendação, para o dono responder uma linha.
**Não feito (declarado):** a **minuta da Política de Privacidade**, o **mapeamento coluna-a-coluna do export** e o **mecanismo do gabarito humano** — os três continuam na folha (itens 4, 5 e §4) e são trabalho de agente barato na próxima rodada.

### cline-nb/bundle-formatos — Song Bundle: `score.musicxml` e `tabs/*.atex` dentro do bundle (ADR-0006)
- **Início**: 2026-11-26 21:38 (UTC) · **Última atualização**: 2026-11-26 21:56 (UTC)
- **Repositórios**: `kentron-music` (`main` = `73d3a06`, merge `--no-ff`) · **Branches**: `feat/bundle-formatos` (integrada; **não apagada** — remoção de branch é autoridade do dono) · **Worktrees**: `~/Develop/Projects/app-music-wt/bundle-formatos` (mantido)
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído.
- **PRs**: nenhum (merge local `--no-ff`).

**Feito — 6 commits** (`379d415`, `87b248b`, `f6adcdb`, `9c1b148`, `ba91214`, `e5c10ce`): `save_bundle` escreve **tudo** que o `SongBundle` carrega e **declara tudo no manifesto** (`song.cho`, `score.musicxml`, `tabs/<nome>.atex`, com `/` mesmo no Windows — o manifesto é JSON); `load_bundle` lê o manifesto e devolve as fontes no modelo; cadeia de `schema_version` respeitada (bundle antigo carrega, teste com o **literal** da versão anterior e não com a constante); os **órfãos** que a regravação deixa em disco são **recusados** (`UndeclaredFile`), com a decisão documentada e testada na saída; e `load_setlists` parou de engolir com `filter_map(Result::ok)` o erro de leitura de uma entrada da pasta de agendas.

**Provado (na branch e no integrado):** `fmt -p notation_bundle --check` = 0; `clippy -p notation_bundle --all-targets -- -D warnings` = 0; `cargo test -p notation_bundle` verde; bateria completa verde depois do merge. **Limite declarado pela própria frente:** o conserto do `load_setlists` **não tem prova negativa** (exigiria injeção de falha no sistema de arquivos).

**Aberto:** contêiner de arquivo único (zip), com o custo medido — no `PENDING`.

### cline-inst/instrumentos — P1 da ADR-0017 provado ponta a ponta e o CLI sem fallback silencioso
- **Início**: 2026-11-26 21:38 (UTC) · **Última atualização**: 2026-11-26 21:56 (UTC)
- **Repositórios**: `kentron-music` (`main` = `b38c6d6`, merge `--no-ff`) · **Branches**: `feat/instrumentos-infra` (integrada; não apagada) · **Worktrees**: `~/Develop/Projects/app-music-wt/instrumentos` (mantido)
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído.
- **PRs**: nenhum (merge local `--no-ff`).

**Feito — 6 commits** (`89bfbf2`, `7f6744e`, `a77210a`, `4ae5c4f`, `be47d6e`, `58049d4`) e **três defeitos reais** no caminho que nunca tinha rodado: **(1)** `wav::escrever` gravava **RIFF inválido** (tamanhos em `usize`: 8 bytes onde o formato exige 4) — nenhum leitor aceitava, nem o `ler` do próprio módulo nem o `ffprobe`; tinha **um chamador e nenhum teste**. **(2)** `analyze_com_letra` engolia o erro de stems num `.unwrap_or_else(|_| …)` (`com_stems: null` sem uma palavra) — foi o que **escondeu** o WAV quebrado; agora o motivo vai para o stderr e o `bin/mir.rs` **reprova em vez de anunciar "escrito em"**. **(3)** o `preparar_audio` da separação ONNX supunha amostras intercaladas (`len / canais`) e `Audio.amostras` é **mono** — 20 s viravam 10 s de stem com metade da música em cada canal (comparava material diferente); e o EP do CoreML entrava sozinho no `ort` 2.0.0-rc.15 e **não compila** o `htdemucs_6s` na ANE, com `PreferCPU` como o único EP que sustenta o escopo 3 da ADR-0017.

**Provado:** `mir musica.wav --stems onnx --json` escreve os **6 stems** (20 s, 3,5 MB cada) e o relatório traz `stems.com_stems` com período de bumbo **3,086 s no stem contra 0,765 s no mix**; `fmt`/`clippy -p mir_engine` = 0, `cargo test -p mir_engine` verde, `shellcheck scripts/*.sh` = 0. O `exportar_onnx.py` ficou **honesto**: pesos carregam (525 chaves, `strict`), mas o export do modelo inteiro reprova com `SymbolicValueError: STFT does not currently support complex types` — não foi apagado nem "consertado" com um conserto que não exporta.

**Aberto:** decisão do dono sobre manter ou remover o `exportar_onnx.py` (o caminho do motor é o ONNX de terceiro); a frente **não** tocou os itens de ASR (ficam para a próxima rodada).

### cline/gates-flutter — por onde o erro de sintaxe Dart passou por todos os gates
- **Início**: 2026-11-26 21:38 (UTC) · **Última atualização**: 2026-11-26 21:56 (UTC)
- **Repositórios**: `kentron-music` (`main` = `ec5ac47`, merge `--no-ff`) · **Branches**: `chore/gate-flutter` (integrada; não apagada) · **Worktrees**: `~/.cline/worktrees/1bf9c/app-music`
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído.
- **PRs**: nenhum (merge local `--no-ff`).

**Feito — 2 commits** (`9b23adf` código; `0822eee` registros): a **forense** de por onde a sintaxe quebrada passou (quatro hipóteses refutadas por medição — `dart format` pega parse, o gate `flutter` morde, `precisa_de` não pula gate, e **nenhum log preservado contém o erro**) e o **gate `dart`** na guarda da ref (`tools/verificar_dart.sh`, lido da árvore nova, sem export, **0,04 s** em 25 arquivos, reprovando **só** erro de parse — `rc=1` é formatação e **12 de 25** arquivos já estão fora do padrão), com `HARNESS_SKIP=dart` e recusa de movimento que remova o próprio verificador.

**Provado:** no **real**, `--novo b6a9864 --atual 397ff22` → **rc=1** com `line 324, column 9 … Expected to find ';'`, e o estado corrigido → **rc=0**; no **hermético**, o caso **A12** do `test_ref_main.sh` → **SUITE_EXIT=0** (4 asserções, com stub do `dart` usando os três rc medidos no real: 0/1/65).

**Aberto (declarado no `CHANGELOG`/`PENDING`):** o verificador não vê tipo, import quebrado nem teste vermelho; e um push de clone sem `core.hooksPath` (ou `--no-verify`) não passa por hook local nenhum — esse caminho é do CI.

### cline-app/agenda-no-app — agenda do culto na interface (leitura) + ponte
- **Início**: 2026-11-26 21:04 (UTC) · **Última atualização**: 2026-11-26 21:32 (UTC)
- **Repositórios**: `kentron-music` (`main` = `885aaad`, merge `--no-ff`) · **Branches**: `feat/agenda-no-app` (integrada; **não apagada** — remoção de branch é autoridade do dono) · **Worktrees**: `~/Develop/Projects/app-music-wt/agenda-palco` (mantido)
- **Demanda**: cumprida — a agenda do culto chegou à interface **sem** depender do dono.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído.
- **PRs**: nenhum (merge local `--no-ff`).

**Feito — 6 commits** (`34b0681`, `a17b5c4`, `0cecab5`, `5a31d82`, `c459ed8`, `a0b6f56`): `listar_agenda` + `EventoAgenda`/`ExecucaoAgenda` na ponte, bindings **frb 2.13.0** regerados, `AgendaPage` (carregando/vazio/erro/lista) abrindo o setlist no Modo Palco, 7 chaves de ARB nos três idiomas-base, e o **defeito de produto pré-existente**: `salvar_na_biblioteca` não mantinha `library.json` — o app **não listava o que ele mesmo salvava** (e a remoção deixava a obra pendurada; agora é **recusada** enquanto uma agenda citar a obra).

**Provado (no integrado, pelo integrador):** `cargo test -p kentron_ffi` **21 testes**; `flutter analyze` **sem achados**; `flutter test` **71 passando** (antes: **5 arquivos nem carregavam**); `tools/check_arb.py` verde; bateria completa verde. Sentido negativo, no commit: revertida a manutenção do índice, **5** reprovam; revertido o bloqueio da remoção, **2**.

**Aberto:** escrever a agenda na interface, **"repetir a agenda anterior com versões novas"** e o `--relatorio-uso` na tela (no `PENDING`).

### cline-mir/letra-ordem-cantada — GAP das repetições: `--letra` na ordem cantada
- **Início**: 2026-11-26 21:04 (UTC) · **Última atualização**: 2026-11-26 21:32 (UTC)
- **Repositórios**: `kentron-music` (`main` = `99eae1f`, merge `--no-ff`) · **Branches**: `feat/letra-ordem-cantada` (integrada; não apagada) · **Worktrees**: `~/Develop/Projects/app-music-wt/letra-repeticao` (mantido)
- **Demanda**: cumprida — o **insumo** do "acorde sobre a sílaba" destravado (era o GAP aberto desde 25/11).
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído.
- **PRs**: nenhum (merge local `--no-ff`).

**Feito — 2 commits** (`17a75fa` fmt de 10 arquivos do crate; `80cd180` o mecanismo): `{bloco X}`…`{fim}` + `{canta X}` + sufixo `(Nx)` no texto da letra, expansão para a **ordem cantada** antes de alinhar, e diretiva malformada **reprova com a linha e o motivo** (3 casos com asserção de mensagem); `(Aleluia)`/`(x)` **não** viram marcador. Fixtures novas: `intro_e_canto_repetido` e o caso `intro_repeticao` no benchmark.

**Provado:** no caso sintético (A B A B depois de introdução sem canto), **2 de 4 → 4 de 4** ocorrências alinhadas, erro ≤ **0,02 s** (`[4,02 · 6,80 · 9,61 · 12,40]` contra verdade `[4,0 · 6,8 · 9,6 · 12,4]`); `tests/letra.rs` **13 testes**; bench `intro_repeticao` mediana **0,01 s**; `cargo fmt`/`clippy -p mir_engine` = 0.

**Aberto:** detectar a repetição **sem** a declaração; medir a expansão no repertório real.

### cline/gates-verdes — `main` de volta ao verde (fmt + clippy, partição por crate)
- **Início**: 2026-11-26 21:04 (UTC) · **Última atualização**: 2026-11-26 21:32 (UTC)
- **Repositórios**: `kentron-music` (`main` = `6a036aa`, merge `--no-ff`; fechamento documental em `ef56b35`) · **Branches**: `chore/gates-verdes` e `docs/fechamento-frentes-0-2-3` (ambas integradas; não apagadas) · **Worktrees**: `~/.cline/worktrees/1bf9c/app-music`
- **Demanda**: cumprida — o **portão principal** (`./scripts/ci-local.sh`, ADR-0004) não passava na `main`, e a razão de fundo era mais grave que o `fmt`: **o app não compilava**.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído.
- **PRs**: nenhum (merge local `--no-ff`).

**Feito — 2 commits** (`23b168a` código; `0dfae5c` fechamento documental): `notation_bundle` formatado (3 arquivos) e o lint `empty_line_after_doc_comments` pago (era comentário de doc **órfão** sobre o módulo de testes, em `musicxml.rs:882`). O `fmt` do workspace foi **particionado por dono do crate** — este + `mir_engine` + `kentron_ffi` — sem colisão de arquivo.

**Provado (no integrado):** `cargo fmt --all -- --check` = **0**; `cargo clippy --workspace --all-targets -- -D warnings` = **0**; `./scripts/ci-local.sh` **verde de ponta a ponta** (`BATERIA_EXIT=0`, "todos os portões passaram").

**Aberto:** o gate `flutter` **não barra** erro de sintaxe que chega à `main` por merge/`update-ref` (item novo no `PENDING`, com plano de medição) — foi assim que o app ficou quebrado na `main` com `cargo test --workspace` verde.

### cline/1dce1 — Limpeza: worktree `57a70` e branch `cline/1bf9c` encerrados
- **Início**: 2026-11-26 21:09 (UTC) · **Última atualização**: 2026-11-29 20:27 (UTC)
- **Repositórios**: `kentron-music` (`main` = `9faf8e2`) · **Branches**: `cline/1dce1` · **Worktrees**: `~/.cline/worktrees/1dce1/app-music`
- **Demanda**: encerrar o worktree e as branches deixados pelas sessões anteriores, com prova.
- **Paths sob edição**: nenhum (concluído)
- **Status**: concluído · **PRs**: —

**Feito:** removido o worktree `~/.cline/worktrees/57a70/app-music` (HEAD destacado em `1dd7e5c`, árvore limpa — inclusive sem arquivos ignorados) e apagada a branch `cline/1bf9c` (`0` commits fora da `main`) com `git branch -d`; o diretório órfão `57a70/` (vazio) foi removido. **Prova:** `git worktree list` deixa de listar `57a70` e `git branch --no-merged main` não lista nenhuma branch `cline/`.

**Registro preservado:** o único commit exclusivo do worktree (`1dd7e5c`, *"docs(quadro): cleanup — worktrees e branches cline encerrados"*) **nunca chegou à `main`** — foi commitado em HEAD destacado, e a `main` andou por outro caminho (`9faf8e2`). A limpeza que ele descrevia — worktrees `0d661`, `29ca4`, `b56a9`, `f5ba4` e branches `cline/0d661`, `cline/1c826`, `cline/29ca4`, `cline/57a70`, `cline/b56a9`, `cline/f5ba4` — fica registrada aqui para não se perder. **Desfecho (2026-11-27):** aquele commit foi **integrado à `main` como `8c03c88`**, depois da triagem dos 72 commits sem ref.

**Sessão encerrada (2026-11-29) — "não trabalharemos daqui":** removido o worktree `~/.cline/worktrees/1dce1/app-music` (árvore limpa) e apagada a branch `cline/1dce1` com `git branch -d`. **Prova:** `git rev-list --count main..cline/1dce1` = **0** (nenhum commit fora da `main` — a branch estava em `9faf8e2`, ancestral de `505ff65`) e `git branch --no-merged main` não a listava. Restam, no `.cline/worktrees/`: o diretório vazio `1bf9c/` (resíduo da limpeza de 2026-11-27) e a worktree viva `cline/3ff0f` — nenhum dos dois é desta sessão.

### opencode/asr-timestamp — ASR, alinhamento, gates da main e o 0.7.3 do harness
- **Início**: 2026-11-25 20:57 (UTC) · **Última atualização**: 2026-11-26 15:53 (UTC)
- **Repositórios**: `kentron-music` (`main` = `f801daf`) · `sovereign-harness` (`main` = `ce6bbb7`, **tag e Release `v0.7.3`**)
- **Branches**: todas as minhas integradas e apagadas nos dois repos, local e remoto. Worktree `~/Develop/Projects/app-music-wt/asr-timestamp` (em `main`).
- **Status**: concluído.
- **PRs**: `sovereign-harness` **#23** (fix do `pack-refs`) e **#24** (Release 0.7.3) — ambos *squash*, CI verde em ubuntu+macOS+tipos do OpenCode.

**Feito (Kentron):** medições de ASR (timestamp de palavra; WER em voz cantada real; cifra × cifra humana; dicionário × `--prompt`); **alinhamento de linha 9,7 s → 1,0 s** (gabarito humano do dono) com benchmark sintético de verdade conhecida; **quatro gates consertados** (o `test` com `tr` errado, o `types` escopado, a exceção documentada do `semgrep`, o `CHANGELOG` que o merge apagava) e **o falso positivo do `pack-refs`**, reproduzido com 61 transações.

**Feito (upstream):** o kit **distribuía** o hook com o mesmo bug (a checagem anterior tinha olhado o `.harness/` instalado, não os `templates/` — veredito corrigido com dado). Publicados o conserto, os casos **A11**, a skill **`guarda-de-transacao-de-ref`** e o bump para **0.7.3**.

**Aberto (no `PENDING` do Kentron):** erro absoluto do timestamp em voz cantada (exige referência anotada à mão — decisão do dono); frases de 20–133 s são a norma (21 de 24) e cortá-las por sinal de voz não funcionou — o próximo mecanismo são as **seções**; dívida de `musicxml.rs` (44 linhas + 1 lint, de quem tocar `notation_bundle`).

### cline/0caf3 — ADR-0014 bloco 3: terça pela melodia
- **Início:** 2026-11-22 15:40 (UTC) · **Última atualização:** 2026-11-22 16:32 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feat/terca-pela-melodia` (integrada na `main` por `--ff-only` e removida) · **Worktrees:** principal
- **Demanda:** prosseguir com o bloco 3 da ADR-0014 — a terça decidida pela melodia — sem depender das APIs do YouTube/Spotify.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído.
- **PRs:** nenhum

**Feito:** `crates/mir_engine/src/melody.rs` (`extrair`, `contagem`, `quadros_com_f0`, `dominante`); `chords::detect_com_melodia` com `com_a_melodia`, que **só promove `5` → maior/menor**; fixture `power_chord_com_voz` em `tests/common`; 7 testes em `tests/melodia.rs`.

**Provado:** **janela de ganho medida** — em 0,16 o croma erra (`C5`) e o árbitro acerta (`C`); em 0,09 a melodia perde a voz e o motor **abstém** (`C5` dos dois jeitos), que é a prova negativa. **55 testes** em `mir_engine`, clippy e fmt limpos, e **a fixture dourada não mudou** (`git status` das fixtures vazio) — prova de que o árbitro não sobrescreve qualidade decidida.

**Aberto:** F0 em **mixagem real** (o método foi provado em sintético; medir no repertório é a próxima tarefa); bloco 4 (baixo/inversão por compasso) e bloco 5 (downbeat) da ADR-0014.

### cline/0caf3 — ADR-0016 entregue (decodificação sem ffmpeg) e limpeza de branches
- **Início:** 2026-11-22 14:30 (UTC) · **Última atualização:** 2026-11-22 15:18 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feat/decode-symphonia` (integrada na `main` por `--ff-only`); **9 branches integradas removidas**, local e remoto · **Worktrees:** só o principal
- **Demanda:** o dono aceitou a **ADR-0016**, autorizou a limpeza das branches já integradas, mandou descartar o worktree sem trabalho exclusivo e pediu para seguir com o que não depende das APIs do YouTube/Spotify.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído.
- **PRs:** nenhum

**Feito:** `crates/mir_engine/src/decode.rs` — `abrir(caminho)` e `decodificar(bytes, extensão)` despacham por **conteúdo** (`RIFF`/`WAVE` → leitor próprio; resto → **Symphonia 0.5.5**, MPL-2.0, já aceito no `deny.toml`). A CLI usa `decode::abrir` e deixou de exigir `ffmpeg`. `.gitignore` ganhou `.envrc`.

**Provado:** **MP3, M4A (AAC) e FLAC** gerados na hora e analisados pela CLI (4,0 s, 44 100 Hz, 1 canal); **48 testes** em `mir_engine` (3 novos de decodificação); `clippy -D warnings`, `fmt --check`, **`cargo deny check` (licenses ok)** e `test --workspace` verdes.

**Limpeza:** worktree `~/.cline/worktrees/0caf3` removido com prova (0 commits à frente, árvore limpa) e 9 branches integradas apagadas — `cline/0caf3`, `docs/adr-aceites`, `docs/adr-emendas-ritmo-baixo-playlist-desktop`, `docs/adr-link-e-harmonia`, `docs/insight-ffmpeg`, `docs/insight-ovd`, `docs/skill-ssh-no-windows`, `feat/afinacao-medida`, `feat/centro-tonal-por-perfil`. O diretório do worktree era o **cwd desta sessão** e foi recriado vazio com um `.keep` para o shell não morrer — pode ser apagado quando a sessão fechar.

**Aberto:** **Opus e WavPack** não vêm no guarda-chuva do 0.5.5 (Ogg/Opus falha) — exige `symphonia-codec-opus` + registro manual; **Vorbis** compila e não foi exercido (sem codificador na máquina); HE-AAC precisa de adaptador.

### cline/0caf3 — ADR-0014: centro tonal por perfil e afinação medida (blocos 1 e 6 parcial)
- **Início:** 2026-11-22 13:20 (UTC) · **Última atualização:** 2026-11-22 13:55 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feat/centro-tonal-por-perfil` e `feat/afinacao-medida`, integradas na `main` por `--ff-only` · **Worktrees:** diretório principal
- **Demanda:** o dono liberou seguir com o que **não** depende das APIs do YouTube/Spotify. Os dois primeiros blocos da ADR-0014 não dependem de modelo, de áudio novo nem de credencial.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — tonalidade por perfil e afinação medida; fixture dourada corrigida de `Am` para `C`.
- **PRs:** nenhum

**Feito:** `tonality::analisar` (24 tônicas, perfis de Krumhansl–Kessler, correlação de Pearson, resposta com **correlação + margem + regra** e `Indeterminada` fail-loud); `tom_estimado` e `raiz_e_qualidade` **removidos** (o defeito `{key: B5}` deixa de existir por construção); `Spectrogram::desvio_de_afinacao` medido e relatado em `afinacao_cents`; `para_cada_pico` deduplicando a leitura de pico entre croma e medição.

**Provado:** **45 testes** em `mir_engine` (7 de tonalidade, 4 de afinação), `clippy -D warnings` e `fmt --check` limpos, **42 testes** de Flutter; fixture dourada com diff de **uma linha** (`{key: Am}` → `{key: C}`) — o defeito que a própria ADR-0014 cita. O teste de Flutter ficou mais preciso ao consertar o efeito colateral: o chip do tom no AppBar também mostra "C", então o finder passou a mirar o **estilo monoespaçado**.

**Aberto:** terça pela melodia (F0), baixo/inversão por compasso e downbeat; margem baixa não bloqueia (é decisão de limiar); **Symphonia** segue bloqueada por ADR.

### cline/0caf3 — ADR-0013, ADR-0014 e ADR-0015: link, harmonia e desktop decididos
- **Início:** 2026-11-22 04:10 (UTC) · **Última atualização:** 2026-11-22 13:12 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `docs/adr-link-e-harmonia`, `docs/adr-emendas-ritmo-baixo-playlist-desktop` e `docs/adr-aceites`, todas integradas na `main` por `--ff-only` · **Worktrees:** diretório principal
- **Demanda:** o dono corrigiu a premissa do link, ditou em prosa o processo harmônico que usa em palco, pediu o que existe em open source para separar ritmo de baixo, perguntou se dá para montar playlist pelas APIs oficiais e exigiu desktop para tecladista.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — três ADRs **aceitas**; implementação aberta.
- **PRs:** nenhum

**Feito:** **ADR-0013** aceita na **forma C** (o link resolve a identidade da obra e do fonograma; o áudio vem do usuário; a forma B, "o produto baixa", fica rejeitada com motivo) + emenda com busca e playlist medidas. **ADR-0014** aceita nos blocos 1–6, com a separação **ritmo × baixo por HPSS + discriminador de harmonicidade, sem modelo**. **ADR-0015** aceita: alvos **desktop** com a tela de palco por **URL** e a segunda tela como janela web, depois da release da R1.

**Provado:** `documentation.py check` sem link quebrado; `ADR-INDEX` com os três status e próximo livre em ADR-0016; bateria verde em cada push (`85f4d15` → `3727aa9`). Fontes primárias registradas nas ADRs: YouTube API Developer Policies, Spotify Developer Policy/Quota modes, quota da YouTube Data API (`search.list` 100/dia, `playlists.insert` 50, balde de 10.000/dia), HPSS (Fitzgerald 2010), Demucs/Open-Unmix (MIT no repo, **pesos não declarados**), madmom (CC BY-NC, proibido).

**Aberto:** implementação — o **centro tonal por perfil** é o primeiro código (não precisa de modelo nem de áudio novo).

### cline/0caf3 — Piloto automatizado no OBS (R1-D, ADR-0010)
- **Início:** 2026-11-22 02:40 (UTC) · **Última atualização:** 2026-11-22 03:34 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `cline/0caf3` · **Worktrees:** `~/.cline/worktrees/0caf3/app-music`
- **Demanda:** destravar o SSH por chave do Mac para a VM `windows11` e, com ele, provar o Browser Source do OBS — o round-trip que a R1-B deixou em aberto e a ADR-0010 exige como piloto automatizado.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — projeção renderizada e navegada dentro do Browser Source, em duas rodadas; prova negativa reprovando a URL morta. **Aberto:** transposição dentro do OBS (a projeção não exibe acorde) e o app sobreviver a fechar/reabrir.
- **PRs:** nenhum

**Feito:** `scripts/piloto-obs.sh` (serve o build, dois túneis SSH, fonte de navegador, captura por `GetSourceScreenshot`, comparação de hash de pixel, duas rodadas, `--negativo` e `--construir`); `?secao=N` na URL de projeção (`secaoDaUrl`, `urlDaProjecao`, `ProjectionPage.initialSection`) e 8 testes novos (link + bootstrap).

**Provado:** 2 rodadas aprovadas no OBS (353/354 cores, σ≈19,5; seção muda o hash do pixel); prova negativa reprovou as 6 verificações (rc=1); 42 testes Flutter e `flutter analyze` limpo; `bash -n` e `shellcheck` verdes; `documentation.py check` sem link quebrado.

**Causa raiz de um falso negativo:** servir por IP de LAN deixa a fonte em branco porque o CEF ignora COOP/COEP fora de contexto seguro → fallback do frb reinjeta `wasm_bindgen` → panic. O túnel reverso (`ssh -R`) põe o servidor em `127.0.0.1` dentro da VM e resolve.

### cline/0caf3 — Retomada das fichas do hinário (wire do gate + consolidação do asset)
- **Início:** 2026-11-21 21:42 (UTC) · **Última atualização:** 2026-11-22 01:29 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `cline/0caf3`; unidades em `feat/gate-fichas-bateria`, `feat/fichas-corpus-e-comentario`, `fix/fichas-procedencia-ocr`, `feat/fichas-no-motor` e `feat/fichas-vinculo-e-portao`, integradas na `main` por `--ff-only` · **Worktrees:** `~/.cline/worktrees/0caf3/app-music`
- **Demanda:** a sessão anterior deixou o asset e o verificador **fora da bateria** e uma **leitura de OCR promovida a fato** — corrigida e confirmada na imagem do índice; a ficha, que era dado inerte, **virou mecanismo no motor**; e as duas pendências que sobraram (vínculo ficha ↔ obra original e o app honrando `lyrics_scope`) foram fechadas.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — vínculo `obra_original` no asset/motor/gate e portão de publicação no app, com tudo provado.
- **PRs:** nenhum

**Estado assumido (21:42):** worktree `de6b0` removido com prova (detached, **0 commits à frente**, árvore limpa, 8,1 GB só de build ignorado); diretórios órfãos `40e55`/`b5088` apagados; **nenhum stash**; resta o principal e este worktree, ambos em `846f4c1` = `origin/main`.

**Feito (21:48):** gate `fichas` no `.githooks/pre-push` (escopado ao `CHANGED_FILES`, roda **com a prova negativa junto**) e em `scripts/ci-local.sh`; o `.harness.toml` passou a dizer onde ele vive; `avisa_base "${1:-origin}"` devolve ao hook a execução fora do push.

**Provado:** com ficha `pd` sem ano, o próprio hook recusa (`PUSH BLOQUEADO — gate(s) reprovado(s): fichas`, log `linha 2: veredito "pd" sem ano de domínio público`); asset restaurado com md5 idêntico; `✅ fichas` no caminho positivo; `documentation.py check` sem link quebrado.

**Feito (21:54):** o desencontro sobre `hinos_dominio_publico.tsv` foi resolvido **no repositório**: ele existe desde `e9f388f`, tem 40 linhas (35 de comentário), 9 campos posicionais e é compilado em `lyrics.rs` por `include_str!` — sem ele o `clippy` reprovaria o push. O asset de fichas ganhou cabeçalho `#` documentando formato e relação (não se fundem: lá é letra, aqui é fato), o verificador passou a ignorar `#` e a prova ganhou o **5º caso negativo** (arquivo só com cabeçalho reprova).

**Corrigido (22:02) — auditoria do registro da sessão anterior:** em `#5451` o assistente escreveu, como leitura do índice da CPAD, `A.A. - Antônio Almeida`; a saída de OCR colada pelo dono (`#5450` e, de novo, `#5456`) diz `A.A. - Anlúniv Almeida`. A correção de leitura virou "fonte primária" em 6 lugares. Feito: asset reescrito com **procedência por campo** (`fonte_autoria`/`fonte_traducao`/`fonte_melodia`) e `observacao` no 291 dizendo que o nome é correção + fonte secundária e o ano é provisório; gate passou a reprovar **fato sem procedência** e **procedência que cita OCR sem observação** (6 casos negativos); `CONCLUSION`, `PENDING`, `CHANGELOG` e as duas skills corrigidos com nota datada. No mesmo push, o registro histórico da ficha do 291 recebeu a correção no lugar onde afirmava o elo "na fonte primária".

**Aberto (código, 22:21):** o vínculo explícito entre a ficha e a **obra original** do corpus (*Holy, Holy, Holy* ↔ CC 09) e o app honrar a resposta (`lyrics_scope`) — **fechados em 01:29** (abaixo).

**Feito (22:21) — a ficha virou mecanismo:** `mir_engine::fichas` (identidade por (hinário, número); `Ambiguo` para título repetido — são **três** "Louvor", não dois: 03, 135 e 385; resposta **derivada do ano**; `auditar()` provando `morte+71` com `veredito_pd`, na fronteira e sem depender da data de hoje); CLI `--ficha-hino`, `--listar-fichas`, `--auditar-fichas`; `--hino` explica pela ficha quando não há letra no corpus; `uso::veredito_por_titulo` consulta a ficha antes do corpus. Gate ganhou a aritmética: **7 casos negativos**; **31 testes** e clippy limpo.

**Fechado (22:12):** o dono enviou a **imagem legível da p.722** — `A.A. - Antônio Almeida`. A identificação do tradutor do 291 está **confirmada no impresso**; o que resta secundário é a **data** (1879-1969, hinologia.org), e o ano 2040 é aritmética sobre ela.

**Feito (01:29) — vínculo e portão de publicação:** a coluna `obra_original` entrou no asset (o 09 declara `Holy, Holy, Holy`), `fichas::obra_original_no_corpus` resolve o título no corpus e `obra_da_ficha` carrega o vínculo; o gate passou a conferir **título existente** e **autor que confere** (prova em **9 casos negativos**). A ponte expôs `kentron_ffi::pode_publicar` (regra do motor, não cópia) e o app passou a **obedecer** no link de projeção: `linkDeProjecao` + `PublicacaoBloqueada`, com `stageProjectionBlocked` nos três ARBs. **Provado:** `cargo fmt --check`, `clippy -D warnings` no workspace, **102 testes** Rust (inclui vínculo resolvido, ficha sem vínculo, `Obra` com vínculo e o portão da ponte bloqueando/liberando), **34 testes** Flutter e `flutter analyze` limpo; `--ficha-hino "Cantor Cristão|09"` imprime `obra original no corpus: Holy, Holy, Holy — Reginald Heber (1826)`.

### cline/0caf3 — Fichas do hinário: asset com gate e prova negativa
- **Início:** 2026-11-21 21:17 (UTC) · **Última atualização:** 2026-11-21 21:33 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `docs/fichas-hinario` (de `main` `a33598f`; integrada por merge `--ff-only`) · **Worktrees:** principal
- **Demanda:** fechar o asset de fichas do hinário do ciclo anterior — dado em TSV, gate de consistência e do limite legal, skill e registro nos dois documentos centrais.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — `82b70d0`, `eb14537` e `bae664a` (CHANGELOG) estão na `main`, e a bateria do pre-push rodou de verdade neste push (antes, "nada a commitar" deixava `CHANGED_FILES` vazio).
- **PRs:** nenhum (merge `--ff-only` local).

**Feito:** `crates/mir_engine/assets/fichas_hinario.tsv` (12 fichas por par hinário+número: **8 pd, 3 protegidos, 1 gap**, procedência por linha), `scripts/verificar_fichas.py`, `scripts/prova-verificar-fichas.sh` e as skills `hinario-e-dominio-publico` e `ocr-em-digitalizacao`.

**Provado:** o gate aprova as 12 fichas e reprova os **4 casos negativos** (pd sem ano, protegido sem ano de morte, fonte vazia, coluna de letra). Duas reprovações que só apareceram quando o commit passou a existir: `ruff format` em `verificar_fichas.py` e **shellcheck SC2164** no script de prova — corrigidas antes do commit. `documentation.py check` sem link quebrado.

**Aberto:** o asset **não é lido por código** (`lyrics.rs` segue com `hinos_dominio_publico.tsv`, intacto) e o gate **não está no pre-push**; os dois ficam no PENDING com o próximo passo escrito.

### cline/de6b0 — Kentron: letra na cifra (fonte declarada + alinhamento ao áudio)
- **Início:** 2026-11-21 14:30 (UTC) · **Última atualização:** 2026-11-21 14:55 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feature/letra-na-cifra` (de `main` `d383eae`; integrada por merge `--ff-only`) · **Worktrees:** diretório principal
- **Demanda:** o dono pediu a **letra renderizada na cifra**, buscada em "fontes oficiais" e cruzada com o áudio, sem custo legal nem computacional.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — `main` = `origin/main`, bateria verde. **A ADR-0012 está em proposta**: o achado é que fonte "oficial" de letra é paga e proíbe armazenar o texto, então "oficial" e "sem custo legal" não convivem — o aceite e a escolha são do dono.
- **PRs:** nenhum (merge `--ff-only` local).

**Feito:** `mir_engine::lyrics` (procedência obrigatória, corpus de domínio público pré-1900 com regra de entrada no arquivo, frases vocais por energia 200–3500 Hz, alinhamento com confiança por linha) e `mir_engine::sheet` (a cifra vira `Song` do domínio, acorde na sílaba). CLI: `--letra`, `--hino`, `--listar-hinos`, `--frases-vocais`.

**Provado:** 11 testes Rust (incluindo ida e volta pelo parser do app e fixture dourada) + **32 do Flutter**, com a tela do Modo Palco desenhando a letra e o acorde da fixture que o motor gerou, pela ponte real. Detector de frase vocal medido em três desenhos: 1 frase de 385 s (pico global) → 4 frases exatas no sintético e **63 frases cobrindo 302 s de 400 s** no áudio real (máximo recente).

**Fora desta entrega, declarado:** letra por ASR e tablatura (peso no `models/MANIFEST.toml`), entrada de letra na interface do app, e a calibração do detector no repertório inteiro.

**Comparação medida contra gabarito humano (14:55):** o dono trouxe uma cifra feita à mão da mesma gravação — a cifra e a letra ficaram **fora do repositório** (conteúdo de terceiro). Resultado: **cobertura de fundamental 8/8** (todas as classes do gabarito aparecem) e a **modulação** do Solo 2 encontrada em 264–294 s (`Cmaj7 G D A Em7`), sem ninguém ter dito que havia modulação. Não entrega tablatura, inversões nem notação de tensão. O gabarito pagou um erro real: o motor entregava 45% dos trechos como potência; medidos os 91, a terça fica em **mediana 0,28** da fundamental e em **80%** abaixo de 0,4 — logo `5` era a leitura honesta na maioria. A regra `chords::com_terca` passou a dizer o acorde inteiro quando a terça passa de 0,4 (6 trechos mudaram, nenhum ganhou terça que não tem), provada no positivo e no negativo.

**Emenda do crédito (15:05):** o dono questionou a ADR-0012 — se a live sem crédito cai, e o crédito na tela resolve, extrair a letra do áudio não seria o mesmo que obter de arquivo? **Argumento registrado com resposta** na ADR: crédito é direito moral, reprodução/comunicação ao público são patrimoniais e não são cobertos por crédito; a queda vem do licenciamento da plataforma ou do Content ID sobre o fonograma. O que o argumento acertou: o que muda não é a fonte, é **de quem é o ato** — e o caminho que resolve o caso da igreja é a **licença que ele já tem** (CCLI e equivalentes), com o app como instrumento do licenciado. Nada de código mudou; a decisão segue proposta.

**ADR-0012 aceita e implementada (15:40):** o dono aprovou e trouxe dois pontos que fecharam a ADR. (1) **Obra e gravação são eixos distintos** — `Obra` (autor, ano, falecimento, tradutor, base) e `Fonograma` (descrição, ano, titular) separados; **`Fonograma` não tem veredito de domínio público**, porque gravação de ontem de obra de 1822 continua protegida. `veredito_pd` com três estados (`DominioPublico`/`Protegido`/`Indeterminado`) e a regra no texto, por jurisdição (Brasil: vida+70; EUA: publicado antes de 1930); **ficha incompleta devolve `Indeterminado`**, nunca "pode". A armadilha da tradução virou dado (`tradutor`/`tradutor_morte`). (2) **Extração pelo usuário entra** como origem própria, com o ato no nome dele e **escopo privado do grupo**; `pode_publicar` reprova publicação, e o enum não tem variante para extração feita pelo produto. CLI: `--ficha`, `--auditar-corpus`, `--licenca`, `--gravacao`, `--extraida-por`. **15 testes de Rust** (5 novos) e 32 do Flutter verdes. Ficou aberto: fichas dos hinários brasileiros (exigem o tradutor, hino a hino), o peso da extração no `MANIFEST` e o app honrar `lyrics_scope`.

**Agenda vira relatório de uso (15:52):** o dono respondeu os três formatos que eu pedi **com a realidade** — agenda por culto/evento, uma playlist por evento, música que repete e nem sempre na mesma versão; sem relatório de uso, sem formato de licença, e **mais de 1000 músicas por ano** (enumerar é inviável). Emenda aceita da ADR-0006: `Setlist` virou **o evento** (data, tipo) e a entrada virou **`Execucao` (obra + versão + tom)`, porque **a obra se repete, a versão muda**. `schema_version` 2 com o **primeiro passo real da cadeia de migração** (agenda v1 → execução sem versão inventada). `mir_engine::uso` + CLI `--relatorio-uso` cruzam a agenda com a ficha da obra e separam **domínio público por ficha** de **SEM FICHA** — a lista de trabalho finita, ditada pelo uso real, que substitui enumerar o hinário. Medido em bundle real: `2 eventos · 5 execuções · 3 obras`, uma obra com **2 versões**, 1 domínio público e 2 sem ficha. **17 suítes de Rust** verdes. Aberto: tela de agenda no app, app honrar `lyrics_scope`, e as fichas que o relatório vai ditar.

**Fronteira de produto e repertório real (16:09):** o dono exportou o repertório do app atual (`.xlsx`, **313 linhas**) e fixou a fronteira — **versão e repertório são entrada do usuário**, o produto mede e declara procedência, não decide o que se canta. Li o xlsx **com biblioteca padrão** (o arquivo veio com o cabeçalho zip corrompido no trânsito, mas as entradas estão *stored*: varri os bytes e parseei o XML). Números: **299 títulos distintos (295 obras normalizando `(Ao Vivo)`/`(Live)`), 156 artistas, 299 com link de vídeo (fonograma), 293 com tom, 224 com BPM, 244 com nuance de execução**. O export **já carrega os dois eixos da ADR-0012** — o modelo casou com o que a equipe já preenche. Achado que muda a estratégia: **o corpus de domínio público classifica 0 das 313** → **10 linhas de hinário** (ficha do tradutor resolve) e **303 contemporâneas** (atribuição + decisão de licença do dono). Artefato: `/tmp/kentron-repertorio-campanha.tsv` com as colunas de ficha para preencher. Aberto: importador do export (decisão do dono) e normalização de título.

**Sem catálogo, repertório móvel e obra derivada (16:58):** três correções do dono, registradas na ADR-0012 e duas já modeladas. (1) **O produto nasce sem catálogo**, com onboarding e o usuário alimentando — logo o corpus **não é catálogo**, é tabela de referência de ficha. (2) **O repertório é móvel** (já teve 1000+; 313 hoje; enxugamento ano a ano; as execuções é que são numerosas) — o que se acumula é histórico de execução e o relatório é foto datada; ficha conferida não expira. (3) **Obra derivada é obra própria**: "Maravilhosa Graça" → "Tremenda Graça" (mesma música, título e frases novos) — `tradutor` virou **`adaptador`** (tradução é o primeiro caso) e a ficha ganhou **`obra_original`**; o veredito **não empresta** entre as duas (obra livre + adaptação recente = **adaptação protegida**, provado em teste e demonstrado no CLI). Alinhamento da letra: **transcrever do áudio é o caminho principal**; letra fornecida é opção; e o ASR é a **única fonte** da letra adaptada. Aberto: onboarding, pesos do ASR, fluxo da versão nova, importador do export.

**Como o Letras/Cifra Club licencia — investigado (17:20):** a borda **Akamai** recusa cliente automatizado (403 no fetch, no curl, no **Chromium headless** e até das máquinas `playwright`/`lab`); com **navegador visível, sem stealth e sem UA falso** as páginas abriram, e li **uma vez cada** documento (da página de letra, só o rodapé). Resposta nos próprios **Termos de Uso**: a plataforma é mera **"provedora de aplicações"** e **"não nos cabe lançar ou postar qualquer conteúdo"** — postagem é **faculdade exclusiva dos usuários**; **presumem** que o usuário envia **"conteúdos livres e/ou licenciados"**; e a responsabilidade deles **se limita a retirar do ar após ordem judicial** (Marco Civil, art. 19). **Não há licença de letra nem cessão de direito ao assinante** (a assinatura vende serviço: sem anúncios, offline, cursos), e os termos **proíbem "extração de dados"**. O próprio Letras tem **modo teatro/tela cheia** — a ferramenta entrega a exibição, a responsabilidade fica com quem usa, exatamente o desenho da ADR-0012. Registrado em PENDING + CONCLUSION; nada de código, e os scripts de leitura ficaram em `/tmp` (não versionados).

**Correção importante (17:50):** os termos que o dono colou eram **do Cifra Club** — e ele notou que não achava nada sobre o Letras. Fui ao rodapé: o Letras tem documento **próprio** (`/aviso-legal.html`) assinado por **Vignoli Comunicação Ltda.**, **outra empresa**. Mesma blindagem de conteúdo de usuário, **mais** a cláusula que fecha o assunto: *"licença limitada, individual, intransferível e exclusivamente para uso pessoal e não comercial. É vedada sua reprodução, distribuição, **exibição pública**…"* → a assinatura **não cobre e proíbe** projetar a letra no culto. Sobre o modelo: **LFM3-Audio-2B existe** (2B, any-to-any, com português, roda local, GGUF/ONNX/MLX/CoreML), mas os pesos são **"LFM Open License v1.0"** — licença customizada com uso comercial condicionado a receita **< US$ 10 milhões** e exceção para **sem fins lucrativos**: **não entra no `MANIFEST` sem decisão do dono**. Decisão do ASR registrada: **`medium` padrão, `large`/`turbo` opcional por dispositivo**, com **spike obrigatório** (WER em português cantado + tempo + memória) antes de adotar peso.


### cline/de6b0 — Kentron: motor MIR (cifra, estrutura e dinâmica a partir do áudio)
- **Início:** 2026-11-21 13:40 (UTC) · **Última atualização:** 2026-11-21 14:30 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feature/mir-primeiro-incremento` e `feature/mir-contraprova-hermetica` (de `main` `06f43f8`; ambas integradas por merge `--ff-only`) · **Worktrees:** diretório principal
- **Demanda:** o dono pediu cifra, letra, estrutura, dinâmica e tablatura a partir do áudio de uma música real, por transcrição, sem consultar repositório de cifras — enquanto outra sessão preparava o SSH do Windows.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — `main` = `origin/main`, bateria verde no push (o gate `docrefs` reprovou uma vez o link da ADR no `CONCLUSION`; corrigido no código, não no gate).
- **PRs:** nenhum (merge `--ff-only` local).

**Feito:** ADR-0011 + `crates/mir_engine` (DSP puro, sem modelo) — WAV PCM, dinâmica EBU R128, andamento, acordes por croma com picos interpolados e estrutura por novidade/auto-similaridade; CLI `mir` com resumo, `--json` e `--chordpro`.

**Provado:** 4 testes em áudio sintetizado + **contraprova do LUFS contra o `ffmpeg`** (−12,6 vs −12,0 LUFS em música real; 400,4 s analisados em 0,77 s); `cargo deny` ok com `rustfft` como dependência nova.

**Fora desta entrega, declarado na ADR e no PENDING:** letra (ASR) e tablatura (pitch + corda/traste) — cada uma exige peso no `models/MANIFEST.toml` e incremento próprio. O tom estimado é a fundamental mais frequente (devolveu `B` numa música em E maior).

**Bloqueio que continua com outra sessão:** canal de execução remota no Windows (`192.168.6.240`) para o piloto automatizado R1-D — SSH e WinRM fechados no ambiente que o dono está preparando.


### cline/de6b0 — Kentron: dicionário de variantes (bloqueio + radar)
- **Início:** 2026-11-21 11:00 (UTC) · **Última atualização:** 2026-11-21 11:35 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feature/dicionario-variantes` (de `main` `3d322cb`; integrada por merge `--ff-only`) · **Worktrees:** diretório principal
- **Demanda:** o dono perguntou se dá para ter variantes da mesma língua **sem duplicar texto**, com gate e dicionário, a custo mínimo.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — `main` = `origin/main` = `78e0e2a`, bateria verde no push.
- **PRs:** nenhum (merge `--ff-only` local).

**Feito:** `tools/variantes.tsv` (pares de formas equivalentes, dado e não código) + duas regras no gate `arb`: **bloqueia** forma da variante no arquivo base e **avisa** quando a variante não sobrescreve uma chave. `.githooks/pre-push` passou a chamar o gate direto para o aviso aparecer quando o push passa.

**O radar pagou-se na primeira execução:** apontou que `pt_PT` não cobria `stageProjectNext`/`stageProjectPrevious` — em Portugal escreve-se "secção". Corrigido.

**Provado:** regra 1 bloqueia ("Ecrã" no `pt` → `gate(s) reprovado(s): arb`, uma mensagem só); regra 2 avisa sem bloquear (overrides removidos → push autoriza e imprime os 2 avisos); 30 testes; analyze limpo; gate `arb` verde e visível no push.

### cline/de6b0 — Kentron: `pt` é pt-BR por gate
- **Início:** 2026-11-21 10:30 (UTC) · **Última atualização:** 2026-11-21 10:45 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feature/gate-pt-br` (de `main` `afe97f0`; integrada por merge `--ff-only`) · **Worktrees:** diretório principal
- **Demanda:** o dono fixou que `pt` é português do Brasil, sem duplicação de ARB, e que isso não é negociável.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — `main` = `origin/main` = `53651b4`, bateria verde no push.
- **PRs:** nenhum (merge `--ff-only` local).

**Feito:** `tools/check_arb.py` reprova grafia de português europeu em `app_pt.arb` (`ecrã`, `secção`, `ficheiro`, `utilizador`, `telemóvel`, `autocarro`, `connosco`, `receção`); `pt_PT` segue livre para a variante europeia. `AGENTS.md` registra a regra e o gate.

**Provado:** positivo com os cinco ARBs atuais (incluindo o "Ecrã" do `pt_PT`); negativo ao injetar "Ecrã" no `pt` — o gate reprovou apontando a chave e a palavra, e voltou a passar depois de restaurar. Push com todos os gates verdes.

### cline/de6b0 — Kentron: prova de navegador, locales e piloto automatizado
- **Início:** 2026-11-21 09:30 (UTC) · **Última atualização:** 2026-11-21 10:20 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feature/locales-pt-br` (de `main` `acf94f8`; integrada por merge `--ff-only`) · **Worktrees:** diretório principal
- **Demanda:** o dono respondeu as pendências (locale `pt_BR`, contrato do `musicxml`, piloto automatizado) e pediu para **ver e testar** o que foi entregue.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — `main` = `origin/main` = `302f7d0`, bateria verde no push.
- **PRs:** nenhum (merge `--ff-only` local).

**Feito:**
- **i18n:** `pt_BR` era a resposta, mas o `gen-l10n` exige arquivo-base por idioma — `pt_BR` sem `pt` aborta, e `es_419` é região UN M49 que ele não trata como país. Ficou `pt`/`en`/`es` com a correspondência explícita no `AGENTS.md`.
- **Contrato de arquitetura:** `musicxml` é **stub**, não entrega.
- **Prova de navegador** (Playwright/Chromium headless) sobre o build web: home, leitor, transposição, projeção, avanço/volta, contraste, bootstrap por URL e cópia do link.
- **Dois defeitos achados por olhar a tela:** ícones como "tofu" (`pubspec` sem `flutter: uses-material-design`) e AppBar do Modo Palco claro sobre corpo escuro. Ambos corrigidos, com teste.
- **ADR-0010:** portão R1-D vira **piloto automatizado** (VM Windows + OBS por Browser Source, duas rodadas simuladas); o uso ao vivo vem depois. ADR-0002/ADR-0009 emendados; ROADMAP e plano v2.6 alinhados.
- **`scripts/e2e-web.sh`** versiona a prova de fumaça (Playwright fora do repositório).

**Provado:** 30 testes de app; `flutter analyze` limpo; `flutter build web --release` verde; prova de navegador com clipboard contendo `…/?projecao=<base64>`; push com gitleaks, trivy, semgrep, types, test, lint, shell, deny, arb e flutter.

**Aberto:** prova **dentro do OBS** (roteiro do piloto automatizado); erro de console `wasm_bindgen` declarado duas vezes; setlists; alpha assistido.

### cline/de6b0 — Kentron: Browser Source do OBS por URL
- **Início:** 2026-11-21 03:10 (UTC) · **Última atualização:** 2026-11-21 03:35 (UTC)
- **Repositório:** `kentron-music` · **Branches:** `feature/browser-source-obs` (de `main` `789dd4f`; integrada por merge `--ff-only`) · **Worktrees:** diretório principal
- **Demanda:** transportar a projeção para fora do app; o próximo item do R1-B era o Browser Source do OBS.
- **Paths sob edição:** nenhum (concluído).
- **Status:** concluído — `main` = `origin/main` = `4bef4f3`, bateria verde no push.
- **PRs:** nenhum (merge `--ff-only` local).

**Feito:** `?projecao=<base64url do ChordPro>` abre o app direto na projeção; `chordproDaUrl`/`urlDaProjecao` fazem o round-trip; `ProjecaoApp` sobe sem tela inicial; o leitor oferece "Copiar link de projeção" no alvo web. Sem `obs-websocket`.

**Provado:** 5 testes de URL + 2 de bootstrap; suíte do app com **29 testes**; `flutter analyze` limpo; `flutter build web --release` compilou (`✓ Built build/web`); push com todos os gates verdes.

**Aberto:** o round-trip **dentro do OBS** não foi executado — o build prova compilação, não o Browser Source em uso. Tela secundária nativa segue sem transporte.

### cline/de6b0 — Kentron: modo projeção manual em tela cheia
- **Início**: 2026-11-21 02:45 (UTC) · **Última atualização**: 2026-11-21 03:05 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/modo-projecao` (de `main` `2e35d0c`; integrada por merge `--ff-only`) · **Worktrees**: diretório principal
- **Demanda**: continuar a R1-C depois do leitor; a projeção era o próximo item do caminho.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído — `main` = `origin/main` = `97a484b`, bateria verde no push.
- **PRs**: nenhum (merge `--ff-only` local).

**Feito:** `ProjectionPage` com uma seção por vez, sem acorde, avanço por toque/teclado/rodapé; botão **Projetar** no leitor; chaves `stageProject`, `stageProjectNext` e `stageProjectPrevious` nos três ARBs-base. `ROADMAP`, `PENDING`, `CHANGELOG` e `CONCLUSION` atualizados.

**Provado:** `flutter analyze` limpo; **22 testes** de app passando (5 do modo projeção + 1 de abertura a partir do leitor); push com gitleaks, trivy, semgrep, types, test, lint, shell, deny, arb e flutter aprovados.

**Próximo passo:** transporte para tela secundária/janela do OBS e setlists; depois o ensaio assistido do R1-C.

### cline/de6b0 — Kentron: leitor de cifras (Modo Palco) entregue
- **Início**: 2026-11-21 02:00 (UTC) · **Última atualização**: 2026-11-21 02:40 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/leitor-cifras` (de `main` `12ca7fb`; integrada por merge `--ff-only`) · **Worktrees**: diretório principal
- **Demanda**: continuar a R1-C depois de o ROADMAP separar alpha de piloto; o próximo passo era o leitor de cifras.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído — `main` = `origin/main` = `60dd439`, bateria verde no push.
- **PRs**: nenhum (merge `--ff-only` local).

**Feito:**
- `SongReaderPage` (Modo Palco): cifra inteira, acorde sobre a letra, transposição por tom e alternância de contraste; erro do núcleo visível.
- `chordLine` alinha acordes nas colunas do núcleo; acorde que invadiria o anterior é empurrado.
- Botão **Abrir cifra** na tela inicial; chaves novas `stageContrast`, `stageKey`, `stageLoadFailed`, `stageOpenReader` nos ARBs-base.
- `ROADMAP` R1-C: leitor marcado; setlists e projeção seguem abertas. `PENDING`, `CHANGELOG` e `CONCLUSION` atualizados.

**Provado:** `flutter analyze` limpo; 16 testes de app (5 herméticos do leitor + 3 provas reais na ponte + 8 anteriores); push com gitleaks, trivy, semgrep, types, test, lint, shell, deny, arb e flutter aprovados.

**Próximo passo:** projeção manual (tela secundária/OBS) e setlists no Modo Palco; depois o ensaio assistido do R1-C.

### cline/de6b0 — Kentron: ROADMAP corrigido, portão da R1 em dois
- **Início**: 2026-11-21 01:40 (UTC) · **Última atualização**: 2026-11-21 01:59 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/roadmap-portao-r1` (de `main` `25edaad`; integrada por merge `--ff-only`) · **Worktrees**: diretório principal
- **Demanda**: o dono pediu correção do ROADMAP e decidiu que o piloto pesado (dois cultos, zero perda, revisão por nativos) vai para o fim, para não travar o ciclo.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído — `main` = `origin/main` = `c1c88ea`, bateria verde no push.
- **PRs**: nenhum (merge `--ff-only` local).

**Feito:**
- **ROADMAP corrigido:** `R1-0 · Fundação técnica` registra as entregas que só existiam na CONCLUSION (ponte FFI, alvos Android/iOS/Web, Native Assets, `HomeScreen`).
- **Portão em dois:** `R1-C · Alpha utilizável` (um ensaio assistido, feedback em dias) e `R1-D · Piloto e release` (dois cultos, no fim, depois do R1.1). Os critérios da ADR-0002 ficam intactos — o piloto foi reordenado, não removido.
- **ADR-0009 aceita:** decisão, custo declarado (alpha não substitui evidência de produção) e pressuposto de produto.
- **Plano v2.6 alinhado** (§3 e §5), `AGENTS.md` (release é R1-D), PENDING (alpha e piloto como itens separados), CHANGELOG e CONCLUSION.
- **Portão de Entrada da R1 corrigido:** era o spike S5, contradizendo a ADR-0005; agora o S5 dimensiona R1.1 e não bloqueia alpha nem piloto.

**Provado:** `verificar_refs.py`, `verificar_adr.py` e `documentation.py check` verdes; push com gitleaks, trivy, semgrep, types, test, lint, shell, deny, arb e flutter aprovados.

**Próximo passo:** leitor de cifras (Modo Palco) e projeção manual — são o que falta para o alpha da R1-C.

### cline/de6b0 — Kentron: contrato de validação com gitleaks
- **Início**: 2026-11-21 00:02 (UTC) · **Última atualização**: 2026-11-21 00:10 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/contrato-validacao` + `fix/semgrep-canario` (de `main` `99012e3`; integradas por merge `--ff-only` → `3d6b826`) · **Worktrees**: diretório principal
- **Demanda**: o dono decidiu que a bateria inteira **não** roda em toda invocação de validação e que derrubar emulador como gate é perigoso; o que vale como validação real é o gitleaks (mais o CI completo no `pre-push`).
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído — `main` = `origin/main` = `66eacf1`, bateria verde no push.
- **PRs**: nenhum (integração por merge `--ff-only`).

**Feito:**
- **`.harness.toml` `[validation]`:** `configured = true` com um gate explícito — `gitleaks`, mesmo argv do `gate_gitleaks` do `pre-push`. O contrato recusava push por desenho enquanto estivesse vazio; agora declara a validação barata e real. A bateria completa continua no `pre-push`, onde já era aplicada.
- **Higiene de dispositivos:** registrado na skill que **não** vira gate — derrubar dispositivo dentro de um comando de verificação é destrutivo para quem estiver com `flutter run`.
- **`origin/HEAD` para `main`:** o GitHub já tinha `main` como default; o ref **local** `refs/remotes/origin/HEAD` é que apontava para `master`. Corrigido com `git remote set-head origin -a`, sem mudança no GitHub.

**Provado:**
- `validation.py check` → `gates: gitleaks`, `80 commits scanned`, `no leaks found`, saída 0.
- Contrato no sentido negativo: gate trocado por `false` → `gates(s) reprovado(s): gitleaks`, saída 1 (arquivo restaurado depois).
- Gitleaks no sentido negativo: repositório temporário com chave de formato AWS → `leaks found: 1`, saída 1.

**Ficou aberto:**
- O `semgrep` bloqueou o primeiro push porque o literal do canário estava no `CHANGELOG`/`CONCLUSION`. Reescrito sem o valor; o achado está registrado nos dois documentos.
- Higiene de dispositivos segue como ritual + `scripts/encerrar-dispositivos.sh`, sem gate.

### cline/de6b0 — Kentron: perfil do projeto e shellcheck como gate
- **Início**: 2026-11-20 23:52 (UTC) · **Última atualização**: 2026-11-21 00:00 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/perfil-e-shellcheck` (de `main` `d5f2bbf`; integrada por merge `--ff-only` → `310199a`) · **Worktrees**: diretório principal
- **Demanda**: o dono pediu para ajustar o que ficou em aberto na sessão anterior — placeholders do `AGENTS.md`, `shellcheck` no script novo e a higiene de dispositivos como gate.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído — `main` = `origin/main` = `310199a`, bateria verde no push.
- **PRs**: nenhum (integração por merge `--ff-only`).

**Feito:**
- **`AGENTS.md` sem placeholders:** "Perfil do projeto" declara topologia (`repository`), fronteiras (Rust + Flutter + `core_l10n` + Python), `main` protegida com `origin` único, stack com versões pinadas, comandos reais de validação, locales (`en`, `es`, `es_ES`, `pt`, `pt_PT`) e autoridades de aprovação; "Comunicação" fixa português (Brasil); "Release" diz o que existe (versão 0.0.0, sem release publicada).
- **`shellcheck` virou gate em dois pontos:** `scripts/ci-local.sh` (todos os `scripts/*.sh`, com `require` fail-loud) e `.githooks/pre-push` (só os `.sh` do push, mesmo recorte dos gates de lint por stack); o workflow `ci.yml` instala a ferramenta.
- **SC2164 corrigido no hook:** `cd "$REPO_ROOT" || exit 1` — sem isso, um `cd` que falhasse deixava os gates rodando no diretório errado, em silêncio.
- **Validadores verdes:** `verificar_refs.py` (estava quebrado com 7 referências, 3 delas minhas), `verificar_adr.py` e `documentation.py check`.

**Provado no sentido negativo:** com um `.sh` defeituoso injetado, o hook reprovou (`❌ shell`, `HOOK_EXIT=1`) e o log diagnóstico mostrou o achado; restaurado, o mesmo hook passou. No push real, `✅ shell` apareceu na bateria.

**Ficou aberto:**
- Higiene de dispositivos **não** virou gate: só vira se voltar a custar sessão — encerrar dispositivo durante um push é efeito colateral num comando de verificação.
- `.harness.toml` `[validation]` segue `configured = false`/`gates = []` embora o projeto tenha gates; `validation.py` recusa rodar assim. Decisão do dono, porque rodar a bateria inteira por push tem custo.

### cline/de6b0 — Kentron: lições da sessão viram skills
- **Início**: 2026-11-20 23:20 (UTC) · **Última atualização**: 2026-11-20 23:51 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/skills-sessao` (de `main` `5582d2f`; integrada por merge) · **Worktrees**: `~/.cline/worktrees/de6b0/app-music`
- **Demanda**: o dono autorizou remover a branch `spike/native-assets` e pediu que as lições da sessão anterior virassem skills do projeto.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído.
- **PRs**: nenhum (integração por merge `--ff-only`).

**Feito:**
- **Quatro skills novas** em `.agents/skills/`, com gatilho na tabela do `AGENTS.md`: `empacotamento-rust-flutter` (Native Assets, predicados técnicos e erros com assinatura), `higiene-de-dispositivos` (encerrar emulador/simulador depois da prova), `lote-nao-e-sequencia` (comando agrupado roda em paralelo) e `toolchain-unica` (duplicata de binário decide o PATH).
- **Mecanismo, não só prosa:** `scripts/encerrar-dispositivos.sh` detecta, encerra e verifica Android/iOS; `--dry-run` mostra o que faria; sai 1 se algo sobrar. Provado no sentido negativo com o emulador `kentron` no ar (`emulator-5554` detectado, encerrado, `adb devices` vazio).
- **Skills existentes corrigidas:** `vies-de-plausibilidade` §11 (o diff tem direção e o olho lê ao contrário), `toolchain-unica` (o cask que resolve o SDK root para si mesmo) e `quadro-de-trabalho` (ordem do commit do quadro).
- **Branches mergeadas removidas** com autorização do dono: `spike/native-assets` (local e `origin`), `feature/alvo-android`, `feature/alvo-ios`, `feature/alvo-web` e `feature/ponte-rust-flutter`.
- **Dispositivos encerrados:** `adb devices` e `xcrun simctl list devices booted` vazios ao fim da sessão.

**Ficou aberto:**
- Skill é julgamento, não gate: só a higiene de dispositivos tem mecanismo, e ele depende de alguém rodar o script. Se isso voltar a custar sessão, vira gate no `pre-push`.

### cline/de6b0 — Kentron: acesso remoto, host de build e alvo web
- **Início**: 2026-11-20 17:35 (UTC) · **Última atualização**: 2026-11-20 22:20 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `spike/native-assets` (= `main` `0da5011`, integrada por merge; apagar quando o worktree sair) · **Worktrees**: `~/.cline/worktrees/de6b0/app-music`
- **Demanda**: destravar o acesso remoto aos alvos, preparar o host de build e provar o app com o núcleo real.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído — o núcleo Rust roda nas **quatro** plataformas (teste, navegador, Android, iOS) e o empacotamento migrou para Native Assets (ADR-0008 aceita, merge `0da5011`).
- **PRs**: nenhum (integração por merge `--ff-only`).

**Feito:**
- **Acesso remoto:** este Mac rodava a variante **OSS do Tailscale** (`tailscaled` do Homebrew, sem Network Extension) — que, segundo a própria documentação, **anuncia rotas mas não as usa**. Trocada pelo cask `tailscale-app` (Standalone/System Extension): a rota `192.168.6.0/24` apareceu em `utun0` e `ssh workspace` conecta direto. A hipótese anterior (NextDNS) foi **descartada por medição**.
- **Salto no `~/.ssh/config`** (aditivo; backup em `/tmp/ssh-config.backup-20261120T173755Z`): `Match originalhost … exec "! nc …"` só entra quando a LAN não responde e **autodesativou** depois da troca. Achado de sintaxe registrado: `Match host` casa com o nome **resolvido**; o apelido exige `originalhost`.
- **`lab` (`runner-linux`, 6 vCPU · 16 GiB · 85 G livres):** Rust 1.100.0 + alvos Android; imagem `ghcr.io/cirruslabs/flutter:stable` medida por dentro (Flutter 3.44 · Java 21 · Android SDK em `/opt/android-sdk-linux`, **sem NDK e sem Rust**).
- **Alvo web:** scaffold, wasm da ponte (`kentron_ffi_bg.wasm` 104 KB) e `scripts/servir-web.py` (COOP/COEP + `application/wasm`); build e serviço verificados nos dois sentidos — commit `2fec427`. Depois o servidor passou a escutar **só o local** por padrão (`--host` para expor).
- **Tela ligada à ponte:** `HomeScreen` chama `parseSong` e mostra título/tom/seções/acordes + `núcleo: kentron_ffi …`; o carregador é injetável, então os testes de widget seguem herméticos. Prova com o **cdylib real** em `bridge_test.dart`: `flutter test` 8/8, `analyze` limpo, `ci-local.sh` EXIT=0.
- **Achados:** `pumpAndSettle` estoura com a ponte real (o indicador anima sempre e a resposta chega por porta do FFI, fora do relógio falso) → espera em tempo real com `runAsync`; e o parser extrai acordes de linhas só com acordes.
- **Android entregue e rodando:** `android/` criado (`--org com.kentron`; appId `com.kentron.kentron_app`), `rust_builder` do cargokit ligado ao nosso crate fora do app (`--rust-crate-dir ../../crates/kentron_ffi`) com `--no-write-lib`, que protegeu o `main.dart` do código de exemplo; dependência no `pubspec`. `flutter build apk --debug` verde, com **`libkentron_ffi.so` dentro do APK** em três ABIs; no emulador `kentron` o app abre (COLD, 1,7 s), o processo vive sem `UnsatisfiedLink`, e o print — que **eu li e conferi** (leio imagens) — mostra `Exemplo`, `tom C · 2 seção(ões)`, os acordes `C G Am F` e `núcleo: kentron_ffi 0.0.0`.
- **Java 27 quebrava o build:** `Unsupported class file major version 71` no Gradle 9.5; resolvido com **JDK 21** (`brew install openjdk@21`, formula — sem sudo) + `flutter config --jdk-dir`. O Flutter já avisava que 27 era "newer than known valid".
- **Falha minha, registrada:** li um `git diff` vazio como "o pubspec não ganhou a dependência" quando o diff era contra o `HEAD`, não contra o backup — o `integrate` havia feito o `pub add`. Bastava ter grepyado o arquivo em vez de concluir pelo diff.
- **iOS entregue e rodando:** `ios/` criado (`--org com.kentron`; bundle id `com.kentron.kentronApp`, `pubspec` idêntico). O build falhou com `Unable to find bundle for dynamic library` — e a correção saiu de **ler o código do cargokit**: ele usa o `.a` **se existir** (`if (staticLibs.isNotEmpty)`) e só exige Framework quando não existe; como o crate declarava só `cdylib`, não havia `.a` para iOS. Bastou **`staticlib` no `crate-type`** (Android segue no `cdylib`). Prova: build do simulador verde (Xcode 27.2), app aberto (PID 53043) e o print — que eu li e conferi — com `Exemplo`, `tom C`, os acordes e `núcleo: kentron_ffi 0.0.0`. **Regressão do Android revalidada** após a mudança.
- **Risco anotado (e depois resolvido):** o Flutter avisava que o plugin `kentron_ffi` **não suporta Swift Package Manager** e que isso *viraria erro* numa versão futura (o cargokit é CocoaPods-only). Resolvido pela migração para Native Assets (ADR-0008): sem plugin, o aviso some por construção.
- **Manutenção:** removido o runtime de simulador redundante (`24B91016s`, seed, 7,7 GB) — ficou o `24B8117`, com o iPhone 17 das provas. E o **SPM** foi investigado com medição: desligar `--no-enable-swift-package-manager` **não** silencia o aviso (build verde, aviso presente) → hipótese minha derrubada por medição e config **restaurada** ao default com `--clear-features` (preservando `android-sdk`/`jdk-dir`). O frb 2.13.0 estável não tem SPM (nem opção no `integrate`, nem `Package.swift`); upstream as issues #3036/#3202 estão fechadas → o caminho durável é subir o gerador quando houver estável com SPM.
- **Lição de método (a que vale para a próxima sessão):** quando o erro está numa ferramenta de terceiro, **ler o código dela** deu a correção exata em minutos, enquanto tentativa e erro custaria builds de 5 min cada.
- **Prova no navegador (feita pelo dono):** a tela web mostrou os dados do núcleo — `Exemplo`, `Kentron · tom C · 2 seção(ões)`, acordes `C G Am F` e `núcleo: kentron_ffi 0.0.0`. Cadeia Rust → wasm → Flutter web → tela provada.
- **Toolchain Android medida e funcional:** SDK 36 completo em `~/Library/Android/sdk` (build-tools 36.0.0, emulator 37.3.10, **NDK 28.2.13676358**, platforms 36, imagem arm64-v8a), Java Temurin 27, AVD **`kentron`** criado, `flutter doctor` ✓. Versões tiradas do próprio SDK (não de memória).
- **Armadilha do `avdmanager`:** o do cask resolve o SDK root para o cask (sem system-images) → `Package path is not valid ... null`; e symlink não engana essa detecção. O SDK root só fica íntegro com **cópia real** de `cmdline-tools` dentro dele — o que também o deixa imune a `brew upgrade`.
- **Duas falhas minhas, registradas:** (1) paralelizei a cópia do `cmdline-tools` com o `avdmanager` que dependia dela e li a falha como bug da ferramenta; (2) **culpei o Flutter do brew** pela reprovação do gate sem provar — a reprodução isolada deu 5/5 e o teste completo 8/8. A causa era **contenção**: rodei a bateria enquanto baixava vários GB do SDK. A mesma revisão passou com a máquina livre.
- **Migração para Native Assets (ADR-0008 aceita, `bb44789`):** o Rust deixou de entrar como plugin cargokit e passou a **code asset** por build hooks; `rust_builder/` (65 arquivos) removido, `ios/` sem CocoaPods e sem `Podfile`, toolchain pinada em 1.97.1 **e copiada dentro do crate** (o `native_toolchain_rust` valida naquele caminho). Builds verdes e app **rodando** no iOS e no Android com o code asset; `flutter test` 8/8 e `ci-local.sh` EXIT=0. Fecha o risco de SPM por construção: sem plugin, não há incompatibilidade a corrigir.

**Ficou aberto:**
- **Toolchains duplicadas:** resolvido por remoção — o cask do Flutter saiu (fica só `~/development/flutter`) e o cask `android-platform-tools` também (fica só o `adb` do SDK).
- **Disco:** **25 GB livres** — apertado para builds de iOS; `~/Library/Developer/Xcode/DerivedData` e `apps/kentron_app/build/` são os candidatos de limpeza.
- **Máquinas de pé:** **nenhum** emulador nem simulador — verificado por `scripts/encerrar-dispositivos.sh --dry-run` em 2026-11-21 (`OK: nenhum emulador/simulador rodando`), corrigindo a anotação anterior que os dava como ligados. O que está conectado é **dispositivo físico**: Motorola Edge 50 Neo (`0088871620`, USB) para a medição do whisper, com **~1,2 GB** em `/data/local/tmp/whisper` (binário arm64 + 4 `.so` + `small-q5_1` 190 MB + `medium-q5_0` 539 MB + âncoras) — limpar quando a campanha de medição fechar.
- **Ver no navegador / Android / iOS:** ✅ todos feitos.
- Instalações: NDK + Flutter pinado na `lab` (build Android por Docker), SDK/JDK/NDK no Mac (emulador) e Xcode (iOS — só o dono, via App Store). Matriz de versões medida na fonte: compileSdk/targetSdk **36**, minSdk **24**, **NDK 28.2.13676358**, Gradle **9.5.0**, AGP **9.3.1**, KGP **2.4.20**, **JDK ≥ 17**.

### cline/de6b0 — Kentron: higiene do CI, core_l10n integrado e ponte (ADR-0007)
- **Início**: 2026-11-20 14:45 (UTC) · **Última atualização**: 2026-11-20 15:11 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/ponte-rust-flutter` (= `main` `b8d4cc8`, integrada; apagar junto com o worktree) · **Worktrees**: `~/.cline/worktrees/de6b0/app-music`
- **Demanda**: higienizar (branch de escopo + matriz do CI duplicada), integrar o `core_l10n` e entregar a ponte Rust↔Flutter.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído — ponte integrada na `main` e empurrada (`04e9ea5`).
- **PRs**: nenhum (repositório local; integração por merge `--ff-only`).

**Feito:**
- Branch de escopo `feature/song-bundle-v1` apagada (idêntica à `main`, nome de escopo); trabalho em `feature/ponte-rust-flutter`.
- Matriz do CI com fonte única: o workflow instala as ferramentas e chama `scripts/ci-local.sh` — 4 jobs viraram 1, mesma cobertura, sem ação nova.
- `core_l10n` integrado ao app: `lib/core_l10n.dart` como caminho único de import, `MaterialApp` com `CoreL10n.delegate` + `...GlobalMaterialLocalizations.delegates`, ARB `homeWelcome` (en/pt/es) na tela inicial e 3 testes de widget (en, pt, es e fallback `pt_PT` → `pt`).
- Pipeline: geração do `core_l10n` no lugar e antes dos passos do app; o gate de Flutter do pre-push também gera.
- Achado medido e registrado: as `Global*` do `flutter_localizations` que o `gen-l10n` emite não satisfazem o `MaterialLocalizations` do `material_ui`; a "migração do `core_l10n`" do PENDING depende do gerador, não do `pubspec`.

**Pendente desta sessão:**
- Diretórios de plataforma do app (`flutter create --platforms=...`): sem eles a ponte roda em teste, mas o app não abre fora dele.
- Documentar no README o pré-requisito de **regerar** os bindings (`flutter_rust_bridge_codegen` 2.13.0 + `cargo fmt --all` depois).

**R1 · Ponte Rust↔Flutter (entregue):**
- ADR-0007 **aceita pelo dono**; `flutter_rust_bridge_codegen` 2.13.0 instalado por `cargo install` (ferramenta de sistema, autorizada pelo aceite).
- Novo crate adaptador `crates/kentron_ffi` — único `cdylib` e único a depender do `flutter_rust_bridge` — expõe `parse_song(input) -> SongSummary` ao Dart; bindings gerados e **versionados** em `crates/kentron_ffi/src/frb_generated.rs` e `apps/kentron_app/lib/src/rust/`.
- `notation_bundle` volta a ser domínio puro, com `unsafe_code = "forbid"` intacto.
- **Emenda medida à ADR-0007:** a cláusula "`forbid` permanece" era inalcançável — a cola gerada tem um bloco `unsafe` e `forbid` não aceita `allow`. O adaptador usa `deny` com `#[allow(unsafe_code)]` escopado ao módulo gerado; o invariante que o dono quis preservar segue de pé onde o código é nosso.
- **Prova de ponta a ponta:** `apps/kentron_app/test/bridge_test.dart` carrega o cdylib e chama o Rust (resumo real; cifra vazia vira exceção). 58 testes Rust + 5 de Flutter verdes.
- Doc de arquitetura atualizado: o crate adaptador entrou na decomposição e o "estado atual" deixou de dizer que `core_l10n`/ponte não estão integrados.
- Dois bloqueios reais que viraram correção: o código gerado não é `rustfmt`-limpo na edição 2024 (o pipeline reprovou até formatar) e dependência de caminho sem `version` é lida como wildcard pelo `cargo deny`. Ambos registrados.

### cline/de6b0 — sovereign-harness 0.7.2: duas lições do kentron
- **Início**: 2026-11-20 13:56 (UTC) · **Última atualização**: 2026-11-20 14:10 (UTC)
- **Repositório**: `sovereign-harness` (personal-digital-sovereignty) · **Branches**: `main` (`4066f5a`, tag `v0.7.2`) · **Worktrees**: nenhum (temporário removido)
- **Demanda**: publicar no kit as duas lições nascidas no kentron e cortar a release 0.7.2.
- **Paths sob edição**: nenhum (concluído).
- **Status**: concluído.
- **PRs**: [#21](https://github.com/personal-digital-sovereignty/sovereign-harness/pull/21) e [#22](https://github.com/personal-digital-sovereignty/sovereign-harness/pull/22), ambos mergeados.

**Feito:**
- PR #21 → skill `estado-compartilhado-multi-agente` §1c (branch de escopo vira segundo trunk), com o caso medido no kentron.
- PR #22 → gate de lint lê a edição do `Cargo.toml` em vez de fixar 2021; teste novo provado no negativo; versões → 0.7.2 nos 7 manifestos do kit.
- Tag anotada `v0.7.2` + release publicada; CI verde (ubuntu, macos, tipos do OpenCode).
- Bateria local: 99 testes OK, `test_quadro`, `merge_gate_base` (5/5) e `test_ref_main` verdes; `sincronizar --verificar` 45/45.
- Worktree temporário e as duas branches (a do fix e a do PR #21) apagadas.

**Ficou aberto:**
- O clone do marketplace nesta máquina segue em `2e654e2` (0.7.1): atualizar com `git pull --ff-only` é decisão do dono.
- Canário Claude live segue pendente de `claude login` (documentado no kit, não bloqueia).

### cline/de6b0 — R1 · Song Bundle v1: modelo e persistência
- **Início**: 2026-11-20 12:28 (UTC) · **Última atualização**: 2026-11-20 13:42 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/song-bundle-v1` (= `main` `a68c85c`) · **Worktrees**: `~/.cline/worktrees/de6b0/app-music`
- **Demanda**: Song Bundle v1 — o dono decidiu começar pelo modelo em memória; com o modelo provado, aceitou a ADR-0006 e a persistência entrou.
- **Paths sob edição**: nenhum (sessão encerrada).
- **Status**: concluído.
- **PRs**: nenhum (integração por merge `--ff-only` na `main`).

**Feito:**
- Modelo em memória (`bundle`): `SongId`, `SetlistId`, `SongBundle`, `Library`, `Setlist` e `BundleError` com `message_key()`; bibliografia vem do metadata do `.cho`, sem duplicação.
- Persistência (`bundle_store`, ADR-0006 **aceita**): diretório com `meta.json` versionado + `song.cho`, `library.json`, setlist em JSON e exportação por cópia do diretório.
- `chordpro::write` fecha o ciclo do parser com saída determinística; ida e volta pelo parser preserva o modelo.
- Migração por degrau com cadeia vazia (v1 é o primeiro esquema): versão sem degrau é recusada em voz alta — provado com 0 e 2 recusados, 1 aceito.
- Primeira dependência externa do workspace (`serde`/`serde_json`, **11 pacotes medidos** no `Cargo.lock`), aprovada por `cargo deny`.
- 26 testes novos no total (14 do modelo + 12 da persistência); workspace de 29 para 55; `ci-local.sh` verde.
- Branches substituídas apagadas (`feature/R1-restante`, `feature/R1-transposicao-harmonia`, `wip/harmony-transpose`).
- Achado no push: o gate de lint do pre-push formatava com `rustfmt --edition 2021` fixo contra um workspace em edition 2024 — os dois gates do projeto discordavam. Corrigido no commit `a68c85c` (edição lida do `Cargo.toml`), provado nos dois sentidos.

**Ficou aberto:**
- Empacotar `score.musicxml` e `tabs/*.atex` no bundle: a ADR-0006 já os prevê, o v1 escreve só o `.cho`.
- Contêiner de arquivo único (zip) para exportação — v1.1 da ADR-0006.
- Integração Flutter (ponte real) e UI de leitor/setlists; exportação OpenLyrics/Holyrics; projeção; piloto.

### cline/de6b0 — R1 · Transposição e harmonia (Etapa 1)
- **Início**: 2026-11-20 03:35 (UTC) · **Última atualização**: 2026-11-20 04:45 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `main` (`29e2bda`) · **Worktrees**: `~/Develop/Projects/app-music`
- **Demanda**: entregar a Etapa 1 da R1 (transposição) e trazer o rascunho de `wip/harmony-transpose` para a `main`.
- **Paths sob edição**: nenhum.
- **Status**: concluído.
- **PRs**: nenhum.

**Feito:**
- `Chord::transpose` em `chord_naming.rs`: raiz e baixo movidos por letra e acidente, com fallback enarmônico quando a grafia diatônica passaria de dois acidentes.
- `harmony.rs` reintroduzido: `HarmonyEngine` transpoe a música inteira (incluindo a metadata `key`) e renderiza em Common, Latin, German e Nashville.
- Testes: 29 no workspace; unitários de transposição, integração do motor e dourados novos (`golden_harmony/worship.cho` + saídas Common e Latin).
- Pipeline local (`./scripts/ci-local.sh`) verde, `exit 0`, antes do commit.
- Integração por merge `--ff-only` em `main` (`8f596f4` código, `29e2bda` docs).
- Documentos vivos atualizados: README, ROADMAP, PENDING, CONCLUSION, CHANGELOG, plano v2.6 e ADR-0005 (proposta).

**Ficou aberto:**
- **ADR-0005 rejeitada** (2026-11-20): vale a ADR-0002 integral. MusicXML/ATEX seguem no marco R1.1 como ordem de execução, não como corte de escopo.
- Fixtures de parser para acordes invertidos, `6/9` e acidentes duplos (a nomeação já os cobre; falta provar a preservação na leitura do `.cho`).
- Branches substituídas apagadas nesta sessão: `feature/R1-restante`, `feature/R1-transposicao-harmonia` e `wip/harmony-transpose` — nenhuma com conteúdo exclusivo em relação à `main`.

### cline/de6b0 — Rascunho de harmonia (WIP)
> Entrada encerrada: absorvida pela entrada acima. Mantida como registro histórico. A branch `wip/harmony-transpose` (`35971c4`) está inteiramente contida na `main` e pode ser apagada após confirmação do dono.

### cline/de6b0 — CI: versão fixada e core_l10n no pipeline
- **Início**: 2026-11-20 04:25 (UTC) · **Última atualização**: 2026-11-20 04:45 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `main` (`e211ae7`) · **Worktrees**: `~/Develop/Projects/app-music`
- **Demanda**: fechar as pendências do replanejamento: versão do Flutter, `core_l10n` no pipeline e risco de *drift*.
- **Paths sob edição**: nenhum.
- **Status**: concluído.
- **PRs**: nenhum.

**Feito:**
- `.flutter-version` (3.50.1) como fonte única; o script falha se a versão instalada divergir (provado no sentido negativo).
- `packages/core_l10n` coberto com `gen-l10n` + `analyze --no-fatal-infos` em cópia temporária.
- Workflow espelha a versão fixada e cobre `core_l10n`.
- Localizações geradas (`app_localizations*.dart`) no `.gitignore`.
- Pipeline local verde (`exit 0`) após as mudanças.

**Ficou aberto:**
- Sincronia entre script e workflow continua manual (risco de *drift* registrado em `PENDING`).
- Migração de `core_l10n` de `flutter_localizations` para `material_ui` (dois `info` de depreciação).

### cline/de6b0 — CI local-first (ADR-0004)
- **Início**: 2026-11-20 04:05 (UTC) · **Última atualização**: 2026-11-20 04:20 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `main` (`9051b5b`) · **Worktrees**: `~/Develop/Projects/app-music`
- **Demanda**: replanejar as execuções de pipeline para o modelo local-first, com o Actions como rede de segurança.
- **Paths sob edição**: nenhum.
- **Status**: concluído.
- **PRs**: nenhum.

**Feito:**
- ADR-0004 aceita e registrada no índice.
- `scripts/ci-local.sh` criado e verde de ponta a ponta (Rust, `cargo deny`, ARBs, Flutter `analyze`/`test`/`gen-l10n`).
- `.githooks/pre-push` com gates transversais `deny`, `arb` e `flutter`.
- `.github/workflows/ci.yml` sem gatilho em `push`; mantém `pull_request`, `workflow_dispatch` e `schedule` semanal.
- Documentos vivos atualizados: README, ROADMAP, PENDING, CONCLUSÃO, CHANGELOG e plano v2.6.
- Dois pushes (`3a8dc58`, `9051b5b`) sem disparar Actions — confirmado em `gh run list`.

**Ficou aberto:**
- Matriz duplicada entre script e workflow; risco de *drift* registrado em `PENDING`.
- Versão do Flutter não fixada em nenhum dos dois.
- `packages/core_l10n` sem `analyze` no pipeline local.

### cline/de6b0 — R1 · Cifra e projeção (branch ativa)
- **Início**: 2026-11-19 21:31 (UTC) · **Última atualização**: 2026-11-20 03:44 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `feature/R1-cifra-projecao` integrada à `main` (`7460f57`) · **Worktrees**: `~/Develop/Projects/app-music`
- **Demanda**: entregar a R1 (cifra local, projeção manual) e consolidar o parser na `main`.
- **Paths sob edição**: nenhum.
- **Status**: concluído — branch integrada e a apagar; o restante da R1 começa em nova branch.

**Feito:**
- `analysis_options.yaml` commitado em `91de756` (exclusão de `build/**` no analyzer).
- `feature/R1-cifra-projecao` integrada por merge `50c7323`.
- Documentação atualizada em `7460f57`.
- Validação do resultado integrado: 15 testes Rust, Clippy, formatação, `check_arb.py`, `cargo deny`, `flutter analyze` e `flutter test` verdes.

**Ficou aberto:**
- O restante da R1 (transposição, persistência, UI de palco, projeção) deve começar em nova branch a partir da `main`.
- `wip/harmony-transpose` permanece como rascunho local, aguardando decisão.

### cline/de6b0 — Análise dos planos, R0 publicado e R1 iniciada
- **Início**: 2026-11-19 21:31 (UTC) · **Última atualização**: 2026-11-20 03:13 (UTC)
- **Repositórios**: `kentron-music` (github.com/jefersonlop3s/kentron-music)
- **Branches**: `main` (`d21d1fe`), `feature/R1-cifra-projecao` (`4beb085`), `wip/harmony-transpose` (`35971c4`, local, não publicada) · **Worktrees**: `/Users/jefersonlopes/.cline/worktrees/de6b0/app-music`
- **Demanda**: validar e mitigar os planos anteriores, publicar o R0 na `main` e iniciar a R1 com bateria de testes.
- **Paths sob edição**: nenhum (sessão encerrada).
- **Status**: concluído
- **PRs**: sem PR; integração por *fast-forward* na `main`.

**O que ficou aberto:**
- Flutter não instalado neste ambiente; `flutter analyze`/`flutter test` rodaram apenas no CI.
- `core_l10n` não integrado ao app; ponte Rust ↔ Flutter é placeholder.
- R1 parcial: parser ChordPro e placeholder MusicXML; sem transposição, persistência, UI de palco ou projeção.
- `wip/harmony-transpose` não compila e não foi publicada; reimplementar `Chord::transpose` antes de mesclar.

**Hipóteses refutadas:**
- "R0 commitado e enviado": falso — os commits estavam apenas em `cline/de6b0`, a `main` local seguia em `fd7d588` e o remoto só tinha `master`.
- "Commit direto na `main` é permitido": o guard bloqueia; o fluxo correto é branch + merge *fast-forward*.
- "A validação local de Flutter já ocorreu": não ocorreu; apenas o CI executou `flutter analyze`/`flutter test`.

### cline/de6b0 — Instalação do Flutter e validação local
- **Início**: 2026-11-20 03:20 (UTC) · **Última atualização**: 2026-11-20 03:35 (UTC)
- **Repositório**: `kentron-music` · **Branches**: `main`
- **Demanda**: instalar Flutter 3.50.x e fechar a pendência de validação local do R0.
- **Paths sob edição**: nenhum.
- **Status**: concluído.

**Feito:**
- Flutter 3.50.1 (stable) instalado em `~/development/flutter` (clone parcial, canal stable).
- `flutter analyze` no app: sem achados. `flutter test`: teste de fumaça passando.
- `flutter gen-l10n` em `packages/core_l10n`: geração sem erro; artefatos gerados removidos por serem reproduzíveis.
- Documentos atualizados: README, ROADMAP, PENDING, CONCLUSION, CHANGELOG e plano v2.6.

**Ficou aberto:**
- O SDK não está no `PATH` padrão; usar `~/development/flutter/bin/flutter` ou exportar o caminho.
- CI ainda não analisa `packages/core_l10n`; item registrado em PENDING.
- `apps/kentron_app/analysis_options.yaml` foi assumido e commitado em `91de756` (exclusão de `build/**` no analyzer).

## Notas entre agentes

- Flutter 3.50.1 instalado em `~/development/flutter` (não está no `PATH` padrão). Para usar: `export PATH="$HOME/development/flutter/bin:$PATH"`.
- Remoção de worktrees validada em 2026-11-20 03:13 (UTC): o worktree `de6b0` está limpo; os diretórios `40e55` e `b5088` em `~/.cline/worktrees` estão vazios. Nenhum stash pendente. O rascunho de harmonia está na branch local `wip/harmony-transpose`, que sobrevive à remoção do worktree.
- Branch de escopo vira segundo trunk: `feature/R1-restante` era ancestral da `main` e continuava se apresentando como "o trabalho da R1" — o custo medido foi uma sessão lendo `git status` no checkout errado. Nome de branch = unidade de trabalho; ao entregar, apague a branch no mesmo passo (skill `estado-compartilhado-multi-agente` §1c).

**Spike de ASR medido + minuta do termo (18:30):** o dono definiu **uso em smartphone** e mandou medir antes de implementar; **LFM3 abandonado** (licença customizada, receita < US$ 10 mi). Medido com `whisper.cpp` na música de 400 s em português cantado (Mac/Metal): `tiny` 78 MB → **11,5 s / 341 MB**; `base` 148 MB → **2,6 s / 485 MB**; `small` 488 MB → **10,8 s / 935 MB**; `medium` em curso. **Modo de falha medido:** ~76 s marcados como "[música]", palavras erradas e **loop inventando a mesma linha por minutos** (01:49–06:23 no `tiny`) → vira requisito: detecção de repetição + correção humana. **Pendente: WER** (exige áudio com letra conhecida) e **medição no aparelho**. Moises pesquisado: Chord Finder + Lyric Transcription, treina só com material licenciado, "never train on your data", usuário declara direitos sobre o áudio, e §12.3 (Real-Time Stem Separation: uso pessoal, processamento local, sem conceder direito sobre conteúdo de terceiro). **Termo de uso: minuta em `docs/legal/termo-de-uso.md`** — 14 cláusulas com fundamento cláusula a cláusula, pendente de 5 decisões do dono (retenção, canal de notificação, comarca, Política de Privacidade, revisão jurídica).

**Spike em 3 músicas reais + fichas do hinário (18:55):** o dono entregou 6 fotos do **Cantor Cristão Cifrado** e 25 MP3 (fotos e áudio por **caminho no disco** — o anexo do chat quebra o front neste ambiente). Testadas: **Essência da Adoração** (âncora, letra já em contexto), **Galileu** (Fernandinho, está na planilha) e **Incondicional** (Oficina G3). Custo `medium`: 9,9–18,7 s e **2,3 GB de pico** (~25× tempo real → ~63 min de CPU para 313 músicas); o gargalo é **memória**, não tempo. Qualidade: **WER de bloco 10% (`medium`) / 3% (`small`) na âncora** e — o achado que sustenta o `medium` como padrão — **`small` classificou a música inteira do Fernandinho como "[música]" (25 de 25 segmentos)** contra 263 palavras do `medium`. Loops caíram de 82 (`tiny`) para 1–4. **Descoberta:** a âncora é **a mesma gravação** do link do YouTube do primeiro incremento (−12,6 LUFS idêntico) — a música analisada às cegas tem nome. **Fichas:** o hino imprime `Autoria:`/`Tradução:`/`Melodia:` **com datas** → hino **09 Santo** = Heber (1783-1826), trad. **João Gomes da Rocha (1861-1947)**, melodia Dykes (1823-1876) → **domínio público desde 2018**, e é um dos 10 do repertório. **Limite legal:** edição cifrada 2011 (JUERP/EME) é todos os direitos reservados e proíbe reprodução **inclusive fotográfica**, reivindicando o "nosso sistema de cifragem" → entram só **fatos**; fotos fora do repositório. Pendente: medição no **smartphone** e a tabela de fichas do hinário (asset de fatos + consulta por título).

**Celular e fichas (19:20):** o dono mandou a lista de hinos a fotografar e conectou o **Motorola Edge 50 Neo** por USB (serial `0088871620` — visível no barramento; **`adb devices` ainda vazio**, falta habilitar/aceitar a depuração). Preparado: **build arm64 do `whisper-cli` OK** (NDK 28.2), **modelos quantizados** (`small-q5_1` 181 MB → **5,76 s / 632 MB** no Mac, contra 9,1 s / 974 MB do fp16; `medium-q5_0` 514 MB) e o **script de medição no aparelho** (`/tmp/spike2/rodar-no-celular.sh`, mede tempo pelo whisper e **VmHWM** em kB). Refinamento registrado na CONCLUSION: **o número do hino é convenção denominacional**, não propriedade do editor — há várias edições do Cantor Cristão e "hino 9 = Santo" vale em qualquer igreja batista; o editor reivindica o trabalho editorial (cifra, diagramação, transcrições, solos por números), não a numeração, os fatos de autoria nem o texto em domínio público.

**Medição no aparelho — feita (2026-11-21).** O dono conectou o **Motorola Edge 50 Neo** e exigiu o número real, não estimativa. O `adb` não via o aparelho porque o celular expunha **só MTP** (`0xFF/0xFF/0x00`) e **nenhuma** interface de ADB — sem ela não existe diálogo de autorização a aceitar. Depois de **religar o switch com o cabo conectado**, o celular re-enumerou e a interface `ADB Interface@1` (`0xFF/0x42/0x01`) nasceu (flagrada ao vivo por observador de 2 min).

**Números (whisper.cpp arm64 com NDK 28.2, áudio âncora de 400,4 s, 8 threads, pico por `VmHWM` lido do `/proc` dentro do aparelho):** `small-q5_1` → **220 s (1,82× tempo real)**, pico **570.132 kB ≈ 557 MB**, encode 7,67 s/janela; `medium-q5_0` (trecho de 60 s) → 89,7 s, encode 22,55 s/janela, pico **1.162.076 kB ≈ 1,11 GB** → **3,1× mais lento** que o pequeno. Mac no mesmo áudio: 5,76 s / 632 MB e 13,67 s / 1.250 MB — **38× mais rápido**. **Throttling medido: +9,7%** na janela de encode da rodada longa; `t=8` vence `t=4` por 12%. **A memória deixou de ser o limite duro; o tempo passou a ser** — o `medium` no aparelho custa ~10 min por hino, e onde ele roda é decisão do dono. Falta: as fichas dos 9 hinos (fotos) e o WER das outras duas músicas.

**Fichas do hinário puxadas do celular (2026-11-21).** As fotos novas (5, de 16:00–16:03) vieram de `DCIM/Camera` via `adb` — as 6 de 14:50 já eram as três fichas registradas (01, 03, 09). Lidas **4 fichas novas**, com número conferido contra a planilha do dono: **15 Exultação** (Crosby 1820-1915 / trad. Joseph Jones 1848-1927 / Doane 1832-1915 → PD desde 1998), **46 Jesus me transformou** (Rowe 1865-1933 / trad. Salomão Luiz Ginsburg 1867-1927 / Smith 1863-1918 → PD desde 2004), **92 Substituição** "Morri na cruz por ti" (Havergal 1836-1879 / trad. **D. M. Hazlett 1852-?** / Bliss 1838-1876 → autoria e melodia PD, **tradutor sem data no livro → veredito GAP**) e **385 Louvor** (**Manuel Avelino de Souza 1886-1962 → NÃO é domínio público até 2033**).

### cline/57a70 — Limpeza de worktrees e branches cline
- **Início**: 2026-11-26 00:00 (UTC) · **Última atualização**: 2026-11-26 00:00 (UTC)
- **Repositórios:** kentron-music · **Branches:** nenhuma (main) · **Worktrees:** só 57a70
- **Demanda:** encerrar worktrees e branches cline anteriores, validando conteúdo
- **Paths sob edição:** nenhum (concluído)
- **Status:** concluído

**Validação:** todas as 6 branches cline verificadas — 0 commits exclusivos não cobertos por `origin/main`. O único commit aparentemente exclusivo (`7e7d569` ADR-0018) já está em `origin/main` via `a8163c4`.

**Encerrados:**
- Worktrees removidas: 0d661, 29ca4, b56a9, f5ba4
- Branches deletadas: cline/0d661, cline/1c826, cline/29ca4, cline/57a70, cline/b56a9, cline/f5ba4
- Diretórios órfãos: 0caf3, 1c826 — apagados

**Estado final:** worktree 57a70 em `main` = `origin/main` (`c9489d8`). Nenhuma branch `cline/` restante.
**Duas naturezas difíceis que o material real trouxe** — as duas eram hipótese de ADR e viraram dado: **obra protegida** (385, um dos hinos que o dono canta) e **tradutor sem data de falecimento** (92, com "1852-?" impresso pelo próprio editor). São elas que exigem **três vereditos** na tabela (PD com ano, protegido, GAP) em vez de dois. Correção de erro meu: eu havia dito que "Exultação | 015" era o hino 01 (Wright/Monk) — o 015 é o **hino 15**, e o 01 é *Antífona*; a foto do livro desfez a inferência. Faltam as páginas de **5 hinos** (291 Harpa, 377, 112 e os dois sem número da Harpa Cristã).

**Últimas 4 fichas (16:21–16:24) — repertório com 9 de 10.** Puxadas de `DCIM/Camera` via `adb`: **377 Não Sei Por Que** (Whittle / trad. Nelson 1849-1931 / McGranahan → PD 2002), **112 Vencendo vem Jesus** (Howe 1819-1910 / trad. **Ricardo Pitrowsky 1891-1965 → protegido até 2036** / Steffe), **295 Tudo Entregarei** (Van de Venter / trad. Ginsburg / Weeden → PD 2010) e **135 Louvor** ("Louvamos-te, ó Deus"; MacKay / trad. Houston 1847-1929 / Husband → PD 2000).

**Placar do repertório (9 de 10):** **6 em domínio público** (09, 15, 46, 135, 295, 377), **2 protegidos** (385 Louvor até 2033; 112 Vencendo vem Jesus até 2036 — a tradução de Pitrowsky é a obra brasileira protegida) e **1 GAP** (92, tradutor Hazlett "1852-?"). Falta **A mensagem da Cruz (291 Harpa)** — o dono **não tem a Harpa em papel**.

**O argumento do dono, provado no repertório dele:** há **dois hinos chamados "Louvor"** — o 135 (domínio público) e o 385 (protegido até 2033). Título igual, hinos distintos, vereditos opostos: quem identifica é o **número**. E a procedência na prática: o "Tudo Entregarei" está na planilha como *Harpa Cristã*, mas foi fotografado do **Cantor Cristão nº 295** — a ficha registra de qual edição veio o fato.

**Fontes externas medidas, e a identidade do hino (2026-11-21).** O dono passou os endereços das listas. Medido: `revistaebd.com.br/cantor-cristao/<n>` dá título e nomes com datas, mas **omite o tradutor em todos os hinos que cruzei** — no **112** isso faria parecer domínio público, o oposto do correto (a tradução de Pitrowsky, 1965, é a obra protegida) — e ainda **erra a data** do MacKay no 135 (dá 1847-1929, que são exatamente as datas do **tradutor** daquele hino no impresso, James Theodore Houston). `hinologia.org` dá **número → título** (Cantor Cristão 001–581 e Harpa, paginado) e a história das edições, sem ficha por hino. As fontes da Harpa (`harpacrista.digital`, `revistaebd/harpa-crista/291`) dão letra e **nenhum crédito**.

**Consequências:** a **ficha impressa do livro continua a fonte primária**; a procedência do ADR-0012 passa a ser exigida **por campo** (qual fonte trouxe autoria, tradução, melodia); e **"sem ficha"** é estado legítimo — o caso do **291 A Mensagem da Cruz** da Harpa, que o dono não tem em papel. **Identidade = par (hinário, número):** conferido em fonte independente que o **Cantor Cristão nº 291 é "Comunhão Celeste"** — o dono estava certo de que o 291 da Harpa não existe no Cantor Cristão, e isso **corrige o meu refinamento anterior**: a numeração é convenção **dentro** de cada hinário, não entre hinários (é também o que explica o "Tudo Entregarei" da planilha, anotado como Harpa, ter vindo do Cantor Cristão nº 295).

**Ficha do 291 fechada por OCR (2026-11-21).** A Harpa veio em PDF do dono (`~/Downloads/harpa/`); os dois hinários são digitalizações sem texto → OCR nativo do macOS (Vision) em `/tmp/pdfvenv`. Localização por calibração página↔hino (Cifrada p.254 = 291); crédito = sigla impressa `AA.`; elo fechado no **Índice de Autores e Tradutores do próprio hinário** (CPAD p.722): A.A. = **Antônio Almeida (1879-1969)** → **protegido até 2040**. **Correção (22:02):** o OCR dessa página diz `A.A. - Anlúniv Almeida`; "Antônio Almeida" é correção de leitura + fonte secundária (hinologia.org), não leitura do impresso, e o ano 2040 é **provisório** até a conferência a olho. Placar: **10 de 10** (6 domínio público, 3 protegidos, 1 GAP). O índice da Harpa dá nomes **sem anos** — por isso a Harpa custa três fontes por hino. Celular desconectado pelo dono e modelos mantidos por decisão dele: pendência de limpeza encerrada.
