# ADR-0062 — Separação local de stems: memória apenas avisa, não bloqueia

Status: **Aceito** pelo dono em 2026-12-20, por instrução direta no chat: *"Não podemos limitar o uso do separador de stems, apenas avisar."* Substitui parcialmente a [ADR-0028](0028-separacao-local-requisito-de-memoria.md) (a guarda dura de 4 GiB vira aviso).
Repositórios/contratos afetados: `kentron-music` — `crates/mir_engine` (`memoria`), `crates/kentron_ffi` (`diagnostico_de_memoria`, `separar_stems`), `apps/kentron_app` (`audio_import_page.dart`, `pesos_do_separador.dart`), ARBs `pt`/`en`/`es`.

## Contexto

A [ADR-0028](0028-separacao-local-requisito-de-memoria.md) decidiu, em 2026-12-01, que **sem 4 GiB livres a separação local não começa** — a tela desligava o botão "Separar stems" e a ponte repetia a recusa antes de carregar os pesos. O número veio da medição do pico de ~4,1 GiB de PSS no aparelho; a intenção era evitar a morte silenciosa do processo pelo sistema.

No uso real de 2026-12-20 (tela de Separação, 136 MB do separador baixado e instalado, 1,7–2,3 GB livres), o dono viu o botão desligado com "Memória insuficiente agora para separar localmente" e decidiu que **o app não pode limitar o uso do separador**: o aviso deve informar o risco e os números, mas a decisão de tentar é do usuário.

## Decisão

1. **A memória só avisa.** `mir_engine::memoria::avaliar` continua calculando disponível × requisito recomendado (4 GiB) e o motivo com números, mas `pode == false` significa apenas "abaixo do recomendado": **não é trava**.
2. **A tela mantém o botão acionável.** Em `AudioImportPage`, "Separar stems" fica desabilitado só enquanto separa ou enquanto o peso não está instalado; o botão continua habilitado com memória baixa. O aviso aparece em cor de alerta (não de erro), com o motivo e "Verificar de novo".
3. **A ponte não recusa por memória.** `separar_stems` deixa de checar `pode` antes de carregar os pesos; a falta de memória real aparece como erro honesto do `ort`/alocação se a inferência falhar. O caminho de cache e a conferência de sha256 dos pesos não mudam.
4. **O aviso orienta o caminho alternativo.** O texto continua dizendo quantos GB livres são recomendados, quanto há, e que o músico pode fechar outros apps, reiniciar, verificar de novo ou importar stems feitos no computador. O botão "Importar stems feitos no computador…" permanece.
5. **O aviso é só de separação local.** Baixar/instalar o peso (136 MB em disco) nunca foi bloqueado por RAM e continua liberado.

## Consequências

**Ganhos:** o usuário decide tentar mesmo em aparelhos com pouca memória livre, sem um limite que ele não pediu; o aviso continua visível com os números medidos e o caminho alternativo (stems do computador) segue à mão.

**Custos e fatos assumidos:**

- Em aparelho abaixo de ~4 GiB livres, o processo pode ser encerrado pelo sistema durante a inferência — o modo silencioso que a ADR-0028 queria evitar. O aviso torna o risco explícito; a escolha é do usuário.
- O requisito de 4 GiB não muda como recomendação (pico medido ~4,1 GiB de PSS; modelo de 136 MB, working set ~3 GB); muda apenas a consequência de não atingi-lo.
- O teste de widget "sem memória" passou a provar que o botão **continua acionável**, que o toque chega à separação e que "Verificar de novo" some com o aviso após liberar memória. O teste de `memoria` prova que abaixo do recomendado o aviso traz os números e não afirma incapacidade permanente.
- Não há mudança de schema na ponte (`MemoriaParaSeparar.pode`/`motivo` continuam), portanto não há regeneração de bindings.

## Referências e evolução

- [ADR-0028](0028-separacao-local-requisito-de-memoria.md) — requisito de memória e recusa explícita (parcialmente substituída: pontos 1–3 viram aviso).
- [ADR-0029](0029-pacote-de-stems-do-host.md) — pacote de stems do host (caminho alternativo mantido).
- [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md) — download/hash dos pesos.
- `crates/mir_engine/src/memoria.rs`, `crates/kentron_ffi/src/bridge.rs`, `apps/kentron_app/lib/src/stage/audio_import_page.dart`, `apps/kentron_app/test/audio_import_page_test.dart`.

