# O que falta ao baixista no Moises e no Cifra Club (pesquisa do dono)

**Data:** 2026-12-02
**Origem:** pesquisa do dono (2 dez. 2026), com fontes abertas; as inferências
para o motor estão marcadas como **inferência**, não como resultado.
**Status:** insumo de produto — não é decisão. Conecta-se ao
[GAP dos stems](../gaps/2026-12-02-stems-nao-isolam-instrumento.md) (guia do
baixo), à [ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md)
(nota → função no acorde) e ao [GAP da cifra](../gaps/2026-12-02-cifra-da-gravacao-nao-entregue.md).

---

## O achado

Os dois resolvem **metade** do problema e nenhum liga **o que se ouve ao que a
mão faz, nota a nota**:

- **Moises**: entrega o áudio do baixo isolado — e **nenhuma nota escrita**.
- **Cifra Club**: entrega texto (cifra/tablatura de alguém) — **sem vínculo
  garantido com a gravação** que se ouve.

## O que cada um entrega hoje

| | Moises | Cifra Club |
|---|---|---|
| áudio isolado | stem de baixo, velocidade, tom, loops, metrônomo | — |
| acordes | três níveis, compasso e batida (plano grátis: só o 1º minuto) | cifra enviada por usuário, com selo de revisão |
| escrita | **sem** tablatura, partitura, MIDI ou nota de baixo | cifra e tablatura (inclusive baixo), transposição, rolagem |
| vínculo com a gravação | sim (é o áudio) | **não garantido** |

O perfil "Baixo" do Moises só muda o padrão para acordes avançados — não vira
linha de baixo.

## O que fica de fora (7 itens do dono)

1. **A linha de baixo como dado** — o Moises não escreve as notas; há relato de
   raiz errada (avaliação na App Store), e na música popular há "ausência de
   linhas de baixo escritas" (Gama, UFRJ).
2. **Ritmo e duração** — a crítica mais repetida à tablatura; no Cifra Club
   depende de quem enviou.
3. **Posição no braço** — a tab mostra *uma* posição possível, não
   necessariamente a gravada; corda/casa é estimação à parte (Abeßer).
4. **Notas mortas, fantasma e slides** — o Moises confunde baixo com bumbo ou
   piano em mixagem densa; transcritores erram ghost notes, slides e passagens
   rápidas.
5. **Feel** — "tempo e feel pesam mais que as notas" (Erskine); duração, ataque,
   antes/depois do tempo. "All the expression is gone" (Stu Cook). Nenhuma das
   duas páginas compara a execução do aluno com a original.
6. **Qual versão e quão confiável** — tab é interpretação recopiada; estúdio ×
   ao vivo; o Moises omite e erra notas; tabs de IA com ritmo estranho; a ajuda
   do Moises não avisa precisão.
7. **O porquê harmônico** — a linha cumpre funções (estrita, contrapontística,
   híbrida — Gama); **nenhum dos dois relaciona cada nota ao acorde** (raiz,
   quinta, aproximação, passagem, inversão).

## Limite técnico relatado

- Modelo de baixo para **jazz**: acurácia global **0,60**, contra 0,54 do melhor
  concorrente; o ganho veio da detecção de atividade, e a sobreposição de
  harmônicos causa **erros de oitava** (Abeßer e Müller, 2021).
- A tese de Abeßer lista: confusão com o bumbo, polifonia, pouca resolução nos
  graves e ambiguidade corda/casa.
- Klangio (março/2026) não cita baixo nos modos; a Songscription diz que o modelo
  de piano é o mais confiável.

## O que isso confirma no nosso desenho

1. **O vínculo com a gravação é o diferencial** — não é detalhe: é o que o
   Cifra Club não garante e o que o Moises não escreve. Nós já guardamos a
   análise **junto da gravação** (sha256, versões) e a cifra derivada do tom.
2. **Confiança por nota e guiado marcado** — o limite de 0,60 e o erro de oitava
   da literatura são a mesma coisa que medimos no nosso motor (sonda: 19/33 de
   oitava; `pyin`: 95,7% dos quadros com probabilidade < 0,5).
3. **A oitava não é o número** — a decisão do dono ("baixista brinca entre
   oitavas, dentro das ~3 do instrumento") já é a resposta certa ao erro de
   oitava dominante na literatura.

## O que acrescenta (e é o mais barato de fazer)

- **Nota → função no acorde** (item 7). É o único item da lista que **ninguém
  entrega** e que depende só do que já temos: `grau` (ADR-0030) + a linha de
  baixo. Custo baixo, valor alto. Dá para nascer como campo por nota:
  `raiz | 3ª | 5ª | 7ª | aproximação | passagem | pedal | inversão`.
- **Feel em números** (item 5): desvio em ms da batida, razão duração/intervalo,
  curva de dinâmica. Barato — **mas herda o erro da grade**: medimos margem
  0,036 no *Agnus Dei*, então "desvio da batida" mediria o erro do compasso
  como se fosse do músico. Só vale com a grade confiável (ou com o compasso
  indicado pelo usuário, que já existe).
- **Gate de nota percussiva no guia**: o motor já tem `tonalidade` por quadro
  (separa nota de bumbo). O guia **não pode preencher** onde o quadro é
  percussivo — é a resposta direta ao item 4 (ghost note não é nota harmônica).

## O que a evidência **não** sustenta

- A evidência dos baixistas é **anedótica** (fóruns) — não é taxa de erro.
- O 0,60 é de **jazz, 2021, um modelo** — não é o nosso domínio nem a nossa
  tarefa (nós nomeamos acorde e derivamos a linha; a transcrição nota a nota é
  outro problema).
- Não testamos o Moises; o "primeiro minuto" é da página de ajuda, não medido
  por nós.

## Ordem sugerida (inferência)

1. **Nota → função no acorde** (barato, diferencial, usa o que existe).
2. **Confiança e origem por nota** (já decidido no guia; falta expor).
3. **Feel em números**, depois da grade confiável.
4. **Ghost/slide** — exige detector de ataque sem altura; o `tonalidade` é o
   começo.
5. **Corda/casa** (2–3 posições) — exige modelo de digitação e afinação.
6. **Comparação aluno × original** — produto, depois da linha.

## Fontes

Abertas e lidas em 2 de dezembro de 2026: Moises (recursos, App Store, ajuda
sobre acordes, detecção avançada, novidades, página para baixistas); Cifra Club
(app, tabs de baixo); Bonedo, Songscription, BassBuzz, Basschat, No Treble
(tab/notação/ouvido; Erskine), For Bass Players Only (Stu Cook); Abeßer (tese,
2014), Abeßer e Müller (2021), Gama (UFRJ); Klangio (Sound On Sound),
Songscription (TechCrunch).
