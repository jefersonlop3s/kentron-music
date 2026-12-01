# ADR-0027 — Distribuição dos pesos do separador: baixar no primeiro uso, com hash conferido

Status: **Proposto** — aguarda aceite do dono (a escolha muda o artefato de release).
Repositórios/contratos afetados: `kentron-music` — `apps/kentron_app` (tela de instalação e empacotamento), `crates/kentron_ffi` (ponte de instalação/conferência), `crates/mir_engine` (constantes do modelo), `models/MANIFEST.toml` (registro canônico).
Relação: executa o resíduo da [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F2/F3) apontado no [GAP dos pesos no aparelho](../gaps/2026-12-01-stems-sem-pesos-no-aparelho.md); não altera a [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (o modelo e a licença continuam os mesmos) nem a [ADR-0016](0016-decodificacao-de-audio-sem-ffmpeg.md).

## Contexto

A separação de stems é o que sustenta metade do produto (mixer do Estudo, relação bumbo×caixa, modos Baixo/Drum chart), e ela **não roda no aparelho**: medido em 2026-12-01, o **runtime ONNX já viaja** com o app nos três alvos — o `ort` 2.0.0-rc.15 linka os artefatos pré-compilados **estaticamente** (`llvm-readelf` no `libkentron_ffi.so` arm64 não pede `libonnxruntime.so`; 32.192 ocorrências do runtime num binário de 34,7 MB; framework iOS de 30,1 MB) — e o que falta é **o arquivo de pesos**, de **130,1 MB** (`htdemucs_6s.onnx`, fp16, sha256 `7ce55792…dce56869`, MIT, `StemSplitio/htdemucs-6s-onnx`).

Três fatos delimitam a decisão:

1. **O peso não é código.** É dado versionado por conteúdo: o `models/MANIFEST.toml` já registra licença, URL e sha256, e a doutrina do projeto é **nada de peso no git** (`scripts/baixar-pesos.sh` baixa e confere).
2. **130 MB não cabem confortavelmente no APK.** O `app-debug.apk` tem hoje **106,5 MB** (o `.so` do núcleo sozinho são 24,9 MB comprimidos) e os pesos comprimem pouco (fp16). Empacotar levaria o artefato a ~230 MB, encostando nos limites de download do Play para o módulo base (~200 MB) e exigindo **Play Asset Delivery** — maquinário que o Flutter não oferece sem plugin nativo e que muda o pipeline de release.
3. **O uso é offline, a instalação não precisa ser.** Depois de instalado, o app não faz rede para separar (é o que a ADR-0013 sustenta: o áudio é do usuário, local). O momento de rede é único e explícito.

## Decisão

1. **Baixar no primeiro uso, sob comando explícito do usuário** — nunca em silêncio, nunca no arranque. O botão vive onde a separação é pedida (importação) e diz **quanto** vai baixar (130 MB), **de onde** e **para quê**.
2. **O download é conferido por sha256 antes de ser aceito.** O arquivo desce para um temporário e só é promovido a `<base_dir>/modelos/htdemucs_6s.onnx` se o hash bater com o registrado; truncado ou corrompido é **recusado com o hash obtido e o esperado** — a mesma conferência que a ponte já faz a cada separação, aqui antecipada para o momento da instalação.
3. **"Instalar de um arquivo" é caminho de primeira classe**, não consolo: quem já tem o `.onnx` (ou está sem rede) escolhe o arquivo e a mesma conferência decide. É também o caminho do **desktop**, onde não há loja e o arquivo pode vir do `scripts/baixar-pesos.sh`.
4. **O registro canônico continua sendo o `models/MANIFEST.toml`.** A URL, o tamanho e o sha256 usados pelo app **não** são uma segunda verdade: vivem em constantes do `mir_engine` (`stems_onnx`) com **teste que compara com o MANIFEST** — se um mudar sem o outro, o teste reprova. Hash de conteúdo vale mais que frase de licença, e um registro que diverge do outro é dívida silenciosa.
5. **Sem download em segundo plano e sem rebaixar o que já confere:** se o arquivo do caminho canônico já tem o sha256 certo, o app não baixa nada e a tela mostra "instalado".
6. **Fora de escopo:** espelhos/retomada de download (ficam como melhoria), atualização automática do modelo, e qualquer telemetria do download.

**Alternativas rejeitadas:**

- **Empacotar como *asset*** (offline desde o primeiro minuto): rejeitada pelo tamanho — o artefato dobra, o limite do Play exige *Play Asset Delivery* e cada atualização do app reenviaria 130 MB que não mudaram. Se o dono priorizar "funciona sem rede desde a instalação", é a alternativa legítima, e a decisão inverte.
- **Baixar no arranque, em silêncio**: rejeitada por doutrina (fallback silencioso é proibido) e por respeito ao plano de dados do usuário.
- **Híbrido (asset + download de reserva)**: rejeitada por dobrar caminhos, testes e o artefato.

## Consequências

**Ganhos:** o APK fica em ~106 MB, os pesos viajam por conteúdo (hash), o offline no uso é preservado, e o desktop e o aparelho passam a usar **o mesmo caminho** (`<base_dir>/modelos/…`) — o que elimina o caminho relativo ao CWD que quebrou no aparelho. O aceite (a) da E-005 (*separar no app*) fica alcançável sem tocar no pipeline de release.

**Custos e riscos assumidos:**

- **Uma rede no setup.** Sem rede e sem o arquivo, a separação não roda — e a tela **diz isso** em vez de fingir. O caminho "instalar de arquivo" cobre o caso offline.
- **A dependência da URL do Hugging Face** é operacional: a URL é dado do MANIFEST e pode mudar; o **hash** é o que garante a identidade, e o teste de deriva mantém os dois registros juntos.
- **130 MB no plano do usuário** — mitigado por ser comando explícito, com tamanho à vista (Wi-Fi preferencial fica como melhoria).
- **Trabalho a construir:** botão com progresso, instalação por arquivo, a ponte `instalar_pesos`/`informacoes_dos_pesos`, o teste de deriva com o MANIFEST e a **prova em aparelho** (separar uma gravação real em Android arm64 e iOS, com tempo e stems).

**Reversibilidade:** alta. A decisão é de **empacotamento**, não de domínio: trocar para *asset* depois muda só a origem do arquivo — o caminho canônico e a conferência continuam valendo.

## Referências e evolução

- [GAP: stems sem pesos no aparelho](../gaps/2026-12-01-stems-sem-pesos-no-aparelho.md) — a medição que abre esta ADR.
- [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F2/F3) · [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (modelo e licença) · [ADR-0016](0016-decodificacao-de-audio-sem-ffmpeg.md) (sem ffmpeg) · [ADR-0001](0001-licenca-apache-2-0.md) (licenças aceitas para pesos, via `models/MANIFEST.toml`).
- [Insight dos aprendizados de ASR/separador](../insights/2026-11-30-aprendizados-do-asr-dos-modelos-e-da-separacao.md) — "stem cacheado + versões com hash" é a doutrina de previsibilidade que esta ADR estende à **distribuição** do peso.
