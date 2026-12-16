# Inversão: o **baixo** acerta 11/12; quem erra é o **acorde**

**Data:** 2026-12-04 · **Método:** 12 barras escritas pelo motor, cortadas em clipes
(`~/Music/kentron-inversoes`), julgadas de ouvido pelo dono
(`tools/bench/verdade_inversoes.json`). Cada ponto foi julgado em **três** coisas
separadas: acorde, baixo e barra.

## Os números

| | acertos |
|---|---|
| **baixo** (a nota da barra) | **11/12 (92%)** |
| **barra** (acorde + baixo) | **7/12 (58%)**; com a ambígua, **8/12 (67%)** |
| acorde | **8/12 (67%)**; com as ambíguas, **10/12** |

## O que os quatro erros ensinam (e são de tipos diferentes)

1. **Acorde errado — `D/A` que é `Am`** (Abraça-me 0:07). O baixo (`A`) está certo;
   o motor leu um `D` que não soa maior. **É o croma, não a inversão.**
2. **Baixo que não é do baixista — `C/G`** (Eu Sou Livre 2:12). O dono: *"a linha do
   baixo não tem este G"*. Medido nos graves: **129 Hz (C3) a 45,1 dB × 97 Hz (G2) a
   42,6 dB** — o `G` existe, mas **não domina**. O motor chamou de baixo uma nota do
   arranjo (guitarra/teclado), não do contrabaixo.
3. **Acorde duvidoso — `E7/D`** (Ressuscita 0:00). O baixo (`D`) está certo; o `E7` o
   dono atribui a engano de escala (pentatônica de Bm).
4. **Acorde errado — `Gbm/Db`** (Ressuscita 0:43). O dono não ouve `F#m`; o baixo
   (`Db`) está certo.

## As duas dúvidas do dono, medidas

- **`Em/G` × `G6`** (Eu Sou Livre 1:41): o croma tem **G 1,0 · E 0,53 · B 0,50 · D
  0,47**. O `D` **está** no som — `G6` é leitura legítima, e a barra `Em/G` não
  menciona a nota que faz a diferença. Falta a **extensão** na nomenclatura, não a
  inversão.
- **`C/G`** (2:12): ver acima — o `G` está 2,5 dB abaixo do `C3`.

## Conclusão

**A inversão está validada como mecanismo:** o baixo foi lido certo em **11 de 12**
pontos, inclusive nas passagens (`G–A–B–E`, `Bm→A/C#→D`) e no caso em que o solo
grave é **guitarra** (0:13 — *"não é um erro, falta a nossa medição da guitarra"*,
E-002).

**O gargalo continua sendo o acorde** — os dois erros de barra por acorde
(`D/A`→`Am`, `Gbm/Db`→não é `F#m`) são os mesmos do GAP do croma, não da inversão.

## O que fazer com isso

1. **Dominância do baixo**: exigir que a classe do baixo seja o **pico dominante** da
   banda grave (não só a maioria de quadros). Corrigiria o `C/G` do 2:12.
2. **Extensão provada pelo croma**: quando a 6ª/7ª está no croma, o nome deve
   incluí-la (`G6`), em vez de escrever uma barra que esconde a nota.
3. **O acorde**: seguir o GAP do croma (é o mesmo problema do `Bm7`/`G/B`), não
   mexer no limiar de confiança da barra.

## O `Gbm/Db` do 0:43, medido (a dúvida do dono)

O dono levantou a hipótese de ser **`A/C#` com o F# (6ª) no agudo** — e as notas
foram medidas:

| instante | croma (topo) | E | F# |
|---|---|---|---|
| 43,0 s | C# 1,0 · A 0,79 · G# 0,38 · E 0,37 | 0,37 | fora do topo |
| 43,5 s | C# 1,0 · A 0,62 · E 0,48 · G# 0,43 · F 0,42 · F# 0,38 | 0,48 | 0,38 |
| 44,0 s | C# 1,0 · E 0,60 · A 0,47 | 0,60 | fora do topo |

