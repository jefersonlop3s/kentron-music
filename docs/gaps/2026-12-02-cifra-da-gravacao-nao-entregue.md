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

## O que falta para fechar

1. **Precisão:** um conjunto de validação com gravações de referência (tom, acordes por compasso) e erro medido — hoje o motor não tem esse corpus.
2. **Cifra tocável:** barras por compasso, repetição de seção e, quando houver letra do usuário, alinhamento (F4.1/F4.2 já existem no motor; falta a tela aceitar e o critério de saída da F4).
3. **Cifra no Estudo:** a tela do Estudo deve mostrar a cifra da obra junto do transporte — é o pedido literal do dono (*"se o player só tocasse a música com a cifra renderizada, já era de grande valia"*).
4. **Fonte da verdade:** decidir se a cifra gerada é **proposta** (o usuário revisa/edita) ou **resultado** — enquanto for proposta, a tela precisa dizer isso.

## Evidência de teste (o que está provado e o que não)

- **Provado:** `mir_engine` monta o ChordPro (2 testes); `kentron_ffi` grava na obra sem perder a versão (1 teste); o import chama a geração e a falha dela **não** derruba a gravação salva (2 testes de tela); título normalizado (6 testes).
- **Não provado:** que a cifra gerada represente a música (nenhuma comparação com referência humana foi feita) e que ela apareça no Estudo.
