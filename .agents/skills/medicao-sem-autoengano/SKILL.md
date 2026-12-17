---
name: medicao-sem-autoengano
description: Como medir comportamento de modelo e de agente (tool-calling, aderência a contrato, classificação, desempenho) sem que o número minta — fixture que apodrece, placar desalinhado com o produto, referência fora do mesmo relógio do áudio, silêncio como modo de falha, poder estatístico, regime que mudou, agregado que esconde classe em 0%, e espera que nunca termina. Carregar antes de rodar/interpretar qualquer bench ou placar de trials, e antes de decidir algo com base num número de modelo.
---

# Medir sem se enganar — o instrumento erra antes do produto

Um placar de trials é um instrumento, e instrumento descalibrado mente com a mesma confiança com que mede. Caso de origem: uma pergunta trivial ("adicionar 2 tools degrada o tool-calling?") levou quatro rodadas até um número confiável — todos os tropeços foram na medição, e três defeitos reais de produto só apareceram porque a medição foi feita direito.

## Regras

1. **Fixture que cita dado vivo apodrece em silêncio.** Resolva a referência em runtime e aborte com explicação se a precondição não existir. Sub-teste que zera por completo (0/N) quase nunca é o modelo piorando — modelo degrada em gradiente; zero absoluto cheira a precondição quebrada. **E a precondição se mede no material, não se supõe:** um módulo que declara "precisa de bateria" reprovou `0 de 4` em hinos — e o stem de bateria isolado deu **−61,9 LUFS**, silêncio: era piano e voz. **O instrumento barato é o `LUFS` (ou a energia) do stem isolado da peça que o módulo exige.** Rodar fora da precondição mede o uso indevido, não o motor — e o placar resultante é pior que inútil: parece resultado.
2. **O mesmo modelo emite o mesmo argumento em formas diferentes** (objeto, string serializada, lista). Capture a forma bruta antes de concluir.
3. **O placar aceita o que o PRODUTO aceita.** Pontuação e execução são a mesma decisão em dois lugares; mudou uma, muda a outra no mesmo commit.
4. **Silêncio é o pior modo de falha, e costuma ser comportamento correto sem instrução.** Toda proibição num prompt vem com a alternativa ("não invente X — diga que não achou e ofereça Y").
5. **Poder estatístico.** Sub-teste saturado não informa. n=6 não separa 5/6 de 4/6. Concentre trials no que discrimina — e separe ruído de mecanismo: "não detectável na amostra, MAS existe este custo específico" é o relato honesto.
6. **Número histórico foi medido noutro regime.** Antes de usar baseline do CHANGELOG, confirme dados, modelos, fixture e contexto iguais; senão, re-meça o baseline agora.
7. **Hipótese refutada fica escrita**, inclusive quando a mudança é mantida por outro motivo ("contenção de custo, não conserto").
8. **Agregado esconde classe em 0%.** Todo placar de classificação sai desdobrado por classe e por origem do dado; confira quantas classes o conjunto realmente cobre. Caso de origem: 84% global com uma classe inteira em 0/8 e 14 de 25 classes sem nenhum dado.
9. **Mudou o número de classes, o conjunto ou a forma do prompt: os baselines viraram história.** Menos classes é tarefa mais fácil.
10. **Medir o agente de ponta a ponta**: o harness de medição tem de fazer o que o usuário faria (responder diálogos, parar no prazo), senão mede o próprio travamento. Confira quem escreveu cada turno antes de acreditar num placar por turno. Placar de tool-calling num papel não transfere para outro.
11. **Desempenho**: compare decode com decode e prefill com prefill; cache de prefixo e throttling térmico são variáveis experimentais — controle ou registre.
12. **Métrica de texto não mede escuta.** O WER achava o SCNet o “melhor custo” (0,138) e o teste cego o pôs **último** (4,33); o Mel (0,117) ganhou o ouvido. Antes de escolher modelo para **ouvir**, rode um [teste cego de áudio](skill:teste-cego-de-audio) com nível equalizado e o dono como ouvinte.
13. **A verdade pode estar incompleta — e aí a métrica pune o acerto.** Os PDFs são a **letra oficial**, não a performance: o “Quanto” da 13 e o “Jesus!” da 12 são **ad-libs cantados** (razão vocal alta); o WER contra o PDF os conta como inserção. A 01 é um medley com verdade parcial. Antes de “corrigir” o número, pergunte **o que é a verdade** (letra oficial? performance? trecho?) e registre a incompletude.
14. **Ajustar e medir no mesmo conjunto é overfit.** O 27,7 s foi escolhido nas mesmas 9 faixas em que foi medido, com sensibilidade de **0,2 s** (27,5 conserta a 13 e quebra a 12). O número é um **ponto**, não uma regra; para generalizar, holdout com músicas que não participaram da escolha.
15. **Amostra de conveniência não é o catálogo.** As 9 faixas (com PDF e vocal válido) deram **0,114 ± 0,06 (IC95)**, sd 0,078; a diferença BS 0,112 × MIMO 0,116 × Mel 0,117 é **ruído**, e o “catálogo total” não foi medido. Diga o que a amostra é (e não é) antes de ordenar modelos por 0,003; 1 ouvinte decide o produto, não representa o público.
16. **A SELEÇÃO do material faz o número tanto quanto a feature.** A mesma feature de decaimento deu **0,43** no piano medindo **notas isoladas** e **0,84** medindo **todos os onsets** — com o pedal, a nota cai dentro da seguinte e a retenção sobe. A divergência entre a medição (Python) e o motor (Rust) **não era bug de feature**: era a seleção. Antes de calibrar limiar: (a) **fixe a seleção** e documente-a; (b) prove que duas implementações concordam **no mesmo material e na mesma seleção**; (c) quando a seleção não existe no material (pedal, polifonia densa), **abdique** — não invente número. Caso de origem: E-002, 2026-12-08.
17. **Rótulo de origem não é verdade de treino — inclusive rótulo falado.** O vídeo que dizia **"distorção"** mediu **OD leve** (HF 0,057 × 0,166 do OD medido; o próprio apresentador diz que a linha é difusa). Treinar num rótulo falado ensina **a fala do demonstrador**, não o som. O material de treino tem de ser **medido** (par com corte conhecido), e o rótulo, quando existir, entra como hipótese a conferir.

