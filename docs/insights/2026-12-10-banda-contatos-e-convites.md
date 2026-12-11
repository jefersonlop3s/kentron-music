# Banda a partir de contatos, papéis e convite por e-mail (2026-12-10)

> *"Cadastrando a banda a partir de contatos do Android, possibilidade de já definir
> papéis, envio de convites da agenda via e-mail, e todos que receberem o convite
> sabem quais integrantes estão naquela banda com a respectiva função. É possível?"*

**Sim — com uma consequência que muda o desenho: sem servidor, o convite carrega a
banda.** E a segunda mensagem do dono fecha a outra ponta: **Spotify sem OAuth e
sem API**, só link.

## 1. Spotify e Deezer: só link (decisão de 2026-12-10)

> *"Não quero autenticação nem uso de API… com o link, apenas redirecionar para
> abrir no app oficial ou página web quando desktop."*

- **O botão "Ouvir" abre o link** — no app oficial (celular) ou na web (desktop).
- **Sem OAuth, sem API, sem playlist na conta.** O `pkce.dart` foi **removido**
  nesta data: código sem uso é dívida. Ele está no histórico (`ee4c85f`) se um dia
  a decisão mudar.
- A "playlist" continua sendo a **tabela do evento** (agenda × cifra × link) — que
  é o que o músico usa, e não depende de plataforma nenhuma.
- Deezer segue o mesmo caminho (link) e o YouTube também (já era).

## 2. Banda a partir dos contatos do Android

**Possível, com permissão explícita.**

- **`READ_CONTACTS`** (plugin de contatos) para **escolher** os membros e trazer
  nome/e-mail — nada de varrer a agenda toda em silêncio: a tela pede a permissão,
  explica o motivo e o usuário seleciona.
- O contato vira **`Membro`** (o modelo da v3): `nome`, `email`, **`papeis`**.
- **Papéis definidos no cadastro**: teclado, violão, guitarra, baixo, bateria, voz,
  som, projeção, direção — e **mais de um por membro**.
- **Privacidade**: os contatos são lidos **no aparelho**; sem rede, nada sai dele a
  não ser pelo convite que o usuário enviar.

## 3. Convite por e-mail — e o que "todos sabem a banda" significa sem servidor

Sem servidor, **não existe roster vivo**. O que existe é **um pacote** — e o
convite é o pacote.

- **Convite = a agenda do evento + a banda (membros e papéis)** no mesmo pacote do
  "compartilhar agenda".
- O envio usa o **compartilhamento do sistema** (e-mail, WhatsApp, Drive): o app
  entrega o arquivo ao app de e-mail do usuário. **Nada de SMTP próprio** e nada de
  credencial de e-mail.
- Quem recebe, **abre no Kentron** e vê: o evento, as cifras, os links e **quem
  está na banda, com a função**.
- **A consequência honesta:** cada convite é uma **foto** do estado. Se o líder
  trocar um integrante depois, os convites antigos não se atualizam sozinhos —
  atualizar é **reenviar** o pacote. Roster vivo é a **sessão ao vivo**, e essa
  depende de rede (decisão separada).
- **RSVP** (quem confirmou) **não existe sem servidor**: confirmar exige um canal de
  volta; a resposta seria por e-mail/WhatsApp, fora do app, até a rede existir.

## 4. O que entra na fila

1. **Cadastro de membros a partir de contatos** (permissão, seleção, papéis).
2. **Escala no evento** (`Atribuição`, agenda v3).
3. **Pacote de agenda com a banda** (membros + papéis + cifras + links).
4. **Compartilhar pelo sistema** (e-mail/WhatsApp) — convite é o pacote.
5. **Abrir o pacote no Kentron** e mostrar "quem está na banda, com a função".
6. **Botão "Ouvir"** abrindo o link no app oficial (ou web no desktop).

## 5. O que **não** é possível sem servidor (e fica declarado)

- **Roster vivo**: ver a banda mudar em tempo real.
- **RSVP automático**: confirmar presença e o líder ver a confirmação.
- **Convite que "aceita" sozinho**: sem conta e sem servidor não há a quem associar
  o aceite.
- **Revogar convite já enviado**: o arquivo já saiu; o controle é do usuário.
