# Índice de ADRs

Numeração global e única (nunca reiniciada por repositório). Confira o próximo número livre antes de criar.
Status: Proposto → Aceito | Rejeitado | Descontinuado | Substituído. **O aceite é do dono do projeto.**

| # | Título | Status | Data | Repositório(s) |
|---|---|---|---|---|
| ADR-0001 | Licença Apache-2.0 | Aceito | 2026-11-18 | kentron-music |
| ADR-0002 | Primeira release: cifra e projeção | Aceito | 2026-11-18 | kentron-music |
| ADR-0003 | Nome do projeto e do produto: Kentron Music Hub | Aceito | 2026-11-19 | kentron-music |
| ADR-0004 | CI local-first com GitHub Actions como rede de segurança | Aceito | 2026-11-20 | kentron-music |
| ADR-0005 | Escopo da R1: ChordPro primeiro; MusicXML/ATEX em R1.1 | Rejeitado | 2026-11-20 | kentron-music |
| ADR-0006 | Song Bundle v1: formato de persistência e primeira dependência externa | Aceito | 2026-11-20 | kentron-music |
| ADR-0007 | Ponte Rust ↔ Flutter: mecanismo e alvo do primeiro incremento | Aceito | 2026-11-20 | kentron-music |
| ADR-0008 | Empacotamento do Rust: Native Assets em vez de Cargokit | Aceito · **emenda 2026-12-06:** Android só arm64+x86_64 (o `ort-sys` não publica armv7); build por `scripts/build-android-apk.sh`, gate `verificar_toolchain.py` — **aceite pelo dono em 2026-12-06** | 2026-11-20 · emenda 2026-12-06 | kentron-music |
| ADR-0009 | Portão inicial da R1: alpha assistido antes do piloto de culto | Aceito, emendado pela ADR-0010 | 2026-11-21 | kentron-music |
| ADR-0010 | Piloto automatizado antes do uso ao vivo | Aceito | 2026-11-21 | kentron-music |
| ADR-0011 | MIR: primeiro incremento da análise de áudio | Aceito | 2026-11-21 | kentron-music |
| ADR-0012 | Letra: fonte, alinhamento e limites | **Aceito, emendado** (proveniência em dois eixos e extração pelo usuário) | 2026-11-21 | kentron-music |
| ADR-0013 | Link de música: referência, playlist e a fronteira do áudio | **Aceito** (forma C; emenda: busca e playlist nas APIs) | 2026-11-22 | kentron-music |
| ADR-0014 | Análise harmônica pós-extração: tonalidade, baixo e qualidade do acorde | **Aceito** (emenda: ritmo × baixo sem modelo) | 2026-11-22 | kentron-music |
| ADR-0015 | Alvos desktop (Windows, macOS, Linux) e a tela de palco por URL | **Aceito** | 2026-11-22 | kentron-music |
| ADR-0016 | Decodificação de áudio: o motor lê o arquivo do usuário, sem ffmpeg | **Aceito** | 2026-11-22 | kentron-music |
| ADR-0017 | Separação de bateria: o primeiro modelo no motor | **Aceito** — prova conceitual executada; 3 ressalvas em `PENDING` | 2026-11-24 | kentron-music |
| ADR-0018 | Presença web do produto: landing page, domínio e hospedagem | **Aceito** — implementação **não iniciada** por decisão do dono | 2026-11-25 | kentron-music |
| ADR-0019 | Identidade de instrumento: rastreador de pitch, ataque e a saída abstinente | **[Aceito quanto à direção](0019-identidade-de-instrumento.md)** (2026-11-29). **Emenda 2026-12-06:** material medido (violão real × guitarra limpa × guitarra com pedaleira × sampler) — o expoente centroide×f0 separa **natural × processado** (0,85–0,86 × 0,18/0,01), **não** instrumento; a regra de produto é **abster** no par limpo e dizer **“guitarra elétrica com efeito”** no processado. Identidade segue fora do produto, agora por **falta de feature** — **emenda aceita pelo dono em 2026-12-06**; **emenda 2026-12-12:** corpus de 58 calibra a abstenção (`Teclado` só com evidência forte; 37/1/19; 0 cordas→Teclado) | 2026-11-29 · emendas 2026-12-06 e 2026-12-12 | kentron-music |

