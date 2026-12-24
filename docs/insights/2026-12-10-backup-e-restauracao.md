# Backup e restauração — com o nome certo (2026-12-10)

## 1. A restrição que vem antes do desenho

> *"Este backup, principalmente, não pode ser entendível como cópia não
> autorizada: a feature precisa declarar apenas backup e restauração de dados."*

Isso é **regra de produto**, e ela governa nome, texto, ícone e manual:

- O nome é **"Backup"** e **"Restaurar"**. **Nunca** "compartilhar", "enviar para a
  banda", "exportar acervo", "sincronizar músicas".
- O texto diz o que é: **uma cópia dos dados do próprio usuário**, para ele
  mesmo — outro aparelho dele ou o mesmo após perda/troca.
- A UI não sugere distribuição nem convida a passar o arquivo adiante. Quem
  restaurar em outro aparelho é **o dono dos dados**, não "um membro recebendo".
- O arquivo é o dado do usuário (títulos, cifras que **ele** criou/importou,
  agenda, stems gerados a partir do áudio dele). O Kentron **não** distribui obra
  de terceiro: a regra de licença continua a mesma (ADR-0012 e a lição das duas
  letras removidas em 2026-11-27).

**Por que isso importa:** o app já carrega cifra/letra de origem declarada. Um
"compartilhar" com nome de compartilhamento vira, na prática, um canal de
redistribuição — e é exatamente o que o projeto evita desde a primeira letra
removida do repositório.

## 2. Seleção por item — o recorte é do usuário (decisão de 2026-12-10)

> *"O backup pode ser realizado por seleção, não precisa ser tudo."*
> *"É uma forma rápida de compartilhar conteúdo sem ficar preso a gigabytes."*

O backup **não é o acervo inteiro**: o usuário marca **obras**, **eventos da
agenda** e, **por obra**, se quer os **stems**.

- **Padrão sensato:** tudo que é **texto** (cifras, fichas, agenda) marcado;
  **stems desmarcados** — eles são o peso (centenas de MB por música).
- **Total estimado antes de gerar:** a tela soma o que está marcado e mostra o
  tamanho. O usuário decide com o número na frente.
- **Leveza é o ponto:** um recorte só de texto de um repertório inteiro fica na
  casa de **centenas de KB** — cabe num anexo e viaja em segundos. O que
  transforma em gigabytes é o áudio separado, e ele é **opcional por obra**.
- **Áudio original é dado do usuário** e pode entrar no backup (decisão de
  2026-12-10) — desmarcado por padrão por **tamanho**, não por licença.
- **O manifesto registra a seleção:** o `.zip` diz o que foi incluído, com o hash
  de cada arquivo. A restauração aplica **só o que veio**; o que não veio naquele
  recorte **fica como está** na biblioteca.
- **Restauração também por seleção:** dá para trazer um evento sem as obras, ou
  três obras sem os stems — e o que não veio não é tocado.

## 3. O que o backup contém

| conteúdo | inclui? | por quê |
|---|---|---|
| cifras (`.cho`, bundles) | **sim** | é o trabalho do usuário |
| agenda | **sim** | idem |
| metadados/fichas | **sim** | idem |
| **stems** | **opcional** | são grandes (centenas de MB por música); o usuário escolhe |
| modelo/ONNX, caches | **não** | não é dado do usuário; reinstalável |
| áudio original | **por seleção** (padrão desmarcado **por tamanho**) | é **dado do usuário**; a responsabilidade pelo conteúdo é dele |
| **links de áudio** (`audio_*`) | **sempre** | são **metadado da cifra** (`song.cho`) — não pesam e não podem se perder |
| **ID3 gravado** no áudio | **só com o áudio** | vive no arquivo; a fonte do link continua no `song.cho` |

**Decisão de tamanho:** um ZIP com stems de um repertório inteiro passa de
**gigabytes**; por isso os stems são **opcionais por obra**, com o tamanho ao lado
de cada uma e o total estimado antes de gerar.

## 4. O formato

- `.zip` com **manifesto** (`manifest.json`): versão do esquema, data, contagem de
  obras/eventos, e o **hash** de cada arquivo incluído.
- Restauração **por manifesto**: confere hash, e diz o que vai substituir.
- **Conflito:** obra com o mesmo `id` → o padrão é **perguntar** (manter a nova ×
  manter a local); nunca sobrescrever em silêncio. Sem `id`, entra como nova.
- **Nada de sobrescrever a biblioteca inteira**: restaura o que veio, preserva o
  que ficou de fora — senão restaurar um backup antigo apaga trabalho novo.

## 5. O que já existe e o que falta

| peça | estado |
|---|---|
| `export_bundle` / `import_bundle` (bundle_store) | ✅ existe, para **um** bundle |
| biblioteca em diretório com `library.json` | ✅ |
| agenda em disco | ✅ |
| **arquivo único de backup com manifesto** | ❌ falta |
| **restauração com conflito explícito** | ❌ falta |
| **tela de backup/restauração** | ❌ falta |
| hash por arquivo | ✅ `hash::hash_arquivo` existe |

## 6. Ordem de implementação

