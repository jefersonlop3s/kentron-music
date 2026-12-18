# ADR-0043: o evento da agenda ganha histórico de revisões

**Data:** 2026-12-18. **Gatilho:** o dono pediu "Ataque b" depois do fechamento de (a), (c), (d) e (g) da ADR-0040; (b) era o ponto 7 — o evento que ainda comparava só por texto, copiava `<id>-minha` e lembrava o "manter a minha" só em memória.

## O que foi decidido

A ADR-0043 aplica ao evento a mesma ideia da ADR-0040, sem tocar no formato de `setlists/<id>.json`:

- **revisão** = o JSON canônico do evento (`eventoParaTexto`/`EventoRecebido.paraTexto`); identidade = sha256 (`crypto`), com `pai`, origem (`anterior`, `local`, `banda`), `autor`, `em` e `pendente`;
- **histórico** = `setlists/<id>.revs` (schema 1; `id` conferido; leitura valida hash, duplicata, atual e origem; arquivo adulterado é erro, não vazio);
- **limites**: 20 revisões, 8 pendentes no total, 4 pendentes por autor; a revisão em uso nunca sai;
- **envio**: `hash`/`pai` passam a viajar também para evento e a caixa os guarda (só com forma de revisão);
- **recebimento**: evento novo com obras entra e vira atual; evento existente garante o histórico (evento atual como `anterior`, edição local como `local`), texto repetido/decidido é `igual`, texto inédito entra pendente sem alterar o `.json`, sem obras `aguardaObras`; com "aceitar sozinha a atualização" ligada e pai = atual, entra sozinho;
- **decisão**: "Usar o da banda" grava o evento e move a `atual` **sem cópia `<id>-minha`**; "Manter o meu" grava `pendente: false` no `.revs` (sobrevive a fechar o app);
- **tela**: `RevisoesDoEventoPage` lista as revisões com etiquetas Em uso/pendente e **Usar esta**; botão de histórico no editor de evento;
- **Backup**: `setlists/*.revs` entra no catálogo como agenda; `load_setlists` continua lendo só os `.json`.

## O que foi implementado

| arquivo | mudança |
|---|---|
| `apps/kentron_app/lib/src/stage/evento_da_agenda.dart` | `EventoRecebido` e `eventoParaTexto` extraídos de `cifras_recebidas.dart` (re-exportados para não quebrar chamadas) |
| `revisoes_do_evento.dart` | modelo, `RepositorioDeRevisoesDoEvento` (`.revs`, `garantirComEvento`, validar/ler/salvar/remover), `listarHistoricoDoEvento`, `usarRevisaoDoEvento`, limites |
| `cifras_recebidas.dart` | `_aplicarEvento`, `manterDaBanda` e `_trocarEvento` com histórico; sem `_idDaCopia`; `RepositorioDeRevisoesDoEvento` injetável |
| `cifras_sincronizadas.dart` | sem `_mantidas` (decisão no disco); `enviarEvento` manda `hash`/`pai` |
| `cifras_da_banda.dart` | caixa guarda `hash`/`pai` de evento também |
| `enviar_a_banda.dart` | decisão do evento usa aviso/mensagem de histórico; parentesco do evento tem texto próprio |
| `revisoes_do_evento_page.dart` + `agenda_editor_page.dart` | página do histórico do evento e botão `agenda-historico` no editor |
| `crates/kentron_ffi/src/backup.rs` | catálogo inclui `.revs` na agenda; teste novo no catálogo |
| `pubspec.yaml` | `crypto: ^3.0.8` direto (já estava no lock como transitivo) |
| ARBs pt/en/es | `eventoHistoricoTitulo`, `eventoHistoricoVazio`, `eventoRevisaoOrigemLocal`, `eventoRevisaoUsada`, `bandaDecidirAvisoHistoricoEvento`, `bandaDecidirUsadaNoHistoricoEvento`, `bandaDecidirAtualizacaoEvento`, `bandaDecidirOutroCaminhoEvento` |

## Provas

