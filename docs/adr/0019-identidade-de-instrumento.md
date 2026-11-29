# ADR-0019: Identidade de instrumento — rastreador de pitch, ataque e a saída abstinente

**Status**: **Aceito quanto à DIREÇÃO** — implementação **bloqueada por material** (biblioteca de orquestra/piano reais, sala com vários microfones, a instalar)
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
