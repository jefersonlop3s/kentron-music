# ADR-0019: Identidade de instrumento — rastreador de pitch, ataque e a saída abstinente

**Status**: **Aceito quanto à DIREÇÃO** (2026-11-29). **Emenda de 2026-12-06**: o material chegou e foi medido (violão real, guitarra limpa e com pedaleira, sampler); a identidade continua **não implementada** — agora não por falta de material, mas por **falta de feature**. **Emenda aceita pelo dono em 2026-12-06** — a regra de produto está fechada. **Emenda de 2026-12-12:** o corpus de 58 (55 violões + 3 piano) calibrou a **abstenção** da decisão 4 e a regra foi **aplicada ao motor**: `Teclado` só com evidência forte; 0 cordas → `Teclado`, 0 piano → `Corda`; 19 dos 58 abstêm.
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


## Emenda 2026-12-12 — o corpus de 58 calibra a abstenção

**Status:** aplicada ao motor no escopo da **decisão 4** (saída abstinente). A
direção de 2026-11-29 e a regra de produto de 2026-12-06 continuam; esta emenda
só calibra a fronteira do `Teclado`.

**Corpus:** 55 violões (41 de aço, 14 de nylon) + 3 piano solo = **58 arquivos**,
material **próprio do dono**; sem publicar dados nem nomes de obras; o rótulo é
**instrumento** (cover/interpretação só com referência, e o nome não sai). O
conjunto derivado e o manifesto são locais.

**O que a regra anterior fazia (2026-12-08):** 37 `Corda` · **13 `Teclado`** · 8
`Indefinido`; **12 dos 13 `Teclado` eram cordas** (7 arpejos de aço + 5 nylon).
O nylon cru e o arpejo caíam no balde do ataque baixo; o produto chamava corda de
teclado.

**A regra aplicada (2026-12-12):**

- `TecladoSustentado` se `ataque_ms ≥ 200` (inalterado);
- `Corda` se `modulação ≥ 45` e `retenção < 0,60`, ou `ataque > 0,0028`
  (inalterado);
- **`Teclado` só com evidência forte:** `ataque ≤ 0,0005` **e** `modulação ≤ 8`
  **e** `retenção ≤ 0,60`;
- **`Indefinido` no resto** — a decisão 4 em prática.

**Resultado medido no corpus:** **37 `Corda` · 1 `Teclado` · 19 `Indefinido`**;
**0 cordas → `Teclado`** e **0 piano → `Corda`**. O recall de teclado cai para
**1/3** (2 pianos abstêm) e 19 arquivos abstêm: o preço declarado de não mentir.

**Limite conhecido:** o piano real no microfone antigo (ataque 0,0074) cai em
`Corda` pelo ramo do ataque ruidoso; ele não está neste corpus e é o alvo da
próxima feature (inarmonicidade/decaimento de parciais), não de um ajuste de
limiar. Se a feature for um modelo, passa pela **ADR-0017** (licença, tamanho e
portão).

**Consequência para o produto:** a regra de 2026-12-06 — **violão × guitarra
limpa = abstenção**; guitarra processada = “guitarra elétrica com efeito” — passa
a ser honrada pelo motor no que ele mede. A **identidade do instrumento continua
fora do produto**; o que mudou é que o motor **não chama mais corda de teclado**.

## Emenda 2026-12-13 — taxonomia pública: nylon e aço são "violão"

**Status:** decisão do dono em 2026-12-13; aplica-se à **apresentação**, não ao
motor. A decisão 4 (abstenção) e a direção de 2026-11-29 continuam.

**Decisão:** para o músico, o que importa é **violão**; a distinção nylon × aço
é detalhe interno do motor. A taxonomia pública fica:

| rótulo público | o que cobre |
|---|---|
| `piano` | piano/teclado |
| `violão` | violão nylon **ou** aço — inclusive quando o motor está ambíguo |
| `guitarra elétrica` | guitarra elétrica (limpa ou processada) |
| `Indefinido` | o motor não tem evidência suficiente |

O motor **continua** com as 4 classes internas (`piano`, `nylon`, `aço`,
`elétrica`) para diagnóstico, calibração e o segundo estágio; a projeção pública
colapsa nylon+aço em **violão**.

