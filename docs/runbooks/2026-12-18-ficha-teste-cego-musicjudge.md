# Ficha de teste cego — seis dimensões (MusicJudge)

**Quando usar:** todo teste cego de escuta (separador, “só voz”, codec,
timbre), junto do protocolo de nível equalizado, rótulos sorteados e mapa no
servidor da skill `teste-cego-de-audio`. As dimensões vêm do **MusicJudge**
(arXiv 2612.11348; só o vocabulário, sem código/pesos/dados do benchmark).

**Escala:** 1,0 a 5,0 em passos de **0,5**. Escreva uma **razão curta** por
dimensão — é o que explica o número. Para **instrumental**, deixe Letra e Canto
em branco (só Melodia, Arranjo, Mixagem e Geral contam).

## Cabeçalho

- Data / ouvinte(s):
- Trecho(s) (música, segundos, 30 s):
- Candidatas: rótulos A–E (mapa só no servidor depois de ouvir):
- Nível: `loudnorm=I=-18:TP=-1.5` (ou RMS igual) em todas; mix como controle:
  sim (rótulo: ____)

## Por candidata (repetir para cada trecho × rótulo)

| dimensão | nota (1,0–5,0) | razão curta |
|---|---:|---|
| Letra *(omita em instrumental)* | | |
| Melodia | | |
| Arranjo | | |
| Canto *(omita em instrumental)* | | |
| Mixagem | | |
| Geral | | |

**Ranking cego neste trecho (1 melhor … N pior):** ____

## Depois de revelar o mapa

- Qual modelo/rótulo venceu por trecho:
- A nota **Geral** concorda com o ranking? Se não, onde diverge:
- Comentário do ouvinte (frase literal):
- Limites declarados (nº de ouvintes, nº de trechos, seleção de trechos):

> **Leitura:** ranking decide a preferência; as seis dimensões localizam o
> motivo (ex.: arranjo pior, mixagem pior, canto melhor). Para mais de um
> ouvinte, faça uma rodada de revisão com as razões dos pares **sem mostrar as
> notas**; divergência ≥ 1,5 numa dimensão marca o trecho para revisão.
