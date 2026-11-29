# Insight — Como os serviços de transcrição de letra fazem (Lynote, Musely)

**Data:** 2026-11-27 · **Autoria:** sessão de engenharia · **Escopo:** leitura das páginas públicas de dois serviços que transcrevem letra de música; **não testamos as ferramentas** · **Questão:** o que eles usam, o que prometem, e o que disso muda a nossa medição.

## Evidências e hipóteses

**Fontes:** `lynote.ai/pt/ai-music-transcription` e `musely.ai/pt/tools/song-lyrics-transcriber` (ambas consultadas em 2026-11-27). São **páginas de marketing** — o que está abaixo é o que elas **afirmam**, não o que verificamos.

### Lynote

- Produto de "transcrição por IA" **genérico** (transcrição de YouTube, notas, resumo) com uma página para música. Entrada: arquivo, **link do YouTube** ou URL.
- Afirma **"precisão de 99,9%"**, 130+ idiomas, lote, tradução embutida, "privado e seguro".
- **Não nomeia modelo, método, nem separação de voz.** Nenhum detalhe técnico.
- O FAQ admite o que importa: *"instrumentação de fundo intensa, ruídos complexos ou baixa qualidade de gravação podem afetar os resultados"* e recomenda *"faixas vocais nítidas"*.

### Musely

- É o mais concreto: motor **Seed-ASR 2.0** (modelo de ASR real), **"97,3% de precisão em 51 idiomas"**, **10 minutos de duração máxima**.
- **Truque declarado: `dica de gênero`** (8 presets — Pop, Rock, Hip-Hop, R&B, Funk, Clássico, Eletrônico, Folk) "para otimizar como lida com entrega vocal, quebras de linha e ad-libs". Ou seja: **condicionamento do ASR**, não separação de fonte.
- Saídas: 4 presets — letra padrão, **karaokê com marcadores de tempo**, **Caderno do Compositor com sugestões de acordes + esquema de rima**, multilíngue com romanização. Estrutura detectada automaticamente (`[Verso 1]`, `[Refrão]`, `[Ponte]`). Toggle de backing vocals. Exporta Markdown/texto.
- **Também não menciona separação de voz.**

## Alternativas e crítica

| Eixo | Eles | Nós (medido) |
|---|---|---|
| Nunca separa a voz | afirmam precisão alta com "vocais claros" | **separamos** (Demucs) e medimos o ganho: 0,995 → 0,151 no pior caso |
| `dica de gênero` | 8 presets, sem número por gênero | nosso equivalente é o **`--prompt` de léxico**; medido: ajuda 8/13 dos casos ruins e **atrapalha** os bons |
| Karaokê com marcadores de tempo | linha (provável) | **alinhamento forçado sílaba a sílaba** (ADR-0012) — mais fino |
| Sugestões de acordes | "sugestões", sem precisão | medido: **raiz 93,4%**, rótulo exato 29,2% |
| Detecção de estrutura | verso/refrão automático | mecanismo `{bloco}`/`{canta}` + expansão de repetição (PENDING) |
| Precisão anunciada | 97,3%–99,9% | **1,136 de WER no mix**; 0,957 com voz+léxico — **números piores e verificáveis** |

**Leitura:** os dois são **ASR + formatação por LLM**, com pipeline **não divulgado**. A diferença entre os 97,3% deles e o nosso 0,957 é, com alta probabilidade, **o material medido**: eles medem (ou anunciam) voz limpa; nós medimos um repertório de hinos com instrumentação densa contra a letra do dono. O FAQ do Lynote confirma o pressuposto ("faixas vocais nítidas") e o do Musely tem teto de 10 min.

**Crítica que se aplica a nós também:** nenhum dos dois publica erro por música nem declara o conjunto de teste — e nós só temos 17 músicas (11% do repertório), num único gênero. Nossa vantagem não é o número: é **publicar o número**.

## Encaminhamento

- **Decisão do dono (2026-11-27), registrada:** recurso **experimental**, *"melhor erro que silêncio"*, **sem garantia de sucesso** e **sujeito a revisão** — ver §7.6 do [termo de uso](../legal/termo-de-uso.md) e a [nota técnica](../runbooks/transcricao-de-letra-experimental.md).
- **O que adotamos:** separar a voz, `-sns` obrigatório, léxico como contexto **condicional**, e o interruptor por sinal da própria saída (§5 da nota técnica).
- **O que não copiamos:** anunciar precisão sem conjunto de teste declarado; o `dica de gênero` só entra se medido contra o léxico.
- **Hipótese a medir:** o proxy (`[música]`/loop) como preditor do interruptor — sem isso o interruptor é hipótese, não recurso.
## Adendo — Medido num arquivo real: o Musely fez 0,023 e nós 0,074 (2026-11-28)