| ADR-0020 | Design das telas: as seis telas do app e o onboarding | **Substituído pela ADR-0023** (2026-12-01) — nunca aceito; absorvido pelo inventário do brief | 2026-11-29 | kentron-music |
| ADR-0021 | Estágios de entrega: build de desenvolvimento, alpha e release | Aceito | 2026-11-29 | kentron-music |
| ADR-0022 | Identidade, sincronização e backup: Matrix, SSO e contas de grupo (R2) | **Aceito pelo dono em 2026-12-11** — Synapse+MAS, SSO, E2EE+key backup, LWW+merge, papéis, LAN por Iroh; execução no R2 (portão Spike S4) | 2026-11-30 · aceito 2026-12-11 | kentron-music |
| ADR-0023 | Inventário de telas e navegação do app (as 11 famílias do brief) | **Aceito** pelo dono (2026-12-01); substitui a ADR-0020 | 2026-11-30 | kentron-music |
| ADR-0024 | Prévia de telas em mock (execução do inventário antes da integração) | **Aceito** — por instrução direta do dono (esta sessão) | 2026-11-30 | kentron-music |
| ADR-0025 | Vínculo áudio ↔ obra: a versão é a unidade, a obra é o agrupador | **Aceito** pelo dono em 2026-12-01 (revisado no mesmo dia: a redação de lista plana caiu com os casos *Espelhos Mágicos* / *Ousado Amor*) | 2026-12-01 | kentron-music |
| ADR-0026 | Afinador por corda: estimador de pitch para afinação (e o limite contra a identidade) | **Aceito** pelo dono em 2026-12-01 (escopo do F5.1); emenda a ADR-0019 (identidade segue bloqueada) | 2026-12-01 | kentron-music |
| ADR-0027 | Distribuição dos pesos do separador: baixar no primeiro uso, com hash conferido | **Aceito pelo dono em 2026-12-01, emendado no mesmo dia**: baixar da **origem oficial** (CDN) — o espelho próprio foi rejeitado (*"GitHub não é CDN"*) | 2026-12-01 | kentron-music |

| ADR-0028 | Separação local: requisito de memória e recusa explícita | **Aceito** pelo dono em 2026-12-01 — sem 4 GB livres a separação **não começa**; o fallback 6→4 stems foi medido e **rejeitado** (mesmo pico) | 2026-12-01 | kentron-music |

| ADR-0029 | Pacote de stems do host: manifesto com hashes e seleção múltipla | **Aceito** pelo dono em 2026-12-01 (bifurcação desktop/host) — seis WAV + `manifest.json` com hash da entrada e do modelo; importação valida antes de registrar | 2026-12-01 | kentron-music |

| ADR-0030 | O nome do acorde depende da tonalidade — tom primeiro, baixo como inversão, extensão por evidência | **Aceito** pelo dono em 2026-12-02 (implementação pendente; os critérios de aceite são a régua); `9` = nona sem sétima (`C9` = C E G D); taxonomia determinística por (conjunto, tom, baixo) — `C9`, `C9/G`, `C9/E`, `C9/D`; baixo decide a inversão e nunca a raiz; simplificado = nome do músico (extensão sobrevive por evidência; `sus4`/`5`/`dim` não se simplificam); avançado mostra tudo com micro-acorde em outra cor; análise guardada em **graus** (tônica/qualidade/extensões/baixo/grau), com a grafia absoluta **derivada** — transpor é trocar o tom e re-renderizar; a escala do tom é a autoridade de grafia e a tabela diatônica valida a qualidade (divergência = empréstimo marcado) | 2026-12-02 | kentron-music |

| ADR-0031 | Separador de vocal para a transcrição: BS-RoFormer | **Aceito pelo dono em 2026-12-07** — o vocal do `htdemucs_6s` **não serve para ASR** (medido: “O que é isso?” no small, “A CIDADE NO BRASIL” no large, mesmo normalizado); o mix + large FP16 é o fallback; adota BS-RoFormer **se** passar 3 gravações com erro menor que o mix (≥10% relativo), ONNX, licença e memória medidas (ADR-0028), download com hash (ADR-0027) | 2026-12-07 | kentron-music |
| ADR-0032 | Alinhador de sílaba cantada (o “orchestra attack”) | **Aceito (direção)** pelo dono em 2026-12-08 — o Qwen3-ForcedAligner alinha por sílaba e põe o acorde na sílaba cantada (13: 10–200 ms do split); ganho fino e runtime desktop; **não integrar agora**; reavaliar no desktop pós-R1; o split proporcional continua | 2026-12-08 | kentron-music |

| ADR-0033 | Separação em dois níveis — nível 1 “teclado × cordas” | **Aceito pelo dono em 2026-12-09** — agrupar os stems do `htdemucs_6s` em **5 stems** (drums, bass, vocals inalterados; cordas = guitar; teclado = piano+other) em vez de prometer instrumento; medido em 6 misturas sintéticas (5 positivas, `ig_Clm` falha); o modelo do zero **não** aprende as classes mescladas (treino +0,95; validação −6,62 em 2500 passos); nível 2 condicionado a dado; **implementado** na ponte (`agrupar_stems`, cinco stems + guarda do stem de cordas) | 2026-12-09 | kentron-music |
| ADR-0034 | Backup e restauração (por seleção) e agenda no calendário do aparelho | **Aceito pelo dono em 2026-12-10** — a feature diz só "Backup"/"Restaurar" (nunca compartilhar: ADR-0012); seleção por obra/evento, stems opcionais com total estimado; `.zip` com manifesto e hash; restauração do recorte (não apaga o que ficou de fora) e conflito que pergunta; `.ics` com um VEVENT por evento, dia inteiro, repertório na descrição e data inválida fora — `agenda_ics` com 5 testes | 2026-12-10 | kentron-music |

