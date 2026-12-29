# ADR-0034: Backup e restauração (por seleção) e agenda no calendário do aparelho

**Status**: **Aceito pelo dono em 2026-12-10**
**Data**: 2026-12-10
**Repositório(s) afetado(s)**: kentron-music

## Contexto

O acervo do usuário (cifras, agenda, fichas, stems gerados do áudio dele) vive
**só no aparelho**. Trocar de celular, perder o aparelho ou querer levar o acervo
para outro dispositivo **hoje não tem caminho** — e o `bundle_store` só sabe
exportar **um** bundle.

Duas pressões puxam em direções opostas:

1. **Portabilidade**: o usuário precisa levar o próprio trabalho consigo.
2. **Licença**: o Kentron carrega cifra/letra de origem declarada; qualquer coisa
   com nome de "compartilhar" vira, na prática, canal de redistribuição — o que o
   projeto evita desde as duas letras removidas do repositório (2026-11-27,
   ADR-0012).

Além disso, o compromisso da agenda **vive só no app**: o músico não tem o culto
no calendário do celular, e a equipe de mídia não vê o evento na agenda comum.

## Decisão

1. **A feature se chama "Backup" e "Restaurar"** — e nada mais. Nome, texto e
   ícone não usam "compartilhar", "enviar para a banda", "exportar acervo" ou
   "sincronizar músicas". O que existe é **cópia dos dados do próprio usuário**,
   para ele mesmo (outro aparelho dele, ou o mesmo após perda/troca). O app **não
   hospeda nem distribui** conteúdo; o arquivo sai da máquina do usuário.
2. **O backup é por seleção, não "tudo"**: o usuário marca **obras**, **eventos**
   e, **por obra**, se quer os **stems**. Padrão: texto (cifras, fichas, agenda)
   marcado; **stems desmarcados** — são eles que pesam (centenas de MB por
   música). A tela mostra o **total estimado antes de gerar**.
3. **Formato**: um `.zip` **ZIP64** (backups com stems passam de 4 GB), com
   **método por arquivo** — `deflate` para texto e **`store` para áudio e para o
   que já é comprimido** (PCM não comprime e custa CPU por GB) — e **manifesto**
   (`manifest.json`): versão do esquema,
   data, o que foi incluído e o **hash** de cada arquivo. **Não entram** modelo
   ONNX e caches (reinstaláveis). **O áudio original entra por seleção** — é dado
   do usuário, e **a responsabilidade pelo conteúdo é dele**; o padrão é
   desmarcado **por tamanho**, não por licença.
4. **Os links de áudio fazem parte do backup** — e sem custo: `audio_youtube`,
   `audio_deezer`, `audio_spotify` e `audio_gravacao` são **metadado da cifra**
   (`song.cho`), que entra **sempre**. Consequência: o link **sobrevive** mesmo num
   backup só de texto. O que **não** entra junto é o **ID3 gravado no arquivo de
   áudio**: essa escrita vive no arquivo, e o arquivo só vai no ZIP se o **áudio**
   for selecionado — sem perda, porque a **fonte** do link continua no `song.cho`.
5. **Restauração aplica só o recorte que veio.** O que não veio fica como está —
   restaurar um backup antigo **não apaga** trabalho novo.
6. **Conflito pergunta**: obra com o mesmo `id` → a tela oferece manter a local ou
   a do arquivo; **nunca sobrescreve em silêncio**. Sem `id`, entra como nova.
7. **Agenda no calendário do aparelho**: exportação **`.ics`** (iCalendar RFC
   5545), um `VEVENT` por evento, `DTSTART;VALUE=DATE` (dia inteiro, sem fuso — a
   agenda não tem hora), repertório com tom na descrição, `UID` **estável** para
   não duplicar em importações repetidas. Evento **sem data** fica fora; **data
   inválida não vira compromisso**.

**Emenda 1 (2026-12-29), as gravações vêm marcadas.** O padrão passa a ser
texto, agenda, pessoas **e o áudio original** marcados; **os stems continuam
desmarcados**. Substitui o padrão do áudio do item 3. No celular a gravação mora
dentro do app ([ADR-0025](0025-vinculo-audio-obra.md), emenda 1): desinstalar
depois de um backup sem ela perdia o áudio. Os stems pesam muito mais e se
separam de novo a partir da gravação. Decisão do dono: *"Sim, leve as
gravações"*.

## Alternativas rejeitadas

- **Backup sempre completo**: um ZIP com stems de um repertório passa de
  gigabytes; o usuário pagaria o custo do que não quer.
- **"Compartilhar acervo"**: transformaria o app em canal de redistribuição de
  cifra/letra de origem declarada — colide com a ADR-0012.
- **Sincronização como forma de backup** (R2): acopla portabilidade a rede, e
  portabilidade tem de funcionar **offline**, hoje.
- **Restauração que substitui a biblioteca**: um backup antigo apagaria trabalho
  novo; rejeitado.
- **`.ics` com hora**: a agenda não tem hora; inventar uma criaria compromisso no
  horário errado.

## Consequências

- **Ganho:** o acervo deixa de ser refém de um aparelho; um recorte só de texto
  fica na casa de **centenas de KB** e viaja em segundos; e o culto aparece no
  calendário que a equipe já usa.
- **Custo:** um formato a versionar (manifesto), uma tela com seleção e conflito, e
  a responsabilidade de manter o esquema estável entre versões.
- **Risco assumido:** o arquivo, por ser leve, é fácil de repassar. A mitigação é
  a da decisão 1 — **o produto não chama isso de compartilhar e não distribui
  nada**; o conteúdo de terceiro segue a regra de origem declarada (ADR-0012).
  **O áudio original é dado do usuário**, incluível no backup, e a
  responsabilidade pelo que ele guarda e leva é dele — o produto não decide por
  ele.
- **Fora de escopo:** sincronização entre membros (sessão ao vivo) é outra
  decisão, registrada em [sync ao vivo](../insights/2026-12-10-sync-ao-vivo-na-banda.md);
  esta ADR **não** a cobre.
- **Nota (2026-12-15):** o pedido de **enviar a cifra à banda** é uma função
  nova e separada, **aceita** na [ADR-0039](0039-enviar-a-cifra-a-banda.md) (2026-12-15). Ela
  **não altera esta ADR**: o Backup e o Restaurar **seguem como estão**, com o
  nome, o texto e a postura daqui.

## Referências

- [Backup e restauração — desenho](../insights/2026-12-10-backup-e-restauracao.md)
- [ADR-0006](0006-song-bundle-v1.md) — persistência local
- [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) — letra e domínio público
- [ADR-0022](0022-identidade-sincronizacao-e-backup.md) — identidade, sincronização e backup (R2)
- Núcleo: `agenda_ics` (5 testes) e `bundle_store::export_bundle`/`import_bundle`
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a F0.9 e a F3.8 mantêm a seleção item a item e o total antes de gerar. Vínculo de 2026-12-25; não muda esta decisão.
