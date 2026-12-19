# ADR-0043: Histórico de revisões do evento da agenda — o evento também decide pela sua própria história

**Status**: **Aceito pelo dono em 2026-12-18** ("Ataque b" para o ponto 7 da ADR-0040, confirmado depois como "a 43, já aceita") e **implementado** na fatia do evento (histórico em `setlists/<id>.revs`, sem cópia `-minha`, `manter` persistente, página com usar/comparar/fixar/soltar/apagar).
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-006 · Palco conectado](../epics/E-006-palco-conectado.md) (F5.1, o conteúdo do evento)
**Relaciona-se com:** [ADR-0040](0040-versionamento-de-cifras-por-revisao.md) (o ponto 7 deixou o evento para esta ADR; a mesma ideia de revisão/atual/cópia é aplicada aqui), [ADR-0039](0039-enviar-a-cifra-a-banda.md) (§4 e §5: o que viaja, o caixa e a decisão do músico), [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) (o Backup leva a agenda) e [ADR-0035](0035-sessao-ao-vivo-na-lan.md) (a sessão não leva o evento; ele vem da agenda local).

## Contexto

A ADR-0040 resolveu a **cifra** da obra: cada gravação é uma revisão que fica, a obra aponta a `atual`, a banda manda `hash`/`pai` e a decisão do músico é gravada. O **ponto 7** dessa ADR deixou o **evento da agenda** de fora, e o que ficou no código até 2026-12-18 é o desenho antigo da ADR-0039 §5:

- a comparação do evento recebido é **texto igual × texto diferente** (`AplicadorDeCifras._aplicarEvento` compara `eventoParaTexto` com o do aparelho);
- quando o evento da banda difere, `usarDaBanda` **cria uma cópia `<id>-minha`** com o nome `<nome> (a minha)` antes de gravar o da banda;
- o "manter a minha" é lembrado só **em memória** (`_mantidas` no `SincronizadorDeCifras`): a pergunta volta depois de fechar o app, porque o evento não tinha onde guardar a decisão;
- o evento que a banda mandou não entra em histórico nenhum; o músico que usa o da banda perde a versão anterior a não ser que ache a cópia `-minha` na agenda;
- `hash` e `pai` que a obra já usa (ADR-0040, fatia 4) eram descartados para eventos na caixa de cifras.

O custo desse desenho é o mesmo que a ADR-0040 mediu para a cifra: versão por duplicação, decisão volátil e nenhuma história para voltar.

## Decisão

### 1. A revisão do evento é um retrato imutável do JSON canônico

- O texto canônico do evento é o mesmo que já viaja e já é comparado: `eventoParaTexto`/`EventoRecebido.paraTexto` (JSON de campos em ordem fixa: `id`, `nome`, `data`, `tipo`, `execucoes`, `participantes`).
- A **revisão** é esse texto; o identificador é o **sha256** desse texto (o mesmo `revDeEnvio` de 64 hex minúsculos que a obra usa). Texto igual é a mesma revisão: não nasce revisão vazia nem duplicada.
- Cada revisão guarda: `rev`, `texto`, `pai` (quando conhecido), `origem` (`anterior`, `local` ou `banda`), `autor` (a chave autenticada do par, quando veio da banda), `em` (texto livre, o núcleo não tem relógio) e `pendente` (`true` enquanto o músico não decidiu uma versão da banda).
- O evento guarda também **qual revisão está em uso** (`atual`). É o texto de `setlists/<id>.json` que a agenda, o Modo Palco e o relatório de uso leem.

### 2. Onde fica: ao lado da agenda, sem mudar quem lê os eventos

