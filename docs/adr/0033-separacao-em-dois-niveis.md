# ADR-0033: Separação em dois níveis — nível 1 “teclado × cordas”

**Status**: **Aceito pelo dono em 2026-12-09** (emendado em 2026-12-27) — implementado na ponte (`agrupar_stems`): cinco stems + guarda medida do stem de cordas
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

**A medição principal é por fonte isolada, não por pares.** Medir com pares
escolhidos por nós é vulnerável a **viés de seleção**: parear um órgão **com
efeitos** com guitarra testa o caso que a própria taxonomia do produto declara
ambíguo (classe 3 / abstenção do E-002), não o desenho. A medida que não depende
do pareamento é separar **cada fonte sozinha** e ver para qual grupo a energia
dela vai:

| fonte isolada | esperado | teclado (`piano+other`) | cordas (`guitar`) | |
|---|---|---|---|---|
| piano `ig_C8` | teclado | **88,7%** | 7,7% | ✔ |
| piano `sampletank` | teclado | **98,1%** | 1,5% | ✔ |
| piano `extremos` | teclado | **89,2%** | 3,6% | ✔ |
| **piano `ig_Clm`** | teclado | **5,3%** | **80,2%** | **✘** |
| órgão tonewheel | teclado | **99,6%** | 0,2% | ✔ |
| pad do YouTube (strings) | teclado | **98,9%** | 0,1% | ✔ |
| pad `Sigma Centauri` | teclado | **75,9%** | 23,2% | ✔ (vaza 23%) |
| guitarra limpa `ig_Cmjs` | cordas | 2,0% | **96,1%** | ✔ |
| guitarra bend `ig_Cmk` | cordas | 17,1% | **82,4%** | ✔ (vaza 17%) |
| violão escala | cordas | 0,9% | **93,5%** | ✔ |
| violão mic | cordas | 0,6% | **80,2%** | ✔ |

**10 de 11 fontes atribuídas corretamente.** A única falha é **um piano**
(`ig_Clm`): 80,2% da energia dele cai em `cordas`. Não é o pareamento — é aquela
gravação.

**Completude da classe: dois instrumentos ao mesmo tempo.** A classe tem de
absorver **todos** os instrumentos dela — inclusive quando soam juntos (mesmo
músico ou dois). Medido com o agrupamento, comparando o grupo com a **soma** das
duas fontes:

| caso | grupo vs soma | vazamento para o outro grupo |
|---|---|---|
| **órgão + piano** (ambos teclado) | **+16,16 dB** | **0,9%** da energia |
| **guitarra + violão** (ambos cordas) | **+27,63 dB** | **0,4%** da energia |

É o que sustenta a abstração por **papel**: a classe não é “um instrumento”, é o
conjunto que o músico toca — e o agrupamento o carrega inteiro.

**A falha do piano é detectável, e isso muda a consequência.** O `ig_Clm` é o
piano mais **brilhante** do acervo (centroide 957 Hz, contra 922 Hz da guitarra
`ig_Cmjs` e 638/633 Hz dos pianos que funcionam): piano e guitarra são ambos
cordofones com harmônicos, e o separador agrupa por acústica. Mas o **conteúdo
mal-atribuído se identifica**: a regra de identidade aplicada ao stem `guitar`
desse piano diz **Teclado** (retenção 0,98; modulação 15 cents), enquanto o stem
`guitar` de uma guitarra real diz **Corda** (retenção 0,54; modulação 60 cents).

| stem medido | família | retenção | modulação |
|---|---|---|---|
| `guitar` do piano `ig_Clm` | **Teclado** | 0,98 | 15 cents |
| `guitar` de guitarra real (`ig_Cmjs`) | **Corda** | 0,54 | 60 cents |
| `piano` de piano correto (`ig_C8`) | Teclado | 0,48 | 15 cents |

**Consequência:** o app não precisa entregar o stem contaminado em silêncio —
pode **avisar** (“o stem de cordas contém conteúdo de teclado”) usando a regra que
já tem.

**O limite da guarda, medido (7 tomadas do Reaper):** 1 de 7 guitarras **com
efeito** lê `Teclado` e geraria **falso aviso** — a de **chorus + reverb + delay**
(`01-261206_1501`, flatness 0,0019, modulação 21 cents). As outras seis (clean,
overdrive, distorção, reverb 70s, delay sujo) leem `Corda` ou `Indefinido`.
**Taxa de falso aviso: 1/7** nesta amostra; o aviso é informativo, não bloqueia, e
refinar a guarda (segunda feature) é trabalho de nível 2.

**Medição secundária: misturas com verdade conhecida.** Confirma o desenho e
localiza a falha do piano, mas **não** serve como evidência contra ele quando o
par é intrinsecamente ambíguo:

