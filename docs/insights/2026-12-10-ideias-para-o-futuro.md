# Ideias para o futuro — o que não entra agora (decisão do dono, 2026-12-10)

> *"Tudo que for burocrático agora fica como insight; sua ideia não é ruim, entra
> como insight pro futuro."*

Registro único das ideias **boas e ainda não devidas**: cada uma com o que exige, e
o link do documento onde o desenho está. **Nada daqui é fila** — a fila é outra
(telas, cifra correta, estudo no celular).

## 1. Banda a partir dos contatos do Android

- **O que exige:** permissão `READ_CONTACTS`, tela de seleção, cadastro de
  `Membro` com papéis.
- **Por que espera:** é fluxo de permissão e consentimento (burocracia de loja e de
  usuário final), e o mesmo resultado se obtém digitando o nome — que é o que a v3
  já permite.
- **Desenho:** [banda e convites](2026-12-10-banda-contatos-e-convites.md) §2.

## 2. Convite por e-mail com a banda

- **O que exige:** pacote do evento + banda, compartilhamento pelo sistema.
- **Por que espera:** o **pacote de agenda** já é o convite (a foto do estado); o
  refinamento (destinatários, texto do convite, endereços) é conveniência.
- **Limite honesto:** sem servidor **não há roster vivo nem RSVP** — isso é a
  sessão ao vivo.
- **Desenho:** [banda e convites](2026-12-10-banda-contatos-e-convites.md) §3.

## 3. Sessão ao vivo (líder → seguidores)

- **O que exige:** descoberta na mesma rede, sessão, publicação de `{música, seção}`,
  fallback local.
- **Por que espera:** é o maior bloco de engenharia em **zero linha** hoje, e o
  valor depende de a banda estar usando o app.
- **Desenho:** [sync ao vivo](2026-12-10-sync-ao-vivo-na-banda.md).

## 4. Playlist nas plataformas (OAuth)

- **O que exige:** app registrado, OAuth PKCE, deep link, revisão por faixa.
- **Status:** **cancelada por decisão do dono em 2026-12-10** — Spotify/Deezer são
  **só link**. O `pkce.dart` foi removido (histórico em `ee4c85f`).
- **Desenho:** [playlist na conta](2026-12-10-playlist-na-conta-do-usuario.md).
  **Não reabrir sem decisão explícita.**

## 5. ID3: ler e escrever o link no áudio

- **O que exige:** ler `WOAS`/`WOAF` na importação; escrever **só sob comando**.
- **Por que espera:** o link já vive no `song.cho`; o ID3 é conveniência para quem
  abre o arquivo fora do Kentron.
- **Desenho:** [link do áudio](2026-12-10-link-do-audio-na-obra.md) §3.

## 6. MusicXML: ler o link da obra

- **O que exige:** capturar `<miscellaneous-field name="kentron-audio-…">` na
  importação.
- **Por que espera:** importa quem traz MusicXML de fora; o nosso export já carrega
  o link no `song.cho`.
- **Desenho:** [link do áudio](2026-12-10-link-do-audio-na-obra.md) §1.

## 7. Conta e permissão (quem pode editar)

- **O que exige:** identidade de usuário, servidor ou assinatura.
- **Por que espera:** sem rede, "quem edita" é do aparelho.
- **Desenho:** [membros e papéis](2026-12-10-membros-e-papeis.md) §4.

## 8. Histórico de escalas

- **O que exige:** guardar a escala por evento ao longo do tempo.
- **Por que espera:** útil e barato, mas depois da v3 existir.
- **Desenho:** [membros e papéis](2026-12-10-membros-e-papeis.md) §4.

## O que **não** está aqui (está na fila)

- **Telas funcionais** (importação em etapas, leitor/estudo, biblioteca, ajustes).
- **Cifra correta** (o defeito medido: inversões com acorde errado, `Bm7→G/B`).
- **Estudo no celular** (1 boa de 5 hoje).
- **Tabela do evento** com cifra/áudio/ouvir — o "Ouvir" já resolve links.
- **Backup e restauração** (ADR-0034 aceita) e **compartilhar agenda** (o pacote).
