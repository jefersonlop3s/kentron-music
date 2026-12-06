# ADR-0019: Identidade de instrumento — rastreador de pitch, ataque e a saída abstinente

**Status**: **Aceito quanto à DIREÇÃO** (2026-11-29). **Emenda de 2026-12-06**: o material chegou e foi medido (violão real, guitarra limpa e com pedaleira, sampler); a identidade continua **não implementada** — agora não por falta de material, mas por **falta de feature**. **Emenda aceita pelo dono em 2026-12-06** — a regra de produto está fechada.
**Data**: 2026-11-29
**Repositório(s) afetado(s)**: `app-music` (`crates/mir_engine`)

## Contexto

A frente **E-001 (F3–F7)** tentou responder *“qual instrumento toca”* com o que o motor já tinha — e **reprovou cinco vezes**, com número, no material real:

| sinal | o que mediu de fato | prova |
|---|---|---|
| coincidência de onsets (3 bandas, ±120 ms) | **textura / arranjo** | dois violinos em terças paralelas **0,56** × bloco de teclado **0,69**; o dono previu: *“dois tecladistas fariam o mesmo”* |
| planicidade / HNR | **pureza tonal do trecho** | pad de teclado **0,0000** × cordas **0,0003**; o **mesmo** teclado dá 0,0000 e **0,0711** conforme o arranjo |
| centroide | **registro** | o *violin lead* dá **2145 Hz** por estar **agudo**; o pad dá 343 Hz por ser grave |
| fatia 3–6 kHz | **produção** | separa medianas; o **p10 das cordas (0,0002)** está dentro da faixa dos pads |
| vibrato (energia 4–8 Hz) | — | **7×** no sintético virou **1,3×** no real (pads **sem fala**: 0,195–0,313 × violino 0,330–0,360) |

O **controle perfeito** (136 loops isolados da mesma biblioteca, seção F7) fechou a questão estatística: **as famílias se sobrepõem em todos os eixos** e **os rótulos da biblioteca são de arranjo** (`String Synth`, `String Pad`, `Strings and Brass`).

Duas forças ficam contra qualquer atalho: (a) **um rótulo não é o objeto** — num sampler, o “strings” é um patch de synth; (b) o eixo `melody::Melodia` publica **só a classe de altura**, por decisão da **ADR-0014** — e o vibrato mora em **poucos por cento de semitom**, imensurável por classe.

**Material que fecharia a medição** (indicado pelo dono e **ainda não instalado**): biblioteca de **pianos e orquestras reais** com **sala única e vários microfones captando a mesma nota** — o que permite, pela primeira vez, **separar o instrumento da sala/microfone**.

## Decisão

1. **A pergunta “qual instrumento” NÃO será respondida por estatística de espectro.** Nenhum dos quatro eixos medidos entra em produto como rótulo de família; eles permanecem **descritores** do catálogo do motor (brilho, pureza, alta frequência, textura).
2. **O motor ganhará um RASTREADOR DE PITCH** (F0 contínuo por quadro + **segmentação de nota**), porque a modulação de afinação — o vibrato — é **físico** do arco/sopro e **não** existe num pad sustentado. Isso **emenda a ADR-0014** no escopo (a classe de altura permanece válida para a terça do acorde; o rastreador é **peça nova**, não substituta).
3. **O ataque será medido como componente percussivo por nota** (total − HPSS harmônico) nos primeiros **50–150 ms**, em notas expostas — é o **gesto** do instrumento (fricção/breu do arco, martelo do piano), o sinal que **não** depende de rótulo, registro nem produção.
4. **A saída será ABSTINENTE**: família × instrumento × confiança, **e a abstenção é um resultado legítimo** — como o motor já faz com a inversão do baixo e o compasso (`batidas_por_compasso = 0` quando não há evidência). **Sem evidência, o motor não afirma instrumento.**
5. **O consumo no produto é declarado:** a **cifra** escolhe acorde × **linha de seção** pelo sinal de **textura** (já aceito em E-001 F3.5, independente desta ADR); a **partitura** ganha o naipe **quando** o instrumento for provado; o **registro** nunca publica o que o motor não pode provar.
6. **Limite declarado:** a identidade é do **som gravado** (com sala, microfone e produção), **não** da partitura da obra.

