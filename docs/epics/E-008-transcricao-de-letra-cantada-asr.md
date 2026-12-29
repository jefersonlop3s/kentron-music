# E-008 · Transcrição de letra cantada (ASR): modelo, tempo e confiança

**Aberto em 2026-12-19** pela triagem do PENDING aprovada pelo dono. Responsável: dono (decisões de modelo/licença e escopo experimental) + sessão de engenharia. Repositórios: `app-music` (`crates/mir_engine`, `crates/kentron_ffi`, `apps/kentron_app`; ferramentas em `tools/`).

## Resultado e escopo

**Problema:** a transcrição de letra existe como recurso experimental (`whisper-cli` desktop, aviso experimental) e a medição de timestamp de palavra só foi feita em fala sintetizada. Sem timestamp confiável em voz cantada, o alinhamento da letra ([E-001](E-001-registro-do-evento-e-alinhamento-metrico.md)) não fecha a F3/F4 e o "acorde na sílaba cantada" não é mensurável. O modelo precisa ser trocável, sem amarrar o produto a um fornecedor.

**Resultado observável:** um contrato de transcritor com modelo/versão/licença/hash declarados; métrica dupla reproduzível em voz cantada real contra referência anotada; ordem cantada/repetição aceita; integração experimental declarada sem prometer garantia.

**Inclusões:** abstração de transcritor e manifesto do modelo; timestamp de palavra em voz cantada real; idiomas/dicionário (`--prompt`, gramática `GBNF`, licença de léxico); `--letra` com ordem cantada/repetição; medição de parâmetros (`-tp 0.4`, voto entre modos, busca em feixe); gate vocal/instrumental; validação em repertório.
**Exclusões:** prometer acurácia sem referência anotada; juiz de aderência por LLM sem validação; guardar letra/conteúdo de terceiro no repositório; trocar o modelo em produção sem decisão registrada; substituir o alinhamento métrico (E-001).

## Origem e decisões

Triagem de 2026-12-19: itens 73, 97, 99, 100, 101, 102, 103, 104, 105, 106, 109, 125 e 126 da lista do [PENDING](../PENDING.md). Decisões existentes: [ADR-0012](../adr/0012-letra-fonte-alinhamento-e-limites.md) (procedência e limites), [ADR-0032](../adr/0032-alinhador-de-silaba-cantada.md) (alinhador de sílaba — spike viável, não integrado agora), e a transcrição experimental da [E-005](E-005-integracao-do-motor-no-app.md) F4.3, e a adoção do Cohere Transcribe na [ADR-0072](../adr/0072-cohere-transcribe-como-asr-do-produto.md) (aceita em 2026-12-26; em execução na branch `opencode/adocao-cohere-asr`, Whisper como reserva). O dono já decidiu os quatro pontos de transcrição de letra (2026-11-27) e que o modelo deve ser trocável; as decisões de licença/hospedagem e o termo de aceite seguem no dono ([E-011](E-011-prontidao-de-entrega-conformidade-e-registro.md)).

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **F0 · Decisão e spike de modelo** | decisão de provedor/modelo (manifesto com licença/fonte/hash), onde roda (medium/turbo, custo), spike de timestamp de palavra em voz cantada real contra referência anotada | decisão do dono sobre licença/modelo; gabarito anotado (item 138, E-001) | em parte (auditado 2026-12-23) |
| **F1 · Idioma, léxico e parâmetros** | medir `--prompt` em voz cantada real; gramática `GBNF`/dicionário; licença do léxico; default de parâmetro (`-tp 0.4` como candidato) com validação em conjunto maior; gate vocal/instrumental | F0; sem armazenar conteúdo de terceiro | em parte (auditado 2026-12-23) |
| **F2 · Ordem cantada e repetição** | `--letra` aceita ordem cantada com repetições (ou detecta repetição); métrica de fala/interlocutor/idioma fora da letra | F0/F1; consumido por E-001 F3/F4 | em parte (auditado 2026-12-23) |
| **F3 · Integração experimental** | manter o botão/recurso marcado experimental com aviso experimental, tempo declarado e conferência humana; provas por plataforma | E-005 F4.3 (entregue); termo dispensado pelo E-011 C3 em 2026-12-25 (só contato) | em parte (auditado 2026-12-23) |