**Medido no corpus de 92 (LOOCV por gravação):** a projeção pública sobe a
acurácia de **89,1%** (4 classes) para **94,6%** (3 classes): piano **18/22**,
violão **56/56**, guitarra **13/14**. Os 5 erros públicos são todos **para
violão** (4 piano→violão, 1 guitarra→violão); não há violão→piano nem
violão→guitarra. A ambiguidade nylon × aço (5 trocas internas) **não chega ao
músico**.

**Consequência:** a tela não mostra "nylon" e "aço" como hipóteses concorrentes;
mostra **violão**. O sub-rótulo só aparece como detalhe quando o motor tem
evidência forte, nunca como dúvida. A apresentação de candidatos (top-2/top-3)
passa a valer para **piano × violão × guitarra**, não para as quatro classes.

## Emenda 2026-12-13 — o piso do produto é E2; o C2 não é violão/guitarra

**Status:** decisão do dono (2026-12-13). A direção de 2026-11-29, a taxonomia
pública (nylon + aço = violão) e a abstenção continuam.

**Decisão:** o app é para **bandas e grupos musicais**, não para orquestras ou
peças clássicas de instrumentos fora do comum. No descritor de material:

- o piso do **violão/guitarra** é **E2 (82,41 Hz)**; abaixo disso o registro é
  **baixo/contrabaixo**;
- **C2 (65,41 Hz) não é classe de violão/guitarra** no produto. O violão de
  **7 cordas** (C2/B1) é caso de **partitura/manual**, fora do dia a dia; não
  vira regra automática;
- o **piano C2** continua piano (é o registro do piano; não é o baixo);
- o **C6 (1.047 Hz)** continua aceito: é o **topo do violão de 6 cordas**; a
  falta de amostra é **lacuna de coleta**, não regra;
- no `classificar_material`, notas abaixo de E2 **não contam** como evidência de
  violão/guitarra; se o arquivo só tiver isso, **Indefinido**; o baixo/contrabaixo
  seguem no espaço deles.

**Motivo:** o C2 do 7 cordas cai no registro do baixo/contrabaixo e mexeria com
a stem de baixo — complicação desnecessária para o público do app. A correção
técnica da pesquisa (o 7 cordas existe) é verdadeira, mas **não é de produto**.

## Emenda 2026-12-13 (2) — o piso desce para C2/D2; a guitarra em C não é bloqueada

**Status:** decisão do dono (2026-12-13). Substitui o piso **E2** da emenda
anterior; a taxonomia pública e a abstenção continuam.

**Decisão:** bandas afinam abaixo de E2 — guitarra elétrica em **Eb/D/C** desce
a **C2** (65,41 Hz); violão em **DADGAD** ou um tom abaixo desce a **D2**
(73,42 Hz). O piso E2 bloquearia essas gravações reais.

- o piso da **guitarra elétrica** é **C2 (65,41 Hz)** — cobre Eb, D e C;
- o piso do **violão** é **D2 (73,42 Hz)** — cobre DADGAD e afinação um tom
  abaixo; o **7 cordas C2/B1** continua **manual** (partitura), não regra;
- o **piano** não tem piso de corda: A0–C8 continuam piano (o estimador cobre
  A0–C7; C8 está na faixa);
- o gate **não usa o YIN** (que erra subharmônico em material polifônico). Ele é
  **espectral**: mede a fração de energia abaixo de **A1 (55 Hz)**. Um
  baixo/contrabaixo tem energia real lá; a guitarra em **C2 (65,4)** e o violão
  em **D2 (73,4)** não. Com corte 55 Hz e limiar 0,05, o gate remove a evidência
  de corda só de baixo/contrabaixo e **não bloqueia a guitarra em C/Eb/D**;
- a validação com **material real afinado em C** (Oficina G3) segue como
  próximo passo, mas **não bloqueia** o uso: o modelo pitch-free decide pelo
  timbre e o gate espectral não barra C2/D2.

**Motivo:** o piso E2 nasceu do receio do 7 cordas C2/B1 mexer com a stem de
baixo; mas o público do app toca guitarra em C/Eb/D. A medição mostrou que as
notas "< E2" do corpus atual são, em maioria, **erro de subharmônico** do
pyin/YIN em material polifônico (pico espectral em 108–781 Hz), não afinação
abaixada — então o gate automático não tem base confiável hoje.