- O evento atual continua em `setlists/<id>.json`, **sem mudança de formato**: leitor, agenda, repetir último evento, ICS, relatório de uso e app antigo seguem iguais.
- O histórico mora em `setlists/<id>.revs` (extensão própria; `@` não entra no id e `.revs` não colide com `<id>.json`). O id é conferido por `idDeCifraValido` antes de virar caminho; o arquivo tem `schema_version: 1`, `id`, `atual` e `revisoes` completas.
- O leitor de agendas (`load_setlists`) e o app antigo ignoram `.revs` (não é `.json`), então uma base nova não quebra a agenda de um app antigo. O Backup do Kentron passa a incluir `setlists/*.revs` na categoria **agenda** (restaurar leva o histórico junto); um Backup restaurado num app antigo mantém o evento atual e ignora o histórico, que é o limite declarado desta compatibilidade.
- Leitura do histórico confere: `schema_version`, `id` esperado, `rev` igual ao sha256 de `texto`, `pai` com forma de revisão, `origem` conhecida, sem `rev` repetido e `atual` presente. Arquivo adulterado ou ilegível é **erro** (não vira histórico vazio em silêncio): o aplicador recusa a entrada e a decisão falha; a agenda atual não é tocada.

### 3. O que a banda manda e o que o músico decide

- O envio de evento passa a levar `hash` e `pai` como o de obra (ADR-0040 §5); a caixa de cifras guarda os dois também para `evento` (só valores com a forma de revisão). Quem recebe **não acredita** no par declarado para além do texto: recalcula o hash; o `pai` só vale se o hash declarado conferir.
- **Evento novo (não existe na agenda):** com todas as obras já na biblioteca, grava o evento e cria o histórico com a revisão da banda como `atual` (`origem banda`, `autor` da chave, `em`). Sem alguma obra, continua `aguardaObras`, sem gravar nem o evento nem o histórico.
- **Evento que já existe:**
  - o histórico é garantido antes da comparação: se ainda não existe, nasce com o evento atual como `anterior`; se o `setlists/<id>.json` mudou por edição local, a edição entra como revisão `local` e move `atual`;
  - texto da banda **igual** ao atual: nada a perguntar; se havia uma revisão pendente desse mesmo texto, ela vira decidida (`igual`);
  - texto da banda **diferente** e já presente no histórico: se a revisão está decidida, `igual`; se está pendente, `retida`;
  - texto inédito: entra no histórico com `origem banda`, `autor` = chave autenticada do par, `em`, `pai` declarado (quando válido) e `pendente: true`; `atual` e `setlists/<id>.json` **não mudam**; o aparelho devolve `retida` com a classe `atualizacao` (quando o `pai` é a `atual`) ou `outroCaminho`;
  - com a opção "aceitar sozinha a atualização" ligada e a revisão sendo uma atualização (pai = atual), a revisão entra como `atual`, o evento é salvo e a anterior fica no histórico. Vale a mesma regra da ADR-0040: opção do músico, desligada por padrão; outro caminho sempre pergunta.
- **Decisões:**
  - "Usar o da banda" (`usarDaBanda`): grava o evento da revisão escolhida via `salvar_evento_agenda` (a ponte confere as obras e a consistência do evento) e move `atual` no histórico. **Não cria mais a cópia `<id>-minha`**; a versão anterior continua no histórico, e `DecisaoAplicada.copia` fica `null`.
  - "Manter o meu" (`manterDaBanda`): marca a revisão da banda como `pendente: false` no histórico, sem tocar o evento atual; a decisão **sobrevive a fechar o app**, o sincronizador novo lê o histórico e devolve `igual` (a pergunta não volta para a mesma versão; uma versão diferente da banda entra como revisão nova e pergunta).
  - Se a gravação do evento falhar depois de mover o histórico, o histórico é restaurado ao estado anterior e a decisão devolve `falhou`; o evento atual segue o de antes.

### 4. Limites e tela