1. **Catálogo de seleção**: `backup::selecionar(base_dir) -> catálogo` (obras,
   eventos, stems e **tamanho de cada**), para a tela montar as caixas.
2. **Formato**: `backup::criar(base_dir, destino, seleção) -> manifest` e
   `backup::restaurar(arquivo, base_dir) -> relatório` (com conflitos).
3. **Teste** com uma biblioteca de fixture: backup → apagar → restaurar → acervo
   igual (hash a hash), **recorte parcial** que não toca o que ficou de fora, e
   conflito que **pergunta** em vez de sobrescrever.
4. **FFI + tela** com as caixas, o **total estimado** e o texto da regra (só
   "backup"/"restaurar").
5. **Agenda no calendário do aparelho**: `.ics` — já implementado no núcleo
   (`agenda_ics`, 5 testes: um VEVENT por evento, repertório na descrição,
   evento sem data fora, escape RFC 5545, data inválida não vira compromisso).

## 6. Formatos: ZIP, mas com o método certo por arquivo (2026-12-10)

**O container é ZIP**, e ele é o certo por um motivo simples: **abre nativo** em
Windows, macOS, Android e iOS. Um backup que exige o app para ser lido não é
backup — é formato proprietário. Mas "ZIP" não decide a **compressão**, e é aí que
a escolha importa:

| conteúdo | método | por quê |
|---|---|---|
| **texto** (`song.cho`, `meta.json`, `setlists`, `library.json`) | **deflate** | comprime 3–8×; é o grosso do valor e o mínimo do tamanho |
| **áudio** (`.wav` das gravações e stems) | **store** (sem compressão) | PCM **não comprime**: deflate tira 5–15% e **custa minutos de CPU** por GB. Comprimir aqui é queimar bateria por nada |
| **já comprimido** (`.mp3`, `.m4a`, `.ogg`, `.onnx`) | **store** | recomprimir não reduz e pode até crescer |

**ZIP64 é obrigatório**, não opcional: um backup com stems passa de 4 GB, e o ZIP
clássico não representa isso — o arquivo sairia corrompido. O crate `zip` trata
ZIP64 sozinho quando o tamanho exige.

### O que **não** fazer

- **Transcodificar para FLAC/Opus para "economizar"**: FLAC cortaria ~50% do WAV,
  mas **muda o dado**. Backup que altera o áudio não é backup — é conversão. Se o
  usuário tem o áudio, o backup guarda o áudio **como está**.
- **7z/LZMA**: comprime melhor texto, mas (a) não abre nativo em todo lugar, (b) é
  lento na geração, (c) o ganho real está no áudio, que não comprime.
- **Comprimir tudo com deflate "por simetria"**: em 1 GB de stems, isso é tempo de
  CPU e bateria sem ganho — e o arquivo fica quase do mesmo tamanho.
- **Dividir em volumes** (`.zip.001`): complica o usuário e não resolve nada que a
  seleção por item já não resolva.

### O ganho real não está no compressor

Se o backup está grande, o problema é a **seleção**, não o formato: stems são
centenas de MB por música, e a ADR já os deixa **opcionais por obra**. O
compressor não conserta escolha — a tela com o **total estimado** conserta.

### Criptografia

**Não por padrão.** Um ZIP com senha é fácil de perder (senha esquecida = backup
perdido) e o ganho é limitado num arquivo que o usuário controla. Se entrar, entra
como **opção explícita**, com aviso de que sem a senha não há restauração.

## 7. A tela (entregue em 2026-12-10)

- **Onde o arquivo vai:** `<raiz do app>/backups/backup-AAAA-MM-DD-HHMMSS.zip`.
  A data no nome é o que impede o backup de hoje apagar o de ontem.
  **Atualização 2026-12-24 (pedido do dono):** a pasta é privada no celular;
  cada item da lista de backups agora mostra o **caminho completo** do arquivo
  e tem a ação **Salvar cópia** (diálogo nativo de salvar no desktop; folha do
  sistema no celular) para o `.zip` sair para Arquivos/Drive/e-mail.
- **Restaurar de arquivo local e parcial (2026-12-24):** a restauração deixou de
  depender de copiar o `.zip` para a pasta privada: o botão **Escolher arquivo
  do aparelho** abre o seletor do sistema (`file_selector`) e confere o `.zip`
  escolhido. Em Ajustes há entrada própria **Restaurar backup** (a seção de
  restauração aparece antes da lista de inclusão). Na prévia, cada item
  restaurável (obra, evento, stem, áudio) tem caixa de seleção; **Restaurar**
  aplica só o recorte marcado (ou todos), preservando o que ficou de fora.
- **A prévia é obrigatória:** novos · iguais · conflitos · corrompidos, com o
  **aplicar bloqueado** quando há corrompido. Conflito tem interruptor por
  arquivo: desmarcado = **manter local**; marcado = **substituir**.
- **Áudio:** entra como `audio/<obra>/<arquivo>`; na restauração, a gravação do
  `meta.json` é **religada pelo sha256** quando o caminho antigo não existe
  (é o `relocalizar` automático), e a tela diz quantas obras ficaram sem religar.