## Emenda 1 (2026-12-23) — progresso real, confirmação, alerta de falha e leitura Android

A decisão de fundo continua: **memória avisa, não bloqueia**. Esta emenda fecha a experiência em volta disso, sem reintroduzir trava:

1. **Progresso real por chunk.** `mir_engine::stems_onnx::separar_para_diretorio_estereo_com_progresso` avisa `(chunk_idx + 1, n_chunks)` a cada bloco concluído; a ponte expõe `separar_stems_com_progresso(base_dir, caminho, sink: StreamSink<ProgressoStems>)` com `fracao` (`0.0` a `1.0`), `stems` no evento final de sucesso (inclusive cache hit) e `erro` no evento final de falha. A tela mostra `LinearProgressIndicator` determinado + **porcentagem real** (`Separando stems… N%`); não há cronômetro nem estimativa.
2. **Confirmação na memória baixa.** Quando `MemoriaParaSeparar.pode == false`, tocar em "Separar stems" abre um diálogo com os números e a opção **"Tentar mesmo assim"** (ou Cancelar). A confirmação torna a escolha explícita; a ponte continua sem recusar por memória (ADR-0062).
3. **Ícone `(i)`.** Ao lado de "Separar stems" (importação e Estudo), explica que a separação roda localmente em blocos de 7,8 s, que a porcentagem é o avanço real dos blocos, que o custo é de ~3–4 GB mesmo em músicas longas e que a tentativa pode falhar ou ser encerrada pelo Android sob pressão de RAM.
4. **Alerta de falha.** Erro do motor (ou do stream) aparece **nos dois lugares**: no texto inline existente e num `AlertDialog` "Falha na separação de stems", com o motivo e a orientação de fechar outros apps/tentar de novo/importar stems do computador.
5. **Leitura Android oficial.** No Android o app lê `ActivityManager.MemoryInfo.availMem` pelo canal `kentron/memoria` (Kotlin `MainActivity`) e avalia pela mesma política de 4 GiB via `avaliar_memoria(disponivel_bytes)`; se o canal não responder, mantém o fallback `/proc/meminfo`. iOS/desktop e testes usam o caminho anterior. A política continua num lugar só (`mir_engine::memoria`).

**Medição no emulador (2026-12-23, AVD arm64 Android 16, `-memory`):**

| RAM configurada | `availMem` lido pelo canal | `pode` | Efeito na tela |
|---|---|---|---|
| 2 GB (pouca) | 961.785.856 B (0,90 GiB) | `false` | aviso + confirmação "Tentar mesmo assim" |
| 4 GB (média) | 1.943.007.232 B (1,81 GiB) | `false` | aviso + confirmação (o Android reserva ~2 GB; não é defeito da leitura) |
| 8 GB (suficiente) | 6.205.534.208 B (5,78 GiB) | `true` | sem aviso; separação direta |

`flutter test integration_test/memoria_android_test.dart` passou nos três AVDs (o teste imprime `ANDROID_MEMORIA` e exige coerência `pode ⇔ disponível ≥ 4 GiB`). O aparelho físico não estava disponível; a prova física da separação com o modelo continua pendente. O teste de widget cobre a progressão 0% → 42% → 84% → resultado, o diálogo `(i)`, a confirmação/cancelamento e os dois caminhos de falha (exceção e evento `erro`).

## Emenda 2 (2026-12-31) — o recomendado passa a 2 GiB livres

A tela ainda dizia que a separação usa de 3 a 4 GB e pedia 4 GB livres. O dono viu o texto no celular e
pediu: *"Faça a correção da informação"*.

O número de origem era o pico de ~4,1 GiB, de antes de o `ConstantFolding` do `ort` ser desligado. Medido
em 2026-12-29: 1,5 GB numa música inteira no celular do dono (7,6 GB) e, no Mac, pico de 1,83 GiB.

1. O requisito recomendado (`REQUISITO_SEPARACAO_BYTES`) passa de 4 GiB para **2 GiB**. A folga sobre o
   medido é pequena de propósito: o número avisa, não bloqueia.
2. O `(i)` passa a dizer que a separação usa cerca de 2 GB.

As medições da Emenda 1 ficam como foram feitas. Com o limite novo, o emulador de 2 GB continua avisando
(0,90 GiB livres) e o de 4 GB também (1,81 GiB). Em iPhone com pouca memória o aviso deixa de aparecer
entre 2 e 4 GiB livres; o pico não foi medido lá.

