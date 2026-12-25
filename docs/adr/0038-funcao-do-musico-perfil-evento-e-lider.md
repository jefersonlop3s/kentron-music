# ADR-0038: A função do músico e a liderança da banda: o perfil dá o padrão, o evento define, os líderes restringem

**Status**: **Aceito** pelo dono em 2026-12-15 ("ADR-0038, aceita"); proposto em 2026-12-14 e ampliado no mesmo dia com a regra dos vários líderes. As **regras** são do dono, ditas em conversa e transcritas abaixo. **O aceite cobre as regras e a Decisão (itens 1 a 3); os nove pontos de "O que esta ADR ainda não decide" seguem em aberto: o dono não os respondeu**, e as "minhas leituras, a confirmar" continuam sendo só leituras. Nada foi implementado.
**Emenda 1 (decisão do dono, 2026-12-25):** só nomes de tela. “Líder” continua sendo a função desta ADR; o aparelho que hospeda a sessão passa a aparecer como **“Aparelho principal”**, e quem o substitui, como **“Reserva”**. Regras, código e protocolo não mudam. Detalhe na [ADR-0067](0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md), emenda 1.
**Data**: 2026-12-14
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-006 · Palco conectado](../epics/E-006-palco-conectado.md)
**Relaciona-se com:** [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (quem entra na banda; o que está implementado **não muda**, mas **dois papéis e um host único não bastam para a regra dos vários líderes**: ponto 9), [ADR-0035](0035-sessao-ao-vivo-na-lan.md) (a sessão que leva o estado) e [ADR-0022](0022-identidade-sincronizacao-e-backup.md) (identidade por perfil; papéis como "power levels").

## Contexto

Com o pareamento e a sessão cifrada de pé (ADR-0037, fatia B), a banda de 7 ou 8 aparelhos já se conecta, mas **todos recebem o mesmo estado** ("música X, seção Y, pausado") e o `band_link` só distingue `Host` e `Musico`; o membro tem apenas nome. O que cada músico **faz** na apresentação, e **quem manda em quê**, não existe em lugar nenhum do código: o app não tem modelo de perfil do músico nem de liderança, e a tela de prévia do palco usa uma lista de exemplo (`_banda`, em `stage_screen.dart`). A ADR-0037 prevê **dois papéis por banda** (host e músico); a separação entre host, líder da banda e líder da sessão foi adiada (P3) e a sucessão do host também (P8).

**Regra do dono, sobre a função (2026-12-14), em palavras dele:**

1. "A função de cada músico é definida pelo seu **perfil**, em relação aos seus instrumentos, e **no convite de cada evento**."
2. "Quando não definido, segue o **padrão**": o perfil pode ter **duas ou mais funções** (vocalista e tecladista; violonista e backing vocal).
3. "O **líder** pode definir o que aquele músico poderá atuar frente a um ou outro instrumento, **por música ou evento**, se precisar descer mais o nível."
4. A função em relação à apresentação e às **nuances nas músicas** é válida, prevista e necessária, mas "vai em relação à **extração diretamente da música**, que é **outro assunto**".

**Regra do dono, sobre os líderes (2026-12-14), em palavras dele:** "pode-se ter **mais de um líder** e eles **variam**. E em cada **evento** também pode ter essa variação." Exemplos que ele deu:

- responsáveis por criar playlists;
- responsáveis por criar agendas e eventos;
- responsáveis por instrumentos harmônicos;
- responsáveis por instrumentos percussivos;
- responsáveis por vocais e/ou corais;
- líder do grupo;
- vice-líder do grupo;
- líder de louvor ou musical;
- líder e vice-líder do evento.

**Três conceitos que não podem se misturar:** a **função** (musical: vocalista, tecladista, violonista, backing vocal), o **papel** (permissão: líder, músico, convidado; os "power levels" da ADR-0022; no pareamento, `Papel::Host` e `Papel::Musico`) e a **liderança** (uma responsabilidade **com escopo**, exercida por um ou mais membros: uma área, o grupo inteiro ou um evento). A liderança é um tipo de permissão com escopo; não é uma função musical.

## Decisão

### 1. A função tem três níveis e vale o mais específico que estiver definido

| Nível | Quem define | Para quê |
|---|---|---|
| **Perfil** | o próprio músico, no seu aparelho | o **padrão**: uma ou mais funções, por instrumento |
| **Evento** | o convite do evento | quais funções o músico exerce **naquele evento** |
| **Música** | quem lidera aquilo, quando precisa descer o nível | o que o músico atua **naquela música** (um instrumento ou outro, uma função ou outra) |

- **Sem definição num nível, vale o de cima.** Evento sem definição segue o perfil; música sem definição segue o evento.
- **Quem lidera tem a última palavra sobre o seu escopo.** O que um líder define para o evento ou para a música prevalece sobre o que o músico declarou no perfil. O perfil é padrão, não direito.
- **Um músico pode ter mais de uma função** em qualquer nível (vocalista e tecladista na mesma música é um caso válido).

### 2. Pode haver mais de um líder, e eles variam por tipo e por evento

- **Mais de um líder por banda.** Não existe "o" líder: existem **responsabilidades de liderança**, cada uma com um ou mais responsáveis.
- **Os líderes variam.** A lista do dono é de **exemplos**, não um conjunto fechado. Para organizar, e **a organização é minha, a lista é dele**:

| Tipo | Exemplos do dono | Escopo |
|---|---|---|
| **Do grupo** | líder do grupo, vice-líder do grupo, líder de louvor ou musical | a banda inteira |
| **De uma área** | criar playlists; criar agendas e eventos; instrumentos harmônicos; instrumentos percussivos; vocais e/ou corais | a área, em qualquer evento |
| **Do evento** | líder do evento, vice-líder do evento | só aquele evento |

- **A variação por evento:** quem lidera pode mudar de um evento para outro. A liderança do evento (líder e vice) **só existe dentro do evento**; as demais podem ser as mesmas ou outras a cada evento.
- **Um membro pode acumular lideranças**, e pode liderar num evento e ser músico comum em outro. Isso decorre de "eles variam" e fica a confirmar (ponto 6).
- **Onde a regra de função diz "líder", leia "quem tem liderança sobre aquele músico ou instrumento"**, e não um único aparelho.

### 3. O que fica fora do pareamento e fora desta ADR

- **Nem a função nem a liderança entram no QR, no handshake nem na aprovação.** O `band_link` não ganha campo. O que está implementado (um host que gera o QR, aprova, remove e publica a sessão) continua valendo e **não atende** a regra dos vários líderes por si só (ponto 9).
- A função e a atribuição das lideranças viajam **depois**, pelo pacote de agenda do evento e pelas mensagens da sessão, que na fatia B chegam a cada membro **autenticadas pela chave do par**; assim, um membro não forja a atribuição do host. (A tela ainda não usa esse transporte.)
- **O conteúdo das nuances** (o que o backing vocal faz no refrão, o que o teclado toca na introdução) **não é desta ADR**: depende da extração da música, que é outro assunto e terá o seu próprio registro. Esta ADR só garante que **cada aparelho sabe qual função exerce em cada música**, para que a extração tenha a quem se dirigir.

## O que esta ADR ainda não decide

Pontos que as regras do dono deixam em aberto e que eu **não** resolvi por conta própria:

1. **O "convite do evento".** É o mesmo QR da banda? Pela leitura da regra, **não**: o QR faz entrar na banda (ADR-0037) e o convite do evento atribui função a quem já é membro. Resta saber **onde ele mora** (no pacote de agenda do evento, que o app já tem, ou em estrutura nova) e se o músico **aceita ou recusa** a função proposta.
2. **Várias funções numa música.** Se alguém fica como vocalista e tecladista na mesma música, o aparelho mostra **uma visão combinada** ou o músico **alterna**?
3. **Mudança no meio do show.** Quem lidera pode reatribuir a função durante a apresentação? Se pode, ela chega pela sessão cifrada e vale a partir da música seguinte ou na hora?
4. **Função não é fronteira de segurança.** Todos os membros recebem o mesmo estado da sessão e cada aparelho decide o que mostrar. A cifra protege contra **quem não é da banda** e contra **personificação**; ela não impede um membro de ver o estado dos outros. Se algum dia a função precisar **esconder conteúdo**, isso exige outro desenho.
5. **O perfil do músico não existe no app.** Onde ele fica (aparelho, backup, perfil da ADR-0022), como se edita e se ele **viaja** com o músico entre bandas é decisão de outra fatia.
6. **Quem pode o quê.** Falta a tabela de **responsabilidade × ação**: gerar o QR e aprovar entrada; remover membro; criar evento; montar playlist; definir função por evento; definir função por música; conduzir a sessão (avançar, pausar). **Minha leitura, a confirmar:** o responsável por uma área define a função dos músicos **daquela área** (o de vocais, os vocalistas); o líder do evento, a do evento; o do grupo, tudo. Também a confirmar: **onde entram o líder de louvor ou musical e o vice-líder do grupo** (colocados por mim no tipo "do grupo"), e se um membro **acumula** várias lideranças.
7. **Conflito entre líderes.** Dois líderes definem funções diferentes para o mesmo músico na mesma música (o líder do evento e o responsável por vocais, por exemplo). Quem vence: a hierarquia (grupo, evento, área), o escopo mais específico ou o mais recente? **A regra do dono diz que o mais específico vale entre os níveis de função, mas não diz nada entre líderes.**
8. **Quem nomeia os líderes**, e como: o líder do grupo? A variação por evento sai do convite do evento? Quem pode **tirar** uma liderança? Sem isso, a lista de líderes é um ponto de escalada de privilégio.
9. **Ligação com as ADRs aceitas.**
   - **ADR-0037:** o v1 tem **dois papéis** e **um host** (o aparelho que gera o QR, aprova, remove e publica a sessão); a separação entre host, líder da banda e líder da sessão (P3) e a **sucessão do host** (P8) foram adiadas para depois do alpha. Vários líderes **empurram os dois**: se o vice-líder do grupo precisa aprovar entradas, ou se o líder do evento conduz a sessão, o host deixa de ser "o" líder. A chave de cada par é entre o músico e o **host**; hoje um líder que não é o host só conseguiria agir **por intermédio dele** (um membro pode mandar ao host um pedido selado com a chave do par, e o host decide e repassa; **nada disso existe**), e o host segue sendo ponto único (se o aparelho cai, ninguém aprova, remove nem publica). **O dono decidiu subir P3 e P8 (2026-12-14)**; o desenho está na **emenda 2 da ADR-0037** (aceita em 2026-12-14).
   - **ADR-0022:** os "power levels" (admin, músico, convidado) são **três graus**; a regra do dono pede **responsabilidades com escopo** (área, evento). Falta reconciliar antes de implementar a sincronização por Matrix.

### Folha de decisão dos nove pontos (2026-12-15)

O que eu recomendo para cada ponto, para o dono responder de uma vez. **Nenhuma destas linhas foi decidida.**

| # | Recomendação | O que ela custa |
|---|---|---|
| 1 | O convite do evento mora no **pacote da agenda do evento** (já existe e já viaja pela sessão cifrada); o músico **vê e aceita** a função proposta; recusar avisa quem liderou e não impede o evento. Não reaproveita o QR. | O pacote da agenda ganha um campo; a recusa precisa de uma resposta no protocolo. |
| 2 | Visão **combinada** por padrão, com alternância num toque. | A tela precisa mostrar duas funções sem poluir; no palco, ninguém pode perder o acorde ao alternar. |
| 3 | O líder pode reatribuir no meio do show; vale **a partir da música seguinte**, e na em curso só se o músico aceitar. | Uma mensagem a mais na sessão e uma regra de "efeito na próxima música". |
| 4 | Confirmar como está: **função não é fronteira de segurança** (todos recebem o estado). Esconder conteúdo é outra ADR. | Nenhum agora. |
| 5 | O perfil fica **no aparelho do músico**, entra no Backup e viaja com ele entre bandas como padrão; o líder vê, não edita. Primeiro corte: funções por instrumento. | Uma tela de perfil e um arquivo novo no backup (ADR-0034). |
| 6 | Tabela de ações: aprovar e remover (já existem como capacidades do núcleo) = grupo; criar evento = grupo e responsáveis por agendas; montar playlist = grupo e responsáveis por playlists; função no evento ou na música = líder do evento e, para os músicos da área, o responsável pela área; conduzir = quem tem a capacidade de conduzir. Vice-líder do grupo = tudo do líder, menos nomear. Líder de louvor ou musical = as ações musicais, sem aprovar nem remover. **Um membro acumula** lideranças. | São capacidades **de conteúdo, com escopo**, uma camada nova sobre as quatro do transporte (aprovar, remover, conduzir, nomear). |
| 7 | Entre níveis vale o mais específico (já decidido). Entre dois líderes no mesmo nível, **a tela mostra o conflito a quem liderou** e, até alguém resolver, vale o definido por quem tem a hierarquia maior (grupo, depois evento, depois área). Nunca resolver em silêncio. | Uma tela de conflito. |
| 8 | Quem nomeia é o líder do grupo e quem ele delegar (a capacidade de nomear que o núcleo já tem); a liderança do evento sai do convite do evento, assinada por quem o criou; **toda mudança de liderança fica registrada e visível** na lista de membros. | O registro de mudanças de liderança. |
| 9 | Manter os três graus da ADR-0022 como **piso** e as responsabilidades com escopo como a camada acima; reconciliar quando a sincronização por Matrix for desenhada. | Nada agora; não bloqueia o alpha. |

**O que já pode andar com respostas parciais:** a **função em três níveis** (perfil, evento, música) só precisa dos pontos 1, 2 e 5. A **liderança plural** precisa dos pontos 6, 7 e 8.

## Consequências

**Ganhos**
- O pareamento e a sessão cifrada **não mudam**: nenhuma reabertura do `band_link` nem da ponte para registrar a regra.
- A mesma regra serve ao caso simples (um líder, todos no padrão do perfil) e ao detalhado (vários líderes, descendo até a música), sem exigir que ninguém configure tudo.
- Separar função, papel e liderança evita que uma permissão seja confundida com um instrumento, e que um instrumento seja confundido com autoridade.
- A regra espelha como um grupo de louvor ou uma banda se organiza de fato, com responsáveis por área e por evento.

**Custos, sem esconder o lado ruim**
- **O alpha atual não atende a liderança plural.** Ele tem um host único e dois papéis; atender vários líderes mexe em P3 e P8, que **subiram por decisão do dono** (2026-12-14) e **antecedem** as telas de pareamento (emenda 2 da ADR-0037, aceita), para que as telas nasçam com o modelo certo.
- **Uma matriz de autoridade** (responsabilidade × ação × escopo) é bem mais complexa que "líder e músico", e **precisa de tela** para o líder entender quem pode o quê; o risco principal é o líder não entender por que o aparelho de alguém mostra ou permite algo diferente do que ele definiu.
- **Quem nomeia os líderes é um ponto sensível**: um erro ali dá a um membro autoridade que ele não devia ter.
- **Sem a extração, a função só escolhe a visão.** Enquanto as nuances por música não existirem, definir "backing vocal no refrão" não muda o que o músico vê além do nome da função.
- **Mais dados sincronizando** entre 7 ou 8 aparelhos (funções por evento e por música, e a lista de líderes por evento), com o risco de estados diferentes se alguém editar sem rede.
- **O perfil do músico é pré-requisito** e ainda não existe.

## Referências

- Regras do dono: conversa de 2026-12-14 (a função, em resposta à pergunta de onde ela vive, e depois os vários líderes).
- [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), item 1 da Decisão e pontos P3 e P8; e o [insight da fatia B](../insights/2026-12-14-ponte-e-transporte-do-pareamento.md): a chave do par que autentica o que chega ao membro.
- [E-006](../epics/E-006-palco-conectado.md): os cues "só teclado/pad", "banda completa" (F3.2) são o primeiro consumidor da função; ficam **fora do alpha proposto**.
- [E-012 — Banda: membros, funções, liderança e compartilhamento](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) — vínculo criado na triagem do PENDING de 2026-12-19.
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a resposta 5 do dono virou a emenda 1 (nomes dos papéis na tela). Vínculo de 2026-12-25.

## Nota de 2026-12-24

Para o **alpha da banda**, o dono indicou que o **líder presente** é a **pessoa marcada como líder/administração na formação local** ([ADR-0070](0070-portao-e-escopo-do-alpha-da-banda.md), resposta 6); os nove pontos desta ADR continuam em aberto para a frente [E-012](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md).
