# Alinhamento de linhas: âncora pela estrutura de seções e classe densa no benchmark (2026-12-18)

Item 3 da Pesquisa do motor. O que faltava no registro (linha 632 do PENDING):
uma **classe difícil** de ataques densos que não fosse resolvida só pelas pausas
de 0,5 s do `ataques_densos`, e um **mecanismo que usasse a estrutura de
seções** — `Report.sections` já era calculado e o alinhamento o ignorava.

## 1. A fronteira de seção estava 1 s adiantada

`structure::segment` usa assinaturas por blocos de 1 s `[k, k+1)` e o kernel de
tabuleiro de Foote. O pico `i` marca a troca do bloco `i−1` para o bloco `i`; o
tempo gravado era `i` em vez de `i + 1`. Medido num tom puro com troca de acorde
em **10,0 s**: a primeira fronteira saía em **9,0 s**; com `t = i + 1`, sai em
**10,0 s** (troca em 10,5/11,0 s também cai no bloco certo, ±0,5 s da grade).

No Harmonix Set (26 faixas locais, lote de 2026-12-18), varrer o deslocamento
mostra que **+1,0 s é o vértice**: F fronteiras **0,348 → 0,382** (+0,5 s dava
0,374; +1,5 s caía para 0,363; +2,0 s 0,355; −0,5 s 0,358). BPM, compasso
(16/26 exatos, nível 26/26, ambiguidade 11), batidas (0,32), downbeats (0,14) e
a leitura da `GradeRitmica` (BPM 26/26, compasso 23/26) ficaram iguais.

## 2. A classe densa nova no benchmark: `ataques_densos_em_secao`

`crates/mir_engine/tests/common/mod.rs` ganhou `canto_denso_em_secoes`:

- **4 linhas contínuas**, cada uma com **10 sílabas** (o mesmo número em todas:
  o prior proporcional por sílaba não distingue as durações);
- pausa de **0,05 s** entre sílabas **e** entre linhas (a mesma; não há pausa de
  frase como no `ataques_densos` de 0,5 s), linhas de **6 / 5 / 5 / 5 s**;
- um **acorde de fundo distinto por linha** (C/D/E/F, com amplitudes alternadas
  e ruído determinístico), de modo que `structure::segment` marca o início de
  cada linha (6, 11, 16 s) e não é o detector de frase vocal que resolve.

Sem âncora o modelo proporcional põe os inícios em 5,25 / 10,5 / 15,75 s contra
verdade 6 / 11 / 16 s: **mediana 0,50 s, máximo 0,75 s** (mediana aqui é o
elemento `n/2` do benchmark).

## 3. O mecanismo: âncora de seção em `lyrics::montar_linhas`

Dentro de cada frase, as fronteiras provisórias continuam proporcionais às
sílabas. Agora, se um `section.inicio_s` cai dentro da frase e está a
**≤ `ANCORA_SECAO_S` (1,0 s)** de uma fronteira interna prevista, essa fronteira
vira **âncora** naquele instante. Várias âncoras são mantidas monotônicas e
distintas; entre âncoras consecutivas (incluindo os extremos da frase) as linhas
são redistribuídas proporcionalmente às sílabas. Seção fora de ±1 s não ancora: a
grade da estrutura é de 1 s, e ancorar além de um passo trocaria um erro de
sílaba por um erro de seção (com 1,5 s o `desigual` piorava para máximo 3,0 s).
O trecho/papel e o bônus de confiança por início perto de seção continuam como
antes (a linha ancorada ganha o `+0,15` de confiança por começar na seção).

## 4. Placar no benchmark (8 casos, `alinhamento_sintetico_por_caso`)

| caso | antes (mediana / máx) | depois (mediana / máx) |
|---|---:|---:|
| `blocos_separados` | 0,02 / 0,02 | 0,02 / 0,02 |
| `com_introducao` | 0,02 / 0,05 | 0,02 / 0,05 |
| `intro_repeticao` | 0,01 / 0,02 | 0,01 / 0,02 |
| `sem_pausa` | 0,00 / 0,00 | 0,00 / 0,00 |
| `com_repeticao` | 0,01 / 0,02 | 0,01 / 0,02 |
| `duracao_desigual` | 1,65 / 1,95 | **1,45 / 2,10** |
| `ataques_densos` | 0,00 / 0,46 | 0,00 / 0,36 |
| **`ataques_densos_em_secao`** | 0,50 / 0,75 | **0,00 / 0,00** |

**Trade-off declarado:** no `duracao_desigual` a mediana melhorou (1,65 → 1,45 s)
mas o máximo subiu 0,15 s (1,95 → 2,10 s): a âncora em 7 s e 13 s redistribui o
primeiro trecho igualmente entre as duas primeiras linhas de 1 s/5 s, e o modelo
continua sem evidência de duração por linha. O teste do benchmark exige mediana
≤ 2,0 s em todos os casos e, no caso novo, mediana ≤ 0,1 s e máximo ≤ 0,25 s
(pega a ausência de âncora e a fronteira sem `+1`). Os outros cinco casos não
mudaram.

## 5. Provas e limites

- `cargo test -p mir_engine --test alinhamento` → 2 testes verdes: o placar dos 8
  casos e `a_secao_ancora_o_inicio_da_linha_em_ataques_densos` (exige as seções em
  6/11/16 s e as linhas a ≤0,1 s da verdade).
- `cargo test -p mir_engine` → **322 verdes** (3 ignorados); clippy/fmt limpos.
- Mutações no sentido negativo: `ANCORA_SECAO_S = 0.0` reprova o teste explícito;
  `t = i` (sem `+1`) em `structure::segment` também reprova.
- **Sanity no material real:** *Teu Santo Nome* com as marcas locais em
  `~/Downloads` (40 linhas, aprox. de tempo por página) continua com mediana
  2,8 s / p90 6,7 / máx 18,1 antes e depois — a âncora não muda esse arquivo
  (as seções estão a mais de 1 s das fronteiras previstas na maior parte). O
  gabarito por música confiável continua fora do repositório e é dependente de
  material do dono; o benchmark sintético mede o mecanismo, não a música real.

## Referências

- [Avaliação do Harmonix](2026-12-09-harmonix-set-e-harmonyset.md) ·
  [Régua e resíduos de R4](2026-12-18-regua-de-andamento-e-residuos-de-r4.md) ·
  [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) ·
  [CHANGELOG](../../CHANGELOG.md) ·
  [ADR-0012](../adr/0012-letra-fonte-alinhamento-e-limites.md)
