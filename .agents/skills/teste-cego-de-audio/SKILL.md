---
name: teste-cego-de-audio
description: Como decidir qualidade de áudio (separador, "só voz", modelo, codec) sem que a métrica de texto ou o nome do modelo decida — A/B cego com nível equalizado, rótulos sorteados, mapa no servidor, o dono como ouvinte, o mix como controle e o registro do que a métrica não vê. Carregar sempre que a decisão envolver ouvir (separação de voz, timbre, naturalidade) e antes de escolher um modelo por WER/SDR.
---

# Teste cego de áudio — a métrica de texto não ouve

Caso de origem (2026-12-08): o WER dizia **SCNet 0,138** (o “melhor custo”,
12,9 MB/4,7 s), o MIMO 0,116, o Mel 0,117. O teste cego com o dono deu
**Mel 1,33 · MIMO 1,67 · ft 3,67 · mix 4,00 · SCNet 4,33** — o SCNet **último**,
e o dono preferiu o **mix** ao isolado distorcido em duas das três faixas. O nome
do modelo e o número de texto não previam a escuta.

## Quando usar

- Escolher o separador/modelo de “só voz”, timbre, codec ou qualquer entrega
  **para ouvir**.
- Decidir entre dois modelos que o WER/SDR empata.
- Validar se um artefato de separação (ruído metálico, vazamento) é aceitável.

## O protocolo (o que funcionou)

1. **Mesmo trecho, mesmo comprimento**: 3 faixas **diversas** (pt/inglês,
   densa/limpa, aguda/grave), 30 s, os mesmos segundos.
2. **Nível equalizado**: `loudnorm=I=-18:TP=-1.5` (ou RMS equivalente) em todas as
   candidatas. Sem isso, a mais alta ganha — e o ruído parece “melhor”.
3. **Rótulos sorteados por faixa**: A–E por faixa, sorteio diferente em cada uma;
   o mapa **A–E → modelo** fica no **servidor**, fora da página. O ouvinte não
   pode ver o nome do modelo.
4. **O dono (o alvo) é o ouvinte**: preferência do usuário é o critério do
   produto; SDR/WER são proxies. 1 ouvinte (o dono) é válido para **decidir**;
   não é amostra para **generalizar** — registre “1 ouvinte, 3 trechos”.
5. **O mix como controle**: uma das cinco é o áudio original. Serve para medir
   o ganho real da separação e para o caso “prefiro o instrumental de fundo a um
   ruído distorcido”.
6. **Sem instrução que revele**: não diga “uma é o mix”, “a melhor é a Mel”;
   a instrução é só “voz isolada, 1 melhor a 5 pior”.
7. **Ordene à cega e revele depois**: rank 1–5 por faixa; o servidor guarda o
   resultado; o assistente lê e revela o mapa.
8. **Registre o motivo do voto**: o dono disse “em alguns casos, é preferível o
   instrumental de fundo a um ruído distorcido” — é o que explica o SCNet último
   e o mix acima dele. A frase é o dado que o número não dá.

## As seis dimensões do MusicJudge (adotadas em 2026-12-18)

**Todo teste cego novo** registra, além do ranking (1 melhor … N pior), uma
nota por dimensão — escala **1,0–5,0, passo 0,5** — com uma **razão curta** por
dimensão (o *porquê* é o dado que o número não dá):

| dimensão | o que avalia |
|---|---|
| **Letra** | coerência narrativa, rima, expressividade, cantabilidade |
| **Melodia** | contorno, fluxo rítmico, progressão estrutural, memorabilidade |
| **Arranjo** | orquestração, camadas de textura, transições de seção, suporte à melodia/voz |
| **Canto** | execução vocal, afinação, dicção, expressividade |
| **Mixagem** | equilíbrio voz/instrumento, dinâmica, clareza espectral, limpeza |
| **Geral** | harmonia entre os elementos, consistência estilística, impacto emocional |

Em **instrumental**, Letra e Canto saem (ficam Melodia, Arranjo, Mixagem,
Geral). A fonte é o **MusicJudge** (arXiv 2612.11348; texto em
`docs/insights/2026-12-08-papers/2612.11348.md`): só as dimensões foram
adotadas — sem código, pesos ou dados do benchmark. A escolha entre candidatas
continua pelo **ranking cego e equalizado** do protocolo acima; as dimensões não
revelam qual é o mix nem substituem o mapa no servidor. Ficha pronta em
[`docs/runbooks/2026-12-18-ficha-teste-cego-musicjudge.md`](../../../docs/runbooks/2026-12-18-ficha-teste-cego-musicjudge.md).

## Regras de leitura

- **WER/SDR não medem artefato**: um modelo pode transcrever melhor e soar pior.
  Nunca escolha para **ouvir** por WER.
- **Agregado esconde a faixa**: o Mel 1,33 e o MIMO 1,67 são próximos; o SCNet
  4,33 é o sinal claro. Um modelo pode ganhar numa faixa e perder em outra
  (o MIMO ganhou a 12; o Mel, a 15/11).
- **Distorção vence o “isolamento”**: se o isolado vira ruído, o original é
  melhor — a UI precisa oferecer **“original”** ao lado de “isolado”.
- **Equalize antes de comparar**; o volume é a variável mais fácil de confundir
  com qualidade.
- **1 ouvinte = preferência; não é população**. Para o catálogo, o dono é o
  critério; para o público, precisa de mais ouvintes.

## O que a sessão decidiu (exemplo real)

- **SCNet**: fora do default de “só voz” (preview barato **com aviso**; gate).
- **Mel/MIMO**: qualidade **desktop** (Mel 1º, MIMO 2º; 712 MB × 68 MB).
- **htdemucs_ft**: o mid (já no app, 3,67).
- **R1**: **mix + ft**; o “só voz” de qualidade é pós-R1/desktop.
- **UI**: “original” ao lado de “isolado”.
