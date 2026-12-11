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

## 3. O que o dono quis dizer (correção de 2026-12-10)

> *"Grátis é construção de playlist por listas de eventos. O músico recebe a
> agenda e a lista de músicas/cifras. Quem tem o áudio e stems é tranquilo, e quem
> não tem? Precisa de alguma forma ouvir a música e acompanhar com a cifra que ele
> recebeu."*

Ou seja: **não é criar playlist na plataforma com OAuth**. É o caminho inverso,
e é o que importa no culto:

- o líder monta a **agenda** (músicas, ordem, tons);
- o membro **recebe a agenda e as cifras**;
- quem **tem** o áudio/stems usa o player do app;
- quem **não tem** precisa **ouvir a música** e **acompanhar a cifra que recebeu**.

**A resposta grátis é por música**: cada obra da agenda ganha **"Ouvir"**, que abre
a busca da plataforma com `título + artista` — no app do usuário, sem conta, sem
API, sem playlist a criar. Ele ouve, volta ao Kentron e segue na cifra.

**Por que não criar a playlist**: criar exige OAuth e casamento revisado; e o que
o membro precisa é **ouvir esta música agora**, não uma playlist de 12 faixas com
três versões erradas. O "Ouvir" resolve o caso dele sem cadastro nenhum.

**Incremento 2 (futuro, opcional):** criar playlist nas plataformas continua
possível — OAuth PKCE, app registrado pelo dono, revisão do casamento por faixa —
mas **não é o que este pedido pede**, e fica como conveniência para o líder, não
como requisito do membro.

## 4. Recomendação

1. **Entregar o "Ouvir" por música na agenda** — barato, offline, sem conta, e é
   exatamente a necessidade do membro sem áudio.
2. **No leitor, o mesmo botão**: com a cifra aberta, "Ouvir" abre a busca da
   plataforma escolhida, para acompanhar tocando.
3. **A lista exportável** (`.m3u`/`.csv` com título, artista, tom e ordem) continua
   útil para quem quer levar o repertório — e serve de "busca em lote".
4. **Criar playlist com OAuth** fica como conveniência futura, **não** como
   requisito: quem tem a agenda tem o que precisa.

## 5. O que **não** entra

- **Baixar o áudio** das plataformas: isso é outra coisa, e não é o que o pedido
  diz.
- **Guardar token no repositório**: token de usuário vive no aparelho (cofre do
  sistema), nunca no código — regra de segredos do projeto.
- **Criar playlist sem o usuário ver**: a confirmação por faixa é o que evita a
  versão errada.