| ADR-0035 | Sessão ao vivo na LAN: líder → seguidores, sem conta | **Aceito pelo dono em 2026-12-11**, com **emenda de transporte aceita** (medição: broadcast da sub-rede entrega, multicast não) — v1 em broadcast; **emenda 2 aceita em 2026-12-14** (medição com o app nas duas pontas, Mac × VM: o broadcast passa de 200 ms, o unicast não) — v1 em **unicast aprendido por broadcast** | 2026-12-11 | kentron-music |

| ADR-0036 | As 4 notas abaixo de E2 (C2–D#2): protocolo de captura e o que já sabemos | **Aceito pelo dono em 2026-12-13** (não executar agora) — substitui o stopgap do pitch bend (11/12 OOF) e valida o C2 do braço; piso C2/D2 e gate espectral (A1/55 Hz) não mudam | 2026-12-13 | kentron-music |

| ADR-0037 | Pareamento da banda por QR com aprovação do líder e sessão cifrada | **ACEITA** (2026-12-14) — revisa a decisão 6 da ADR-0035 (criptografia) e o ticket de uso único da ADR-0022; **emenda 1 aceita em 2026-12-14** (chave de sessão **por par** host–membro, sem chave de grupo nem época); **emenda 2 ACEITA em 2026-12-14** (host, condutor e autoridade separados; sucessão do host — P3 e P8 sobem, antes das telas); o núcleo Rust e a ponte + transporte (fatia B) estão implementados, spikes S7/S8 abertos | 2026-12-13 | kentron-music |

| ADR-0038 | A função do músico e a liderança da banda: o perfil dá o padrão, o evento define, os líderes restringem | **ACEITO** (2026-12-15, "ADR-0038, aceita") — as regras são do dono (função em três níveis; **vários líderes**, por área, por grupo e por evento); **os nove pontos seguem em aberto** e a ADR traz uma folha de decisão com a minha recomendação para cada um. **O que está implementado da ADR-0037 não muda, mas o host único não atende os vários líderes** (P3 e P8) | 2026-12-14 | kentron-music |
| ADR-0039 | Enviar a cifra à banda: cada músico manda uma obra, ou o evento com as suas obras, aos aparelhos da própria banda | **ACEITO** (2026-12-15, "ADR-0039 aceita") — a regra é do dono (enviar à banda, na agenda do evento com a playlist, nos ensaios, nos eventos e ao adicionar uma cifra nova); **Backup e Restaurar ficam como estão** (ADR-0034). A redação e os cinco pontos foram aceitos como propostos; **muda a postura da ADR-0034 só dentro da banda fechada** | 2026-12-15 | kentron-music |
| ADR-0040 | Versionamento de cifras: cada gravação da cifra é uma revisão que fica, e a obra aponta qual está em uso | **ACEITO** (2026-12-15, "ADR-0040 aceita, siga as recomendações") — a pedido do dono ("Precisamos de um método de versionamento de cifras"); responde a cifra colada com título que já existe e a cifra gerada da análise; **os sete pontos valem como recomendados**. Nada implementado | 2026-12-15 | kentron-music |

| ADR-0041 | Transcrição polifônica de notas por modelo ONNX (Basic Pitch) | **ACEITO** pelo dono em 2026-12-16 ("ADR-0041 aceita") — spike medido: `nmp.onnx` oficial Apache-2.0, 230.444 bytes, hash no MANIFEST, módulo `pitch_polifonico` + CLI `--notas-polifonicas`; mede 3.584 eventos no *Take Five* real em ~11,9 s, **sem gabarito** e **fora** de `analisar`/notação/FFI; a integração depende de gabarito próprio e gate de abstenção/confiança | 2026-12-16 | kentron-music |

| ADR-0042 | Tempo expressivo e repertório popular: a cozinha marca o relógio, o tatum marca o acorde | **ACEITO** pelo dono em 2026-12-16 ("ADR-0042 aceita") — F1–F3 implantadas: `GradeRitmica` (batida/tatum/curva local/compasso ancorada em percussão+caixa, fallback harmônico), `detect_triades_expressivo` (prior métrico suave, prior de baixo com gate, limpeza por tatum, passagem rejeitada, tempo 3/`3&`), `posicao_compasso`/`deslocamento_tatum`, portão de solo/breakdown, `PerfilRepertorio::Popular` default, CLI `--grade-ritmica`/`--repertorio` e métrica tolerante no validador. Medido: Tudo é Teu 71,1–81,7% básico; Hillsong ao vivo 75,0% básico / 85,1% sequência. **F4 (cores/extensões e golden set por performance) aberto** | 2026-12-16 | kentron-music |

**Próximo número livre**: ADR-0043.
