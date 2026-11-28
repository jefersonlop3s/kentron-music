# Insight — A ideia do dono: assinatura vocal da música para reescutar os trechos derrubados

**Data:** 2026-11-28 · **Autoria:** dono (ideia) + sessão de engenharia (nomeação, verificação e medição) · **Escopo:** avaliação de viabilidade, com as **fontes verificadas na origem** e o **teste de primeira ordem** rodando · **Ideia do dono:** *usar os trechos bons para isolar e reconhecer a voz e formar uma "assinatura" da voz daquela música (um pré-treino dela); nos trechos ruins, aplicar esse reconhecimento para eliminar instrumental e ruído com essa assinatura, melhorando o reconhecimento.*

## A ideia tem nome técnico — e é uma linha de pesquisa real da Microsoft

Isto **é** *Personalized Speech Enhancement* (**PSE**): separação/realce **condicionado por locutor**. A referência canônica é o **VoiceFilter** (Google, 2018: *targeted voice separation by speaker-conditioned spectrogram masking*) e sua versão de dispositivo, **VoiceFilter-Lite**; a Microsoft publica o equivalente para comunicação em tempo real. O paralelo do Teams que o dono trouxe **está correto no conceito**: extrai-se um *embedding* de locutor de uma amostra e ele é **injetado na rede** para dar ganho ≈1 ao locutor-alvo e ≈0 a ruído e **a outras vozes**.

### Verificação das fontes (feita na origem, hoje)

| afirmação | veredito |
|---|---|
| `github.com/microsoft/DNS-Challenge` existe e é da Microsoft | **VERIFICADO** — 1,5k ★, 460 forks, 212 commits; **código MIT**, dados CC-BY; contém **`DNSMOS/`** e **`WAcc/`** (Word Accuracy) e scripts de **DNS1–5**, inclusive **`download-dns-challenge-4-pdns.sh`** — isto é, existe uma **trilha "Personalized DNS"** |
| `github.com/microsoft/AEC-Challenge` existe | **VERIFICADO** — 513 ★, **MIT**, ICASSP 2023, "**second track for personalized acoustic echo cancellation**", latência de **20 ms**, **AECMOS** full-band; os vencedores foram julgados por MOS **e taxa de acerto de palavras** |
| Autores citados (Cutler, Gamper, Braun, Tashev…) | **PARCIALMENTE VERIFICADO** — os nomes existem no diretório de pesquisadores da MSR com contagem de publicações coerente; **os títulos exatos "E3Net" e "Personalized DeepVQE" não foram confirmados** na minha consulta |
| Números do resumo do Gemini (30.000 h de fala, 74 idiomas, 150 classes de ruído, 3.000 salas reais + 115.000 sintéticas, frames 20 ms/10 ms, "10% mais rápido", AVX2) | **NÃO VERIFICADO** — plausíveis e no tom de blog de engenharia, mas **não conferi em fonte primária**. Ficam como **declaração do dono/Gemini**, não como medição |

**Dois achados que importam mais que os números:** as duas trilhas **personalizadas** (PSE, personal AEC) existem de fato, e **a métrica delas é a taxa de acerto de palavras (`WAcc`)** — a comunidade trata realce de fala **como problema de transcrição**, exatamente a nossa ponte. E a lista de dados do DNS inclui o **VocalSet (voz cantada, CC-BY)** — a Microsoft usou **voz cantada** entre os dados de fala limpa.

## O que a nossa medição diz sobre a ideia

1. **A ideia não está contradita — está *não testada*.** A nossa medição de "nível de voz" (proeminência, silêncio) foi feita **só nas 422 linhas que o ASR achou** e deu **plano (0,60/0,58/0,62)**. Os **194 trechos derrubados (31%) nunca foram caracterizados** — e é exatamente neles que a ideia age.
2. **A diferença de classe de interferência precisa ser dita:** DNS/AEC/PSE removem **ruído, eco e *outras vozes***. O nosso interferente principal é **música** — isso é **separação de fontes**, e o Demucs (que aplicamos **globalmente**) mediu **neutro** (mix 0,847 × voz 0,885). **Mas em gravação ao vivo há congregação cantando junto** — e *aí* o análogo do PSE é **exato**, porque há **outra voz** a suprimir. É nesse caso que a ideia tem mais dente.
3. **O alvo e o detector já estão medidos:** as **linhas derrubadas** (31%, mais da metade do erro) são o alvo; o detector *"o ASR não casou nenhuma palavra"* tem **74% de recall e 0% de falso positivo**, e não usa a verdade.

## O teste de primeira ordem (rodando agora)

**v0 — isolar sem assinatura:** para cada uma das **194 linhas derrubadas**, estimar sua janela pelo alinhamento monotônico (entre as linhas casadas vizinhas), recortar **do mix e do stem vocal**, decodificar as duas com `-tp 0,4` e medir **qual das duas recupera a linha** (similaridade ≥ 0,5). Responde à pergunta que precede a assinatura: **nesses trechos há voz recuperável?**

- **Se a voz recuperar e o mix não** → a ideia está de pé e a **assinatura (v1)** entra como refinamento (expulsa congregação/harmonia).
- **Se nenhum dos dois recuperar** → não há voz a isolar ali; a assinatura **não pode** ajudar, e o caminho é outro (a linha pode não ser cantada — repetição, instrumental, ou letra a mais).

**v1 — a assinatura (o que a ideia pede de fato):** requer *embedding* de locutor local. Candidatos de código aberto: **ECAPA-TDNN (SpeechBrain, Apache-2.0)**, **Resemblyzer**, **WeSpeaker**; e, para separação condicionada, algo na linha do **VoiceFilter-Lite**. **Pré-requisitos, nesta ordem:** (a) v0 mostrar recuperação; (b) **conferir a licença dos pesos** (regra do projeto: nenhum peso NC/SA/GPL entra — ADR-0013); (c) rodar **local** (o termo §12.2 promete processamento local e não-treino); (d) medir com o mesmo instrumento (WER por linha + cobertura).

**Limites declarados:** os modelos de PSE são treinados para **fala em ruído/outra fala** — voz **cantada sobre música** é fora de distribuição; e medimos que a decodificação é **frágil** (uma emenda de 2 s trocou um WER de 1,007 para 0,759), então mexer no áudio de um trecho afeta os vizinhos. **A expectativa precisa ser medida, não assumida.**
