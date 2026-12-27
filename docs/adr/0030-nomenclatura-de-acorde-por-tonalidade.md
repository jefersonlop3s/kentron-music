# ADR-0030: o nome do acorde depende da tonalidade — tom primeiro, baixo como inversão, extensão por evidência

**Status**: **Aceito pelo dono em 2026-12-02** — decisão fechada; a
implementação está pendente e a seção *Critérios de aceite* é a régua dela.
**Exceção (2026-12-27)**: na cifra revista pelas notas, o baixo pesa na escolha
da fundamental — [ADR-0073](0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md), contra o item 4.
**Data**: 2026-12-02
**Repositório(s) afetado(s)**: este repositório (`crates/mir_engine`, `crates/kentron_ffi`)

## Contexto

O motor nomeia o acorde por **conjunto de classes de altura** (templates com harmônicos), **independente da tonalidade**, e grava o resultado como uma **string pronta**. O dono apontou, no gabarito de *Tudo é Teu* (2026-12-02), quatro defeitos que nascem da mesma ordem errada — nomear antes de saber o tom:

- `F#` agudo da guitarra sobre G → o motor escreve `Gmaj7`; na prática o acorde é **G** (o F# é ornamento do arranjo).
- `B` no baixo com `F#` agudo → o motor escreve `Bm7`; na prática é **G**.
- melodia cantando `A–G` sobre G → o motor escreve `Gsus2`; na prática é **G** (tensão melódica, não acorde).
- o mesmo conjunto `B–E–F#` aparece como `Bsus4` **ou** `Em9/B` **ou** `Esus2/B` — e o nome depende da tonalidade: em **G maior** o músico lê a função de **vi** (`Em9/B`/`Esus2/B`); em **Si maior** só existe `Bsus4`. "A tonalidade afeta a taxonomia", nas palavras do dono.

A conversa seguinte (mesmo dia) fechou três pontos que uma regra só de "tom primeiro" não resolvia:

1. **O baixo não é a raiz.** As quatro vozes de um mesmo conjunto, `C D E G`, `G C D E`, `E G C D` e `D E G C`, têm **croma idêntico** e nomes diferentes: `C9`, `C9/G`, `C9/E`, `C9/D`. Um detector que só vê croma é obrigado a dar o mesmo nome aos quatro. O baixo decide a **inversão** (a barra), não a raiz — e quando o baixo é a **nona** (`C9/D`) ele nem é tom do acorde.
2. **A ambiguidade que eu propus não existia.** Eu escrevi `D9sus4` para `D E G C` importando a convenção do jazz, em que `9` carrega a sétima (`D9sus4` = D G A C E). Sob a convenção que o dono fixou — `9` = nona **sem** sétima —, `D9sus4` = **D E G A**, sem C. Logo `D E G C` é `C9/D`, e só. A ambiguidade era da régua, não do acorde.
3. **Simplificado não é "tríade".** O dono mostrou `C9/G` para `G C D E`: a nona **fica**, porque é a cor que a banda toca; o que cai é o ornamento (`Gmaj7` → `G`). Reduzir por lista fixa ("toda extensão cai") apagaria a nona real e inventaria uma terça onde não há (`sus4`, `5`, `dim`).

## Decisão

1. **A tonalidade vem primeiro.** O motor decide tom e modo (maior/menor; modos quando o vocabulário do estilo permitir) com **ciclo de 5ª** na avaliação dos candidatos e **preferência pelo maior em empate**; publica a correlação e a **margem**. Tonalidade com margem baixa é **declarada incerta** — e a nomenclatura herda essa incerteza.
2. **A nomenclatura é relativa à tonalidade.** Os candidatos de acorde são grafados **dentro do tom** (grau e função), e a enarmonia segue o tom (`Ab`, não `G#`, em Eb). Acorde **fora do tom** continua permitido (empréstimo modal, dominante secundária), mas é **marcado** com o grau — nunca renomeado para "caber". Exemplo do dono: em **D**, `C9/D` é **bVII sobre I** (empréstimo), e é assim que aparece; em **G**, o mesmo `C9/D` é **IV sobre o baixo do V** (suspensão sobre D), e é comum a música de G **abrir em D** e cair para `C9/D`.
3. **A taxonomia é determinística** dado (conjunto de classes, tom, baixo). Não é escolha com margem: é função. A **incerteza mora na detecção** — se o motor não sabe se soa `C` ou `A`, o relatório diz **qual nota** está incerta, não "duas leituras do acorde". Ambiguidade de nome só permanece onde o conjunto é genuinamente simétrico (`dim7`, `aug`) ou onde a **grafia** enarmônica empata; aí as duas leituras são publicadas (`R02`, `R09`, `R11`).
4. **O baixo decide a inversão, nunca a raiz.** A raiz vem da **função no tom**. Regra operacional:
   - baixo ∈ acorde (raiz, 3ª, 5ª) → **inversão** → barra (`C/E`, `C/G`);
   - baixo = **extensão** (9ª, 11ª, 13ª) → também inversão do acorde estendido → barra (`C9/D`), **nunca** raiz nova;
   - baixo que **gera outro acorde** com o mesmo conjunto → a **função no tom** decide (`D9sus4` só existe se o conjunto for `D E G A`);
   - baixo que só é possível na geometria (`G6sus4` para `G C D E`) → **não entra no vocabulário**; ninguém escreve isso.
5. **Convenção de escrita: `9` = nona acrescentada, sem sétima** (cifra brasileira, decisão do dono). Consequência: a **sétima é sempre explícita** quando soa (`G7`, `Cmaj7`, `Bm7`, `C7(9)`); `9` sozinho nunca a carrega. `C9` = C E G D; `C7(9)` = C E G Bb D. A convenção é declarada no app.
6. **Redução harmônica antes do nome — por evidência, não por lista.** Uma extensão **sobrevive** ao modo simplificado quando (a) **está no baixo** (`C9/D`), ou (b) **sustenta o compasso junto com a tríade** (mesma camada harmônica). Ela **cai** quando aparece só como **pico melódico** ou **ornamento pontual** de um instrumento (o `F#` → `G`; a melodia `A–G` → `G`) ou quando é **micro-acorde**. O acorde publicado é o que a banda toca, não o que o violão desenha.
7. **`sus4`, `dim` e `5` não se simplificam.** Não são extensões: são a identidade do acorde. `Csus4` não vira `C` (inventaria a terça); `C5` não vira `C`; `Cdim` continua `Cdim`.
8. **A análise é guardada em graus, relativa ao tom — não em classes absolutas.** Por acorde, o relatório publica: **grau da tônica** (com alteração: `IV`, `bVII`, `#iv`), **qualidade**, **extensões**, **baixo** (como grau do acorde quando é tom — 1ª/3ª/5ª —, como extensão quando é 9ª/11ª/13ª, e como grau do tom com alteração quando é pedal cromático) e a marca **diatônico × empréstimo**. A classe absoluta e o símbolo impresso (`C9/G`, `Ab9/Eb`) são **derivados**, nunca a verdade armazenada. Hoje `tonica` e `qualidade` existem em `chords.rs` mas com `#[serde(skip)]`, e o que o app recebe é uma string congelada — não dá para renderizar dois modos nem transpor.
9. **A escala do tom é a autoridade de grafia e de qualidade.** A tônica do tom define as **sete letras** e seus acidentes; o grau escolhe a **letra**, e o acidente vem do tom (`IV` em G = `C`; `IV` em Eb = `Ab`; `bVII` em D = `C`; `bVII` em Eb = `Db`). A mesma tabela diz **qual acorde a escala espera em cada grau** (`ii` é menor, `IV` é maior); quando a qualidade detectada **diverge** da esperada, isso é ou **empréstimo** (marcado) ou **erro de detecção** — nunca um nome inventado para caber. Transpor é, portanto, **trocar o tom e re-renderizar**: `(tom, grau, qualidade, extensões, baixo) → símbolo`, sem reanalisar o áudio.

## Modos de exibição na cifra

**1. Modo simplificado (padrão).** O **nome que o músico escreve**: tríade + voz do baixo + a extensão que sobrevive (item 6). `C/E`, `C/G`, `C9/D`, `Em9/B`; `Gmaj7` → `G`; `G → Bm7 → G` no mesmo compasso → `G`.

**Micro-acorde — definição operacional:** segmento **envolvido pelo mesmo acorde dentro do compasso** (`G → Bm7 → G`), **ou** com duração **menor que uma batida**, **ou** com onset **fora do tempo 1**. É subordinado ao acorde do compasso; não é troca harmônica. O **baixo de passagem** de um micro-acorde (`G → Bm7/D → G`) é absorvido junto.

**2. Modo avançado.** Mostra **todos** os acordes detectados — tétrades, extensões e **micro-acordes** — com o micro-acorde em **outra cor** na cifra e **legenda na tela**. É também o modo **literal**: onde o simplificado lê a função (`Em9/B`), o avançado pode mostrar a grafia exata do conjunto (`Esus2/B` = E, F#, B; `Em9/B` é exato quando o G soa). Serve para o músico ver **o que o motor viu** e discordar com informação.

**A tonalidade comanda a sequência inteira.** Mudar o tom (ex.: de G para **Eb**) **transpõe e reescreve** a harmonia e a grafia: as classes são as mesmas, o texto muda (`Bbmaj7` em vez de `Gmaj7`, `Cm` em vez de `Am`) e a enarmonia segue o tom. O ChordPro é **derivado** do tom, não uma string congelada. O tom é entrada de produto (editor), como o compasso.

## Alternativas consideradas

- **A) Manter o nome absoluto (atual).** Simples e independente de tom; erra exatamente a taxonomia que o músico espera (`Gmaj7` onde é `G`; `Bm7` onde é `G`), não distingue `Bsus4` de `Em9/B` e não tem como escrever `C9/D` (o slot de qualidade não tem nona).
- **B) Nomear só dentro da escala (diatônico estrito).** Resolveria a taxonomia, mas **apagaria** empréstimos modais e dominantes secundárias — o "viés do prior tonal" que o próprio dono já rejeitou: um acorde fora do tom com evidência forte deve **vencer e ser sinalizado**.
- **C) Tríade sempre no simplificado (redução por lista).** Seria simples de implementar, mas **recusada pelo dono**: apagaria a nona real (`C9/G` → `C/G`) e, se aplicada sem critério, inventaria terça em `sus4`/`5`.
- **D) Tonalidade primeiro + baixo como inversão + extensão por evidência + estrutura publicada (escolhida).** Mantém a evidência acústica como juiz, usa o tom para **escolher o nome e o grau**, o baixo para a **inversão** e a sustentação para decidir o que **sobrevive** ao simplificado.

