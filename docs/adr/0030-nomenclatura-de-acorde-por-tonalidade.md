# ADR-0030: o nome do acorde depende da tonalidade — tonalidade primeiro, nomenclatura depois

**Status**: Proposto (o aceite é do dono)
**Data**: 2026-12-02
**Repositório(s) afetado(s)**: este repositório (`crates/mir_engine`, `crates/kentron_ffi`)

## Contexto

O motor nomeia o acorde por **conjunto de classes de altura** (templates com harmônicos), **independente da tonalidade**. O dono apontou, no gabarito de *Tudo é Teu* (2026-12-02), que isso produz nomes que o músico não usa — e que o nome **certo depende do tom**:

- `F#` agudo da guitarra sobre G → o motor escreve `Gmaj7`; na prática o acorde é **G** (o F# é ornamento do arranjo).
- `B` no baixo com `F#` agudo → o motor escreve `Bm7`; na prática é **G**.
- melodia cantando `A–G` sobre G → o motor escreve `Gsus2`; na prática é **G** (tensão melódica, não acorde).
- o mesmo conjunto `B–E–F#` aparece como `Bsus4` **ou** `Em9/B` **ou** `Esus2/B` — e o nome depende da tonalidade: em **G maior** (ou a partir de E) fala-se `Em9/B`/`Esus2/B`; em **Si maior** só existe `Bsus4`. "A tonalidade afeta a taxonomia", nas palavras do dono.

O problema, então, não é o dicionário de templates: é a **ordem**. O motor escolhe o acorde antes de saber o tom, e o tom que ele calcula (Krumhansl sobre 24 candidatos) não é usado para **nomear** — só para o campo `{key}`. O mesmo conjunto de notas recebe nomes diferentes conforme a função que ocupa, e a função só existe dentro de uma tonalidade.

## Decisão

1. **A tonalidade vem primeiro.** O motor decide tom e modo (maior/menor; modos quando o vocabulário do estilo permitir) com **ciclo de 5ª** na avaliação dos candidatos e **preferência pelo maior em empate**; publica a correlação e a **margem**. Tonalidade com margem baixa é **declarada incerta** — e a nomenclatura dos acordes herda essa incerteza.
2. **A nomenclatura é relativa à tonalidade.** Os candidatos de acorde são **grafados dentro do tom** (graus e funções), e conjuntos enarmônicos são resolvidos pelo vocabulário da tonalidade: `B–E–F#` em G → `Em9/B`/`Esus2/B`; em B → `Bsus4`. Acorde **fora do tom** continua permitido (empréstimo, dominante secundária), mas é **marcado** como não diatônico — nunca renomeado para "caber".
3. **Redução harmônica antes do nome.** A raiz é decidida pelo **baixo** (inclusive inversão); terça, sétima e nona que aparecem **só como nota aguda do arranjo ou da melodia** e não se sustentam são tratadas como **tensão**, não como qualidade do acorde. O acorde publicado é o que a banda toca, não o que o violão desenha.
4. **Ambiguidade é declarada, não resolvida.** Conjuntos simétricos (`dim7`, `aug`) e enarmônicos com margem baixa saem com **marca de ambiguidade** no relatório de incertezas (`R02`, `R09`, `R11`), com as duas leituras possíveis. O app mostra "incerto" em vez de afirmar.

## Modos de exibição na cifra (decisão do dono, 2026-12-02)

A mesma harmonia tem **duas leituras** — e as duas seguem a tonalidade:

**1. Modo simplificado (padrão).** Mostra o acorde que o músico toca:

- tetrade/extensão **não sustentada** cai para a tríade (`Gmaj7` → `G`);
- **micro-acorde** é absorvido (`Bm7` no tempo 2 **dentro** de `Gmaj7` → o compasso é `G`);
- a **grafia é funcional**: em G maior, `B–E–F#` sai **`Em9/B`** (não `Bsus4`), porque é assim que o músico lê a função.

**Micro-acorde — definição operacional:** um segmento **envolvido pelo mesmo acorde dentro do compasso** (`G → Bm7 → G`), ou com duração **menor que uma batida**, ou numa subdivisão fraca. Ele é **subordinado** ao acorde do compasso; não é troca harmônica.

**2. Modo avançado.** Mostra **todos** os acordes detectados — tétrades, extensões e os **micro-acordes** — com a indicação do que é micro-acorde em **outra cor** na cifra, e uma **legenda** na tela explicando o que aquela cor significa ("micro-acorde: passagem/ornamento dentro do compasso"). Serve para o músico ver **o que o motor viu** e discordar com informação.

**A tonalidade comanda a sequência inteira.** Mudar o tom (ex.: de G para **Eb**) **transpõe e reescreve** a harmonia e a grafia: as classes de altura são as mesmas, o texto muda (`Bbmaj7` em vez de `Gmaj7`, `Cm` em vez de `Am`, e a enarmonia segue o tom — `Ab`, não `G#`). Consequência técnica: a análise guarda **classe de altura + qualidade + função**; o ChordPro é **derivado** do tom, não uma string congelada. O tom é entrada de produto (editor), como o compasso.

## Alternativas consideradas

- **A) Manter o nome absoluto (atual).** Simples e independente de tom; erra exatamente a taxonomia que o músico espera (`Gmaj7` onde é `G`; `Bm7` onde é `G`) e não tem como distinguir `Bsus4` de `Em9/B`.
- **B) Nomear só dentro da escala (diatônico estrito).** Resolveria a taxonomia, mas **apagaria** empréstimos modais e dominantes secundárias — o "viés do prior tonal" que o próprio dono já rejeitou: um acorde fora do tom com evidência forte deve **vencer e ser sinalizado**.
- **C) Tonalidade primeiro + prior suave + redução harmônica + ambiguidade declarada (escolhida).** Mantém a evidência acústica como juiz, usa o tom para **escolher o nome** e o baixo para a **raiz**, e não esconde o que é duvidoso.

