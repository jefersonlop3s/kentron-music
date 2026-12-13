# Resíduo de ataque: piano × nylon × aço (2026-12-13)

**Status:** medição registrada. Responde à pergunta de pesquisa **Q9/Q10** ("o
ataque/resíduo separa as classes?") com o material existente, sem novas
gravações. Não altera o modelo nem o motor; o bloco de resíduo é **candidato**
ao próximo descritor.

**Hipótese do dono:** o ruído residual — traste, palheta, dedo, unha no violão;
martelo, madeira e mecanismo no piano — separa o que o timbre confunde,
independentemente de quem toca.

## Método

- **87 arquivos**: 23 piano (17 covers de piano acústico real, de players/pianos
  diferentes; 3 antigos; 3 capturas), 14 nylon, 41 aço, 9 elétrica limpa.
- Por nota: **50 ms antes do onset** (dedo/unha/traste), **30 ms de ataque**,
  **HPSS** (percussivo × harmônico), **resíduo harmônico** (parciais 1–10
  removidos), **inarmonicidade** dos parciais 2–6 e **cauda** do percussivo
  (150–300 ms ÷ 0–50 ms). Mediana por arquivo.
- AUC por arquivo; o C4/C5 com as amostras do [insight do C5](2026-12-13-c5-piano-aco-nylon.md);
  a consistência do piano nos 17 covers.
- Faltam no lote: os 5 elétricos novos e a Ilona (fora do recorte); o C6 do
  violão não existe; o rótulo de **gesto** (palheta/dedo/unha) não existe.

## A ordem do resíduo

| feature | piano | elétrica limpa | nylon | aço |
|---|---|---|---|---|
| flatness do ataque (30 ms) | **0,00125** | 0,00188 | 0,00201 | **0,00398** |
| percussivo >4 kHz (`perc_hi`) | **0,0265** | 0,0443 | 0,0867 | **0,1432** |
| resíduo harmônico >4 kHz (`res_hi`) | **0,0108** | 0,0184 | 0,0429 | **0,0863** |
| ruído antes do onset (`pre_hi`) | **0,0317** | 0,0676 | 0,0466 | 0,0641 |
| inarmonicidade (cents, 2–6) | 30,2 | 27,5 | 35,3 | 34,7 |
| cauda percussiva | 1,60 | 0,91 | 2,01 | 2,13 |

A ordem é **piano < elétrica limpa < nylon < aço** no ruído de ataque e no
resíduo de alta frequência. O piano é o mais tonal; o aço, o mais “sujo”; a
elétrica limpa fica abaixo do nylon (o captador entrega menos corpo/traste que o
microfone).

## A separação (AUC, arquivo)

| par | flatness do ataque | `perc_hi` | `res_hi` | inarmonicidade |
|---|---|---|---|---|
| piano × aço | **0,984** | **0,977** | **0,977** | 0,679 |
| piano × nylon | 0,848 | **0,935** | **0,941** | 0,741 |
| nylon × aço | **0,753** | **0,732** | **0,711** | **0,459** |
| nylon × elétrica | 0,635 | **1,000** | 0,802 | 0,857 |

**O resíduo separa o piano do violão quase perfeitamente** (AUC 0,93–0,98) e o
nylon do aço com AUC 0,71–0,75. A **inarmonicidade não separa nylon × aço**
(0,459): o discriminante é o **ruído/tilt**, não o esticamento dos parciais.

## O C4/C5: lacuna de feature, não de dado

| C4 | flatness do ataque | o que o modelo de 4 classes disse |
|---|---|---|
| piano mic | **0,0019** | **nylon 0,603** |
| piano digital | 0,0012 | nylon 0,536 |
| aço CSF-TA | **0,0138** | **nylon 0,648** |
| aço do dono | 0,0064 | aço 0,348 |
| nylon transacoustic | 0,0015 | nylon 0,662 |

O piano e o aço CSF-TA, que o modelo chama de **nylon 0,60/0,65**, têm **7×** de
diferença na flatness do ataque e uma ordem de grandeza no resíduo de alta
frequência (piano 0,026 × aço 0,143 na mediana por arquivo). A informação está
no áudio; as 50 features atuais diluem o ataque na janela de 0,6 s. No C5 o
mesmo: piano 0,0019–0,0020 × aço 0,0069–0,0138, e o modelo empata.

## O piano: assinatura × jogador

| grupo | flatness do ataque | `perc_hi` | inarmonicidade |
|---|---|---|---|
| 17 covers (players diferentes) | **0,00109** | **0,0217** | 32,2 |
| 6 capturas/antigos | 0,00152 | 0,0427 | 13,5 |
| CV entre os 23 | 0,41 | 0,80 | 0,42 |

O **ataque tonal** do piano é consistente entre os 17 players (0,0011 × 0,0015)
e o resíduo de alta frequência é baixo nos dois grupos (0,022 × 0,043). A
**inarmonicidade** varia mais (32,2 × 13,5): é do piano/região, não uma
assinatura estável do instrumento. A “assinatura independente de quem toca”
existe — mas é o **ataque tonal + baixo resíduo metálico**, não a inarmonicidade.

## A técnica do violão

- O **aço** tem mais `perc_hi`/`res_hi`/`pre_hi` que o nylon — consistente com
  **traste, palheta e unha** excitando corpo e metal. O nylon é mais macio; a
  elétrica limpa é a mais “seca” (captador).
- O **ruído antes do onset** do aço (0,064) e do nylon (0,047) é maior que o do
  piano (0,032): é o **arrastar de dedo/unha/traste** antes da nota. Mensurável,
  mas **sem rótulo de gesto** no corpus atual.
- A **elétrica limpa** separa do nylon por `perc_hi` com AUC 1,000 nesta amostra.
- **Limite:** o efeito **causal** da técnica (palheta × dedo × unha × posição)
  só fecha com as 36 tomadas controladas ou um lote rotulado por gesto.

## O que a medição decide

1. **A hipótese tem lastro:** o resíduo de ataque separa piano × violão
   (0,93–0,98) e nylon × aço (0,71–0,75); a ordem piano < elétrica < nylon < aço
   é estável.
2. **A inarmonicidade não é o separador** nylon × aço (0,459).
3. **O piano tem assinatura de ataque consistente entre players** (0,0011 nos
   17 covers); a inarmonicidade varia por piano/região.
4. **O C4/C5 é lacuna de feature:** o ataque/resíduo separaria o piano do aço no
   C4, mas as 50 features diluem a janela.
5. **A técnica** aparece no ruído, mas o corpus não tem rótulo de gesto.

## Próximo (sem gravar)

- Adicionar ao descritor o bloco de **resíduo/ataque** (flatness 30 ms,
  `perc_hi`, `res_hi`, `pre_hi`, cauda, inarmonicidade) e **retreinar**; medir
  C4/C5 e a confusão pública.
- O teste da **técnica** (palheta/dedo/unha/traste) fica para as 36 tomadas ou um
  lote rotulado por gesto.
- A consistência do piano pode ser aprofundada nos 22 arquivos (por piano e por
  registro), sem gravar.

## Referências

- [C5: piano × aço × nylon](2026-12-13-c5-piano-aco-nylon.md)
- [Model card — piano primeiro](2026-12-13-model-card-piano.md)
- [Model card — 4 classes](2026-12-12-model-card-identidade.md)
- [ADR-0019](../adr/0019-identidade-de-instrumento.md)
