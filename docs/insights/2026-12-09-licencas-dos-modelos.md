# Licenças dos modelos candidatos — veredito por fonte primária (2026-12-09)

**Pedido do dono:** *"me cobre futuramente sobre este insight"* — pesquisar os
modelos e seus licenciamentos. Consulta feita nas **fontes primárias** (API do
Hugging Face `cardData.license` e API do GitHub `license.spdx_id`), **sem** copiar
código nem dados.

## 1. O que foi checado

| modelo | código | pesos | comercial? |
|---|---|---|---|
| **BS-RoFormer SW** (`FractalSurfer/BS-RoFormer-SW-6stem`) | — | **`license: unknown`** | **não** |
| **Mega 53** (`noblebarkrr/BS-Roformer-MVSep-Mega-53-stems`) | — | **sem licença declarada** | **não** |
| `becruily/mel-band-roformer-guitar` | — | **sem licença declarada** | **não** |
| **SAM Audio** (`facebook/sam-audio-large`, `-base`) | GitHub **NOASSERTION** ("Other") | **`license: other`**, **gated: manual** | **não sem ler os termos** |
| **MSST** (`ZFTurbo/Music-Source-Separation-Training`) | **MIT** | pesos são de terceiros | código sim; **pesos não** |
| **htdemucs_6s** (o que já embarcamos) | **MIT** | **`license: mit`** | **sim** |

## 2. O que isso desfaz

- O insight afirmava **CC-BY-NC-SA** para o BS-RoFormer SW. A ficha do modelo diz
  **`license: unknown`** — o que, para o projeto, é **pior** que NC: **sem
  licença não entra**, e NC também não.
- **Mega 53** e **`becruily`** não declaram licença nenhuma.
- **SAM Audio** é `other` e **gated** (exige aceite manual dos termos) — leitura
  dos termos antes de qualquer uso; por padrão, **pesquisa**.
- O único **MIT** do lote é o **código de treino** do MSST — não os pesos.

## 3. Contraste com o que o produto já usa

O separador embarcado — **`htdemucs_6s` ONNX** + código do **Demucs** — é
**MIT nos dois** (`license: mit` na ficha; `MIT` no repositório). É a razão pela
qual ele é o único que pode ir ao produto.

## 4. Veredito

**Nenhum dos pesos candidatos é adotável.** O item **COBRAR** está **resolvido
com veredito**: o caminho para melhorar a separação continua sendo

1. **modelo próprio**, treinado com material do dono (licença limpa por
   construção — é o que o PoC mediu: teto +13 dB, e a transferência depende de
   mais gravações); ou
2. **um modelo licenciado** que apareça no futuro — não estes.

**O que fica permitido:** rodar qualquer um deles **localmente, para medir**
(SDR, escuta cega), sem entrar em peso, instalador ou release. E o **MoisesDB**
(uso não comercial) como **régua de medição** do nível 2, nunca como treino.
