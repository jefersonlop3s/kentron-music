# ADR-0027 — Distribuição dos pesos do separador: baixar no primeiro uso, com hash conferido

Status: **Aceito** pelo dono em 2026-12-01 (*"Aceitar e baixar no primeiro uso"*) — **emendado no mesmo dia**: o **espelho próprio foi rejeitado** pelo dono (*"não… GitHub não é CDN. Mantemos baixar da fontes oficiais"*). A decisão vigente é **baixar da origem oficial** (StemSplit/Hugging Face), que é CDN.
Repositórios/contratos afetados: `kentron-music` — `apps/kentron_app` (tela de instalação e empacotamento), `crates/kentron_ffi` (ponte de instalação/conferência), `crates/mir_engine` (constantes do modelo), `models/MANIFEST.toml` (registro canônico) e `THIRD_PARTY_NOTICES.md` (aviso de licença).
Relação: executa o resíduo da [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F2/F3) apontado no [GAP dos pesos no aparelho](../gaps/2026-12-01-stems-sem-pesos-no-aparelho.md); não altera a [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (o modelo e a licença continuam os mesmos) nem a [ADR-0016](0016-decodificacao-de-audio-sem-ffmpeg.md).

## Contexto

A separação de stems é o que sustenta metade do produto (mixer do Estudo, relação bumbo×caixa, modos Baixo/Drum chart), e ela **não roda no aparelho**: medido em 2026-12-01, o **runtime ONNX já viaja** com o app nos três alvos — o `ort` 2.0.0-rc.15 linka os artefatos pré-compilados **estaticamente** (`llvm-readelf` no `libkentron_ffi.so` arm64 não pede `libonnxruntime.so`; 32.192 ocorrências do runtime num binário de 34,7 MB; framework iOS de 30,1 MB) — e o que falta é **o arquivo de pesos**, de **136,4 MB** (130,1 MiB; `htdemucs_6s_fp16weights.onnx`, sha256 `7ce55792…dce56869`).

Três fatos delimitam a decisão:

1. **O peso não é código.** É dado versionado por conteúdo: o `models/MANIFEST.toml` já registra licença, URL e sha256, e a doutrina do projeto é **nada de peso no git** (`scripts/baixar-pesos.sh` baixa e confere).
2. **136 MB (130 MiB) não cabem confortavelmente no APK.** O `app-debug.apk` tem hoje **106,5 MB** (o `.so` do núcleo sozinho são 24,9 MB comprimidos) e os pesos comprimem pouco (fp16). Empacotar levaria o artefato a ~237 MiB, encostando nos limites de download do Play para o módulo base (~200 MB) e exigindo **Play Asset Delivery** — maquinário que o Flutter não oferece sem plugin nativo e que muda o pipeline de release.
3. **O uso é offline, a instalação não precisa ser.** Depois de instalado, o app não faz rede para separar (é o que a ADR-0013 sustenta: o áudio é do usuário, local). O momento de rede é único e explícito.

## Licença e redistribuição (medido na fonte, 2026-12-01)

A pergunta que o dono fez foi *"eu mesmo posso redistribuir?"* — e ela importa mesmo sem espelho, porque define o que o aviso de licença precisa dizer. Verificado no arquivo, não na memória:

| fonte | o que diz |
|---|---|
| [LICENSE do `facebookresearch/demucs`](https://github.com/facebookresearch/demucs/blob/main/LICENSE) | **MIT**, "Copyright (c) Meta Platforms, Inc. and affiliates" — concede *"use, copy, modify, merge, publish, **distribute**, sublicense, and sell copies"* |
| [README do Demucs](https://github.com/facebookresearch/demucs) | *"Demucs is released under the MIT license as found in the LICENSE file"* — sem licença separada para os pesos |
| [model card do ONNX que usamos](https://huggingface.co/StemSplitio/htdemucs-6s-onnx) | *"This repo is MIT-licensed, matching the original HT-Demucs"*, com atribuição exigida (Meta + StemSplit + citação do artigo) e metadados do Hub declarando `License: mit` |
| `dl.fbaipublicfiles.com` (origem dos `.th`) | o arquivo é servido **sem termo próprio** — é o que a ADR-0017 registrou |

**Leitura:** a redistribuição é **permitida**, e a cadeia é explícita — o arquivo que usamos é o **export ONNX do StemSplit**, que declara MIT para si mesmo, derivado do peso original do Meta sob MIT. A condição da MIT é simples e verificável: **carregar o aviso de copyright e o texto da permissão**, sem garantia e sem sugerir endosso. Isso vira `THIRD_PARTY_NOTICES.md` no repositório e a tela "Sobre" do app.

**Risco residual, declarado:** a MIT do Meta é a do **repositório**; não há cláusula assinada especificamente para os **pesos** publicados fora dele. É uma ambiguidade comum a modelos abertos, e ela é **menor** aqui porque não redistribuímos o `.th` do Meta, e sim o ONNX de quem já o licenciou em MIT — e, com o espelho rejeitado, **não redistribuímos nada**: o app baixa do próprio publicador.

**Sobre "um repo nosso":** a ideia foi considerada e **rejeitada pelo dono** depois da medição. Os fatos que sustentam a rejeição: o arquivo tem **136,4 MB** e não entra no git (o GitHub recusa acima de 100 MB por push), então o espelho teria de ser *release asset* — e release asset do GitHub **não é CDN**: responde por URL assinada de ~1 h, sem SLA de banda. Hospedar um binário de 136 MB por instalação num lugar que não é CDN cria um ponto de falha **pior** que a origem, sem ganho. A origem oficial que já usamos é CloudFront.

### Comportamento da origem oficial, medido (2026-12-01)

O que o cliente do app precisa saber — medido na URL do StemSplit/Hugging Face, não suposto:

| medido | consequência para a implementação |
|---|---|
| `huggingface.co/…/resolve/main/<arquivo>` responde **302** para `us.aws.cdn.hf.co` (CloudFront) com URL assinada | é **CDN** de verdade, mas a URL resolvida é assinada e **não pode ser cacheada**; cada tentativa recomeça pela URL `resolve` |
| destino responde **`accept-ranges: bytes`** (`206` + `content-range: …/136428532`) | **retomar** download interrompido é possível pedindo `Range` à URL estável |
| a origem envia **`x-linked-etag: "7ce55792…dce56869"`** e **`x-linked-size: 136428532`** | o **sha256 do MANIFEST é o ETag** que o servidor publica — um cruzamento a mais, de graça, na mesma requisição |
| `content-type: application/octet-stream` | progresso vem da resposta final; sem surpresa de compressão |

**Limite declarado:** a disponibilidade do app depende de **um** repositório de terceiro. A mitigação não é hospedar cópia — é o que a decisão 3 já garante: **"instalar de um arquivo"** funciona sem a origem (quem tem o `.onnx` instala), a tela **falha alto** com a URL e o hash quando a origem não responde, e o sha256 garante que qualquer arquivo obtido por fora é o mesmo. Se a origem sumir de vez, o caminho é trocar a URL no MANIFEST — não construir infraestrutura própria.

## Decisão

1. **Baixar no primeiro uso, sob comando explícito do usuário** — nunca em silêncio, nunca no arranque. O convite aparece no **onboarding** como passo opcional (com "pular") e volta na **importação** quando a separação é pedida; a tela diz **quanto** vai baixar (136 MB), **de onde** e **para quê**.
2. **O download é conferido por sha256 antes de ser aceito.** O arquivo desce para um temporário e só é promovido a `<base_dir>/modelos/htdemucs_6s.onnx` se o hash bater com o registrado; truncado ou corrompido é **recusado com o hash obtido e o esperado** — a mesma conferência que a ponte já faz a cada separação, aqui antecipada para o momento da instalação.
3. **"Instalar de um arquivo" é caminho de primeira classe**, não consolo: quem já tem o `.onnx` (ou está sem rede) escolhe o arquivo e a mesma conferência decide. É também o caminho do **desktop**, onde não há loja e o arquivo pode vir do `scripts/baixar-pesos.sh`.
4. **O registro canônico continua sendo o `models/MANIFEST.toml`.** A URL, o tamanho e o sha256 usados pelo app **não** são uma segunda verdade: vivem em constantes do `mir_engine` (`stems_onnx`) com **teste que compara com o MANIFEST** — se um mudar sem o outro, o teste reprova. Hash de conteúdo vale mais que frase de licença, e um registro que diverge do outro é dívida silenciosa.
5. **Sem espelho próprio: o app baixa da origem oficial.** Decisão do dono, com o motivo medido — o arquivo não cabe no git e *release asset* do GitHub não é CDN; hospedar 136 MB por instalação num lugar sem SLA é pior que a origem, que já é CDN (CloudFront) e publica o sha256 como ETag. A origem fica registrada em `weights_url` no `models/MANIFEST.toml`, e trocá-la (se ela sumir ou mudar) é mudar **uma linha** — o app só conhece URL + hash.
6. **O aviso de licença é parte da entrega, não cortesia:** `THIRD_PARTY_NOTICES.md` no repositório (MIT do Meta, MIT do export, citação do artigo) e o conteúdo na tela "Sobre". Mesmo sem redistribuir, a atribuição é exigida pela model card e é o que mantém a proveniência legível.
7. **Sem download em segundo plano e sem rebaixar o que já confere:** se o arquivo do caminho canônico já tem o sha256 certo, o app não baixa nada e a tela mostra "instalado".
8. **A retomada é possível e será usada:** a origem anuncia `accept-ranges`, então o download grava em `.part` e pede `Range` do ponto onde parou, sempre recomeçando pela URL `resolve` (a assinada não é cacheada). Se a origem deixar de honrar `Range`, o cliente **recomeça do zero** e diz que recomeçou — nunca completa um arquivo pela metade.
9. **Fora de escopo:** espelho/espelhos de terceiro, atualização automática do modelo, e qualquer telemetria do download.

**Alternativas rejeitadas:**

- **Empacotar como *asset*** (offline desde o primeiro minuto): rejeitada pelo tamanho — o artefato dobra, o limite do Play exige *Play Asset Delivery* e cada atualização do app reenviaria 136 MB que não mudaram. Se o dono priorizar "funciona sem rede desde a instalação", é a alternativa legítima, e a decisão inverte.
- **Baixar no arranque, em silêncio**: rejeitada por doutrina (fallback silencioso é proibido) e por respeito ao plano de dados do usuário.
- **Híbrido (asset + download de reserva)**: rejeitada por dobrar caminhos, testes e o artefato.
- **Depender só da origem oficial (sem espelho)**: **é a decisão**, não a alternativa rejeitada — o dono comparou e escolheu assim (*"GitHub não é CDN. Mantemos baixar da fontes oficiais"*). A origem é CDN, publica o sha256 como ETag e não exige infraestrutura nossa.
- **Espelho próprio em *release asset* do GitHub**: rejeitada pelo dono no mesmo dia. Não é CDN (URL assinada de ~1 h, sem SLA de banda), e hospedar 136 MB por instalação criaria um ponto de falha pior que a origem — além de exigir o upload como ato manual a cada versão do modelo.

## Consequências

**Ganhos:** o APK fica em ~106 MiB, os pesos viajam por conteúdo (hash), o offline no uso é preservado, e o desktop e o aparelho passam a usar **o mesmo caminho** (`<base_dir>/modelos/…`) — o que elimina o caminho relativo ao CWD que quebrou no aparelho. O aceite (a) da E-005 (*separar no app*) fica alcançável sem tocar no pipeline de release.

**Custos e riscos assumidos:**

- **Uma rede no setup.** Sem rede e sem o arquivo, a separação não roda — e a tela **diz isso** em vez de fingir. O caminho "instalar de arquivo" cobre o caso offline.
- **A disponibilidade depende da origem oficial** — um repositório de terceiro que pode mudar ou sumir. Mitigação declarada: "instalar de arquivo" (funciona sem a origem), erro que nomeia URL e hash, e a troca de URL como uma linha do MANIFEST. Não hospedamos cópia — decisão do dono.
- **136 MB no plano do usuário** — mitigado por ser comando explícito, com tamanho à vista (Wi-Fi preferencial fica como melhoria).
- **Trabalho a construir:** botão com progresso (onboarding e importação), download retomável por `Range`, instalação por arquivo, a ponte `instalar_pesos`/`informacoes_dos_pesos`, o teste de deriva com o MANIFEST, o `THIRD_PARTY_NOTICES.md` na tela "Sobre" e a **prova em aparelho** (separar uma gravação real em Android arm64 e iOS, com tempo e stems).

**Reversibilidade:** alta. A decisão é de **empacotamento**, não de domínio: trocar para *asset* depois muda só a origem do arquivo — o caminho canônico e a conferência continuam valendo.

## Referências e evolução

- [GAP: stems sem pesos no aparelho](../gaps/2026-12-01-stems-sem-pesos-no-aparelho.md) — a medição que abre esta ADR.
- [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F2/F3) · [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (modelo e licença) · [ADR-0016](0016-decodificacao-de-audio-sem-ffmpeg.md) (sem ffmpeg) · [ADR-0001](0001-licenca-apache-2-0.md) (licenças aceitas para pesos, via `models/MANIFEST.toml`).
- [Insight dos aprendizados de ASR/separador](../insights/2026-11-30-aprendizados-do-asr-dos-modelos-e-da-separacao.md) — "stem cacheado + versões com hash" é a doutrina de previsibilidade que esta ADR estende à **distribuição** do peso.
