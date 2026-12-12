# O link do áudio vive na obra, não num arquivo à parte (2026-12-10)

> *"Para quem possui a stem original, seria apontar os links de onde existe o áudio
> equivalente da obra — e isso pode entrar como parte do ID3 tag e ser referenciado
> no JSON ou XML da nossa cifra, tal como no MusicXML."*

O pedido resolve o outro lado do "Ouvir": em vez de o membro procurar a música no
YouTube toda vez, **a obra carrega o link** — e ele viaja com a cifra, com a agenda
e, quando o áudio é do usuário, **dentro do próprio arquivo**.

## 1. Onde o link mora (três lugares, uma verdade)

| camada | onde | estado |
|---|---|---|
| **cifra (ChordPro)** | diretiva de metadado: `{audio_youtube: https://…}` | ✅ **funciona hoje** — o parser já guarda `{chave: valor}` em `Song.metadata`, que é um mapa aberto |
| **MusicXML** | `<identification><miscellaneous><miscellaneous-field name="kentron-audio-youtube">URL</…>` | ⚠️ **ler na importação** — é o ponto de extensão previsto na norma; hoje o parser não captura |
| **ID3 do áudio do usuário** | quadro `WOAS` (fonte oficial do áudio) ou `WOAF` (página da obra) | ⚠️ **ler** quando existir; **escrever só sob comando explícito** |

**Regra de ouro:** o link é **metadado da obra**, com **uma** fonte por plataforma.
Nada de arquivo paralelo (`midias.json`) que possa divergir do `meta.json`.

## 2. As chaves (convenção declarada)

```
{audio_youtube: https://www.youtube.com/watch?v=...}
{audio_deezer: https://www.deezer.com/track/...}
{audio_spotify: https://open.spotify.com/track/...}
{audio_gravacao: <caminho ou id da gravação do acervo>}
```

- **Por plataforma**, e não uma `audio:` só: o mesmo trecho existe em três lugares,
  e o membro escolhe onde ouvir.
- **`audio_gravacao`** aponta para a gravação **do acervo** (o áudio que o usuário
  tem). É o que o player toca; os `audio_*` são o "equivalente público" da obra.
- **Sem URL**: a obra continua válida; o botão "Ouvir" cai na **busca por
  título+artista** (o incremento anterior). O link é atalho, não requisito.

## 3. Por que ID3 e não só o nosso metadado

Quem **tem** o áudio original pode abrir o arquivo em qualquer player. Se o link
estiver no **próprio arquivo** (`WOAS`/`WOAF`), ele aparece lá também — e não se
perde se o arquivo sair da pasta do Kentron.

**Mas o Kentron não reescreve o arquivo do usuário em silêncio.** Escrever ID3 é
**ação explícita** ("gravar o link no áudio"), com o arquivo identificado na tela —
e o backup já cobre o original, então o usuário tem de onde voltar.

## 4. O que isso muda no produto

1. **A obra passa a saber "onde ouvir"** — agenda e cifra levam o link.
2. **O membro sem áudio** abre a obra e toca "Ouvir" **no link exato**, não numa
   busca — o que elimina o casamento errado (a versão ao vivo, o cover).
3. **O membro com áudio** tem o mesmo link no arquivo, se ele mandar gravar.
4. **A curadoria é do líder**: ele escolhe os links ao montar o repertório; o membro
   consome.

## 5. O que falta (ordem)

1. **Convenção + documentação** (esta): três chaves, `audio_gravacao` separado.
2. ~~**MusicXML: ler** `miscellaneous-field`~~ — **entregue (2026-12-12):** `kentron-audio-*`/`audio_*` viram metadado; campo alheio é ignorado.
3. ~~**ID3: ler** `WOAS`/`WOAF`~~ — **entregue (2026-12-12):** leitor próprio de ID3v2 (v2.2/2.3/2.4) roteia por host; `COMM` fica de fora.
4. **ID3: escrever** sob comando explícito (nunca automático).
5. ~~**UI**: "Ouvir" usa o link da obra; campo de edição~~ — **entregue (2026-12-11/12):** folha "Ouvir" + **Editar links** (vazio remove) e **Ler do arquivo de áudio**.

**O que não entra:** baixar o áudio do link, e escrever tag sem o usuário pedir.

## 6. O link no backup (2026-12-10)

- **`audio_*` viajam sempre**: são metadado do `song.cho`, que entra em **todo**
  backup, sem custo de tamanho.
- **`audio_gravacao`** aponta para a gravação **do acervo**; se o áudio não for
  selecionado, a restauração degrada para **"obra sem áudio"** e o link público
  continua lá.
- **ID3 gravado** acompanha **o arquivo de áudio**, e só entra no ZIP quando o
  áudio é selecionado — sem perda, porque a **fonte** do link é a cifra.

## 7. O botão na tela (entregue em 2026-12-11)

- **`links_da_obra`** na ponte lê `audio_youtube|deezer|spotify|gravacao` do
  `song.cho` (id validado como nome de arquivo). É o único caminho: a tela não
  varre metadata por conta própria.
- **"Ouvir" no leitor** abre uma folha com as três plataformas. Cada linha diz se
  é **link da obra** ou **busca por título e artista** — o usuário sabe o que vai
  abrir antes de tocar. O link abre no **app oficial** (celular) ou navegador
  (desktop) via `url_launcher`, sem OAuth e sem API.
- **Falta:** editar o link no leitor (hoje só por ChordPro/importação) e ler
  MusicXML/ID3.
