# GAP: a cifra da gravação não é entregue (geração, precisão e exibição)

**Data:** 2026-12-02
**Origem:** Uso real do dono: *"CADÊ a cifra? Não renderiza, não mostra, não tenho acesso"* e *"parece que está errada muita coisa quanto à tonalidade e acordes"*
**Severidade:** **Alta** — é o que daria valor ao modo Estudo mesmo sem stems
**Status:** **aberto** — a geração foi entregue; o resultado ainda **não é aceito**

---

## Correção de 2026-12-02 (a tela mostrava letra, não cifra)

O botão **Ver cifra com grade** chamava `cifra_com_barras`, que escreve **só a
letra com as barras** — **nenhum acorde**. Medido no uso real: a saída saía
`{title} {key} {tempo}` + a letra, sem `[acorde]` e sem `|` (a grade também não
era confiável). **Corrigido:** a ponte passou a usar `sheet::montar` +
`chordpro::write` — o acorde vem **na sílaba medida** (ex.: `[Ebsus4]`), com as
seções. Verificado com a gravação real: a saída agora tem acordes. As **barras**
(`|`) continuam fora quando a grade não é confiável — decisão do motor, não da
tela. O que segue aberto aqui é a **precisão** de tom/acordes e a **cifra no
Estudo**.

## Entregue em 2026-12-02 (segunda rodada): a cifra é **desenhada** e está no Estudo

- O botão **Ver cifra com grade** agora emite **acordes** (usa `sheet::montar`), e a
  tela **desenha** o ChordPro (acorde na sílaba, seção nomeada) em vez de despejar
  o texto cru. O componente é o mesmo do leitor (`CifraRenderizada`).
- **O Estudo mostra a cifra** embaixo do transporte — o pedido literal do dono
  (*"quando eu vou para o modo estudo, o esperado era ter a cifra ali"*). A
  biblioteca e a importação passam `SongDetail` da obra ao abrir o Estudo.
- O título da cifra gerada deixou de ser `obra`: usa o título da obra salva.

**Segue aberto:** a **precisão** de tom/acordes (o motor escreve acorde em cada
sílaba, e a densidade é dele), as **barras** quando a grade não é confiável, e a
conferência do dono sobre a cifra tocável.

## O que existe hoje (2026-12-02)

- `mir_engine::sheet::cifra_de_acordes` monta o **ChordPro** a partir do relatório (título, `{key}`, `{tempo}`, `{time}`, seções com acordes; sem repetir vizinho).
- `salvar_cifra_da_analise` grava essa cifra na obra **preservando a versão** (a gravação vinculada continua), e o import a chama ao salvar a gravação. A biblioteca tem **Gerar cifra da gravação** para obras antigas (lê a análise pelo hash).
- O leitor (`SongReaderPage`) desenha o ChordPro que existir; a obra importada deixa de abrir vazia.
- **A lista de 24 chips** que a tela de importação mostrava **saiu**: não era a cifra e poluía.

## O que o dono vê (e por que o GAP está aberto)

1. **Não é a cifra musical** — é uma sequência de acordes por seção. Sem letra, sem barras, sem alinhamento; não dá para tocar lendo.
2. **A precisão de tom/acordes é do motor e não foi validada** contra referência: a tela mostra o que ele leu, inclusive quando erra (ex.: tonalidade "A" com acordes que não fecham).
3. **Não aparece no Estudo** — o leitor e o player são telas diferentes; o dono quer **tocar e ler juntos**.
4. O caminho de importação mostra "Seções 13" e uma cifra salva, mas a conferência de que o arquivo salvo é o que aparece na biblioteca **não foi feita na tela pelo dono** (só por teste).

## A régua do músico: acorde na cabeça do tempo (contrato do dono, 2026-12-02)

O dono explicou com um exemplo o que é uma cifra útil:

```
Compasso 1: | C - Am7 |          (dois acordes: tempos 1 e 3)
Compasso 2: | G |                (um acorde)
Compasso 3: | F |                (um acorde)
Compasso 4: | F G F/A G/C |      (quatro acordes: um por tempo)
```

