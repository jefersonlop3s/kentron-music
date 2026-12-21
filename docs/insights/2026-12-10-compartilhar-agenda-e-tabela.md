# Compartilhar a agenda: a tabela agenda × cifra × playlist (2026-12-10)

> *"O compartilhar agenda compartilha a nossa cifra, a agenda — e com isso temos a
> 'playlist' de tabela: agenda × cifras × playlist do que será executado."*

## 1. Duas coisas, dois nomes (não misturar)

| | **Backup** (ADR-0034) | **Compartilhar agenda** (esta) |
|---|---|---|
| o que move | os **dados do usuário** (acervo inteiro ou recorte) | **um evento**: a lista, as cifras dele e os links |
| para quem | o próprio dono (outro aparelho dele) | **a banda** — é a função, e o dono a nomeou |
| restauração | reconcilia com a biblioteca, conflito pergunta | **adiciona** o evento e as obras que faltarem |
| nome na UI | "Backup"/"Restaurar" | **"Compartilhar agenda"** |

A regra de nome da ADR-0034 continua valendo **para o backup**; ela existia para
não transformar a cópia de dados em canal de redistribuição. Aqui o dono declara o
oposto: **a agenda é feita para circular na banda**. São features diferentes, com
nomes diferentes — e o app não deve usar um nome para fazer o outro.

## 2. O que o "Compartilhar agenda" leva

- o **evento**: nome, data, tipo, ordem das execuções e **os tons daquele culto**;
- **as cifras** das músicas do evento (o `song.cho` de cada uma);
- **os links de áudio** de cada obra (`audio_youtube|deezer|spotify`) — vêm no
  metadado da cifra, então viajam junto;
- **não leva**: stems, áudio pesado, o acervo inteiro, tokens, modelos.

Formato: um pacote do evento (`.zip` com manifesto próprio, separado do backup),
que o membro **abre no app** e recebe o evento + as cifras que não tinha. Conflito
por `id`: pergunta (manter a local × a recebida), como no backup.

## 3. A tabela: o "que será executado"

A agenda deixa de ser lista e passa a ser **tabela**, uma linha por execução:

| # | música | tom do evento | cifra | áudio | ouvir |
|---|---|---|---|---|---|
| 1 | Eu Sou Livre | G | ✅ | ✅ gravação | ▶︎ |
| 2 | Ousado Amor | E | ✅ | link Spotify | ▶︎ |
| 3 | Nada Mais | C | ✅ | — | busca |

- **cifra**: presente no pacote? (o membro sabe o que recebeu)
- **áudio**: gravação do acervo **ou** link da obra — a coluna que responde *"e quem
  não tem o áudio?"*
- **ouvir**: abre o link exato (ou a busca) — o botão do incremento anterior.

Essa tabela **é** a playlist: a ordem do culto, com o que tocar. E é a **entrada**
para a playlist nas plataformas (Spotify/Deezer) quando o OAuth existir — os links
já estão ali.

## 4. Por que isso é o "básico para compartilhar"

Com o pacote do evento, um membro que **nunca viu** a música recebe:

1. a **ordem** do culto (o que tocar primeiro);
2. a **cifra** (como tocar);
3. o **tom daquele culto** (não o tom original);
4. o **áudio** (para ouvir e acompanhar, mesmo sem ter o arquivo).

É a mesma coisa que o grupo faz hoje por WhatsApp + CifraClub + "alguém me manda o
áudio", num pacote só.

## 5. O que falta

**Entregue em 2026-12-21 (E-012 B2):** 1. `agenda_pacote` (`criar`/`conferir`/`aplicar` em `crates/kentron_ffi/src/agenda_pacote.rs`, manifesto próprio `agenda.json`, sem áudio/stems, gravação local preservada); 2. importar o pacote (adiciona evento + obras faltantes, conflito por id de evento/obra pergunta, pacote danificado/obra recusada/faltante bloqueia) na tela **Importar agenda**; 3. a **tabela** na tela do evento (`EventoDaAgendaPage`: `# | música | tom | cifra | áudio | ouvir`, com o botão **Ouvir** já existente e **Compartilhar agenda**). Ver [CONCLUSION](../CONCLUSION.md) e [CHANGELOG](../../CHANGELOG.md); auditoria `docs/audit/2026-12-21-agenda-pacote-e-tabela.pdf` (N-33/N-34 informativos).

**Falta:** 4. **OAuth** (Spotify/Deezer) para transformar a tabela em playlist na conta — fora do escopo; a decisão de 2026-12-10 é só link.

**Fora (mantido):** mandar stems no pacote de agenda (é backup, não agenda) e reescrever a cifra de terceiro sem origem declarada (ADR-0012).
