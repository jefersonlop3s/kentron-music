# Insight — A métrica estava contaminada: conteúdo fora da letra (fala, improviso, repetição, outro idioma)

**Data:** 2026-11-28 · **Autoria:** dono (observação) + sessão de engenharia (medição) · **Escopo:** 17 músicas, decodificação `-tp 0,4`, verdade = a letra do dono · **Observação do dono:** *"muitas delas, principalmente as gravações ao vivo, possuem muita fala do cantor com o público, e isso não se alinha com o material musical — é algo fora da letra."*

## A observação está certa — e o número é grande

Descontando do **WER** a parte que **não é letra**, o placar das 17 muda de figura:

| métrica (tp 0,4, 17 músicas) | média | mediana |
|---|---|---|
| **WER cheio** (com inserções — o que reportávamos) | **0,796** | 0,702 |
| **erro SÓ sobre a letra** | **0,555** | **0,485** |
| inserção | **17%** de tudo o que o ASR emite | — |

**E o efeito por música é brutal nas duas piores:**

| música | WER cheio | erro só sobre a letra | inserções |
|---|---|---|---|
| *Desde os confins* | **1,896** | **0,042** | 89 palavras (**65%** do emitido) |
| *Alto Preço* | 1,381 | **0,289** | 106 palavras (60%) |
| *O Verbo* | 1,000 | 0,767 | 17 |
| *Maior é Jesus* | 1,166 | 1,149 | 5 |
| *Raridade* | 1,274 | **1,202** | 28 |

**As duas músicas que tratávamos como piores são, na métrica honesta, duas das melhores** — *Desde os confins* entrega **95,8% das palavras da letra**. O que derrubava o número era **texto a mais** que o ASR emite e a letra não contém.

## O que é esse texto a mais — três naturezas, com evidência

Medindo os **blocos contíguos de 5+ palavras fora do vocabulário da letra** (com os tempos), a amostra é inequívoca:

| música | tempo fora da letra | o que está escrito, de fato |
|---|---|---|
| ***Maior é Jesus*** | **236 s** | `oh oh oh oh oh oh…` → **vocalização: CONTEÚDO MUSICAL** (ritmo + altura), não sobra |
| ***Videira*** | 173 s | `vive, vitorioso…` **repetido** — frase que a letra não lista |
| ***Graças te Damos*** | 85 s | bloco longo fora do vocabulário |
| ***Marca da Promessa*** | 74 s | `i m going to be like` — **CORRIGIDO (2026-11-29): NÃO é inglês.** Ver a correção abaixo |
| ***Eu Te Quero*** | 15 s | **`nós estamos aqui nessa noite para dizer isso`** → **fala com o público** |
| ***Juntos como família*** | 39 s | `nos abençoe…` → **oração/bênção** |

**Total medido: 10,2% das palavras emitidas estão fora do vocabulário da letra**, e **888 s** de áudio somados.

**CORREÇÃO DE FRAMING (dono, 2026-11-28) — e ela é grande:** **"fora da letra" NÃO é "fora da música".** O `oh oh oh` **é feature musical desde que o canto foi inventado** — é **vocalização com ritmo e altura**, e na prática é a **sílaba tônica musical** (melisma, staccato, legato, fermata, ataque, *voicing*, *turnaround*, **ostinato**, **síncope**, **vamp**) — além de técnicas de gravação como o **overdub**. Portanto a natureza (2) desta tabela **não é sobra a descartar: é conteúdo a NOTAR** (entra como **figura e nota** na partitura futura). O que sobra como *descompasso* é só o caso da letra **incompleta/repetição não declarada**. E o `overdub` merece linha própria: é **a mesma voz dobrada** — ou seja, um isolador por assinatura de locutor **não o suprime** (o alvo é o locutor), diferente do caso **congregação** (outra voz), que ele **cobre**. Ver [E-001](../epics/E-001-registro-do-evento-e-alinhamento-metrico.md). As três naturezas: **(1) fala/oração com o público** — o que o dono descreveu; **(2) vocalização e repetição de seções** que a letra lista uma vez — o GAP já documentado do `{canta X}`; **(3) trecho em outro idioma** — prova de que **a letra que temos está incompleta**.

## Distinção que **não** pode ser embaralhada