> *"Se o motor cospe um monte de acorde que não estão na cabeça dos tempos, para
> um músico isso é inútil, perca de tempo, e mais atrapalha que ajuda."*

**A regra:** com a **grade confiável**, o acorde publicado é o que **está soando
na cabeça de cada batida** — não cada troca que o detector viu. Batidas com o
mesmo acorde são fundidas (`| C - Am7 |`, `| G |`). Sem grade, nada é quantizado:
o app não inventa batida que não mediu.

**Entregue (2026-12-02):** `sheet::acordes_na_grade` — pura, testada (um acorde
por troca na batida; o acorde da batida é o que soa, não o último detectado) — e
`montar` passa a usá-la **quando `Compasso::grade_confiavel()`**. No acervo do
dono, a gravação analisada está justamente com a grade **não confiável** ("o motor
não decidiu"), então a cifra dela **ainda sai densa**: é o GAP do compasso que
trava. **A régua só vale quando o compasso é indicável** — os dois GAPs são um.

## A tonalidade precisa ser gabaritada em ciclos de 5ª (contrato do dono)

> *"Toda extração de acordes precisa ser gabaritada em ciclos de 5ª para definir a
> tonalidade, não é só chutar… o maior vence a tonalidade."*

Hoje a tonalidade vem de Krumhansl–Schmuckler sobre **24 candidatos** (12 maiores,
12 menores) e o motor publica a correlação/margem. O que falta: **dispor os
candidatos no ciclo de 5ª**, medir a aderência nesse eixo e, em empate (margem
baixa), **ficar com o maior** — e validar contra um conjunto rotulado por versão,
porque trocar a régua sem referência é o mesmo erro de sempre. **Aberto.**

## O caminho da precisão (análise de 2026-12-02)

O dono trouxe uma proposta de pipeline (stems → chroma por batida → Viterbi com prior de
estilo → relatório de incertezas). A análise está em
[insight](../insights/2026-12-02-analise-do-pipeline-harmonico-por-estilo.md): **adotar**
chroma por batida + Viterbi + posteriores + prior do baixo + relatório de incertezas (R01/R02/R05/
R09 por batida; R07/R08/R10 globais) e **3 presets** com base pública; **recusar** o Python como
produto, os 22 presets sem anotação e a concordância sintética. **Pré-requisito:** o conjunto de
validação anotado (root/majmin). Sem ele, preset é opinião. **Nomenclatura
dependente da tonalidade:** o gabarito do dono mostrou que `Bsus4` × `Em9/B` ×
`Esus2/B` (e `Gmaj7` × `G`) é decisão de **tom**, não de template —
[ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md) (proposta).

## O que falta para fechar

1. **Precisão:** um conjunto de validação com gravações de referência (tom, acordes por compasso) e erro medido — hoje o motor não tem esse corpus.
2. **Cifra tocável:** barras por compasso, repetição de seção e, quando houver letra do usuário, alinhamento (F4.1/F4.2 já existem no motor; falta a tela aceitar e o critério de saída da F4).
3. **Cifra no Estudo:** a tela do Estudo deve mostrar a cifra da obra junto do transporte — é o pedido literal do dono (*"se o player só tocasse a música com a cifra renderizada, já era de grande valia"*).
4. **Fonte da verdade:** decidir se a cifra gerada é **proposta** (o usuário revisa/edita) ou **resultado** — enquanto for proposta, a tela precisa dizer isso.

## Evidência de teste (o que está provado e o que não)

- **Provado:** `mir_engine` monta o ChordPro (2 testes); `kentron_ffi` grava na obra sem perder a versão (1 teste); o import chama a geração e a falha dela **não** derruba a gravação salva (2 testes de tela); título normalizado (6 testes).
- **Não provado:** que a cifra gerada represente a música (nenhuma comparação com referência humana foi feita) e que ela apareça no Estudo.
