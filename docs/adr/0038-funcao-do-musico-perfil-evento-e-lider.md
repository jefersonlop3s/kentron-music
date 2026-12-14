# ADR-0038: A função do músico na banda: o perfil dá o padrão, o evento define, o líder restringe

**Status**: **Proposto** (2026-12-14). A **regra** é do dono, dita em conversa no mesmo dia e transcrita abaixo; a **redação** e os pontos da seção "O que esta ADR ainda não decide" aguardam o "aceito" dele. Nada foi implementado.
**Data**: 2026-12-14
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-006 · Palco conectado](../epics/E-006-palco-conectado.md)
**Relaciona-se com:** [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (quem entra na banda; **não muda**), [ADR-0035](0035-sessao-ao-vivo-na-lan.md) (a sessão que leva o estado) e [ADR-0022](0022-identidade-sincronizacao-e-backup.md) (identidade por perfil; **papéis** como permissão).

## Contexto

Com o pareamento e a sessão cifrada de pé (ADR-0037, fatia B), a banda de 7 ou 8 aparelhos já se conecta, mas **todos recebem o mesmo estado** ("música X, seção Y, pausado") e o `band_link` só distingue `Host` e `Musico`; o membro tem apenas nome. O que cada músico **faz** na apresentação não existe em lugar nenhum do código: o app não tem modelo de perfil do músico com instrumentos, e a tela de prévia do palco usa uma lista de exemplo (`_banda`, em `stage_screen.dart`).

**A regra do dono (2026-12-14), em palavras dele:**

1. "A função de cada músico é definida pelo seu **perfil**, em relação aos seus instrumentos, e **no convite de cada evento**."
2. "Quando não definido, segue o **padrão**": o perfil pode ter **duas ou mais funções** (vocalista e tecladista; violonista e backing vocal).
3. "O **líder** pode definir o que aquele músico poderá atuar frente a um ou outro instrumento, **por música ou evento**, se precisar descer mais o nível."
4. A função em relação à apresentação e às **nuances nas músicas** é válida, prevista e necessária, mas "vai em relação à **extração diretamente da música**, que é **outro assunto**".

**Dois conceitos que não podem se misturar:** o **papel** (permissão: líder, músico, convidado; "power levels" da ADR-0022; no pareamento, `Papel::Host`/`Papel::Musico`) e a **função** (musical: vocalista, tecladista, violonista, backing vocal). Esta ADR trata só da função.

## Decisão

A função tem **três níveis**, do mais geral ao mais específico, e **o mais específico que estiver definido vale**:

| Nível | Quem define | Para quê |
|---|---|---|
| **Perfil** | o próprio músico, no seu aparelho | o **padrão**: uma ou mais funções, por instrumento |
| **Evento** | o convite do evento | quais funções o músico exerce **naquele evento** |
| **Música** | o líder, quando precisa descer o nível | o que o músico atua **naquela música** (um instrumento ou outro, uma função ou outra) |

- **Sem definição num nível, vale o de cima.** Evento sem definição segue o perfil; música sem definição segue o evento.
- **O líder tem a última palavra.** O que ele define para o evento ou para a música prevalece sobre o que o músico declarou no perfil. O perfil é padrão, não direito.
- **Um músico pode ter mais de uma função** em qualquer nível (vocalista e tecladista na mesma música é um caso válido).
- **A função não entra no pareamento.** O QR, o handshake, a aprovação e a chave do par ficam como estão (ADR-0037); o `band_link` não ganha campo. A função viaja **depois**, pelo que já existe: o pacote de agenda do evento e as mensagens da sessão, que na fatia B já chegam a cada membro **autenticadas pela chave do par**, de modo que a atribuição do líder não pode ser forjada por outro membro.
- **O conteúdo das nuances** (o que o backing vocal faz no refrão, o que o teclado toca na introdução) **não é desta ADR**: depende da extração da música, que é outro assunto e terá o seu próprio registro. Esta ADR só garante que **cada aparelho sabe qual função exerce em cada música**, para que a extração tenha a quem se dirigir.

## O que esta ADR ainda não decide

Pontos que a regra do dono deixa em aberto e que eu **não** resolvi por conta própria:

1. **O "convite do evento".** É o mesmo QR da banda? Pela leitura da regra, **não**: o QR faz entrar na banda (ADR-0037) e o convite do evento atribui função a quem já é membro. Resta saber **onde ele mora** (no pacote de agenda do evento, que o app já tem, ou em estrutura nova) e se o músico **aceita ou recusa** a função proposta.
2. **Várias funções numa música.** Se o líder deixa um músico como vocalista e tecladista na mesma música, o aparelho mostra **uma visão combinada** ou o músico **alterna**?
3. **Mudança no meio do show.** O líder pode reatribuir a função durante a apresentação? Se pode, ela chega pela sessão cifrada e vale a partir da música seguinte ou na hora?
4. **Função não é fronteira de segurança.** Todos os membros recebem o mesmo estado da sessão e cada aparelho decide o que mostrar. A cifra protege contra **quem não é da banda** e contra **personificação**; ela não impede um membro de ver o estado dos outros. Se algum dia a função precisar **esconder conteúdo**, isso exige outro desenho.
5. **O perfil do músico não existe no app.** Onde ele fica (aparelho, backup, perfil da ADR-0022), como se edita e se ele **viaja** com o músico entre bandas é decisão de outra fatia.

## Consequências

**Ganhos**
- O pareamento e a sessão cifrada **não mudam**: nenhuma reabertura da ADR-0037, do `band_link` nem da ponte.
- A mesma regra serve ao caso simples (todos no padrão do perfil) e ao detalhado (o líder desce até a música), sem exigir que o líder configure tudo.
- Separar função de papel evita que uma permissão de líder seja confundida com um instrumento.

**Custos, sem esconder o lado ruim**
- **Três níveis de precedência** pedem uma tela de edição que mostre de onde vem cada função; é fácil o líder não entender por que o aparelho de alguém mostra algo diferente do que ele definiu.
- **Sem a extração, a função só escolhe a visão.** Enquanto a extração das nuances não existir, definir "backing vocal no refrão" não muda o que o músico vê além do nome da função.
- **Mais um dado que sincroniza** entre 7 ou 8 aparelhos (a atribuição por evento e por música), com o risco de estados diferentes se o líder editar sem rede.
- **O perfil do músico é pré-requisito** e ainda não existe.

## Referências

- Regra do dono: conversa de 2026-12-14, resposta à pergunta de onde a função vive ("escolhida ao entrar ou atribuída pelo líder").
- [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) e o [insight da fatia B](../insights/2026-12-14-ponte-e-transporte-do-pareamento.md): a chave do par que autentica o que o líder manda.
- [E-006](../epics/E-006-palco-conectado.md): os cues "só teclado/pad", "banda completa" (F3.2) são o primeiro consumidor da função; ficam **fora do alpha proposto**.