O dono rodou o Musely no arquivo real *Oficina G3 — Incondicional (Clipe Oficial MK Music)* (MP3 local, preset **Letras Padrão**, estrutura automática, **dica de gênero `Rock`**, idioma **pt-BR**, sem instruções adicionais) e trouxe a saída em Markdown mais a letra do `letras.mus.br` como verdade. Comparamos os dois **com o mesmo instrumento** (WER com sub/ins/del, normalização própria):

| braço, no MESMO MP3 | WER | acerto | sub | ins | del | palavras emitidas |
|---|---|---|---|---|---|---|
| nosso `medium` no mix | 1,000 | 0% | 175 | 0 | 0 | **12** (colapso) |
| nosso `turbo` no mix | 0,280 | 72,0% | 16 | 9 | 24 | 147 |
| nosso `turbo` + `-mc 0` | 0,086 | 91,4% | 8 | **0** | 7 | 167 |
| nosso `turbo` + instrução (`--carry-initial-prompt`) | 0,091 | 90,9% | 6 | **0** | 10 | 167 |
| **nosso `turbo` na voz + instrução** | **0,074** | **92,6%** | 2 | **0** | 11 | 163 |
| **Musely (Seed-ASR 2.0 + formatação)** | **0,023** | **97,7%** | **0** | **0** | 4 | 171 |

**O que isto afirma:** estamos a **~3× do WER deles** (92,6% contra 97,7% de acerto) **sem a etapa de correção por LLM** — e o que falta é exatamente disso:

- **Os erros deles são só omissão de palavras átonas** ("a" ×3, "um" ×1) e **nunca palavra inexistente** (0 substituições).
- **Os nossos erros residuais são de outro tipo:** palavras **reais mas trocadas** (*trazer* → `transir`; *me entreguei por ti* → `peguei forte`), uma linha derrubada e átonas omitidas — **a classe que um LLM de correção conserta** (é o que o Estágio 2 mede agora).
- E no mix puro aparece **invenção** (`de amor quanto tempo mais qual a prova maior`) — o laço, que **desaparece** com `-mc 0`/instrução neste áudio (ins = 0).

**Confundidores nomeados (não sei provar nem descartar sem a API deles):** (1) a canção é um **estúdio de 1998, famosa** — o padrão "0 substituições, 0 invenções, só átonas omitidas" é consistente com um LLM alinhando à **letra canônica que ele pode conhecer**, e não com decodificação acústica pura; (2) o número de marketing deles (**97,3%**) coincide com o que fizeram aqui (97,7%) — ou seja, vale para **este tipo de áudio** (limpo, famoso), não para gravação ao vivo de hino; (3) **a estrutura que eles rotulam é plausível e não verificada**: no resultado, o bloco marcado `[Pre-Chorus]` é o **refrão**, e o `[Chorus]` **fundiu** dois versos — o nosso motor deriva estrutura de **repetição medida e alinhamento**, não de adivinhação.

**O que isto muda no plano:** as alavancas que **pioraram** o repertório ao vivo (`--prompt`/instrução, que inflou palavras) **melhoram muito** este áudio de estúdio (0,280 → 0,086; ins 9 → 0) — o sinal é **dependente do áudio**, e de novo aponta para a escolha por medição (o proxy de confiança `p` e a **verbosidade** contra o esperado). E a etapa que falta para fechar a distância é **a correção por LLM** — que é o Estágio 2, em curso.

## Adendo — a NOSSA entrega medida contra o Musely, com a MÉTRICA nova (2026-11-29)

Mesmo arquivo (*Incondicional*), mesma verdade (`letras.mus.br`), e agora com **a métrica do motor** (`mir --aderencia`, já com **F1** = repetição como ocorrência e **F2** = fonte declarada) — quatro braços nossos no mesmo material:

| braço | fonte | instrução | **cobertura da letra** | fora da letra | linhas derrubadas | repetições |
|---|---|---|---|---|---|---|
| nosso (A) | **MIX** | não | 77,7% | 8 (5,3%) | **8 de 36** | **2 (7 palavras)** ⚠ |
| nosso (B) | voz | não | 78,9% | 7 | 7 de 36 | 1 |
| **nosso (C)** | **VOZ** | **sim** | **95,4%** | **0** | **0 de 36** | **0** |
| **Musely** | não declarada | formatação por LLM | **97,7%** | — | — | — |

**Três leituras, e a terceira é a que muda o plano:**