## Auditoria por fase (2026-12-23)

Conferida no código e nos registros de medição. Nenhuma fase fecha.

| Fase | O que existe | O que falta |
|---|---|---|
| **F0** | Catálogo de quatro modelos com licença, fonte, hash e tamanho ([`whisper.rs`](../../crates/mir_engine/src/whisper.rs) e [`MANIFEST.toml`](../../models/MANIFEST.toml)), modelo escolhível na tela, transcrição restrita ao desktop. Tempo de palavra medido em voz cantada **contra a grade rítmica** ([letra na batida](../insights/2026-12-21-letra-na-batida-medida.md)). | Aceite (a): erro mediano e p90 contra referência **anotada à mão**. Depende do gabarito (item 138, E-001). |
| **F1** | `--prompt` medido em voz cantada, 9 trechos, e **não adotado** ([spike](../insights/2026-12-18-item-4-f4-e-spikes-dos-tres-papers.md)); `-tp 0.4` medido; gate vocal por trecho e janela variável no app. | Gramática `GBNF` sem medição; licença de léxico sem registro; o default de `-tp` não foi decidido (o app não passa o parâmetro). |
| **F2** | Ordem cantada com repetições (`{bloco}`/`{canta}`, `lyrics.rs`, com teste) e métrica de cobertura, fora-da-letra e repetições (`aderencia.rs`). | A métrica não separa fala, interlocutor e outro idioma (o classificador segue proposto na E-001 F1). |
| **F3** | Botão "Transcrever (experimental)" com aviso, tempo declarado e conferência humana; só desktop; aviso de voz sem texto com minuto e segundo. | Prova registrada em Windows e Linux; **sem registro de aceite de termo** (E-011 C3 dispensado em 2026-12-25: só e-mail de contato). |

Aceites: (a) aberto; (b) atendido no manifesto (a versão vai no `id`); (c) atendido; (d) atendido.

## Aceites

- **(a)** Timestamp de palavra medido em voz cantada real contra referência anotada à mão, com erro mediano/p90 declarados; o instrumento reprova no controle negativo (fala sintetizada/idioma errado).
- **(b)** Modelo trocável: o transcritor declara modelo, versão, licença e hash no `MANIFEST`; trocar o modelo não muda o contrato do app.
- **(c)** Ordem cantada com repetição entra sem quebrar a letra fornecida; nenhum conteúdo de terceiro é armazenado no repositório.
- **(d)** O recurso continua declarado experimental até a validação; testes verdes e gates documentais limpos.

- **2026-12-25 · F1 (parte sem tela) — parâmetro `-tp` preparado, default preservado:** `argumentosDoWhisper`, `transcreverComWhisper` e `repararJanelasDoWhisper` aceitam `temperaturaDePrompt` opcional; `temperaturaDePromptCandidata = 0.4` documenta o melhor braço medido (17 músicas + 3 fora da amostra), mas **não é default** — sem o parâmetro o app continua sem `-tp`, aguardando decisão do dono sobre o padrão (E-008 F0/F1). Valores fora de [0, 1] ou NaN lançam `ArgumentError` antes de montar argv. **Provas:** `transcricao_experimental_test.dart` (sem `-tp` no padrão; `-tp 0.4` quando pedido; recusa de 1,5 e NaN) e suíte Flutter no fechamento. **Segue bloqueado:** modelo/licença/termo e gabarito anotado (F0), separação de fala/interlocutor/outro idioma na métrica (F2), prova Windows/Linux e aceite do termo (F3) — decisões/insumos do dono.

- **2026-12-28 · validação do dono no uso real (Cohere/ADR-0072):** o dono confirmou que já fez e que "funcionou muito bem" o download de 699 MB pelo botão no aparelho, o timestamp em voz cantada e o gate vocal/instrumental em repertório maior. Registro qualitativo; sem números de tempo/erro no repositório. F0–F3 do épico seguem abertos; Whisper permanece como reserva.

## Encerramento

Fecha quando F0–F3 estiverem entregues ou quando o dono decidir encerrar a transcrição experimental; registros em [CONCLUSION](../CONCLUSION.md) e CHANGELOG.
