# ADR-0060: Anotação pessoal por obra no Estudo: texto livre, só neste aparelho

**Status**: **Aceito** pelo dono em 2026-12-19 ("Aceito a ADR-0060 como está"), **sem alterar a redação**: os três pontos de "O que o dono decide" ficam **como recomendados** (limite de 20 000 caracteres; a anotação entra no backup; obra inteira, sem âncora). Proposto no mesmo dia, a pedido dele ("Abra a ADR só da anotação pessoal por obra. Sim... Fechamos só com anotações locais, do músico para ele mesmo"). **Implementado em 2026-12-19** (seção "Estado da implementação" ao fim).
**Emenda 1 (decisão do dono, 2026-12-25):** *"Sim, vale a pena e é útil ao músico.. podemos ter informações que o modo maestro/direção não mostraria"*. A anotação ganha um segundo lugar além do Estudo (§7): o **Palco**, em uma linha acima da cifra, desligada até a pessoa ligar. A linha é de quem toca, e o modo de direção não a mostra. Começa pela anotação; o instrumento da pessoa no evento entra quando ela já disse quem é. Timbre e pressão sonora, pedidos em 2026-12-11 ([E-004](../epics/E-004-previa-navegavel-das-telas.md)), esperam o app ter esses dados. O §4 e o §8 não mudam: nada disso sai do aparelho. E-016, F1.8.
**Data**: 2026-12-19
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-005](../epics/E-005-integracao-do-motor-no-app.md) (delta (b) da prévia: "notas de ensaio" do Estudo)
**Relaciona-se com**: [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) e [ADR-0048](0048-estudo-guiado-preferencias-persistidas.md) (o Estudo e o padrão de falha de gravação), [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) (backup por pasta de obra), [ADR-0039](0039-enviar-a-cifra-a-banda.md) (o canal que **não** pode levar a anotação), [ADR-0023](0023-inventario-de-telas-e-navegacao.md) e [ADR-0024](0024-previa-de-telas-em-mock.md) (origem no brief de 2026-11-30)

## Contexto

**De onde veio.** Do brief de frontend do dono (2026-11-30, Google Stitch). A tela "Estudo, ensaio pessoal" tem um cartão **"Minhas Anotações de Ensaio"**, marcado *Salvo Local* e *Visível para: Você*, e, abaixo, um interruptor **"Sincronizar minhas anotações com a Banda"**. Outras duas aparições no mesmo brief são coisas distintas: a **"Anotação Técnica do Regente"** presa a um compasso (autoria do regente, destino coletivo) e a política de banda **"Sincronização de Anotações Pessoais de Ensaio"**. Hoje só sobrevive o texto do interruptor, no mock da tela de Banda (`band_screen.dart`); o PENDING registrou o resto como "campo novo de domínio, sem épico" em 2026-12-01, quando a tela real do Estudo saiu do mock.

**O que o dono decidiu agora.** Fechar **só** a anotação pessoal, **local, do músico para ele mesmo**. Compartilhar com a banda e a anotação do regente ficam **fora** desta ADR e dependem do E-006.

**O que o app já tem** (verificado no código):
- A obra vive numa pasta `<id>/` da biblioteca (`meta.json`, `song.cho`, `revisoes/`, `score.musicxml`, `tabs/`). O id é estável: `renomear_obra` não o muda.
- O **backup** trata a pasta da obra como um item, somando os bytes recursivamente (`backup.rs`, catálogo de itens "texto"). Um arquivo novo dentro da pasta, portanto, **viajaria sem ninguém decidir**; isso precisa de decisão e de teste, não de acaso.
- O **envio à banda** e a **projeção** não leem a pasta: `carregar_da_biblioteca` devolve só o texto da cifra (`song.cho`). Uma anotação em arquivo separado não vaza por esses caminhos, **desde que continue separada**.
- A ponte escreve por **arquivo temporário e `rename`** (padrão já em uso) e protege o id com `id_de_arquivo` (a categoria IDOR da auditoria de segurança).
- O `StudyPage` já recebe `obraId` (anulável: estudo de gravação avulsa pode não ter obra).

## Decisão

1. **O que é.** Um **texto livre por obra**, do músico para ele mesmo, guardado **só neste aparelho**. Uma anotação por obra, para a obra inteira. Sem formatação rica, sem anexos, sem âncora em compasso ou seção, sem autoria, sem sincronização.
2. **Onde mora.** `<id>/anotacoes.json`, ao lado do `meta.json`:
   ```json
   { "versao": 1, "texto": "…", "atualizado_em": "2026-12-19T20:00:00Z" }
   ```
   O campo `versao` existe para que um dia entrem âncoras (compasso, seção) **sem migrar** o que já foi escrito; esta ADR não as cria. **Texto vazio apaga o arquivo** (não ficam arquivos vazios). **Limite de 20 000 caracteres**: acima disso a gravação é **recusada com aviso**, não truncada em silêncio.
