# Retrospectiva: o metro, a cifra e o jazz — a sessão de 2026-11-28/29

**Escopo:** o que esta sessão entregou (com os commits), e as **lições** que ela deixa — cada uma com a **evidência** que a sustenta, inclusive as que me corrigem.
**Estado:** tudo em `main`; `main...origin/main` sincronizada; árvore limpa.

## 1 · O que foi entregue

**A frente voz/letra (primeira metade):** o **glossário musical** fiel em `docs/glossario-musical.md`; a **ADR-0019** (identidade de instrumento); a **F1** (`aderencia::medir` — repetição é **ocorrência** da letra, não sobra); a **F2** (`Fonte::{Voz, Mix}` + `--fonte`); a **F2b** (módulo `motivo` — o contorno invariante à transposição); a **F2c** (módulo `fonte` — a atribuição pelo par, **abstendo** sem o par).

**A frente do metro e da cifra (esta conversa — 22 commits verificáveis):** a *Oficina G3* medida (8 faixas); o *De Joelhos* (a introdução por etapas); o *A Ele* (**6/8**, não 4/4); o *Better* (o teste final, item por item); o **alerta rítmico** (78% de discordância de nível); a **validação do metro** (`metro_valido` + o parser que recusa com a razão); o **aviso de consistência** (`aviso_de_consistencia` + o campo estruturado `aviso_de_nivel`); o **5/4 lido pela harmonia** (`COMPASSOS = [2,3,4,5]`); a **grade na cifra** (`grade_confiavel()` + `barras_da_linha` + o `{comment: grade: …}`); o **caso de aceite *Take Five*** guardado; a **falsificação do 7**; e a **taxonomia dos oito compassos**.

## 2 · As lições — com a evidência

**1. O detector não tem modelo de estilo** — e a frase é do dono, virada em medida. O mesmo motor lê a Oficina G3 inteira em **4/4 (8 de 8)** e **fabrica grade sobre os pads** do *De Joelhos* (batidas desde 0,448 s com confiança **0,016**). E **38% dos acordes da banda não têm terça** (*Tua Mão* 53%). O detector lê **nota**; a música tem **intenção**.

**2. A raiz é o NÍVEL, não o compasso.** `tempo.bpm ÷ (60/período)` discorda em **21 de 27 faixas (78%)**, e as razões são exatamente **2 (a oitava, 10×)**, **1,5 (o composto, 7×)** e **0,67 (3×)**. E é pior que coincidência: **com a mesma lista de batidas**, baixando o `bpm` à metade, **a grade dobra** ⇒ **a grade se infere de si mesma**.

**3. O erro do METRO cascateia para o detector de acorde.** O *A Ele* aparecia como "13 barras doidas e 0 riffs" — e a causa era o **6/8 lido como 4/4** (barra dobrada ⇒ duas trocas de harmonia por barra). **A "fabricação" não era do detector de acordes.** Antes de melhorar um módulo, vale perguntar qual módulo o está estragando.

**4. Medir antes de acreditar — inclusive na minha própria medição.** O "**27 de 27 trocam o compasso**" era **falso**: tudo múltiplo de ~0,32 s ⇒ o rastreador trocando de **nível**, não o metro mudando. Somam-se: a **LRA** como proxy (falsificada), a expansão do `pecas` (revertida) e o **7** (reprovado na medida). Uma medição limpa demais costuma ser o **meu** erro, não um achado.

**5. A manchete pode contradizer o parágrafo.** Escrevi *"`7/5` não existe"* — e a **segunda metade** do mesmo texto dizia que denominadores não diádicos existem no sistema irracional. O dono trouxe a taxonomia e me corrigiu. **O conserto não foi só o texto:** o **teste passou a exigir** a menção ao sistema de Cowell, para a mensagem não regredir.

**6. O gate paga por si — três vezes numa sessão.** O `aviso_de_consistencia` pegou o defeito **no sintético limpo** (`4/4` a 120 BPM com grade em 60,0) na **primeira execução**; o `verificar_refs` pegou o meu link quebrado (`../ROADMAP.md` dentro de `docs/`); a **fixture dourada** pegou a mudança de saída. E o **pre-push** me pegou: os testes do harness rodam **git real** e eu estava rodando git na mesma janela.

**7. Abster é a feature.** O `time` **nunca** é gravado (o nome erra **7 de 8** no gabarito); a **grade só sai quando confiável** (`grade_confiavel()` — decidiu, não é frágil, e o tempo concorda com a grade); o `fonte` **abstém** sem o par; o `Dobra` declara que mede o **grupo de acento**, não a barra. O motor que diz "não sei" é mais útil que o que escolhe 4/4 por ser comum.

**8. O que o músico lê não é o que o motor mede.** O riff de rock **não é "8 acordes no compasso"**: é **um acorde no contratempo que volta** (`x8: 2:Cmaj7`, `x4: 1:Cmaj7`) — o loop. E a **notação é do músico**: fracionário e irracional não são coisas que o áudio "tenha". **A fronteira: o motor mede o SOM; o músico escreve a NOTAÇÃO.**

**9. Lições de processo (minhas, e custaram).** Paralelizar comandos **dependentes** quebra o `index.lock`; rodar **git durante o push** derruba o gate `test` (que executa git real) — a regra é: **durante o push, nada de git**; e `cargo fmt` invalida as âncoras dos patches (reler a forma atual antes de reeditar).

## 3 · O que fica aberto, com nome

| item | por que continua aberto |
|---|---|
| **O nível** (a raiz dos 78%) | a correção apontada é **arbitrar, não inferir** — e num piano puro o `percussao` também cala |
| **Alternados** (metro por seção) | o `Spectrogram` não recorta janela: pede fatia nova ou refactor do `analisar` |
| **Mistos com 7** | reprovado na medida; precisa de leitura própria (o acento em 3+2+2), não lista maior |
| **O áudio do jazz** | *Take Five* (Kenny Banks Jr) está guardado como **referência**; o áudio é do usuário (ADR-0013) |

**A frase que resume a sessão:** o motor acerta a percussão, o solo, o finale e o crescimento — e **erra a barra**. O trabalho que resta não é melhorar o detector de acordes: é **decidir o nível** e **publicar por seção**.