- O histórico do evento tem os mesmos limites de retenção da cifra (constantes próprias): **20 revisões** no total, **8 pendentes** no total e **4 pendentes por autor** (`OrigemDaRevisaoDeEvento.banda` com o mesmo `autor`). A revisão em uso não sai; as pendentes de outros autores não são expulsas por um autor só; se só sobram protegidas, o histórico passa do limite.
- `RevisoesDoEventoPage` lista as revisões do evento (mais nova primeiro) com origem (`anterior`, `local`, `banda`), autor, data, etiqueta **Em uso** e **Da banda, esperando você**. O músico pode **Usar esta** numa revisão que não é a atual; a tela grava pela ponte, atualiza o histórico e devolve o evento novo ao editor. O botão de histórico fica no editor de evento existente (`agenda-historico`). O diálogo de decisão do cartão "Cifras da banda" continua sendo o lugar de **decidir agora** a versão retida; a página de histórico é o lugar de voltar a qualquer uma depois.
- **Fixar/apagar e comparação visual (entregues em 2026-12-18):** a revisão do evento tem `fixa` (a poda e o apagar não a levam), o menu da página tem **Fixar/Soltar**, **Apagar** (com confirmação; a em uso e a fixa não saem) e **Comparar com o em uso** (as duas versões viram linhas legíveis — nome, data, tipo, obras com tom/versão/escala, participantes — e passam pela diferença linha a linha de `ComparacaoDeRevisoesPage`, com **Usar esta**). O que fica fora de qualquer fatia futura é só o que depende de aparelho físico/LAN (N-4/D2) e a medição de histórico grande.

## Pressupostos declarados

- **Uma agenda local por biblioteca**, como já vale para os eventos; o histórico é um arquivo por evento ao lado de `setlists/`.
- **Evento são poucos e pequenos** (nome, data, tipo, lista de obras e participantes): o histórico completo em JSON é barato; não foi medido o piso de disco de um histórico de mil eventos.
- **Compatibilidade para frente:** um app antigo ignora `.revs`; por isso não lê histórico nem decisões, mas continua lendo o evento atual. Não há volta de versão que preserve o histórico de evento.

## Consequências

**Ganhos**

- O músico que usa o evento da banda **não perde o dele**: a versão anterior fica no histórico e volta por "Usar esta"; não há mais lixo `<id>-minha` na agenda.
- "Manter o meu" deixa de ser lembrado só enquanto o app está aberto: a decisão fica no disco e sobrevive a fechar/reabrir.
- Revisão repetida da banda não duplica nem pergunta de novo; atualização que parte da atual pode ser aceita sozinha se o músico ligou a opção; `hash` e `pai` de evento passam a viajar.
- O Backup leva o histórico de evento junto com a agenda.

**Custos e limites**

- Um arquivo `.revs` por evento no `setlists/`, com o texto de cada revisão (até 20); o Backup fica um pouco maior e o leitor antigo ignora esse arquivo.
- Mais um formato para manter (`schema_version: 1` do `.revs`) e a validação de integridade dele; o histórico do evento não usa o `notation_bundle` porque eventos são JSON de agenda na ponte, e a lógica de decisão do evento já vive no app.
- A edição local do evento só entra como revisão `local` quando o histórico é próximo tocado (abertura da página ou recebimento/decisão da banda); não é um registro contínuo de cada digitada.
- O limite de 20/8/4 pode descartar revisões antigas não atuais e decididas; a atual e as protegidas ficam.
- Não foi medido o tamanho de um histórico real de eventos nem o número de eventos por biblioteca.

## Validação exigida (ao implementar)

- **Revisão pela chave/texto:** texto adulterado no `.revs` não abre; hash é o sha256 do texto canônico; evento cuja `rev` não confere é recusado.
- **Nunca cópia:** usar o evento da banda não cria `<id>-minha`, mantém a anterior no histórico e a próxima rodada vê o da banda como `igual`.
- **Decisão persistente:** manter o meu grava `pendente: false` no `.revs`; um aplicador/sincronizador novo sobre o mesmo disco não pergunta de novo; versão diferente pergunta.
- **Pendente e atual:** receber evento diferente da banda deixa o `.json` intacto e a revisão pendente no histórico; sem as obras, `aguardaObras` e nada é gravado.
- **Limites:** cota por autor não expulsa os outros; a atual nunca sai; total 20/pendentes 8.
- **Backup:** `setlists/*.revs` entra no catálogo como agenda; o leitor de agendas ignora `.revs` e lê só os eventos `.json`.
- **Provas:** testes de tela e de widget, testes com a ponte real em diretório temporário e mutação para as regras principais.