"Não está no alinhamento" **não** é o mesmo que "não é letra": uma palavra **mal-ouvida** conta como falta *e* sobra ao mesmo tempo. A decomposição por **vocabulário** e por **blocos contíguos com tempo** é a que separa conteúdo real de erro acústico — e é ela que produz as evidências acima.

## Consequências

1. **A métrica do produto deve ser dupla:** *erro sobre a letra* (o que o motor deixou de entregar da letra do dono) **+** *conteúdo fora da letra* (diagnóstico, não erro) — somar os dois num só número pune o motor pela **natureza da gravação**.
2. **O `{canta X}`/detecção de repetição sobe a prioridade máxima:** boa parte do "a mais" é **seção repetida que a letra lista uma vez** — e o mecanismo **já está desenhado** (ADR-0012/PENDING). Agora ele tem alvo medido.
3. **A "linha derrubada" (31%) fica parcialmente explicada:** o alinhamento se estica sobre o conteúdo extra (236 s de `oh oh` em *Maior é Jesus*, cujas **31 linhas derrubadas** saem daí).
4. **E o aviso ao usuário vira recurso:** quando o motor vê muito conteúdo fora da letra, ele pode dizer *"a letra fornecida parece incompleta nesta gravação"* — é o caso da *Marca da Promessa* (que falta uma **seção cantada**; ver a correção abaixo, que desfaz a leitura de "inglês").

## CORREÇÃO (2026-11-29): "o trecho em inglês" **não existe** — e a pergunta do dono achou o diagnóstico

O dono perguntou **em que minuto/segundo** ocorria o inglês da *Marca da Promessa* ("nunca notei"). Medi:

- **O bloco vai de `05:30` a `05:53`** (numa música de 06:14), e o **contexto em volta é português legítimo**: `Ele fará diante dos meus olhos` (05:08–05:25) … `as promessas que ele te fez vão se cumprir porque ele não é homem pra mentir` (06:00+).
- **Decodificando a janela ISOLADA, o texto é português:** `A tua vida é alvo da promessa de Deus / Glória a Deus, Glória a Deus, Glória a Deus, Glória a Deus, Aleluia, Aleluia, Aleluia, Glória a Deus` — **idêntico em `-tp 0` e `-tp 0,4`**; e **forçando `-l en`**, sai `Hallelujah! Hallelujah!…`. **Ali há voz** (RMS da voz **2725**, contra 3578 no trecho de letra e 1132 nos últimos 20 s).
- **Portanto: `I'm going to be like` era descarrilamento do decoder na música inteira.** Modo de falha **novo e nomeado**: **descarrilamento de idioma no fim de gravação ao vivo**. A letra **não tem inglês** (verificado).

**O diagnóstico que a pergunta entregou** (entra em **F1**): **redecodificar a janela isolada** separa **conteúdo** de **descarrilamento** — se o texto isolado **reproduz** o bloco, é conteúdo; se **muda** (como aqui), é artefato de contexto. É barato (uma decodificação) e é o discriminador que o classificador de naturezas não tinha.

**E o que sobra de F2 nesta música é mais forte, não mais fraco:** a letra `Letra - Marca da Promessa, Davi Sacer.md` **não contém** `a tua casa`, `a tua vida`, `promessa de Deus`, `glória a Deus` nem `aleluia` — e a gravação canta `A tua casa é algo da promessa de Deus` (05:00–05:30) e o outro de `Glória a Deus/Aleluia`. **A letra é incompleta para ESTA gravação**; o que falta é **seção cantada**, não outro idioma. O aviso de F2 segue correto — **a evidência foi corrigida**.

**Auditoria das coberturas baixas** (feita na mesma ocasião, porque letra casada errado invalidaria a música): **O Verbo** (24%) — letra **correta**; o áudio abre com **fala longa** ("Vamos exaltar o nome do nosso Rei…") e depois canta *No princípio era o verbo*. **Videira** (22%) — letra **correta**; o áudio canta a mesma linha, **repetida** (a letra lista uma vez). **Maior é Jesus** (13%) — áudio abre com `Oh, oh, oh…`; **letra não verificada** (fica aberto). **Marca da Promessa** (27%) — **letra incompleta** para a gravação. **Nenhuma das quatro é "letra trocada"** — todas são **conteúdo fora da letra**.
