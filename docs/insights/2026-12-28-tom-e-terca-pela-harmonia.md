# O tom que soa e o maior ou menor pela harmonia (2026-12-28)

**Data:** 2026-12-28
**Origem:** o dono viu `Bm` no começo de Pai Nosso e `F`/`Gm` em *Deus da Minha
Vida* (ré menor, sem `F`, com `G` no pré-refrão).
**Status:** implementado ([ADR-0073](../adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md));
método na skill `harmonia-tom-e-terca`.

## O que as medições mostraram

| Pergunta | Resposta |
|---|---|
| "No tom menor o V sem terça é maior" generaliza? | Não: 36% em 7 músicas (nascera de uma) |
| Uma escala por música acerta o V? | 64% |
| A regra pela harmonia, com a terça escondida (simulada) | V 83%, IV 93% |
| Tom certo em 11 músicas confirmadas | 7 → 8 com a relativa no confronto e o `iv` no campo menor |
| Terça tocada acima de tudo, em blues maior | 0 e 9 compassos menores viraram 17 e 21: é a *blue note* |
| Com a exceção da *blue note* | 0 e 13 (os 4 a mais têm terça menor fraca) |
| Cifra contrária à terça tocada | 69 → 25 de 2648 compassos |

## O V nas músicas de Joe Bonamassa do conjunto

Compassos de V com terça audível, pelas notas dos instrumentos: quase sempre
menor, com alguns maiores soltos (*I Love You More Than You'll Ever Know*: 23
menores, 2 maiores aos 7:06, 1 com as duas). Dono: há música em que o solista
alterna. A cifra escreve cada compasso como soa.

O dono levantou que o `Gm` dessa música pode ser `G7(#9)`. Nas notas lidas, as
duas terças soam juntas em 1 compasso de V: não sustenta o `7(#9)` como regra da
música, e o motor nem tem essa qualidade.

## Fontes

- [Open Music Theory: Blues Harmony](https://viva.pressbooks.pub/openmusictheory/chapter/blues-harmony/)
- [Open Music Theory: Blues Melodies and the Blues Scale](https://viva.pressbooks.pub/openmusictheory/chapter/blues-melodies-and-the-blues-scale/)
- [Wikipedia: Blue note](https://en.wikipedia.org/wiki/Blue_note)

## Limites

Sem verdade de terreno compasso a compasso: a régua são as notas que o motor lê,
salvo a cifra que o dono forneceu e os tons que confirmou. As regras foram
escolhidas nas mesmas músicas em que foram medidas. Nada ouvido no celular.
