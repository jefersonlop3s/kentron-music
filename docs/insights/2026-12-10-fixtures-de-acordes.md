# R1-A: fixtures de acordes e testes de propriedade (2026-12-10)

Esta medição nasceu de um item do roadmap que afirmava *"a nomeação já os
cobre"*; os fixtures existem para provar, e acharam três defeitos.

O item da R1-A dizia *"a nomeação já os cobre"*. As fixtures existem para **provar**
— e acharam **três defeitos** na primeira execução:

| fixture | esperado | medido | causa |
|---|---|---|---|
| `C6/9` + 2 | `D6/9` | **`D6/D`** | a barra era tratada como baixo sem checar se o que segue é nota |
| `F##` + 0 | `F##` / classe G | **`Gb#`** | `raiz_len` assumia **um** acidente |
| `D/F#` | `D/F#` | **`D/Gb`** | grafia neutra não conhece o tom — usa-se `com_baixo_com` com a grafia |

**Consertado:** `tamanho_da_raiz` consome **todos** os acidentes; a barra só é
baixo quando `classe_do_nome(baixo).is_some()`; e `classe_do_nome` passou a ler
acidente **duplo** (antes caía em C, e a transposição de `Bbb` mentia).

**Testes de propriedade:** transpor por `k` e voltar preserva a **classe** (o nome
pode respellar — `C#` volta `Db`, e isso é contrato do módulo); e transpor
preserva a classe da raiz em todas as 12 raízes. A prova de ida-e-volta **por
texto** foi recusada: ela exigiria que a grafia não mudasse, e a respellagem é
intencional — afirmar o contrário seria testar uma ficção.

**O que fica aberto:** o motor **não tem qualidade `6/9`** (o sufixo é preservado
na transposição, mas não há semântica de acorde para ele); e `com_baixo` sem
grafia devolve o enarmônico bemol (`D/Gb`) — o produto usa `com_baixo_com`.
