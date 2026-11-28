# Insight — Estudo de 5 projetos abertos de transcrição (o que se aprende, o que não se copia)

**Data:** 2026-11-27/28 · **Autoria:** sessão de engenharia · **Escopo:** leitura de código e de README de 5 repositórios, clonados **rasos** em `/tmp/estudo` — **nada foi instalado, executado ou testado**; os apontamentos são de **leitura**, não de uso · **Questão:** que técnica existe nesses projetos, e o que disso serve a este produto sem violar licença nem virar cópia barata.

## Evidências (o que cada um é, de fato)

**1 · `Music-and-Culture-Technology-Lab/omnizart`** — MCT Lab / Academia Sinica, publicado no JOSS (o artigo acompanha o próprio repositório; Wu et al.). **Não transcreve letra** (`lyric` = **zero ocorrência** no repositório): faz **instrumentos com altura, melodia vocal (contorno de F0), acordes, eventos de bateria e batida**. Código em **Keras/TensorFlow**, com modelos **frame-level** por tarefa (`omnizart/{music,vocal_contour,drum,beat,chord,feature,patch_cnn}`) e **pós-processamento musical** descrito por um **esquema de ajustes** (`constants/schema/music_settings.py`). Batida/drum usam **HMM** (`feature/beat_for_drum.py`).

**2 · `chrisdonahue/sheetsage`** — transcreve música pop em **lead sheet (melodia + harmonia)** com saída **PDF + LilyPond + MIDI**, entrada por arquivo **ou URL do YouTube**, empacotado em Docker (~4 GB). Em `sheetsage/infer.py` está o desenho: **duas representações de entrada** (`Handcrafted` × **`Jukebox`** — embeddings de um modelo de música pré-treinado), **encoder Transformer** (`EncOnlyTransducer`), `madmom` para batida, e uma camada simbólica de **teoria** (`Chord, Harmony, KeyChanges, LeadSheet, Melody, MeterChanges, TempoChanges`) antes da notação.

**3 · `AudiTranscribe/AudiTranscribe`** — **arquivado em 09/09/2023** pelo próprio autor. Aplicativo **Java** (Maven) de transcrição **assistida à mão**: converte áudio em **espectrograma**, o usuário clica nas linhas para **ouvir notas** e vai transcrevendo. Não é motor de IA.

**4 · `doomsean/tabs`** — **não é software**: é um **acervo de tablaturas feitas à mão** (Elder, Khruangbin, Ryan Adams…), em texto, com a declaração de que foram tiradas **de fontes primárias, nunca de transcrições existentes**.

**5 · `hanjuTsai/MusicTranscription`** — ferramenta (52 ★, 23 commits) para transcrever **múltiplas fontes** de uma música em **partitura por fonte**, criada para dar partitura grátis ao clube de a cappella da NTU. **O desenho está declarado no README:** como **não existe dataset fim-a-fim**, o projeto se divide em **duas fases — separar as fontes e transcrever cada fonte em partitura** — e **valida por re-síntese**: gera o som da partitura no **MuseScore** e compara com o áudio original.

## Licenças — é isto que separa "estudo" de "cópia" (ADR-0013)

| repositório | licença | consequência para nós |
|---|---|---|
| omnizart | **MIT** | estudo; MIT é compatível em tese, mas **não copiamos** |
| sheetsage | **código MIT, mas dataset e modelos `CC BY-NC-SA 3.0`** (derivados do HookTheory) | ⚠️ **os pesos não podem entrar no produto** — **NC** proíbe uso comercial e **SA** contamina derivados |
| AudiTranscribe | **GPL-3.0** | ❌ **nenhum código** — incompatível com Apache-2.0, mesmo precedente do AGPL já registrado na ADR-0013 |
| tabs | **sem arquivo de licença** | conteúdo do autor → **só referência de formato** |
| MusicTranscription | **sem licença visível** | estudo apenas |

## Alternativas e crítica (o que vale aprender)

| ideia | de quem | o que muda aqui |
|---|---|---|
| **Validação por re-síntese** (áudio → partitura → áudio, comparado no MuseScore) | MusicTranscription | métrica que **não depende de gabarito humano**: serve para cifra/notação, onde hoje medimos com o gabarito do dono. Mesmo princípio de "medir com o instrumento que decide" |
| **Duas fases: separar → transcrever cada fonte** | MusicTranscription | é **o desenho que já temos** (Demucs + `mir_engine`/`notation_bundle`); o deles existe porque **não há dataset fim-a-fim** — o mesmo motivo que nos levou ao caminho por partes |
| **Representação por embeddings de modelo pré-treinado** (`Jukebox`) contra features manuais | sheetsage | A/B que **podemos fazer**: hoje o nosso croma/CQT é "handcrafted" |
| **Camada simbólica de teoria** antes da notação | sheetsage | confirma a fronteira que praticamos: o modelo neural decide, a **camada simbólica explica e nomeia** |
| **Saída por engraver** (LilyPond → PDF) | sheetsage | exportação de partitura sem desenharmos tipografia |
| **Esquema declarado de ajustes musicais** | omnizart | mesma disciplina da nossa `LIMIAR_DA_TERCA`: limiar **nomeado onde mora a medição que o justifica** |
| **Fluxo assistido à mão** (espectrograma + clicar para ouvir) | AudiTranscribe | **UX para a conferência humana**, que o desenho exige (termo §7.2/§7.6) e que hoje não tem interface |
| Tablatura como **acervo humano de fontes primárias** | tabs | referência de **formato** (corda/casa); o conteúdo é do autor |

**Crítica e limites:** a leitura é de **código e README**, sem executar nada; **omnizart** e **sheetsage** resolvem **melodia/harmonia**, não **letra cantada** — não respondem ao nosso ASR; **AudiTranscribe** está arquivado e é GPL; **tabs** é acervo, não engenharia; e do **MusicTranscription** o clone veio **sem conteúdo** (branch quebrada) — o que sei dele vem da **página do repositório**, não do código.

## Encaminhamento

Três candidatas a **medição** (nenhuma autoriza implementação): **(a)** validação por **re-síntese** para cifra/notação; **(b)** A/B **handcrafted × embeddings** na representação do MIR; **(c)** fluxo de **conferência assistida** (espectrograma + audição) para a revisão humana. E uma **regra que já vale**: **nenhum peso ou dataset** desses projetos entra no produto — sheetsage é **NC/SA** e AudiTranscribe é **GPL**. Vinculado a [PENDING](../PENDING.md) e à [nota técnica da transcrição](../runbooks/transcricao-de-letra-experimental.md).