**A tríade de A está inteira (A · C# · E) e o F# é fraco e intermitente.** Então:
`F#m` (F# · A · C#) **não** se sustenta; `A6/C#` (com a 6ª) não está provada; o que
as notas provam é **`A/C#`**. O baixo (C#) estava certo; o nome, errado.

**E o erro é menor do que parecia:** nas duas entradas anteriores (0:29 e 0:42) o
motor escreveu **`A/Db`** e virou `Gbm/Db` só no bloco de **1 s** em 0:43. É
**instabilidade temporal** — a mesma harmonia nomeada de dois jeitos em um segundo.
O conserto é **estabilizar o nome no tempo** (mesma tríade + mesmo baixo = mesmo
acorde), não mexer no limiar da barra.

## Duas tentativas de conserto, medidas e revertidas

**1. Estabilizar o nome no tempo** (trecho curto entre dois vizinhos iguais adota o
nome deles). Não pegou o caso — os vizinhos do 0:43 são `A/Db` e `D`, **diferentes**
— e ainda **moveu a tonalidade fundida** do *Ressuscita* de `Bm` para `Em` (o
`ciclo` e a `cadência` mudaram junto). Revertida.

**2. Desempate de relativos por raiz+terça** (A × F#m). Pela sustentação que o
próprio motor publica no trecho, A venceria (A 0,36 + C# 0,89 = **1,25** × F#m
0,20 + 0,36 = **0,56**), mas o trecho **continuou `Gbm`** — o par relativo não está
entre os dois primeiros naquele quadro — e com a mudança o tom voltou a `Bm`
(efeito colateral de mexer no ranking global). Revertida.

**Conclusão:** o `Gbm/Db` do 0:43 **não se conserta** por regra local de
estabilização nem por desempate de relativo. A decisão está no **croma/template** do
trecho — o mesmo lugar do `Bm7`/`G/B`. O baixo (C#) continua certo; o nome, errado.

**O que sobra sem a guitarra, e é seguro:** a **dominância do baixo** (o `C/G` do
2:12) — mexe só na barra, não na tonica/qualidade, então não realimenta a tonalidade.

## Tentativa com o rastreador polifônico (Basic Pitch) — medido e insuficiente (2026-12-16)

**Pergunta:** com o rastreador polifônico novo (`pitch_polifonico`, ADR-0041,
perfil medido) dá para melhorar os acordes/inversões/extensões acima? **Medido
nos 12 clipes julgados pelo dono** (`~/Music/kentron-inversoes`, a janela de cada
barra ~2,0 s dentro do clipe, com o croma do motor e a ativação `note` do Basic
Pitch por classe) e no trecho de **Tudo é Teu 35,1–36,7 s** (o `Bm7`→`G/B`).

**O que o ativador vê no mix:** a ativação por classe é **difusa** (baseline
~0,22 em todas as 12 classes depois de normalizada) e os eventos decodificados
são poucos e dominados pelo grave — na janela do `D/A` saem só A3/B4 (sem C/E);
no trecho de *Tudo é Teu*, só G2/D3/G3 (sem B). A fusão ingênua croma × ativação
piora (empurra para templates de quatro notas: Em vira Em7, C vira Cmaj7, A vira
A7). Centrando a ativação pela mediana antes de somar, o topo do candidato em
**10 das 11 janelas** coincide com o esperado/aceito (sem regressão), mas a
única mudança real é o empate `Dsus4`/`Gsus2`/`Am7` (0,79/0,79/0,78 → **Am7
0,80** no topo) — e o motor já resolve esse trecho como `Am7/G` pela suavização
temporal. **O caso `D/A`→esperado `Am` continua `D5/D`**: a ativação centrada
tem A 0,48, D 0,33, B 0,31, F# 0,27, C 0,26, E 0,26 — não há C/E para virar Am.
**`Bm7`→`G/B` no *Tudo é Teu* 35,1–36,7 s** também não vira G/B: croma topo
`Dsus4`/`Gsus2` (0,80); ativação centrada topo `Dsus4`/`Gsus2` (0,94, com
G 0,76 · D 0,40 · A 0,46 · B 0,21 · **F# 0,00**); `G/B` não é topo, e o F# zerado
não distingue o `Bm7` do *Tudo é Teu* 48,3 s (que pode continuar `Bm7`), onde a
ativação também zera F# e põe Cmaj7/G/Em no topo.
**Extensão `Em/G` × `G6`** (*Eu Sou Livre* 1:41): o croma tem D 0,33 sustentado;
a ativação centrada tem **D 0,00** (não prova o 6º) — a ambiguidade continua sem
prova para o `G6`/`Em7`. O que a ativação **confirma** é o relativo `A/C#` ×
`F#m` nas três janelas de *Ressuscita* (A 0,88 × F#m 0,81 na ativação centrada,
F# 0,00; o motor já escreve `A/C#` nos clipes) e mantém os acertos `Em/G`,
`C/E`, `Am/C`, `C` e `Dm/F`.
**O `C/G` do 2:12** também não se resolve por limiar do viés para o grave: na
janela, a evidência harmônica por classe é G 0,27 × C 0,16 e o detector
continua em G2 mesmo com margem 1,00 (sem o viés para o grave); exige
timbre/camada, não mais um corte de margem.

**Veredito:** o rastreador nasceu no **piano limpo/isolado** (gabaritos de
amostras, F1 0,83; Tríade C-E-G reconhecida) e **não substitui o croma no mix**
difuso sem separação de camada ou um extrator de nota mais robusto a mixagem.
Fusão não foi ligada ao motor: acrescentaria dependência de peso sem ganho de
acerto na verdade do dono. Os três itens continuam abertos; o próximo passo não
é mais limiar de template, é **camada separada / feature de nota no mix** (ou
tratar a tensão de melodia/arranjo fora da qualidade, como o §7 do pipeline
harmônico já pedia).