## Consequências

**Ganhos:** a pergunta deixa de ser tentada por atalho; o que **já está entregue** (textura de naipe, detecção de cauda) segue valendo sem depender deste trabalho; e o aceite fica **mensurável**, com controles embutidos (registro, microfone, e o negativo obrigatório do sampler).

**Custos e riscos assumidos conscientemente:**
- **um rastreador de pitch é dívida de motor**: mais DSP para manter, com modo de falha próprio (oitava, trechos polifônicos) — e **três estimadores já caíram** nesta frente (autocorrelação, envelope com hop grosso, modulação de pico espectral), o que diz que a barra de verificação é alta: **controle de resposta conhecida antes de qualquer leitura**;
- **a implementação está bloqueada por material**: sem a biblioteca real (mesma nota, microfones variados), o aceite do épico **não pode ser cumprido** — e nada será implementado “no escuro”;
- **o produto não ganha o nome do instrumento agora**: a partitura segue sem naipe até o aceite; é o preço de não mentir.

## Referências

- **Épico**: [E-002 — Identidade de instrumento](../epics/E-002-identidade-de-instrumento.md) (objetivo, estado medido, aceite com controles e o material que fecha).
- **Evidência medida**: `docs/epics/E-001-registro-do-evento-e-alinhamento-metrico.md` — seções **F3.5** (textura), **F3.7** (vibrato reprovado), **F4/F5** (planicidade falsificada), **F6** (alta frequência), **F7** (controle perfeito com 136 loops).
- **ADRs relacionadas**: **ADR-0014** (emenda de escopo: a melodia por classe fica; o rastreador é peça nova) · **ADR-0017** (o precedente para “modelo no motor”: licença dos pesos, tamanho e portão).
- **Implementação**: **não iniciada** — bloqueada por material.


## Emenda 2026-12-06 — o material chegou; o que ele mediu

**Material (próprio, obrigado):** escala C3→C5 no **violão de aço** (condição declarada: afinação +19 cents global, intonação ±10 cents, precisa de luthier), a **mesma escala** na guitarra **Cort CR300** (2 humbuckers EMG ativos) por **AmpliTube limpo** e por **pedaleira** (overdrive + reverb + delay), e o patch `Steel String` do sampler nas mesmas notas.

| feature (por nota) | resultado | lê o quê |
|---|---|---|
| **expoente centroide × f0** | violão **0,85** · guitarra AmpliTube **0,86** · guitarra+pedaleira **0,18** · patch **0,01** | **natural × processado**; não instrumento |
| ataque (10–90%) | **4–20 ms** em todos | nada |
| decaimento global (dB/s) | violão −10 a −22 · guitarra −9 a −14 (−3,5 segurada) · patch −3,9 | pulsado × sustentado; não real × sampler |
| decaimento por harmônico | **instável** (C4 sim, C5 não) | — (não é feature) |
| formante do corpo (100–400 Hz) | **sem diferença** entre violão e guitarra | — |

**O que a medição decide:**

1. **A direção de 2026-11-29 se mantém.** Nenhuma estatística de espectro vira rótulo de instrumento; os eixos seguem como **descritores**.
2. **O expoente centroide × f0 é descritor de CADEIA, não de instrumento.** Ele separa natural (0,85–0,86) de processado/patch (0,18/0,01), mas **não** separa violão de guitarra limpa (0,85 × 0,86).
3. **Regra de produto (dono, 2026-12-06):** violão × guitarra **limpa** → o motor **aponta a indefinição** (abstenção); guitarra **processada** → informa **"guitarra elétrica com efeito"**. O que se afirma é o **efeito/cadeia** — o que a evidência sustenta —, nunca a identidade do instrumento.
4. **O critério que mudaria a decisão:** uma feature que separe **violão × guitarra limpa com margem**, em **≥3 notas** e **≥2 gravações por instrumento**, mantendo a abstenção; se for por modelo, passa pela **ADR-0017** (licença dos pesos, tamanho, portão).

**Consequência:** a identidade de instrumento continua **fora do produto** — o que entra é o descritor de cadeia. O épico [E-002](../epics/E-002-identidade-de-instrumento.md) fica aberto no caso **acústico × elétrico limpo**, com o material e os controles já registrados.
