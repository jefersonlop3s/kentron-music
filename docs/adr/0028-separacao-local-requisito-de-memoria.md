# ADR-0028 — Separação local: requisito de memória e recusa explícita

Status: **Aceito** pelo dono em 2026-12-01 (*"C, e se não tem 4GB+ nem começa o processo… Diz que é incompatível para executar local"*), com a alternativa do fallback 6→4 stems **testada e rejeitada por medição**. **Substituída parcialmente pela [ADR-0062](0062-separacao-de-stems-aviso-de-memoria-sem-bloqueio.md) (2026-12-20):** a guarda dura de 4 GiB virou **aviso**; os números, a mensagem e o requisito recomendado permanecem, mas a separação não é mais bloqueada.
Repositórios/contratos afetados: `kentron-music` — `crates/mir_engine` (memória disponível e o requisito), `crates/kentron_ffi` (guarda e diagnóstico), `apps/kentron_app` (botão e mensagem), `models/MANIFEST.toml` (o modelo de 4 stems fica registrado como candidato, não como fallback).

## Contexto

A separação de stems **não é uma tarefa de LLM**: `htdemucs_6s` é um Hybrid Transformer de **janela fixa** (7,8 s) que roda por segmentos. Medido no host (RSS a cada 0,2 s): **5 s → 2,95 GiB**, **30 s → 3,49 GiB**, **168 s → 3,19 GiB** — o custo é o **mesmo** com 5 s e com 168 s. Não há contexto que cresça com o arquivo; o que cresce é a acumulação das saídas (~2 MB/s), linear e menor.

No aparelho, o pico medido chegou a **~4,1 GiB de PSS** (emulador Android arm64), e o sistema **matava o app sem mensagem** quando a memória não alcançava — o pior modo de falha. A hipótese de contorno era cair de 6 para 4 stems (menos saídas, menos memória).

**O fallback foi medido e não se sustenta:**

| modelo | arquivo | pico no host (mesma janela) |
|---|---|---|
| `htdemucs_6s` (6 stems) | 136 MB | **2,74 GiB** |
| `htdemucs` (4 stems, `StemSplitio/htdemucs-onnx`) | 165 MB | **2,81 GiB** |

Mesma arquitetura, mesmo *working set* de atenção — e o arquivo de 4 stems é **maior**. Trocar o modelo **não economiza memória** e perde guitarra e piano.

## Decisão

1. **Guarda dura: sem 4 GiB livres, a separação não começa.** O número é medido (pico ~4,1 GiB no aparelho) e vem do dono: *"se não tem 4GB+ nem começa o processo"*.
2. **A recusa é explícita, com o motivo e os números:** *"este aparelho não consegue separar localmente: a separação precisa de ~4 GB livres e há X GB — a execução local é incompatível aqui"*. Nada de morrer calado.
3. **A guarda roda em dois lugares:** na **tela** (desliga o botão e explica antes do clique) e na **ponte**, imediatamente antes de carregar os pesos e o modelo — a tela pode estar desatualizada, e a checagem custa microssegundos comparada ao que ela evita.
4. **Um *cache hit* não é bloqueado:** servir stems já separados não aloca o modelo. A guarda está dentro do caminho que separa de verdade.
5. **Sem fallback 6→4:** rejeitado pela tabela acima. O modelo de 4 stems fica **registrado** (`models/MANIFEST.toml`) como candidato de um spike futuro — se aparecer uma **arquitetura** mais leve, não uma variante da mesma.
6. **Desktop não tem guarda:** a plataforma não informa a memória disponível de forma confiável, e o desenvolvedor está no comando — a leitura devolve `None` e a separação segue. O requisito vale para **Android e iOS**, onde a morte é silenciosa.

## Consequências

**Ganhos:** o app deixa de ser morto pelo sistema; a mensagem diz o que falta; e a decisão de produto fica ancorada num número (pico ~4,1 GiB), não em impressão.

**Custos e fatos assumidos:**

- **Um aparelho de 6 GB é recusado.** Medido: o Android entrega **3,8 GiB livres** num emulador de 6 GB — abaixo do requisito. Na prática, a separação local passa a exigir um aparelho de **8 GB**. Isso não é efeito colateral: é a consequência direta de "sem 4 GB, nem começa".
- **O requisito é um piso, não uma garantia:** o pico medido (4,15 GiB) fica **acima** de 4 GiB; a memória pode ser consumida entre a checagem e o uso. Por isso a guarda repete na ponte e o erro é honesto quando o `ort` falha ao alocar.
- **A separação continua cara no aparelho mesmo quando funciona:** **136 s** para 168 s de áudio, com 4,15 GiB de pico.
- **Resolvido no mesmo dia:** a **acumulação** dos stems (streaming por segmento + escritor WAV incremental) — pico de 3,05 para **2,84 GiB** com **saída idêntica** (diferença RMS 0 contra o binário anterior). Não muda o piso do modelo, mas a memória dos stems deixa de crescer com a duração.
- **Aberto:** o caminho alternativo para quem é recusado (stems no desktop/host, importados pelo app) e a prova em **iOS**.

## Referências e evolução

- [GAP: o separador custa ~3 GB pelo modelo](../gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md) — a medição que funda a decisão (por tamanho, por modelo e no aparelho).
- [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md) (distribuição dos pesos) · [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (o modelo e a licença).
- Ferramenta do spike: `crates/mir_engine/examples/memoria_modelo.rs`.