- `revisoes_do_evento_test.dart`: sha256, gravar/ler/recusar id, integridade (texto adulterado, schema, id, atual ausente, duplicata), limites (cota por autor + atual protegida), evento pendente sem mudar o atual, aceitar sozinha com pai na atual, edição local como revisão local.
- `revisoes_do_evento_page_test.dart`: lista, etiquetas Em uso/pendente, `Usar esta` chama a operação e devolve o evento novo.
- Testes existentes atualizados: `decisao_da_cifra_retida_test.dart` (evento sem cópia; revisão anterior no `.revs`; histórico ao lado da agenda; manter sobrevive a novo sincronizador), `cifras_recebidas_test.dart` (retida grava histórico), `cifras_sincronizadas_test.dart` (hash do evento), `decidir_na_tela_test.dart` (avisos/parentesco do evento), `cifras_da_banda_test.dart` (hash/pai de evento), `cifra_da_banda_pela_ascendencia_test.dart` (evento no-op não cria biblioteca).
- `backup.rs`: teste de catálogo confere `culto.revs` na categoria agenda; `cargo test -p kentron_ffi backup::` verde.
- Validação no host: `flutter analyze`; suíte Flutter completa (**885 verdes, 5 pulados**); `scripts/ci-local.sh` completo verde (inclui Rust, licenças, APK debug arm64); refs/ADR/docs/ARB/l10n.
- **Mutação:** retirar o `salvar` do histórico no fim de `manterDaBanda` para evento fez `manter a minha, para um evento, fica gravado no histórico e sobrevive a fechar o app` falhar (`Expected: false, Actual: <true>`); arquivo restaurado e suíte verde.

## Limites declarados

- Não implementados nesta fatia: fixar/apagar revisão de evento e comparação visual linha a linha do evento (o diálogo já mostra nome, data e obras; a página lista e permite usar).
- A edição local só vira revisão `local` quando o histórico é tocado (abertura da página, recebimento/decisão da banda), não a cada gravação.
- App antigo ignora `.revs`; continua lendo o evento atual, mas não conhece o histórico/decisões (não há volta de versão que preserve o histórico de evento).
- Não medido em aparelho físico/LAN (segue N-4/D2) nem o tamanho de histórico com muitos eventos.

## Referências

- [ADR-0043](../adr/0043-historico-de-revisoes-do-evento.md) · [ADR-0040](../adr/0040-versionamento-de-cifras-por-revisao.md) (ponto 7) · [ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)


## Segunda fatia — fixar/soltar/apagar e comparação visual (2026-12-18)

- `RevisaoDeEvento.fixa` (aditivo no `.revs`; ausência = `false`); `HistoricoDoEvento.limitar()` poupa a fixa e a atual nas três podas (cota por autor, pendentes, total).
- `fixarRevisaoDoEvento` e `apagarRevisaoDoEvento` em `revisoes_do_evento.dart`: fixar/soltar grava e reaplica a poda ao soltar; apagar recusa a revisão em uso e a fixa (`StateError`).
- `RevisoesDoEventoPage`: menu por revisão com **Usar esta**, **Comparar com o em uso** (quando há atual), **Fixar/Soltar** e **Apagar** (confirmação; item desabilitado com motivo para a em uso e a fixa). `linhasLegiveisDoEvento` monta as linhas legíveis do evento e a comparação reusa `ComparacaoDeRevisoesPage`; "Usar esta" na comparação chama a adoção e fecha com o evento novo.
- 4 chaves ARB novas em pt/en/es: `eventoRevisaoComparar`, `eventoRevisaoApagarTitulo`, `eventoRevisaoApagarCorpo`, `eventoRevisaoNaoApagaEmUso`.
- Testes: `revisoes_do_evento_test.dart` (fixar/soltar/apagar, proteção da em uso e da fixa, poda com fixa), `revisoes_do_evento_page_test.dart` (menu, confirmação, recusas e comparação com "Usar esta").
- **Validação:** `scripts/ci-local.sh` completo verde (Flutter **890 verdes, 5 pulados**, Rust, licenças, APK debug arm64), `flutter analyze`, ARBs/l10n, refs/ADR/docs.
- **Mutação:** retirar a recusa de apagar a revisão fixa em `apagarRevisaoDoEvento` fez o teste de fixar/soltar/apagar reprovar (`Expected: throws <Instance of 'StateError'>`); restaurado, verde.
- Continua fora: aparelhos físicos/LAN (N-4/D2) e medição de histórico com muitos eventos.