3. **Quem escreve.** A **ponte Rust**, não o Dart: duas funções, `ler_anotacao_da_obra(base_dir, id)` e `salvar_anotacao_da_obra(base_dir, id, texto)`, com `id_de_arquivo` antes de montar o caminho, exigência de que a pasta da obra **já exista** (a anotação nunca cria obra) e escrita atômica. O Dart só chama. O custo, assumido, é regerar os bindings da ponte.
4. **Privacidade como invariante, com teste.** A anotação **nunca** entra em: envio à banda (ADR-0039), projeção por URL, exportação OpenLyrics/ChordPro, nem em qualquer pacote para terceiros. O teste prova pelo caminho real: obra com anotação enviada/exportada, e o conteúdo da anotação **não aparece** na saída.
5. **Backup.** **Entra** no backup e na restauração, como arquivo da pasta da obra (é dado do usuário: perder o que escreveu seria perda real). A restauração a trata como qualquer arquivo da obra: se difere do que já está no aparelho, aparece como **conflito por arquivo**, e a escolha é do músico (comportamento atual do ADR-0034, sem regra nova). Um teste prova a ida e a volta.
6. **Ciclo de vida.** Renomear a obra **mantém** a anotação (o id não muda). **Remover a obra remove a anotação junto** (apaga a pasta); o texto da confirmação de remoção deve dizer isso. Um **arquivo ilegível** (JSON quebrado) **não é apagado nem sobrescrito em silêncio**: é movido para `anotacoes.json.corrompido`, a tela avisa e abre vazia.
7. **Na tela.** No **Estudo**, um cartão **"Minhas anotações"** recolhível, abaixo do bloco de acordes, com uma linha de estado **"Salvo neste aparelho"**. Grava sozinho **com atraso curto depois da última digitação** e ao sair da tela, sem botão de salvar. Falha de gravação **avisa por SnackBar e mantém o texto na sessão** (o mesmo padrão da ADR-0048). **Só aparece quando há `obraId`**: estudo sem obra não mostra o cartão. Textos em pt, en e es.
8. **Fora, e por que fica fora.** (a) **Compartilhar com a banda**: precisa de regra de consentimento por anotação e do canal do E-006; o interruptor do brief **não** é construído, e o texto "Visível para: Você" do desenho passa a ser a única situação, sem rótulo. (b) **Anotação do regente por compasso**: tem autoria e destino coletivo, e pertence ao E-006 (cues). (c) **Âncora em compasso/seção** e **tablatura**: dependem do MusicXML renderizado (R1.1). Cada uma exige ADR própria.

## Provas exigidas na implementação