## Consequências

**Positivas**
- O nome passa a ser o que o músico lê: `G` em vez de `Gmaj7` de arranjo; `C9/G` e `C9/D` em vez de uma tríade sem baixo; `Em9/B` em G e `Bsus4` em Si.
- A **mesma análise** renderiza os dois modos e transpõe para outro tom, porque a estrutura é guardada em **graus** e a grafia é derivada: transpor vira troca de tom, não reanálise.
- A **tabela diatônica do tom** dá um teste de consistência de graça: qualidade divergente = empréstimo ou erro, nunca nome inventado.
- A decisão conversa com o que já foi entregue: o compasso indicável e a cifra na batida; o tom passa a ser o **segundo** dado que o usuário pode corrigir (GAP próprio).

**Negativas / custos**
- **O nome depende do tom**: um tom errado renomeia a cifra inteira. O tom vira **entrada de produto** (como o compasso), com editor e confiança.
- Exige **vocabulário por tom** (graus, funções, enarmonias) e **precedência de grafia** (bemóis × sustenidos por tom), mais testes de nomenclatura que os de detecção.
- **A evidência de "sustenta × ornamento" não existe no croma**: exige separar camada harmônica de melódica (ou testar sustentação/onset). Sem isso, o item 6 vira heurística e precisa de conjunto rotulado para ser medida.
- A detecção de tom por ciclo de 5ª precisa de **conjunto rotulado** para ser medida; sem ele, a mudança de nomenclatura é hipótese, não ganho.
- **Inferir o grau é mais difícil que casar template absoluto**: o motor precisa do tom antes de decidir o acorde, e um tom errado contamina **todos** os graus (não só os nomes). O editor de tom deixa de ser conveniência e passa a ser correção de raiz.
- A representação em graus exige uma **tabela de grafia por tom** (sete letras + acidentes) e testes de transposição — mais superfície que a string absoluta.
- Acordes **não diatônicos** exigem a marca explícita, senão o produto esconde a decisão.

