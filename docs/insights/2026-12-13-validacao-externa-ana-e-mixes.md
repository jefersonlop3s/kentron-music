# Validação externa: Ana passa no material; o mix não é do descritor (2026-12-13)

**Status:** medido. O material **externo** (nylon ao vivo da Ana) passa no
público; os **mixes de banda** não são material e o descritor não deve julgá-los
sem um gate de mix.

## Ana Vidovic (nylon ao vivo, 15 cortes)

Rodando o pipeline real do app (`notas_isoladas` + 50 features + os dois ONNX +
gate espectral) nos 15 cortes:

| decisão | contagem |
|---|---|
| **violão** | **14/15** |
| piano | 0 |
| guitarra | 0 |
| `Indefinido` | 1 (`nylon_ana_03`, p_violão 0,447 — logo abaixo de 0,45) |

A validação anterior (modelo antigo, onsets do extrator Python) dava **1/15
nylon, 9/15 aço e 5/15 piano**. O modelo atual — treinado nos **onsets do app**
e com **global + balance** — acerta o **público** (violão) em 14/15, sem chamar
nada de piano ou guitarra. O detalhe nylon × aço não é o alvo público; o
`Indefinido` é a abstenção correta no corte ambíguo.

## Mixes de banda (3, guitarra elétrica)

| mix | decisão | p_violão | p_guitarra |
|---|---|---|---|
| Little Wing | violão | 0,475 | 0,123 |
| Messing around on a Strat | violão | 0,625 | 0,126 |
| Voodoo Child | `Indefinido` | 0,370 | 0,229 |

O descritor é de **material** (uma gravação de piano/violão/guitarra), não de
**mix**. Num mix com bateria, baixo, voz e guitarra, a resposta "violão" é um
**falso positivo esperado** — não há uma classe "mix" no descritor.

## Por que um gate barato não resolve

Tentei separar mix × material por indicadores baratos:

| grupo | densidade de onsets | percussivo (HPSS) |
|---|---|---|
| mixes | 3,05–3,41/s | **0,16–0,19** |
| Ana (nylon) | 3,5–5,6/s | 0,02–**0,34** |
| material do corpus | 2,5–4,7/s | 0,02–0,09 |

A densidade **não separa** (a Ana é mais densa que o mix) e o percussivo se
sobrepõe (a Ana chega a 0,34). O detector de mix medido em 2026-12-12 usa os
**stems** (bateria 22–36% no mix × ≤1% nas 44 fontes, limiar 5%) — é confiável,
mas exige o separador (136 MB / ~4 GB), pesado para um gate de material.

## Decisão de produto

- O descritor de material **não** deve ser aplicado a um mix sem gate. O app
  deve **abster** quando o áudio é um mix.
- O gate confiável é o **por stems** (já medido); ele só roda quando o app já
  separou (ou o usuário pediu a separação). Sem stems, o app **pergunta** ou
  abstém — não inventa material.
- A validação **de material** (Ana) **passa**; o **gate de mix** foi
  **integrado** ao import (2026-12-13): `triagem_de_mix(base_dir, caminho)` lê o
  cache `<base>/stems/<hash>/`, aplica a regra medida (voz ≥ 8% ou bateria ≥ 5%
  ou duo ≥ 25%) e devolve `mix`/`suspeita`/`aceita`/`sem_stems`. O import chama
  a triagem **antes** do descritor; em `mix`/`suspeita`, mostra a abstenção e não
  classifica. Sem stems, devolve `sem_stems` (não julga).

## Referências

- [Insight do port e dos onsets](2026-12-13-port-invariantes-e-app-onsets.md)
  (§7 gate espectral, §8 piso C2/D2, §9 calibração).
- [ADR-0019](../adr/0019-identidade-de-instrumento.md) (identidade/abstenção).
- Medição do detector de mix por stems: 2026-12-12 (4 mixes com 22,1–36,0% de
  bateria × ≤1,0% em 44 fontes com stems, limiar 5%).
- Material externo: `/tmp/kentron-ana-cortes` (15 cortes) e `/tmp/kentron-mixes`
  (3 mixes).