## Estado da implementação (2026-12-18)

Feita a fatia completa do evento no app:

- `apps/kentron_app/lib/src/stage/evento_da_agenda.dart` (texto canônico e `EventoRecebido`), `revisoes_do_evento.dart` (modelo, arquivo `.revs`, validação, limites, `garantirComEvento`, `usarRevisaoDoEvento`, `listarHistoricoDoEvento`), `revisoes_do_evento_page.dart` (lista e "Usar esta") e o botão de histórico no editor de evento (`agenda_editor_page.dart`);
- `cifras_recebidas.dart`: `_aplicarEvento`, `manterDaBanda` e `_trocarEvento` passam pelo histórico; sem cópia `-minha`; `AplicadorDeCifras` aceita `RepositorioDeRevisoesDoEvento` injetável;
- `cifras_sincronizadas.dart`: remove `_mantidas` (a decisão agora é no disco) e manda `hash`/`pai` no `enviarEvento`; `cifras_da_banda.dart`: caixa guarda `hash`/`pai` para evento também;
- ARBs: novas chaves `eventoHistoricoTitulo`, `eventoHistoricoVazio`, `eventoRevisaoOrigemLocal`, `eventoRevisaoUsada`, `bandaDecidirAvisoHistoricoEvento`, `bandaDecidirUsadaNoHistoricoEvento`, `bandaDecidirAtualizacaoEvento`, `bandaDecidirOutroCaminhoEvento` em pt/en/es; a decisão do evento usa as mensagens de histórico, não as de cópia;
- `crates/kentron_ffi/src/backup.rs`: o catálogo do Backup inclui `.revs` na agenda (teste em `backup.rs`); `load_setlists` segue ignorando `.revs`;
- `pubspec.yaml`: `crypto: ^3.0.8` vira dependência direta do app (já estava no lock como transitivo) para o sha256 das revisões do evento;
- testes: `revisoes_do_evento_test.dart` (arquivo, integridade, limites, recebimento pendente, aceitar sozinha, edição local), `revisoes_do_evento_page_test.dart`, e os testes de decisão/sincronizador atualizados para histórico persistente sem cópia.

**Atualização 2026-12-18 — fixar/apagar e comparação visual:** `RevisaoDeEvento` ganhou `fixa` (campo aditivo no `.revs`, ausente lê como `false`); `fixarRevisaoDoEvento` e `apagarRevisaoDoEvento` vivem em `revisoes_do_evento.dart` (a em uso e a fixa são recusadas; soltar aplica a poda), `limitar()` protege a fixa junto com a atual, e `RevisoesDoEventoPage` ganhou o menu com **Usar esta**, **Comparar com o em uso**, **Fixar/Soltar** e **Apagar** (com confirmação e motivos para o desabilitado). `linhasLegiveisDoEvento` monta as linhas da comparação visual e reaproveita `ComparacaoDeRevisoesPage`; 4 chaves ARB novas em pt/en/es (`eventoRevisaoComparar`, `eventoRevisaoApagarTitulo`, `eventoRevisaoApagarCorpo`, `eventoRevisaoNaoApagaEmUso`). Testes novos em `revisoes_do_evento_test.dart` (fixar/soltar/apagar, recusa em uso/fixa, poda protege fixa) e `revisoes_do_evento_page_test.dart` (menu, confirmação, recusas e comparação com "Usar esta").
**Não provado:** histórico de evento em aparelho físico/LAN real (a mesma prova pendente da ADR-0040, N-4/D2) e tamanho de uma biblioteca com muitos eventos.

## Referências

- [ADR-0040](0040-versionamento-de-cifras-por-revisao.md) (ponto 7; revisões de cifra) · [ADR-0039](0039-enviar-a-cifra-a-banda.md) (§4 e §5) · [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md)
- [Insight da execução](../insights/2026-12-18-adr-0043-evento-em-historico.md)
- [E-012 — Banda: membros, funções, liderança e compartilhamento](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) — vínculo criado na triagem do PENDING de 2026-12-19.