1. **Estamos a 2,3 pontos do Musely — sem nenhum LLM** (95,4% × 97,7%), com **zero sobra**, **zero derrubada** e **zero aviso**. O que falta são as **átonas omitidas**, que são também a classe que **eles** omitem (0 substituições nos dois).
2. **A instrução é a alavanca do ASR neste áudio** (78,9% → 95,4%, **+16,5 pontos**), não a fonte — coerente com o que esta frente já tinha medido: o sinal é **dependente do áudio**.
3. **E o que separa a leitura LIMPA da AMBÍGUA é a fonte:** na **voz**, **0** linhas derrubadas e **0** repetições; no **mix**, **8 derrubadas** e **2 repetições** — que **podem ser do contra-canto instrumental** (música, não palavra). São **7 palavras ambíguas** que, na fonte certa, **não existem**. ⇒ **É isto que declara a ATRIBUIÇÃO AUTOMÁTICA DA FONTE**: sem ela, o relatório não sabe se aquela repetição é **letra** ou **guitarra**, e a regra do F2 fica dependendo de o usuário digitar `--fonte voz`.

**Critério proposto para a atribuição automática (a medir, não afirmar):** o **stem vocal não tem a banda grave da bateria e do baixo** — a energia em **40–250 Hz** (a mesma faixa que o motor já usa para o baixo) separa “mix” de “voz”. Se ela separar com folga nos arquivos reais, a atribuição deixa de ser digitada; se não separar, o motor **abstém** e pergunta — como já faz com a inversão do baixo e o compasso.


## POC medida no mesmo arquivo — e a resposta à pergunta "passamos os 97%?"

Composto o que a rodada aprendeu (`-tp 0,4` · stem vocal · instrução com `--carry-initial-prompt` · votação entre temperaturas · fusão mix×voz por confiança · correção por LLM), no **mesmo arquivo** do Musely e na **mesma verdade**:

| braço (4:17, mesma verdade) | WER | sub | ins | del | acerto |
|---|---|---|---|---|---|
| **voz + instrução + `-tp 0,4`** | **0,051** | 2 | 0 | **7** | **94,9%** |
| voz + `-tp 0,4` (sem instrução) | 0,200 | 12 | 0 | 23 | 80,0% |
| mix + `-tp 0,4` | 0,240 | 23 | 0 | 19 | 76,0% |
| fusão (mix, voz) por confiança | 0,240 | 23 | 0 | 19 | 76,0% |
| votação das 4 temperaturas | 0,074 | 2 | 0 | 11 | 92,6% |
| melhor candidato + correção por LLM | 0,074 | 2 | 0 | 11 | 92,6% |
| **voz + A LETRA DO USUÁRIO como prompt** | **0,909** | 32 | 37 | 90 | **9,1%** ⚠️ |
| **Musely** | **0,023** | **0** | **0** | 4 | **97,7%** |

**Três respostas, e a terceira é a mais importante:**

1. **Não passamos: 94,9% × 97,7%** — mas **a distância caiu pela metade** (era 92,6% com a mesma pilha antes da POC) **e o erro que sobra é OMISSÃO**: 7 palavras faltando e 2 trocadas, **zero invenção**. A pergunta agora é *"por que faltam 7 palavras?"*, não *"por que ele inventa?"*.
2. **A instrução vale muito neste áudio** (0,200 → **0,051** na voz) — o oposto do que ela fez no repertório ao vivo (onde inflou palavras). **Depende do áudio**, de novo.
3. ⚠️ **Dar a letra inteira como `--prompt` é CATASTRÓFICO: 9,1% de acerto** (32 trocas, 37 invenções, 90 omissões). O modelo **continua o prompt** em vez de transcrever. **Isto confirma o desenho do ADR-0012 com uma catástrofe medida: a letra serve para ALINHAR, nunca para PROMPT.** O "teto" que eu imaginava como vantagem do produto não existe por essa via — e era bom ter testado antes de construir.

**O que a POC não fechou, e por quê:** a votação e a correção por LLM deram 0,074 (pior que o braço isolado 0,051) — a votação **ancorou na temperatura errada** porque escolhi a âncora por `p`, e **`p` não é comparável entre configurações** (já medido). Coerente com o que sabíamos; o caminho para as 7 omissões segue aberto.

**E a resposta depende do material:** no *deles* (estúdio, canção famosa) estamos a **2,8 pontos**; no *nosso* (ao vivo, 17 músicas, métrica honesta) o acerto sobre a letra é **44,5% de média e 51,5% de mediana** — **97% não está à vista ali**, e o que explica a diferença é **o material**, não só o motor. A favor deles: canção famosa + LLM de formatação (pode alinhar à letra canônica); **nós chegamos a 94,9% sem conhecer a música**.

