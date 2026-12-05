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
