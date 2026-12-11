# Playlist no YouTube, Deezer e Spotify a partir do repertório (2026-12-10)

**Pedido:** a partir das músicas escolhidas num repertório, gerar playlist nas três
plataformas — *"se isso for grátis, melhor"*.

## 1. "Grátis" tem dois sentidos, e um deles trava

| plataforma | API custa dinheiro? | o que exige de verdade |
|---|---|---|
| **Spotify** | **não** | app registrado no Spotify for Developers, **OAuth com PKCE**, login do usuário, escopos `playlist-modify-*` |
| **Deezer** | **não** | app registrado, **OAuth**, permissão de escrita (`/user/me/playlists`) |
| **YouTube** | **não** (cota grátis de 10 000 unidades/dia) | projeto no Google Cloud, **OAuth**, e **verificação do Google** para os escopos sensíveis de playlist — sem ela, o app fica em *testing* (100 usuários) |

Ou seja: **não custa dinheiro; custa conta, cadastro de app e consentimento do
usuário.** E o YouTube acrescenta uma etapa de **verificação** que não é técnica
nem paga, mas é processo (e pode levar semanas).

## 2. O problema maior não é a API: é o casamento da música

O Kentron tem **título e artista**; a plataforma tem milhares de versões (original,
ao vivo, cover, playback, "remastered"). Criar a playlist "certo" exige:

1. **busca** em cada plataforma;
2. **escolha** entre candidatos — e aqui quem decide é o usuário, não o app;
3. **confirmação** por faixa, ou um "aceitar todos" que vai errar em alguma.

Sem isso, a playlist é gerada com a versão errada — e o músico descobre no culto.
Isso é o mesmo tipo de erro que o projeto já mediu em identidade: **nome não é
identidade**.

## 3. O que dá para entregar **hoje, sem conta e sem cadastro**

**Incremento 1 — o repertório como lista pronta para levar (offline, grátis):**

- um arquivo do repertório (`.m3u`/`.csv`) com **título, artista, tom e ordem**;
- **links de busca** por faixa em cada plataforma (`youtube.com/results?search_query=…`,
  `deezer.com/search/…`, `open.spotify.com/search/…`);
- **copiar a lista** para colar onde o usuário quiser.

Isso resolve a dor real do culto — *"passa a lista pro pessoal"* — **sem OAuth, sem
app registrado, sem rede no app**.

**Incremento 2 — criação de verdade (por plataforma, opt-in):**

- OAuth **PKCE** (sem segredo no código — a regra de segredos do projeto),
  app registrado **pelo dono** em cada plataforma;
- tela de **revisão do casamento** (candidato escolhido por faixa);
- criação e retorno do **link da playlist**;
- **Deezer/Spotify primeiro** (OAuth direto); **YouTube depois**, porque depende da
  verificação.

## 4. Recomendação

1. **Fazer o incremento 1 agora** — é barato, offline e resolve 80% do uso ("manda
   a lista").
2. **Não prometer criação automática** antes de existir o casamento revisado: uma
   playlist com a versão errada é pior que uma lista de links.
3. **Só então** o incremento 2, começando por **Spotify e Deezer** (OAuth
   self-service) e deixando o **YouTube** para quando houver verificação — a cota é
   grátis, o processo não é instantâneo.

## 5. O que **não** entra

- **Baixar o áudio** das plataformas: isso é outra coisa, e não é o que o pedido
  diz.
- **Guardar token no repositório**: token de usuário vive no aparelho (cofre do
  sistema), nunca no código — regra de segredos do projeto.
- **Criar playlist sem o usuário ver**: a confirmação por faixa é o que evita a
  versão errada.