18. **Saída periódica no valor do parâmetro: quem está medindo é o parâmetro.** O detector de estrutura cortava a cada **~15,2 s em 23 de 26 faixas** (CV 0,00 em algumas) porque `trecho_minimo_s = 15` somado a um limiar global mandava cortar "o primeiro pico depois de 15 s". **Teste: histograma do intervalo entre eventos; se a mediana bater um parâmetro do código, o resultado é a grade.** E **tirar a grade não conserta**: o desvio do corte à fronteira real era **5,5 s** — o problema era o **método de novidade** (curva escalar), não o espaçamento. A troca que funcionou (auto-similaridade + kernel de Foote) levou o desvio a **+0,5 s** e a F de 0,28 a 0,33.
19. **Rótulo de região infla positivos e satura o modelo — fronteira é ponto.** Rotular "está a ≤3 s de uma fronteira" marcou **35%** dos segundos numa faixa de 10 seções: o classificador aprendeu "quase tudo é fronteira", a curva saturou e o F foi a **0,03**, com zero picos em metade das faixas. O rótulo marca o **ponto** (tolerância de 1 s pela quantização); os 3 s são da **avaliação**.
20. **Cada curva pede a regra de pico da sua escala — e isso se declara.** A proeminência `1,5 × média local` serve a uma curva **linear** (o Foote pode ser negativo); aplicada a uma **probabilidade** (0–1) ela rejeita pico por construção. Com limiar absoluto, a **mesma** medição foi de **0,08 para 0,31**. Ao comparar dois métodos, dê a cada curva a regra da sua escala e escreva que as regras **diferem** — senão você compara regras, não métodos.
21. **Compare na mesma unidade antes de chamar de erro.** O compasso do motor conta **semínima**; o `6|8` anotado tem 6 **colcheias** = **3 semínimas**. Chamar 3 de erro contra 6 é comparar colcheia com semínima. Converta (comprimento em semínimas = `numerador × 4 / denominador`) e **escreva a unidade** no relatório — foi o que salvou 1 dos 26 casos de compasso antes de qualquer mudança de código.
22. **Modelo linear sobre `[antes, depois]` não exprime "mudou".** Sem a interação (`|a − b|`), o classificador aprende "alto", não "transição": a curva saturava em 0,98 tanto na fronteira quanto no platô. A feature tem de conter a diferença — é o que o kernel de tabuleiro faz com o produto de sinais. Antes de culpar o modelo, verifique se a feature **expressa** o fenômeno.
23. **A referência anotada precisa estar no mesmo relógio do áudio de teste.** Caso de origem (2026-12-17): o golden set do Harmonix usou áudio baixado do YouTube, cujo silêncio/quadro de entrada difere do áudio original anotado (até ~4 s; `0113_giveituptome` tem 4,01 s antes do som). Comparar batidas em tempo absoluto deu F **0,30** e atribuiu ao detector "erro de fase" em `0651`/`0330` que era o offset do download; alinhado por inovação de croma (independente do percussivo do detector), o mesmo motor deu **0,61** e `0330` foi de 0,01 para 0,84 de downbeat. **Regra:** antes de culpar o detector, alinhe a referência ao áudio (DTW oficial ou deslocamento declarado e reproduzível) e reporte cru × alinhado; diga o que o alinhamento corrige (aqui só fase mod barra, não nível de beat nem a ambiguidade de qual tempo da barra o croma marca) e **não alinhe a referência com a mesma feature que o modelo usa** (vira circular). Quando o instrumento muda, **retrate o número antigo no mesmo lugar** e registre o caso corrigido (aqui `0651` virou 0,95 de batida/0,00 de downbeat; `0330`, 0,86/0,84) — número antigo que fica no doc sem retratação vira dívida. E não confunda o score cru com probabilidade: se a AUC fica ~0,5, a calibração está bloqueada, não se ajusta o limiar para parecer bom.