## Consequências

**Positivas**
- O nome passa a ser o que o músico lê: `G` em vez de `Gmaj7`/`Gmaj7` de arranjo; `Bsus4`/`Em9/B` conforme o tom.
- O relatório de incerteza ganha a **tonalidade** como seção (margem, alternativas), e o usuário vê onde o nome depende dela.
- A decisão conversa com o que já foi entregue: o compasso indicável e a cifra na batida; o tom passa a ser o **segundo** dado que o usuário pode corrigir (GAP próprio).

**Negativas / custos**
- **O nome depende do tom**: um tom errado renomeia a cifra inteira. O tom vira **entrada de produto** (como o compasso), com editor e confiança — não um detalhe do motor.
- Exige **vocabulário por tom** (graus, funções, enarmonias) e **precedência de grafia** (bemóis × sustenidos por tom), mais testes de nomenclatura que os de detecção.
- A detecção de tom por ciclo de 5ª precisa de **conjunto rotulado** para ser medida; sem ele, a mudança de nomenclatura é hipótese, não ganho.
- Acordes **não diatônicos** exigem a marca explícita, senão o produto esconde a decisão.

## Aceite

1. No gabarito de *Tudo é Teu* (tom G), os casos apontados pelo dono passam a sair **G** (`Gmaj7` → G; `Bm7` → G; `Gsus2` → G) e o `Bsus4` sai **Em9/B** (ou `Esus2/B`, conforme a grafia escolhida), com o F# do arranjo tratado como tensão.
2. O **mesmo conjunto** `B–E–F#` em contexto de **Si maior** sai **Bsus4** — teste de unidade com as mesmas classes de altura e dois tons, provando que a nomenclatura é função do tom.
3. Acorde fora do tom com evidência forte **vence** e sai marcado como não diatônico (controle negativo do prior).
4. O relatório de incerteza traz a **margem do tom** e as duas leituras nos casos ambíguos.
5. O **compasso 1** de *Tudo é Teu* sai **G5** — o dono confirmou (2026-12-02) que a faixa abre com um *slide* até G; o motor escreveu `C`. É o caso de abertura, com pouca evidência e sem baixo ainda.
6. No **modo simplificado**, a passagem `G → Bm7 → G` dentro do mesmo compasso sai como **um único `G`** (micro-acorde absorvido); no **modo avançado**, o `Bm7` aparece marcado como micro-acorde, em outra cor.

## Referências

- [GAP da cifra](../gaps/2026-12-02-cifra-da-gravacao-nao-entregue.md) — a régua do músico (acorde na cabeça do tempo) e o contrato do ciclo de 5ª.
- [Análise do pipeline harmônico por estilo](../insights/2026-12-02-analise-do-pipeline-harmonico-por-estilo.md) — prior suave, baixo como raiz, relatório de incertezas.
- [GAP do compasso e do andamento](../gaps/2026-12-02-compasso-nao-indicavel.md) — o dado que o usuário já pode indicar; o tom será o próximo.
- Gabarito do dono: `~/Documents/tudo-e-teu-…numbers` (fora do repositório), com as observações de 2026-12-02.
