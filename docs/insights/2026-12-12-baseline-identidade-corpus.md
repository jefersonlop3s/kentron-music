# Baseline de identidade no corpus de 58 — o que o material existente resolve (2026-12-12)

**Pergunta:** com o corpus atual (55 violões + 3 piano), dá para resolver a
identidade do instrumento? **Resposta curta:** o material resolve **nylon × aço**
como protótipo (90,9% por gravação), **não resolve piano × cordas** (0/3 piano) e
**não toca no par violão × guitarra limpa** (não há guitarra limpa no corpus).
O produto continua na **abstenção**; o que o material compra é o **método** e a
régua para a próxima feature.

## Método

- **58 gravações** do conjunto derivado `validacao-violaos` (44,1 kHz, mono
  derivado), rótulo por pasta: `nylon` (14), `aco` (41), `piano` (3).
- **Segmentação por nota:** onsets do `librosa` (backtrack), janela de **0,6 s**
  por nota; 14.150 notas no total (7.574 nylon · 6.499 aço · **77 piano**).
- **88 features por nota:** MFCC (20, média+desvio), contraste espectral (6
  bandas), croma (12), centroide, largura de banda, rolloff, flatness e ZCR —
  todos de **forma** espectral (sem nível absoluto).
- **Validação por gravação, não por nota:** `leave-one-recording-out`; o modelo
  treina nas notas das outras gravações e a decisão é **por arquivo** (média das
  probabilidades das notas). É a pergunta do produto: “que instrumento é esta
  gravação?”, não “que instrumento é esta nota”.
- **Modelo:** Random Forest (300 árvores, `class_weight=balanced`) +
  `StandardScaler`. É um baseline; não é o modelo final.

## Resultado

| tarefa | acurácia por gravação | acerto por classe |
|---|---|---|
| **nylon × aço** (55) | **90,9%** | aço **38/41** · nylon **12/14** |
| **3 classes** (58) | 87,9% | aço 38/41 · nylon 13/14 · **piano 0/3** |
| **piano × cordas** (58) | 87,9% | cordas 51/55 · **piano 0/3** |

- **Nylon × aço funciona como protótipo:** 50 de 55 gravações certas, com
  validação por gravação. É o primeiro número que **usa o corpus inteiro** e não
  uma feature escolhida a dedo.
- **Piano não funciona:** 0/3 gravações; o modelo confunde piano com nylon. São
  **3 gravações e 77 notas** contra 14.150 notas de corda — o material não
  sustenta a classe.
- **A acurácia de 3 classes é enganosa:** 87,9% é quase todo aço/nylon; o piano
  fica em 0%. Não apresentar 87,9% como “identidade resolvida”.

## O que o resultado significa

1. **O material existente é suficiente para nylon × aço** — com duas ressalvas:
   o nylon inclui elétrico/transacoustic (efeito), e o aço inclui stroke e
   arpejo. O próximo teste tem de ser **cross-estilo** (treinar no stroke, testar
   no arpejo) e **cross-modelo** (treinar na L series, testar na FG/FS); se o
   número cair, o modelo aprendeu a gravação, não o instrumento.
2. **Piano × cordas não está resolvido** porque faltam **gravações de piano**:
   3 vídeos curtos não são uma classe. Para o produto, a abstenção é a resposta
   correta; para treinar, precisa de **≥6 gravações de piano** na mesma cadeia
   (ou o sampler e o piano real antigos, que somam 3 arquivos e ainda é pouco).
3. **Violão × guitarra limpa não foi testado**: o corpus não tem guitarra
   elétrica limpa em quantidade (o lote 1 tem 8 notas + 1 progressão de **uma**
   guitarra/cadeia). Sem ≥6 gravações limpas em cadeias diferentes, o modelo
   aprende a guitarra, não o instrumento. A ADR-0019 já manda **abster** nesse par.
4. **Guitarra com efeito** é o caso que a ADR-0019 resolve por **descritor de
   cadeia**: o efeito é o rótulo; não precisa de identidade de instrumento.

## Como resolver de verdade (com o material e com o que falta)

### O que dá para fazer agora

- **Nylon × aço como descritor de material**, não como identidade de família:
  treinar com validação por gravação, testar cross-estilo e cross-modelo, e só
  então decidir se entra no motor. Se a validação externa ficar ≥80% e o
  cross-estilo não desabar, é um ganho real; se cair, o corpus não basta.
- **Abstenção** no resto: a regra de 2026-12-12 (37 `Corda` / 1 `Teclado` / 19
  `Indefinido`; 0 cordas → `Teclado`) já impede o falso “teclado” em corda.

### O que falta para fechar a identidade

| pergunta | material que falta | por quê |
|---|---|---|
| **piano × cordas** | **≥6 gravações de piano** (idealmente acústico, na mesma cadeia) | hoje 3 gravações/77 notas; o modelo não aprende a classe |
| **violão × guitarra limpa** | **≥6 gravações de guitarra limpa** (DI e amp, modelos diferentes) | o corpus só tem uma guitarra/cadeia; a feature espectral se sobrepõe |
| **nylon cru × nylon com efeito** | **nylon cru** em mais registros/gestos | o nylon do corpus é muito elétrico/transacoustic |
| **validação externa** | gravações que **não** entraram no treino | o corpus é o mesmo que calibrou a regra; sem teste de fora o número mente |

### O caminho técnico, em ordem

1. **Cross-estilo e cross-modelo** no nylon × aço (treinar no stroke, testar no
   arpejo; treinar na L series, testar na FG/FS). Só assim o 90,9% vira
   evidência de instrumento, não de gravação.
2. **Balancear as notas por gravação** (cap por arquivo) para o arquivo denso
   (1.801 notas) não dominar o treino; repetir a validação.
3. **Adicionar as gravações que faltam** (piano, guitarra limpa) e repetir o
   mesmo protocolo; sem elas, a classe não existe.
4. Se o modelo passar, implementar como **descritor** no motor, com a **ADR-0017**
   (licença/tamanho/portão) e a **ADR-0019** (saída + abstenção); se não passar,
   o material existente **não** resolve a identidade e a abstenção continua.

## O que não prometer

- **Não** dizer que 87,9% “resolve a identidade”: piano 0/3.
- **Não** usar o corpus como validação e treino ao mesmo tempo; o número de
  90,9% é **calibração**, não prova externa.
- **Não** chamar nylon × aço de “violão × guitarra”: é **material**, não família;
  a guitarra limpa não está no experimento.
- **Não** publicar dados nem nomes de obras; o corpus é material próprio do dono,
  para treino interno, rótulo de instrumento (cover/interpretação só com
  referência, sem publicar o nome).
