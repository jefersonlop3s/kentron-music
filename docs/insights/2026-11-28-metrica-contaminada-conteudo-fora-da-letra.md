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
| ***Marca da Promessa*** | 74 s | **`i m going to be like`** → **trecho em INGLÊS: a letra fornecida está incompleta** |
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
4. **E o aviso ao usuário vira recurso:** quando o motor vê muito conteúdo fora da letra, ele pode dizer *"a letra fornecida parece incompleta nesta gravação"* — é o caso da *Marca da Promessa* (inglês).