| mistura | teclado | mix | oráculo | cordas | mix | oráculo |
|---|---|---|---|---|---|---|
| pad + violão | **+12,75** | −2,02 | +13,43 | **+16,02** | +1,98 | +15,49 |
| piano `ig_C8` + guitarra | **+5,75** | +0,36 | +12,91 | **+8,03** | −0,19 | +12,61 |
| piano `extremos` + guitarra | **+11,05** | +0,14 | +12,35 | **+11,28** | −0,12 | +12,20 |
| piano `sampletank` + guitarra | +0,03 | −1,47 | +22,78 | **+17,02** | +1,50 | +24,28 |
| piano `ig_Clm` + guitarra | **−1,66** | +0,46 | +12,29 | +3,61 | −0,27 | +11,87 |
| **órgão (com efeito) + guitarra** | +7,69 | −0,29 | +11,07 | +7,82 | +0,33 | +11,41 |

A última linha é o caso **ambíguo por definição** (órgão com efeitos ≈ guitarra
com efeito): ela não decide o desenho, e a atribuição por fonte mostra o órgão
indo **99,6%** para o teclado quando medido sozinho.

**Um modelo treinado do zero não aprende as classes mescladas.** Com
piano+órgão no “teclado” e guitarra no “cordas”, 2500 passos deram treino
**+0,95 dB** (oráculo +21,59) e validação **−6,62 dB**: é a incoerência interna do
superclasse para uma máscara por bin, não falta de passos.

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
   no teclado — a variante que somava `bass` recuperava 1,4 dB no `ig_Clm`
   (−1,66 → −0,29) e foi **recusada**, porque tiraria energia do baixo. Nenhum peso novo, nenhuma licença nova (ADR-0017 e ADR-0027
   permanecem).
2. **A promessa do produto passa a ser “teclado × cordas”** — sem afirmar
   instrumento dentro do grupo.
3. **Nível 2 (subdividir teclado; subdividir cordas) é fase futura**, condicionada
   a dado. Ele é exatamente o que está aberto: o 1b (órgão × piano × pad) e o
   violão × guitarra.
4. **A regra de identidade continua abstendo** dentro do “teclado” onde não
   decide — não se inventa 1a/1b para cumprir promessa.
5. **Portão de identidade do teclado (emenda de 2026-12-09)**: quando a regra de
   identidade lê **`Corda`** no stem de teclado, ele é **vazamento de corda/voz**,
   não teclado — a tela entrega a stem **muda por padrão**, com opção "ouvir mesmo
   assim" e aviso. **`Indefinido` não conta como ausência**: o órgão real mediu
   `Indefinido` e é teclado. Medido nas 5 músicas validadas: `08` e `13` (sem
   teclado) leem `Corda`; `05` lê `Indefinido`; `11` e `15` leem `Teclado`.
6. **Presença de escuta no teclado**: +6 dB em 1,2–5 kHz **quando o teclado é
   detectado**. A/B em **nível igual** (mesmo LUFS): melhorou em **3/3** músicas
   com teclado (`05`, `11`, `15`); nas sem teclado o realce só levantou vazamento
   — por isso o portão vem **antes**. É preset de escuta, não altera o arquivo.
7. **Níveis de escuta (emenda de 2026-12-09)**: os arquivos são entregues
   **crus**. A ponte calcula, por stem, um **ganho de escuta** em dB — nível
   medido em LUFS, o mais forte fica em 0 e os outros sobem até ele, com
   **teto de +12 dB** e **portão de −50 LUFS** (stem em silêncio não é
   amplificado). O app aplica o ganho **ao ouvir**; o arquivo não muda. Motivo:
   na validação o **teclado ficou 11–36 dB abaixo do mix** e o baixo 4–7 dB
   abaixo — o dono pediu "um pouco mais alto" para o baixo.

## Emenda de 2026-12-27: o teclado incerto toca, com aviso

Substitui o "muda por padrão" do item 5. No repertório do dono a regra lê
`Corda` no stem de teclado de *Galileu*, *Incondicional* e *Te Adorar*, que têm
teclado: a tela afirmava uma ausência que não existia. Dono: *"Sim, libere o
botão do teclado e deixe só o aviso"*.

- O botão de tocar o teclado fica sempre liberado; sai o "ouvir mesmo assim".
- O aviso passa a declarar a dúvida (pode ser vazamento de corda ou voz), sem
  afirmar que não há teclado.
- A presença (+6 dB, item 6) continua só quando a regra não lê `Corda`.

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
- **O ganho de escuta tem limite.** Um stem com conteúdo logo acima do piso
  (ex.: −49 LUFS) sobe até o teto de 12 dB e pode amplificar artefato de
  extração; o teto é o que evita amplificar um stem quase vazio.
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
