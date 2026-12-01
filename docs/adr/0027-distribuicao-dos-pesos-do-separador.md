# ADR-0027 — Distribuição dos pesos do separador: baixar no primeiro uso, com hash conferido

Status: **Aceito** pelo dono em 2026-12-01 — *"Aceitar e baixar no primeiro uso"*, com o **espelho próprio** proposto por ele (*"um repo nosso, com cópia do peso… para que o app baixe no momento do onboarding"*). Espelho definido: **`personal-digital-sovereignty/sp-assets`** (release `demucs-htdemucs-6s-v1`).
Repositórios/contratos afetados: `kentron-music` — `apps/kentron_app` (tela de instalação e empacotamento), `crates/kentron_ffi` (ponte de instalação/conferência), `crates/mir_engine` (constantes do modelo), `models/MANIFEST.toml` (registro canônico) e `THIRD_PARTY_NOTICES.md` (aviso exigido pela licença); e **`personal-digital-sovereignty/sp-assets`** (hospedagem do binário e da proveniência).
Relação: executa o resíduo da [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F2/F3) apontado no [GAP dos pesos no aparelho](../gaps/2026-12-01-stems-sem-pesos-no-aparelho.md); não altera a [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (o modelo e a licença continuam os mesmos) nem a [ADR-0016](0016-decodificacao-de-audio-sem-ffmpeg.md).

## Contexto

A separação de stems é o que sustenta metade do produto (mixer do Estudo, relação bumbo×caixa, modos Baixo/Drum chart), e ela **não roda no aparelho**: medido em 2026-12-01, o **runtime ONNX já viaja** com o app nos três alvos — o `ort` 2.0.0-rc.15 linka os artefatos pré-compilados **estaticamente** (`llvm-readelf` no `libkentron_ffi.so` arm64 não pede `libonnxruntime.so`; 32.192 ocorrências do runtime num binário de 34,7 MB; framework iOS de 30,1 MB) — e o que falta é **o arquivo de pesos**, de **136,4 MB** (130,1 MiB; `htdemucs_6s_fp16weights.onnx`, sha256 `7ce55792…dce56869`).

Três fatos delimitam a decisão:

1. **O peso não é código.** É dado versionado por conteúdo: o `models/MANIFEST.toml` já registra licença, URL e sha256, e a doutrina do projeto é **nada de peso no git** (`scripts/baixar-pesos.sh` baixa e confere).
2. **136 MB (130 MiB) não cabem confortavelmente no APK.** O `app-debug.apk` tem hoje **106,5 MB** (o `.so` do núcleo sozinho são 24,9 MB comprimidos) e os pesos comprimem pouco (fp16). Empacotar levaria o artefato a ~237 MiB, encostando nos limites de download do Play para o módulo base (~200 MB) e exigindo **Play Asset Delivery** — maquinário que o Flutter não oferece sem plugin nativo e que muda o pipeline de release.
3. **O uso é offline, a instalação não precisa ser.** Depois de instalado, o app não faz rede para separar (é o que a ADR-0013 sustenta: o áudio é do usuário, local). O momento de rede é único e explícito.

## Licença e redistribuição (medido na fonte, 2026-12-01)

A pergunta que decide se existe espelho próprio é *"podemos redistribuir o peso?"*. Verificado no arquivo, não na memória:

| fonte | o que diz |
|---|---|
| [LICENSE do `facebookresearch/demucs`](https://github.com/facebookresearch/demucs/blob/main/LICENSE) | **MIT**, "Copyright (c) Meta Platforms, Inc. and affiliates" — concede *"use, copy, modify, merge, publish, **distribute**, sublicense, and sell copies"* |
| [README do Demucs](https://github.com/facebookresearch/demucs) | *"Demucs is released under the MIT license as found in the LICENSE file"* — sem licença separada para os pesos |
| [model card do ONNX que usamos](https://huggingface.co/StemSplitio/htdemucs-6s-onnx) | *"This repo is MIT-licensed, matching the original HT-Demucs"*, com atribuição exigida (Meta + StemSplit + citação do artigo) e metadados do Hub declarando `License: mit` |
| `dl.fbaipublicfiles.com` (origem dos `.th`) | o arquivo é servido **sem termo próprio** — é o que a ADR-0017 registrou |

**Leitura:** a redistribuição é **permitida**, e a cadeia é explícita — o arquivo que usamos é o **export ONNX do StemSplit**, que declara MIT para si mesmo, derivado do peso original do Meta sob MIT. A condição da MIT é simples e verificável: **carregar o aviso de copyright e o texto da permissão**, sem garantia e sem sugerir endosso. Isso vira `THIRD_PARTY_NOTICES.md` no repositório e a tela "Sobre" do app.

**Risco residual, declarado:** a MIT do Meta é a do **repositório**; não há cláusula assinada especificamente para os **pesos** publicados fora dele. É uma ambiguidade comum a modelos abertos, e ela é **menor** aqui porque não redistribuímos o `.th` do Meta, e sim o ONNX de quem já o licenciou em MIT. Se o dono quiser risco zero de interpretação, a saída é manter a URL de origem como padrão e o espelho como reserva — o hash garante que os dois são o mesmo arquivo.

**Consequência prática para "um repo nosso":** o arquivo tem **136,4 MB** e **não pode entrar no git** — o GitHub recusa arquivo acima de 100 MB por push (e avisa acima de 50 MB). O espelho escolhido é o **`sp-assets`**, que já existe para exatamente isso (as gramáticas tree-sitter), com **asset de release** (limite de 2 GB por arquivo) e a proveniência versionada ao lado.

### Comportamento do espelho, medido (2026-12-01)

O que o cliente do app precisa saber, medido no asset equivalente do `sp-assets`:

| medido | consequência para a implementação |
|---|---|
| `github.com/…/releases/download/<tag>/<arquivo>` responde **302** para `release-assets.githubusercontent.com` com URL **assinada e expirada (~1 h)** | a URL resolvida **não pode ser cacheada**; toda tentativa (inclusive retomada) recomeça pela URL estável do release |
| o destino responde **`accept-ranges: bytes`** (`206` + `content-range`) | **retomar** download interrompido é possível pedindo `Range` à URL estável — o GitHub emite assinatura nova a cada requisição |
| `content-type: application/octet-stream` e `cache-control: no-cache` no 302 | progresso vem da resposta final; nenhuma CDN intermediária garante o objeto |

**Limites do espelho, declarados:** release asset do GitHub **não é CDN** — não há SLA nem limite de banda acordado, e o destino é assinado por hora. Para o volume de um app pessoal é adequado; se o produto escalar, o caminho é objeto em storage próprio (R2/S3) sem mudar o desenho — o app só conhece a URL e o hash.

## Decisão

1. **Baixar no primeiro uso, sob comando explícito do usuário** — nunca em silêncio, nunca no arranque. O convite aparece no **onboarding** como passo opcional (com "pular") e volta na **importação** quando a separação é pedida; a tela diz **quanto** vai baixar (136 MB), **de onde** e **para quê**.
2. **O download é conferido por sha256 antes de ser aceito.** O arquivo desce para um temporário e só é promovido a `<base_dir>/modelos/htdemucs_6s.onnx` se o hash bater com o registrado; truncado ou corrompido é **recusado com o hash obtido e o esperado** — a mesma conferência que a ponte já faz a cada separação, aqui antecipada para o momento da instalação.
3. **"Instalar de um arquivo" é caminho de primeira classe**, não consolo: quem já tem o `.onnx` (ou está sem rede) escolhe o arquivo e a mesma conferência decide. É também o caminho do **desktop**, onde não há loja e o arquivo pode vir do `scripts/baixar-pesos.sh`.
4. **O registro canônico continua sendo o `models/MANIFEST.toml`.** A URL, o tamanho e o sha256 usados pelo app **não** são uma segunda verdade: vivem em constantes do `mir_engine` (`stems_onnx`) com **teste que compara com o MANIFEST** — se um mudar sem o outro, o teste reprova. Hash de conteúdo vale mais que frase de licença, e um registro que diverge do outro é dívida silenciosa.
5. **O espelho é o `personal-digital-sovereignty/sp-assets`, e o upload é ato do dono.** É um repositório **público, sem código** — só distribuição de artefato binário —, que já hospeda as gramáticas tree-sitter no mesmo padrão. O peso vai como **asset da release `demucs-htdemucs-6s-v1`** (o blob **não** entra no git: 136,4 MB excede o limite de 100 MB por push do GitHub), acompanhado de `THIRD_PARTY_NOTICES.md` e `SHA256SUMS`; a proveniência (origem, tamanho, hash, licença, citação) fica versionada no diretório `demucs-htdemucs-6s` do próprio `sp-assets`. A **origem registrada** (URL do StemSplit) continua no MANIFEST como `source_url`, e o espelho é a mesma *bytes* — o sha256 é quem afirma isso.
6. **O aviso de licença é parte da entrega, não cortesia:** `THIRD_PARTY_NOTICES.md` no repositório (MIT do Meta, MIT do export, citação do artigo), o mesmo arquivo **anexado à release** no espelho e o conteúdo na tela "Sobre". Redistribuir sem o aviso é o único jeito de **não** cumprir a licença.
7. **Sem download em segundo plano e sem rebaixar o que já confere:** se o arquivo do caminho canônico já tem o sha256 certo, o app não baixa nada e a tela mostra "instalado".
8. **Fora de escopo:** retomada de download interrompido (fica como melhoria), atualização automática do modelo, e qualquer telemetria do download.

**Alternativas rejeitadas:**

- **Empacotar como *asset*** (offline desde o primeiro minuto): rejeitada pelo tamanho — o artefato dobra, o limite do Play exige *Play Asset Delivery* e cada atualização do app reenviaria 136 MB que não mudaram. Se o dono priorizar "funciona sem rede desde a instalação", é a alternativa legítima, e a decisão inverte.
- **Baixar no arranque, em silêncio**: rejeitada por doutrina (fallback silencioso é proibido) e por respeito ao plano de dados do usuário.
- **Híbrido (asset + download de reserva)**: rejeitada por dobrar caminhos, testes e o artefato.
- **Depender só da URL de terceiro (sem espelho)**: rejeitada pelo dono — a disponibilidade do app não pode depender de um repositório de exportador que pode mudar ou sumir; o espelho próprio é a mesma *bytes*, provada pelo sha256.

## Consequências

**Ganhos:** o APK fica em ~106 MiB, os pesos viajam por conteúdo (hash), o offline no uso é preservado, e o desktop e o aparelho passam a usar **o mesmo caminho** (`<base_dir>/modelos/…`) — o que elimina o caminho relativo ao CWD que quebrou no aparelho. O aceite (a) da E-005 (*separar no app*) fica alcançável sem tocar no pipeline de release.

**Custos e riscos assumidos:**

- **Uma rede no setup.** Sem rede e sem o arquivo, a separação não roda — e a tela **diz isso** em vez de fingir. O caminho "instalar de arquivo" cobre o caso offline.
- **A dependência da URL** é operacional e agora é **nossa**: o espelho (`sp-assets`) tira a disponibilidade do terceiro do caminho crítico, e o teste de deriva mantém MANIFEST, constantes e espelho descrevendo o mesmo arquivo.
- **136 MB no plano do usuário** — mitigado por ser comando explícito, com tamanho à vista (Wi-Fi preferencial fica como melhoria).
- **O espelho não é CDN:** release asset do GitHub não tem SLA e serve por URL assinada de ~1 h. Aceitável no volume atual; trocar por storage próprio depois é mudar uma URL no MANIFEST, sem tocar no app.
- **Trabalho a construir:** botão com progresso (onboarding e importação), instalação por arquivo, a ponte `instalar_pesos`/`informacoes_dos_pesos`, o teste de deriva com o MANIFEST, o `THIRD_PARTY_NOTICES.md` na tela "Sobre" e a **prova em aparelho** (separar uma gravação real em Android arm64 e iOS, com tempo e stems).

**Reversibilidade:** alta. A decisão é de **empacotamento**, não de domínio: trocar para *asset* depois muda só a origem do arquivo — o caminho canônico e a conferência continuam valendo.

## Referências e evolução

- [GAP: stems sem pesos no aparelho](../gaps/2026-12-01-stems-sem-pesos-no-aparelho.md) — a medição que abre esta ADR.
- [Runbook: publicar os pesos no espelho](../runbooks/publicar-pesos-no-espelho.md) — os comandos do ato de upload, a proveniência a versionar e a verificação por fora.
- [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F2/F3) · [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (modelo e licença) · [ADR-0016](0016-decodificacao-de-audio-sem-ffmpeg.md) (sem ffmpeg) · [ADR-0001](0001-licenca-apache-2-0.md) (licenças aceitas para pesos, via `models/MANIFEST.toml`).
- [Insight dos aprendizados de ASR/separador](../insights/2026-11-30-aprendizados-do-asr-dos-modelos-e-da-separacao.md) — "stem cacheado + versões com hash" é a doutrina de previsibilidade que esta ADR estende à **distribuição** do peso.