## Higiene de processo

- Nunca espere por `pgrep -f` (casa o próprio comando → espera infinita). Use arquivo-marcador escrito pelo próprio job, e confirme que o job NASCEU antes de armar a espera.
- O sumário de um test runner é texto colorido: tire a cor (`\x1b\[[0-9;]*[A-Za-z]`) antes de filtrar e cruze com o artefato em disco.

## Ritual

1. Derrubar processos órfãos; confirmar porta livre e o binário certo em execução.
2. Confirmar precondições de dado de cada fixture, em runtime.
3. Medir o baseline agora.
4. Concentrar trials no sub-teste discriminante.
5. Capturar a forma bruta das falhas.
6. Desdobrar por classe e origem.
7. Registrar número, mecanismo dos erros e hipóteses refutadas.

## O teto do z-score e o v2 (2026-12-13)

- **O z-score por gravação era o teto**: o mesmo modelo com **global + F0 + rel_f0 + balance por (classe × oitava) + invariantes** subiu o **público de 56,5% para 96,7%** (piano 21/22, violão 55/56, guitarra 0 erro); C2 0,938 e C6 0,593.
- **Mais feature não é mais acurácia**: o v3 com 102 features (invariantes + isotônica por oitava) deu **95,65%**, **abaixo** do v2. O ganho estava na normalização/altura/balance, não em mais sinal.
- **O número da tabela não é o do app.** O mesmo descritor dava **94,6%** na tabela do extrator Python e **81,5%** no app (o app usa `notas_isoladas`, 48 onsets onde o extrator via 151). Retreinado nos onsets do app: **97,83%**. A seleção de onset é a feature que faltava; ver [modelo no pipeline do app](skill:modelo-no-pipeline-do-app).
- **A calibração fechou no modelo atual**: ECE **0,082 por nota / 0,100 por gravação** (não os 0,429 do v2); Platt do binário 0,008 e multinomial público **0,010**, aplicados só à **confiança exibida** (a decisão de 97,83% não mudou). O ECE do antecessor não se herda.
- **O v2 completo empata com o pitch-free no material real**: com as notas reais, os invariantes+F0+rel_f0 deram **96,74%** — o ganho está no **balance por classe × oitava**, não em mais feature.
- **A validação externa separa**: o material (Ana, nylon ao vivo) deu **14/15 violão**; os **mixes** 2/3 violão — o descritor é de material, e o gate por stems (bateria ≥5%) abstém. O in-sample alto não substitui a Ana.
- **1 erro não é 0**: o aceite "piano→violão = 0" não fechou; registrar o erro e o arquivo, não arredondar.
