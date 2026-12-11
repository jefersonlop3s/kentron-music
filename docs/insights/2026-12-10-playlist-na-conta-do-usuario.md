# Playlist na conta do usuário, gerada uma vez e guardada na agenda (2026-12-10)

> *"Com o link, o usuário, na agenda, ter a opção de gerar playlist. Ela poderá ser
> gerada com esta ação, na conta do usuário — com isso o link da playlist é dele,
> na agenda dele, e ele pode retornar quantas vezes quiser sem gerar nova playlist,
> sem depender de playlist da banda e sem contar com API do app. É possível?"*

**Sim. E o "sem API do app" é exatamente o que já está garantido** — desde que o
OAuth seja feito **no aparelho**, e não num servidor nosso.

## 1. Por que não precisa de servidor do Kentron

- **OAuth PKCE** é o fluxo para app público (celular/desktop): o app abre a tela da
  plataforma, o usuário autoriza, e o **token volta para o aparelho**. Não há
  segredo de cliente — só um `client_id`, que é público por definição.
- A playlist é criada **na conta do usuário**, pelas APIs da plataforma, com a
  autorização dele. O Kentron **não hospeda, não intermedeia e não redistribui**.
- O token fica no **cofre do sistema** (Keychain/Keystore), nunca no repositório e
  nunca no backup (token não é dado da obra).

## 2. Por que o link é durável

Uma vez criada, a playlist **pertence à conta dele**. O Kentron só guarda a URL no
**metadado do evento** da agenda:

```
{playlist_spotify: https://open.spotify.com/playlist/...}
{playlist_youtube: https://www.youtube.com/playlist?list=...}
{playlist_deezer: https://www.deezer.com/playlist/...}
```

Consequências:

- abrir a playlist **não usa API nenhuma** — é um link;
- ela **sobrevive** a reinstalar o app, trocar de aparelho e sair do Kentron;
- **não depende da banda**: cada um gera a sua, na sua conta;
- **gerar de novo** só se o usuário mandar — a existência da URL é a trava
  (idempotência por evento × plataforma).

## 3. O que a plataforma impõe (e é conta, não engenharia)

| plataforma | cadastro | limite de uso |
|---|---|---|
| **Spotify** | app no Spotify for Developers (grátis) | apps em desenvolvimento: **25 usuários** — cabe uma banda/igreja |
| **Deezer** | app no Deezer for Developers (grátis) | OAuth com escopo de escrita |
| **YouTube** | projeto no Google Cloud (grátis) | **verificação do Google** para escopos de playlist; sem ela, **100 usuários em *testing*** |

Para o caso real (uma igreja, uma banda), **todos os limites cabem**. Distribuir
para o público em geral é que exigiria verificação/quota estendida.

## 4. O casamento da música continua sendo o ponto

Criar a playlist exige **track id** por música. O caminho honesto:

1. o link da obra (`audio_spotify` etc.), quando existe, **já dá o id**;
2. sem link, **busca** por título+artista e **revisão por faixa**;
3. o usuário confirma; só então a playlist é criada.

**Sem revisão, a playlist nasce com a versão errada** — e o problema não é a API,
é o casamento (o mesmo que a identidade já ensinou: nome não é identidade).

## 5. Atualizar, não duplicar

Se o repertório mudar (música trocada, ordem nova), a ação é **"atualizar a
playlist"** — usa o `playlist_id` guardado e os escopos de modificação. Criar outra
a cada ensaio encheria a conta de playlists quase iguais.

## 6. O que isso muda no desenho

| peça | onde fica |
|---|---|
| `playlist_<plataforma>` | metadado do **evento** (agenda), como os `audio_*` da obra |
| tokens | **cofre do aparelho**, fora do backup |
| `client_id` | no app, público; **nunca** segredo no repositório |
| criação | ação explícita na agenda, com revisão por faixa |
| abrir | link puro, **sem rede do Kentron** |

**Veredito:** é possível, não precisa de servidor nosso, e o link é do usuário.
O que falta não é engenharia de infraestrutura — é **registrar os apps** (você),
escolher **quais plataformas primeiro** (Spotify e Deezer são self-service;
YouTube depende de verificação) e implementar o **casamento com revisão**.

## 7. Ordem decidida pelo dono (2026-12-10)

> *"Comece pelo mais barato, Spotify e Deezer… YouTube não vamos implementar o
> OAuth agora não: apenas links que podem ser clicáveis para abrir no app."*

- **YouTube**: **só link** — sem OAuth, sem playlist. Clicável, abre no app dele.
- **Spotify e Deezer**: OAuth (PKCE) para playlist na conta, **quando** o app
  estiver registrado (o `client_id` é do dono; sem ele não há o que testar).
- **Entregue agora, sem plugin e sem cadastro**: a **resolução dos links** —
  `lib/src/stage/links_de_audio.dart` — link exato da obra quando existe
  (`audio_youtube|deezer|spotify`), busca por título+artista quando não — 5 testes
  (exato ganha, vazio conta como ausência, acento/espaço codificados, título vazio
  ainda gera busca). É a base do botão "Ouvir" e da geração de playlist.

## 8. O que é preciso do lado da conta (e o que **não** é)

O dono mandou o **link do perfil** do Spotify
(`open.spotify.com/user/…`). Ele **não serve para a API**: é uma página pública,
não autoriza nada. O que a criação de playlist exige:

1. **Client ID** — de um app criado em `developer.spotify.com/dashboard` (grátis,
   modo Development, 25 usuários).
2. **Redirect URI registrado** nesse app, batendo exatamente com o do aplicativo:
   `kentron://callback` (esquema próprio, celular) ou
   `http://127.0.0.1:PORTA/callback` (desktop).
3. Nada de **client secret**: PKCE existe para não precisar.

**Pronto do nosso lado (2026-12-10):** `lib/src/stage/pkce.dart` — geração do
`code_verifier` (64 chars, alfabeto da RFC), `challenge` S256 sem padding, URL de
autorização com `state`, corpo da troca e do `refresh`, e os escopos
`playlist-modify-private|public`. **5 testes.** Falta o `client_id` e o retorno do
deep link na plataforma.