## Critérios de aceite (implementação pendente)

1. No gabarito de *Tudo é Teu* (tom G), os casos apontados pelo dono saem **G** (`Gmaj7` → G; `Bm7` → G; `Gsus2` → G) e o `Bsus4` sai **`Em9/B`** no simplificado (com `Esus2/B` no avançado quando o G não soa), com o F# do arranjo tratado como tensão.
2. O **compasso 1** de *Tudo é Teu* sai **G5** (o dono confirmou que a faixa abre com um *slide* até G; o motor escreveu `C`).
3. As **quatro vozes de `C9`** saem `C9`, `C9/G`, `C9/E`, `C9/D` — mesmo croma, baixo diferente. Em C, `C9/D` é I; em G, IV sobre o baixo do V; em D, **bVII marcado como empréstimo**.
4. **`D E G C` = `C9/D`** e **`D E G A` = `D9sus4`** — teste que falha se a convenção do jazz (`9` com sétima) vazar para o vocabulário.
5. O **mesmo conjunto** `B–E–F#` em **Si maior** sai `Bsus4` — teste de unidade com as mesmas classes e dois tons, provando que a nomenclatura é função do tom.
6. No **simplificado**, `C9` **mantém** a nona e `Gmaj7` **cai** para `G` — o discriminador é evidência (baixo/sustentação), não lista de extensões; `Csus4`, `C5` e `Cdim` **não** se simplificam.
7. `G → Bm7 → G` no mesmo compasso sai `G` no simplificado e `Bm7` marcado como micro-acorde no avançado; `G → Bm7/D → G` absorve também o baixo de passagem.
8. Acorde fora do tom com evidência forte **vence** e sai marcado com o grau (controle negativo do prior).
9. O relatório traz **tom + grau por acorde** e a **estrutura** (tônica, qualidade, baixo, extensões) — sem `#[serde(skip)]` no que a cifra precisa.
10. Mudar o tom de G para **Eb** reescreve a progressão inteira com a enarmonia do tom, sem reanalisar o áudio — e a **ida e volta** (G → Eb → G) devolve exatamente a cifra original (round-trip, teste de unidade).
11. O **mesmo grau em tons diferentes** produz a grafia certa: `IV` maior sai `C` em G e `Ab` em Eb; `bVII` sai `C` em D e `Db` em Eb; `#iv` sai `F#` em C e `A` em Eb.
12. Um acorde **fora da qualidade esperada** para o grau (`ii` maior, `IV` menor) sai **marcado como empréstimo** — e não como um grau inventado.

