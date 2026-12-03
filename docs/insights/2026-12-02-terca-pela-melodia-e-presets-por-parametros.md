# A terça vem da melodia; o preset é um ponto no espaço de parâmetros (2026-12-02)

**Data:** 2026-12-02
**Origem:** respostas do dono às dúvidas da rodada de tonalidade/modulação.
**Status:** decisão de direção (não implementada).

---

## 1. A terça é teórica; quem resolve é a camada melódica

A medição mostrou **51,1%** do tempo de acorde sem terça (`5`/`sus`) e que a
melodia **está presente** em 100% desses trechos, mas **canta a terça em ~1%**
deles. O dono aponta o caminho que a teoria não dá:

> *"Olhar melodia tal como voz cantada, ou contracanto de guitarra, ou ainda,
> melodia dedilhada, em muitos casos resolvem casos em que o motor aponta um
> acorde com quinta."*

E o exemplo que fecha: **heavy metal é forrado de quintas** — o riff não define
acorde, mas **a banda está numa tonalidade**. Ou seja:

1. **`5` é resposta certa**, não erro. O acorde de potência não tem terça; não se
   inventa uma.
2. **A terça, quando aparece**, pode vir de qualquer camada no trecho harmônico
   (compasso/ciclo): voz cantada, contracanto da guitarra, dedilhado. O motor já
   tem `com_a_melodia`; o que muda é **não exigir que a melodia seja a vocal** —
   a camada que carrega a terça é a que vale.
3. **Se a terça não aparecer em nenhuma camada**, o modo é do **tom da peça**
   (encaixe, cadência, croma), não do acorde. E o acorde fica `5`.

## 2. Calibrar pelo repertório — sem anotar tudo

> *"Confie no método… eu não posso analisar todas as músicas."*

O repertório serve para **calibrar pesos**, não para validar cada faixa. A régua
mínima é o **tom por obra** (uma célula) e a seção das duas obras que precisam de
mapa (Agnus, Faz Chover). O resto é **cruzamento**: quando os métodos concordam,
sobe a confiança; quando discordam, o app mostra ambíguo — e é isso que se mede,
não a anotação exaustiva.

## 3. Presets: não são três, e não são nomes

> *"Não são apenas 3, e não precisa exatamente centrar em nomes."*

Decisão de direção: o catálogo de estilo deixa de ser uma lista de **nomes**
(`blues`, `metal`, `gospel`) e vira um **espaço de parâmetros**:

- pesos por método (`encaixe`, `perfil`, `baixo`, `gravidade`, `cadência`, `bordas`);
- priors de escala (quais escalas são esperadas, e com que força);
- pesos de cadência por tipo;
- banda e afinação do baixo;
- temperatura do softmax.

Um "estilo" é um **ponto salvo** nesse espaço — o nome é só rótulo. Consequência:
`registrar_estilo` passa a registrar **parâmetros**, e a **calibração no corpus**
produz os pontos; não há número fixo de presets, e nenhum precisa de nome de
gênero para existir. O metal vira "ponto com quintas toleradas e prior frígio",
não "preset metal".

## O que isso muda na prática

1. O `5` **não** é pendência de terça: é o dado. A promoção só com evidência
   (qualquer camada), nunca por expectativa.
2. A calibração é **contínua** e medida — não uma anotação completa do acervo.
3. O produto não promete "presets por estilo": promete **parâmetros ajustáveis**
   (e alguns pontos de fábrica, que podem ser renomeados sem tocar no motor).
