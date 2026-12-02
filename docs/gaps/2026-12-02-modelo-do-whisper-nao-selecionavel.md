# GAP: o modelo da transcrição não é selecionável — depois do primeiro uso, fica o que veio

**Data:** 2026-12-02
**Origem:** Dono: *"a escolha de qual llm usar não é selecionável… depois do primeiro uso, o que marcou, fica; gostaria de opção pra baixar um segundo modelo e poder escolher na transcrição"*
**Severidade:** **Média** — a transcrição funciona, mas o usuário não controla o modelo (e o modelo muda o resultado)
**Status:** **aberto**

---

## O que existe (2026-12-02)

- **Catálogo** de quatro modelos do Whisper (`mir_engine::whisper::MODELOS`): `small-q5_1` (padrão, 181 MiB), `medium-q5_0`, `large-v3-turbo-q5_0` e `large-v3-turbo`, todos MIT do `ggerganov/whisper.cpp`, com sha256 do metadado LFS.
- **Download com retomada** (`Range`), instalação conferindo o sha256 no núcleo, e a tela mostra **tamanho** e progresso.
- A escolha é feita no seletor que aparece **só quando nenhum modelo está instalado** (`audio_import_page.dart`, `if (_modeloInstalado == null)`) — é o primeiro uso.
- A transcrição **não usa a escolha**: `transcricao_experimental.dart` chama `modeloInstaladoNoDisco()`, que devolve o **primeiro `.bin` em ordem alfabética** da pasta `~/.kentron/whisper/`.
- Não há persistência da escolha (nem global, nem por obra).

## O que o dono vê

1. Instalou o primeiro modelo → **o seletor desaparece** (o código só o mostra sem modelo instalado).
2. Baixar um segundo modelo não tem caminho pela tela; e, mesmo que o arquivo exista na pasta, a transcrição pega o primeiro por ordem alfabética (`ggml-large…` vem antes de `ggml-small…`).
3. O resultado muda com o modelo: a medição de 2026-11-30 mostra o `small-q5_1` com **0,048** de erro de conteúdo no áudio cru contra **0,163** do turbo; na voz ao vivo o small perde metade da letra. Ou seja: **não poder escolher é perder a única alavanca de qualidade** que o usuário tem.

## O que falta (requisitos)

1. **Seletor sempre visível** na importação/transcrição, com o modelo **em uso** marcado — não só no primeiro uso.
2. **Escolha persistente**: gravada (provável `ajustes.json`, junto do idioma) e lida no start; a transcrição usa **o modelo escolhido**, nunca "o primeiro da pasta".
3. **Baixar um segundo modelo** a qualquer momento (lista com instalado × disponível, tamanho à vista) e **remover** um modelo instalado (o arquivo ocupa 181 MB–1,5 GB).
4. **Dizer qual modelo transcreveu** — no resultado e no log do núcleo — para o erro poder ser atribuído a modelo ou a áudio.
5. **Decidir o escopo da escolha**: global (padrão do app) × por obra. A recomendação é **global com exceção por transcrição** (o usuário escolhe na hora e o app lembra a última), porque o modelo depende do material e do hardware, não da música.

## Aceite

Com **dois modelos instalados** (small + medium): escolher o medium, **fechar e reabrir o app**, transcrever → o núcleo recebe o `medium` (registrado no log e no resultado); trocar de volta para o small e repetir. E baixar um terceiro modelo sem apagar os anteriores.

## Por que não foi feito junto

O catálogo e o download foram entregues como **primeira instalação** (o caso que desbloqueava a transcrição); a escolha persistente ficou de fora do contrato daquela entrega. É requisito novo do dono (2026-12-02) e entra como fase própria.