## Emenda (2026-12-03) — o caso do `Bm7` é **`G/B`**, não `G`

O dono corrigiu o **critério 1**: no *Tudo é Teu*, o trecho que o motor chama
`Bm7` (o `B` no baixo com o `F#` agudo da guitarra) **não** vira `G` — a notação
é **`G/B`**, a inversão do `I` com o baixo na terça. Medido no croma do mix
(35,1–36,7 s): `G` **0,88** (a classe mais forte), `A` 0,66, `D` 0,65, `Gb` 0,62;
o `B` fica **fora** das sete mais fortes — o template de quatro notas do `Bm7`
venceu com a raiz fraca.

Consequências para a implementação:

1. O critério 1 passa a ser `Bm7` → **`G/B`**: a **raiz vem do croma/função**
   (a classe mais forte que forma o acorde do tom) e o **baixo decide a
   inversão**. Não é só escrever a barra: o motor hoje escolhe a raiz errada.
2. A regra é **por evidência**, não por lista: o `Bm7` de 48,3 s tem `B` **0,81**
   (a mais forte) e pode continuar `Bm7`.
3. O critério 3 (as quatro vozes de `C9`) e o `G/B` compartilham a mesma peça: o
   **baixo como grau relativo ao acorde**, transposto junto com o tom.

A **formação** do trecho foi decomposta por camada antes de qualquer regra —
croma (motor e librosa), melodia, baixo por 0,2 s e confiança — em
[2026-12-03-formacao-do-bm7-que-e-gb](../insights/2026-12-03-formacao-do-bm7-que-e-gb.md):
o `B` é 0,32 no trecho, o `G` é 0,65–1,00 e fica **fora** do conjunto do `Bm7`, o
baixo é B2 **só no ataque** (depois caminha G–F–G) e o `A` é **melodia** (0,25).
O `Bm7` tem confiança **0,05**. O trecho de 48,3 s tem `B` **0,73** e baixo B —
**outra formação**; a regra única erraria. A decisão da regra fica aberta até a
decomposição **por batida** (a unidade que a cifra usa). **Bloqueado (2026-12-03):**
a separação `htdemucs_6s` não isola o baixo (o ataque é o bumbo, o B2 é a
guitarra, o baixo firme é G1) — veredito do dono: *"o motor não está pronto"*.
Os critérios 1/3/4/5 ficam **bloqueados** até a separação do baixo ser validada
([GAP](../gaps/2026-12-02-stems-nao-isolam-instrumento.md#medição-de-2026-12-03--o-baixo-e-a-inversão-bm7gb)).

## Referências

- [GAP da cifra](../gaps/2026-12-02-cifra-da-gravacao-nao-entregue.md) — a régua do músico (acorde na cabeça do tempo) e o contrato do ciclo de 5ª.
- [Análise do pipeline harmônico por estilo](../insights/2026-12-02-analise-do-pipeline-harmonico-por-estilo.md) — prior suave, baixo como raiz, relatório de incertezas.
- [GAP do compasso e do andamento](../gaps/2026-12-02-compasso-nao-indicavel.md) — o dado que o usuário já pode indicar; o tom será o próximo.
- Gabarito do dono: `~/Documents/tudo-e-teu-…numbers` (fora do repositório), com as observações de 2026-12-02.
- [E-009 — Fidelidade da cifra e da análise](../epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md) — vínculo criado na triagem do PENDING de 2026-12-19.