- **Rust:** ida e volta; id com `..`, `/` ou `\` recusado; obra inexistente recusa e **não cria pasta**; texto vazio apaga o arquivo; limite recusa sem truncar; JSON quebrado vai para `.corrompido` e a leitura devolve vazio; **mutação** (sem o guard do id; sem a recusa de obra inexistente) reprovando.
- **Backup:** a anotação vai no `.zip` e volta na restauração; conflito listado por arquivo.
- **Privacidade:** o envio, a projeção e a exportação **não** carregam o texto da anotação.
- **Dart:** o cartão aparece só com `obraId`; grava com atraso e ao sair; falha de gravação avisa e mantém o texto; **mutação** (grava sem esperar; some quando falha) reprovando; l10n nos três idiomas sem chave solta.
- **Aparelho:** captura no Android e no iOS, com os dispositivos encerrados depois.

## O que o dono decide

1. **O limite de 20 000 caracteres.** Recomendo manter: é bem mais que uma cifra anotada e impede o arquivo de crescer sem teto. Dizer outro número é só trocar a constante.
2. **A anotação entra no backup** (recomendado: sim). A alternativa é deixá-la fora do backup para ser "só deste aparelho" no sentido estrito; o custo é perdê-la ao trocar de aparelho.
3. **Obra inteira, sem âncora** (recomendado para esta primeira entrega). Se você quer anotação presa a uma **seção** já agora, a ADR muda de tamanho: precisa de um identificador estável de seção, que hoje a cifra não garante.

## Consequências

**Ganhos:** o músico anota o que importa no ensaio (o exemplo do brief: *"entrada suave no verso 2, dinâmica sobe no refrão final"*) sem inventar um modelo de compartilhamento; o formato nasce versionado e pronto para âncoras; a privacidade vira teste, não promessa; nada do que já existe muda de comportamento.

**Custos assumidos:** regerar os bindings da ponte; duas funções novas na superfície da ponte (entram no inventário da auditoria de segurança, categoria de acesso por id); a anotação **não** acompanha a obra se o músico trocar de aparelho **sem** passar pelo backup; sem sincronização, duas pessoas da banda anotando a mesma obra não se veem, por decisão.

**Alternativas consideradas:** (a) **guardar no `ajustes.json`** (descartada: ele é de preferências globais, e uma anotação por obra viraria um mapa crescente num arquivo lido a cada abertura); (b) **gravar pelo Dart**, sem a ponte (descartada: duplicaria o guard do id e a escrita atômica fora do lugar onde a auditoria os procura); (c) **dentro do `song.cho` como comentário ChordPro** (descartada: misturaria texto do músico com a cifra que viaja para a banda e para a projeção, justamente o vazamento que o item 4 proíbe; e a anotação passaria pelo histórico de revisões da ADR-0040); (d) **construir já o interruptor de sincronizar** (descartada por decisão do dono).

## Estado da implementação

Entregue em 2026-12-19, em dois commits na `main` local (ponte Rust; cartão e aviso de remoção). Provas, uma a uma:

- **Rust** (`crates/kentron_ffi/src/anotacao.rs`, 13 testes): ida e volta com acento e quebra de linha; id com `..`, `.`, `/`, `\`, `c:x`, vazio e só espaço recusado, e nada escrito fora da biblioteca; obra inexistente (e pasta que não é obra) recusa sem criar pasta; vazio apaga, e apagar o que não existe não é erro; limite conta **caracteres** (20 000 com acento aceitos, 20 001 recusados, o gravado antes fica); JSON quebrado vai para `.corrompido` e abre vazio; sem temporário esquecido. **Sete mutações** reprovadas: sem o guard do id, sem exigir obra, truncar em vez de recusar, apagar em vez de preservar o ilegível, vazio que não apaga, versão futura aceita, outro módulo lendo o arquivo.
- **Backup:** a anotação vai no `.zip`, volta na restauração e o conflito é listado **por arquivo** (`obra-a/anotacoes.json`); sem decisão a local fica, decidido a do backup substitui. A biblioteca restaurada abre.
- **Privacidade:** pelo ciclo real da obra (criar, editar a cifra, renomear, remover) o texto da cifra nunca contém a anotação, renomear e editar a cifra a mantêm, remover a leva; e um teste prende que **nenhum outro módulo** dos quatro crates referencia `anotacoes.json`: quem passar a ler o arquivo para enviar, projetar ou exportar reprova e é obrigado a abrir ADR.
- **Dart** (`anotacao_da_obra_test.dart`, 12 testes; `library_page_remocao_test.dart`, 4): cartão só com `obraId`; grava uma vez, depois da pausa, com o texto final; grava ao sair e ao ir para segundo plano; falha avisa (linha de estado **e** SnackBar) e mantém o texto; acima do limite não grava nem corta, e o limite conta pontos de código (emoji); leitura que falha trava o campo e não grava nem na saída. **Onze mutações** reprovadas (7 do cartão, 4 da remoção). Duas mutações iniciais sobreviveram e viraram correção do teste (a condição de segundo plano mal mutada; a falha que só exigia o SnackBar).
- **l10n:** `check_arb` sem aviso novo, `verificar_l10n --tudo` limpo; pt, en, es e pt-PT.
- **Aparelho** (emulador Android `kentron`, arm64; simulador iPhone 18 Pro, iOS 27.2; builds debug por `flutter run`): em ambos o cartão aparece no Estudo, o texto digitado vira `anotacoes.json` (`versao` 1, texto, `atualizado_em` UTC) sem tocar em botão, **volta depois de encerrar e reabrir o app**, e remover a obra mostra a confirmação que diz que a anotação vai junto (no Android confirmada: a pasta inteira sumiu). Dispositivos encerrados depois (`adb devices` vazio, 0 simuladores). O Android foi emulador, não aparelho físico.

**O que a implementação decidiu além da redação** (revisável pelo dono):

1. **Versão desconhecida** (`versao` ≠ 1, arquivo de um app mais novo): a leitura **recusa com erro**, não move nem sobrescreve, e a tela trava o campo. Tratar como ilegível moveria para `.corrompido` o que é válido para outra versão.
2. **Confirmação ao remover:** a Biblioteca **não tinha** confirmação nenhuma. Em vez de criar uma para toda remoção (mudaria o fluxo de quem não tem anotação), ela aparece **só quando a obra tem anotação** (ou quando a anotação não pôde ser lida: perguntar a mais custa um toque, apagar sem avisar custa o texto). *Desde 2026-12-25 ([E-016](../epics/E-016-experiencia-de-uso.md) F0.7), remover tem volta: “Desfazer” traz a anotação junto com a obra, e a pasta só é apagada quando o aviso fecha. A confirmação continua.*
3. **Sem `maxLength` no campo:** o Flutter cortaria o texto colado. Acima do teto a tela não grava e diz quanto passou.
4. **Gate de segurança:** `anotacao.rs` entrou no inventário (`PONTES`); descobriu-se que `revisoes.rs` e `acervo.rs` nunca estiveram, registrado como GAP no PENDING.

## Referências

- Origem: brief de frontend de 2026-11-30, telas "Estudo, ensaio pessoal" e "Banda, conexão P2P" (fora do repositório, em `Develop/Projects/brief - kentron/`).
- [PENDING](../PENDING.md) (delta (b) da prévia, E-005) · [CHANGELOG](../../CHANGELOG.md)
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a resposta 4 do dono virou a emenda 1 (a anotação também no Palco). Vínculo de 2026-12-25.
