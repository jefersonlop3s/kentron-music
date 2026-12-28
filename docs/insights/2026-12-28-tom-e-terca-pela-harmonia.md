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

Dono: há música em que o solista toca o V ora menor, ora maior; e *"`9#` no grau
`V` é exatamente a blue note sobre um acorde maior, ou seja a terça menor"*.

Nas notas lidas, o V tem quase sempre a terça menor, com alguns maiores soltos
(*I Love You More Than You'll Ever Know*: 23 compassos com a menor, 2 com a maior
aos 7:06, 1 com as duas). **Isso não separa o V menor do `V7(#9)`:** a terça
menor é o próprio `#9`, e a maior não precisa soar junto. A leitura anterior,
de que o `Gm` era o que se tocava porque as duas quase nunca soam juntas, estava
errada.

O motor trata a *blue note* só onde o campo espera maior. Em tom menor o campo
espera o V menor, então o V de um blues menor ainda sai `Gm`. Falta reconhecer
que a música é um blues (não medido). O motor também não tem a qualidade `7(#9)`.

## O que o dono corrigiu, e *Still Got the Blues*

Dono: o V menor no blues não é necessariamente erro; *"se o acorde soa menor mesmo
sem o solo, então é menor"*, e no choque decide-se qual lado é arranjo, solo ou
riff. A "falha aberta" do blues menor registrada acima não se sustenta como regra.

Instrumento por instrumento (tom lido `Am`, sequência igual à publicada em
[Hooktheory](https://www.hooktheory.com/theorytab/view/gary-moore/still-got-the-blues)):
o teclado e as cordas tocam sol sustenido em 6 das 8 cadências para o `Am` e sol
natural nas 5 voltas `Am → V → Am`; aos 2:41 e 3:00 a guitarra toca sol natural
sobre o sol sustenido (*blue note*). O `Bm` da cifra era `Bm7(b5)`.

Do palco, o `V# → V → i`. Nos 7 casos do conjunto em tom menor, nenhum tem terça
maior sozinha: 4 as duas, 2 nenhuma, 1 menor.

**Os números desta nota para *Deus da Minha Vida* e os blues foram medidos sem
`manifest.json`** (o motor ouvia a bateria). Do jeito do app: *Deus* 14% fora da
cifra do dono, *Juke* lida em `C`.

## Fontes

- [Open Music Theory: Blues Harmony](https://viva.pressbooks.pub/openmusictheory/chapter/blues-harmony/)
- [Open Music Theory: Blues Melodies and the Blues Scale](https://viva.pressbooks.pub/openmusictheory/chapter/blues-melodies-and-the-blues-scale/)
- [Wikipedia: Blue note](https://en.wikipedia.org/wiki/Blue_note)

## Limites

Sem verdade de terreno compasso a compasso: a régua são as notas que o motor lê,
salvo a cifra que o dono forneceu e os tons que confirmou. As regras foram
escolhidas nas mesmas músicas em que foram medidas. Nada ouvido no celular.
