# ADR-0033: Separação em dois níveis — nível 1 “teclado × cordas”

**Status**: Proposto
**Data**: 2026-12-09
**Repositório(s) afetado(s)**: kentron-music

## Contexto

O alvo do separador de 3 classes (piano / violão / órgão / guitarra) não se
sustenta no material e na medição:

- a subclasse **1b** (teclado sustentado) é **inalcançável** no código atual: a
  família mede o ataque amostra a amostra contra `0,1 ×` uma amostra do pico, e
  uma senoide cruza zero a cada meio período — o ataque mede ~0 em qualquer nota
  ([captura §8](../insights/2026-12-09-captura-sampletank.md));
- o par **violão × guitarra limpa** está na **fronteira**: +1,53 e −1,52 dB em
  duas dobras, com 3 gravações de guitarra ([plano de coleta](../insights/2026-12-09-plano-de-coleta.md));
- **órgão sustentado** não existe no acervo: o “órgão Roland” é uma música
  inteira (75,9% de banda) e a única fonte é uma nota de 4,9 s.

O dono propôs a abstração de **papel**: órgão, piano, pads e strings são todos do
tecladista; guitarra e violão de aço são “cordas”. Entregar **teclado × cordas**
é honesto — não promete identificar cada instrumento — e a subdivisão fica para
depois.

**Duas medições decidem o desenho:**

1. **O separador que já está no app já faz o agrupamento.** O `htdemucs_6s`
   separa `guitar` e `piano`, e o que não tem classe nele (órgão, pad, strings)
   cai em `other` (ADR-0017). Agrupando `teclado = piano + other + bass` e
   `cordas = guitar`, medido em misturas sintéticas com verdade conhecida:

   | mistura | teclado | mix | oráculo | cordas | mix | oráculo |
   |---|---|---|---|---|---|---|
   | pad + violão | **+12,75** | −2,02 | +13,43 | **+16,02** | +1,98 | +15,49 |
   | órgão + guitarra | **+7,69** | −0,29 | +11,07 | **+7,82** | +0,33 | +11,41 |
   | piano `ig_C8` + guitarra | **+5,75** | +0,36 | +12,91 | **+8,03** | −0,19 | +12,61 |
   | piano `extremos` + guitarra | **+11,05** | +0,14 | +12,35 | **+11,28** | −0,12 | +12,20 |
   | piano `sampletank` + guitarra | +0,03 | −1,47 | +22,78 | **+17,02** | +1,50 | +24,28 |
   | piano `ig_Clm` + guitarra | **−1,66** | +0,46 | +12,29 | +3,61 | −0,27 | +11,87 |

   A variante `teclado = piano + other + bass` foi medida: recupera 1,4 dB no
   `ig_Clm` (−1,66 → −0,29) e **não muda** os outros casos. Foi **rejeitada**:
   tirar energia do `bass` para o teclado estraga um stem que já está bom.

2. **Um modelo treinado do zero não aprende as classes mescladas.** Com
   piano+órgão no “teclado” e guitarra no “cordas”, 2500 passos deram treino
   **+0,95 dB** (oráculo +21,59) e validação **−6,62 dB**. Não é falta de passos:
   é a incoerência interna do superclasse para uma máscara por bin.

## Decisão

1. **Nível 1 é o agrupamento dos stems do separador existente**, não um modelo
   novo, em **cinco stems**:

   | stem entregue | origem no `htdemucs_6s` |
   |---|---|
   | `drums` | `drums` — **inalterado** |
   | `bass` | `bass` — **inalterado** |
   | `vocals` | `vocals` — **inalterado** |
   | `cordas` | `guitar` |
   | `teclado` | `piano + other` |

   **Bateria, baixo e voz não se tocam**: já estão bons, e o `bass` **não** entra
   no teclado. Nenhum peso novo, nenhuma licença nova (ADR-0017 e ADR-0027
   permanecem).
2. **A promessa do produto passa a ser “teclado × cordas”** — sem afirmar
   instrumento dentro do grupo.
3. **Nível 2 (subdividir teclado; subdividir cordas) é fase futura**, condicionada
   a dado. Ele é exatamente o que está aberto: o 1b (órgão × piano × pad) e o
   violão × guitarra.
4. **A regra de identidade continua abstendo** dentro do “teclado” onde não
   decide — não se inventa 1a/1b para cumprir promessa.

## Consequências

**Ganhos.** Entrega um resultado útil **hoje**, com o modelo que já está no app e
sem custo de licença; mede-se com verdade conhecida; e a promessa fica alinhada
ao que o dado sustenta.

**Perdas e limites assumidos.**

- **Uma gravação de piano falha** (`ig_Clm`, −1,66 dB) e outra é marginal
  (`sampletank`, +0,03): onde a confusão piano × guitarra domina, o “teclado” sai
  contaminado. O app **não** deve afirmar “teclado limpo” nesses casos — a
  limitação fica declarada até haver uma medida de confiança por faixa.
- **O nível 1 herda o teto do Demucs**: não se promete mais do que o separador
  existente entrega, e o agrupamento não conserta o que ele confunde.
- **Resíduo de piano no `bass` não é recuperado.** No `ig_Clm`, ~10% da energia
  do piano cai no stem de baixo; trazer isso para o teclado melhoraria o número
  (−1,66 → −0,29) e foi **recusado**, porque o baixo é entregue como está e não
  se mexe nele. É o preço declarado de manter o baixo limpo.
- **O modelo próprio não é o caminho para o nível 1** (treino +0,95 e validação
  −6,62 com 2500 passos); ele continua candidato ao nível 2, com dado licenciado.
- **Nada do material SampleTank/YouTube entra em peso publicável**: servem para
  medir (licenças não cobrem treino).

## Referências

- [Captura do SampleTank — método e o 1b inalcançável](../insights/2026-12-09-captura-sampletank.md)
  (§8 diagnóstico do ataque, §10 agrupamento medido).
- [Plano de coleta](../insights/2026-12-09-plano-de-coleta.md) (critério de aceite e
  resultados das dobras).
- [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (o `htdemucs_6s` e seus
  stems), [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md) (pesos com
  hash), [ADR-0028](0028-separacao-local-requisito-de-memoria.md) (memória).
- `scripts/medir-transferencia.py` (o teste entre gravações) e
  `tools/triagem_amostras.py` (triagem do material).
