# GAP: a separação em stems não isola instrumento — e o player de stems saiu do Estudo

**Data:** 2026-12-02
**Origem:** Uso real do dono: *"canal do piano não toca; a guitarra toca o piano; o baixo é a voz bem grave; a voz é a voz grave e lenta"*
**Severidade:** **Alta** para o Estudo por instrumento (tablatura/partitura); **nenhuma** para o player da gravação
**Status:** **aberto, reduzido (revisão de 2026-12-08)** — o defeito de **software**
(piano mudo, voz no baixo) era o layout da entrada e está **fechado**; o defeito de
**modelo** (guitarra ↔ piano) **continua**. O Estudo segue tocando **só a gravação**
até a decisão de produto sobre o mixer.

> **Revisão de 2026-12-08 — dois dos três sintomas eram NOSSOS.**
> O `stems_onnx` montava o segmento do modelo **intercalado** (`L,R,L,R…`) num tensor
> `[1,2,N]`, que é **planar**: cada canal levava metade de L e metade de R. Corrigido
> em `4900932`, o mesmo material foi remedido:
>
> | medida | antes (2026-12-02/03) | depois (2026-12-08) |
> |---|---|---|
> | piano (*Tudo é Teu*) | **−71,4 dB**, centroide 2807 Hz | **−26,5 dB**, centroide **479 Hz** |
> | piano (*Um Lugar*) | −48,7 LUFS (≈30 dB abaixo de tudo) | **−44,2 dB**, ≤250 Hz 0,61 |
> | bass (*Tudo é Teu*) | centroide **378 Hz** | **114 Hz**, ≤250 Hz **1,00** |
> | bass × vocals | "voz bem grave" (de ouvido) | **0,005** (*Tudo é Teu*) · **0,004** (*Um Lugar*) |
> | soma dos 6 stems × mix | — | **19,89 dB** (*Tudo é Teu*) · **24,47 dB** (*Um Lugar*, WAV 44,1k) |
> | **guitar × piano** | **0,28** | **0,270** |
>
> - **Fechado (software):** o piano tem conteúdo e o baixo não carrega a voz; os seis
>   stems **particionam o mix** (SDR ~20–24 dB) e o maior vazamento entre pares é
>   **0,27** (guitarra × piano); todos os outros ≤ 0,16.
> - **Continua (modelo):** **guitarra × piano 0,270** — o `htdemucs_6s` não separa
>   identidade de instrumento nessa região, e o MUSDB **não tem verdade** para
>   guitarra/piano (moram dentro de "other"). É o **E-002** (identidade de instrumento).
> - **Nota de método:** comparar stems com o mix exige **alinhar** — o nosso decode do
>   mp3 difere do ffmpeg por **1.105 amostras (23 ms)**, o *encoder delay* que o ffmpeg
>   corta e nós não (correlação **1,0000** com o ffmpeg no mesmo lag; não é defeito do
>   separador). Fica registrado como desvio pequeno de linha de tempo.
> - **O que isto desbloqueia:** o F3.2/F3.4 (mixer do Estudo) deixa de estar bloqueado
>   pelo **bug**; o que resta é o rótulo guitarra/piano, que a UI pode declarar com
>   abstenção (é a mesma regra do produto para violão × guitarra limpa).

---

## O sintoma (medido no acervo do dono, 2026-12-02)

Stems de *"Um Lugar para 2"* (`stems/d77ec780…`, 6 WAV, 44,1 kHz, 284,88 s — iguais ao mix em duração e tom):

| stem | LUFS | ≤ 250 Hz | ≥ 4 kHz | leitura |
|---|---|---|---|---|
| vocals | −19,0 | −21,6 | −38,8 | full-range (voz) |
| bass | −19,9 | **−19,9** | −67,8 | toda a energia no grave — mas **com a voz vazada** (o dono ouviu "voz bem grave") |
| guitar | −19,2 | −21,1 | −43,7 | full-range |
| drums | −22,3 | −22,3 | −52,3 | full-range, pouca pratos |
| other | −25,6 | −28,3 | −37,6 | full-range |
| **piano** | **−48,7** | −54,7 | −70,1 | **quase mudo** — "o piano não toca" |

- **Nenhum par de arquivos é idêntico** (sha256 distintos, tamanhos iguais): não é troca de caminho no app.
- A **ordem** dos stems confere com o modelo (`drums, bass, other, vocals, guitar, piano`) e a ponte mapeia por nome.
- O que existe é **vazamento e colapso**: guitarra e piano são a mesma região espectral para o `htdemucs_6s`; o baixo carrega a voz; e o piano saiu praticamente silencioso.
- **A "lentidão" não se reproduziu na mídia**: durações e tonalidade (D) batem com a gravação. O que existia era o player de seis fontes (ver abaixo).

## O que o app fazia com os stems (e por que saiu)

1. **Até 2026-12-01:** um `just_audio` **por stem** — seis relógios independentes, somados com defasagem (*flam*, cancelamento de fase, o "meio velocidade" percebido).
2. **2026-12-02:** um player só, com o mixer **renderizado** num WAV (`mir_engine::mixdown`, 192 ms em release para 284 s × 6). O som ficou coerente, mas **o conteúdo continuava errado** (piano mudo, voz no baixo, guitarra↔piano).
3. **Agora:** o Estudo toca **só a gravação** (mix). O mixer, o mixdown e os modos por stem saíram da tela; a mensagem no rodapé do Estudo diz que o laboratório está fora e por quê.

## O que fica no código (parqueado, não apagado)

- `mir_engine::stems_onnx::separar_para_diretorio` (separação com cache por hash) e `mir_engine::mixdown` (soma com ganhos, testada) — a base para quando o modelo mudar.
- A ponte expõe `separar_stems`/`importar_stems`/`mixar_stems` e a tela de importação mantém "Separar stems" e "Importar stems do computador" (alimentam o cache).
- O `Stems` e o `StudyPage` **não** recebem mais stems.

## O que está aberto (para fechar o GAP)

1. **Modelo:** avaliar 4 stems (`htdemucs_4s`) × 6 stems, e um modelo por instrumento (piano/guitarra) com validação objetiva — hoje não há métrica de isolamento no projeto.
2. **Critério de aceitação por instrumento:** uma gravação com instrumentos conhecidos, e cada stem comparado ao material de referência (energia fora de banda, vazamento medido), não "ouvi e pareceu".
3. **Consumo real:** o objetivo do dono é **tablatura/partitura por instrumento**; isso exige transcrição por stem (fora do escopo do MIR hoje), não só separação.
4. **Player:** se o mixer voltar, ele depende de um modelo que isole; o mixdown está pronto para isso.

## O que **não** se afirma

- Que o `htdemucs_6s` seja inútil em geral: a medição é **desta** gravação e deste acervo.
- Que a lentidão percebida fosse só dos stems: o player de seis fontes explica o *flam*; a percepção de "lento" não foi reproduzida em medição e fica registrada como **não explicada** (a gravação toca na velocidade certa — mesmo tom, mesma duração).

## Caminho proposto (2026-12-02): guia MIDI no baixo — auxílio, nunca juiz

**Contexto de produto:** a [pesquisa do dono](../insights/2026-12-02-o-que-falta-ao-baixista-moises-e-cifra-club.md)
mostra que Moises entrega o áudio sem notas e o Cifra Club entrega texto sem
vínculo com a gravação — e que **nenhum dos dois relaciona a nota ao acorde**.
O guia e a linha de baixo não competem com stem: competem com a **ausência de
dado**.

O dono propôs usar a **nota mais grave da harmonia** como **auxílio MIDI** para
definir a saída audível do baixo quando a separação não resolve a nota — e exigiu
que ela **pulse como um baixo**, seguindo o desenho rítmico da música.

**Regra: altura da harmonia, ritmo da banda grave, nível da dinâmica.**

- **Altura** — a nota mais grave da harmonia naquele instante (o mesmo dado que
  a [ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md) usa para a
  inversão). É o que o stem mal separado não consegue definir.
- **Ritmo** — os **onsets medidos** na banda de 40–250 Hz, alinhados à grade do
  compasso. Não é metrônomo: se a música pulsa em colcheias, o guia pulsa em
  colcheias; se sustenta, sustenta.
- **Nível** — a dinâmica medida do trecho, para o guia não mascarar o que já
  existe.

**Por que "sem distorção" tem três causas concretas:**

1. **Afinação de referência.** Guia a 440 Hz sobre gravação a 435 Hz bate — e o
   batimento é ouvido como distorção. O guia segue a afinação medida
   (`afinacao.rs`), não o temperamento padrão cego.
2. **Sobreposição de envelopes.** Nota sustentada sobre a próxima (ou release
   longo) soma fase e satura. O guia é **evento** com ataque e release curtos,
   sem sobreposição.
3. **Mascaramento.** Guia forte sobre um baixo já definido troca o timbre real
   por sintético. O ganho do guia é proporcional à **abstenção** da separação:
   onde o stem está definido, ~zero; onde ele se cala, carrega.

**Risco declarado: circularidade.** O guia nasce da análise harmônica — se a
harmonia errou, o guia **reforça o erro** e o ouvido confirma. Ele não pode ser
juiz: aplica-se onde a separação se abstém e a confiança da harmonia é alta; o
áudio medido continua sendo o árbitro.

**Controle do juiz (requisito do dono).** O guia é **desligável por stem** — no
mínimo o baixo — com **estado visível** na tela. **Confirmado pelo dono
(2026-12-02): o padrão é desligado**, porque o juiz deve ouvir a separação crua;
o app **oferece** ligar quando a separação daquele stem tem confiança baixa. O
estado tem de acompanhar o arquivo exportado (nome/metadados): stem com guia
**não** pode se passar por stem puro.

**O que já existe e o que falta:**

| peça | estado |
|---|---|
| frequência → MIDI | no motor (`baixo.rs`, `melody.rs`, `shapes.rs`) |
| nota mais grave por quadro | `baixo::extrair` (track por quadro + `tonalidade` que separa nota de bumbo) |
| grade rítmica | `compasso` (indicável, entregue) |
| dinâmica e afinação | `dynamics`, `afinacao` |
| **segmentar o track em eventos** | **falta** — onset, duração, velocity, sem sobreposição |

**Medição:** o guia não pode ser avaliado pelo número que o gerou. Com ele
**desligado** mede-se a separação; com ele **ligado**, mede-se o produto — e a
avaliação **declara a condição**. Nenhum número dos stems vale sem essa
declaração.

## Análise do script do dono (`pyin` → MIDI), medida no baixo de *Um Lugar para 2* (2026-12-02)

O script recebido (`librosa.pyin` → segmentação por mudança de altura →
`pretty_midi`) foi rodado no `bass.wav` real (janela de 60 s, 60–120 s):

| achado | medida |
|---|---|
| **`fmin=E1` (41,2 Hz) está acima do baixo real** | **64,2%** dos quadros "voiced" ficam colados no piso (<42 Hz). O pico espectral do stem é **D1 (36,7 Hz)**, o tônico de D; com `fmin=C1`, **D1 = 41,0%** e E1 cai de 64,8% para **3,1%** |
| **consequência** | o script escreve **E1 (a 2ª de D)** para o baixo inteiro — erro **sistemático**, não aleatório: o limite da busca vira a nota |
| **`voiced_prob` ignorada** | **95,7%** dos quadros usados têm probabilidade **< 0,5** (mediana **0,01**); o HMM sustenta "voz" por inércia (`switch_prob=0.01`), e o script converte isso em nota |
| **segmentação por altura não vê o pulso** | **63%** dos ataques no grave (**159** em 60 s ≈ colcheias a 75 BPM) **não mudam de altura** → não geram nota. O baixo repete a nota e o MIDI funde os ataques |
| **fragmentação** | mediana de **0,14–0,21 s** por nota; cobertura **0,35–0,70** — tremor, não linha |
| **portão de probabilidade (≥0,5)** | dos 159 segmentos, só **7** têm altura confiável (cobertura **0,05**) |

**Leitura:** nem a flag (inventa) nem a probabilidade (cala) resolvem sozinhas —
o stem **não dá evidência suficiente** para o `pyin`. É a prova de que o guia
harmônico não é conveniência: é o que falta. O caminho é **medido onde há
confiança, guiado onde não há, com a origem marcada por nota** (`medido` ×
`guiado`), e o portão de abstenção decide qual dos dois.

**O que o script acerta:** o esqueleto (pyin monofônico → eventos → MIDI) e o
piso de 80 ms contra blips. **O que não se confirmou:** `fmax=C5` **não** gerou
erro de oitava nesta gravação (máx. MIDI 36) — fica como risco latente, não
como fato. Menores: velocity fixa em 90 (sem dinâmica), `program=33` (GM 34,
"pick") e nenhuma correção de afinação (aqui a mediana de cents é 0,0, então não
penalizou).

**Para o nosso motor:** `baixo.rs` soma harmônicos (o 2º harmônico em 73 Hz está
a −3,7 dB), então a fundamental fraca não o derruba — mas `BANDA_HZ` começa em
**40 Hz** e este baixo é **36,7 Hz**: a banda deve descer para ~30 Hz. A
abstenção equivalente à `voiced_prob` já existe como `tonalidade` por quadro
(separa nota de bumbo).

## Medição de 2026-12-03 — o rótulo piano/guitarra e o timbre

O dono, no debug do app: *"o stem que separa a guitarra, na verdade está
separando o piano"*. Medido nos stems do *Tudo é Teu* (`htdemucs_6s`):

| stem | RMS | centroide | < 250 Hz | > 1 kHz |
|---|---|---|---|---|
| vocals | −22,8 dB | 1457 Hz | 0,09 | 0,51 |
| drums | −19,9 dB | 961 Hz | 0,63 | 0,23 |
| **bass** | −23,1 dB | **378 Hz** | 0,67 | 0,15 |
| **guitar** | −31,6 dB | **1754 Hz** | 0,23 | **0,54** |
| **piano** | **−71,4 dB** | 2807 Hz | 0,10 | 0,66 |
| other | −32,8 dB | 2837 Hz | 0,08 | 0,67 |

- O **piano está mudo** no próprio stem (−71,4 dB) e o **guitar** carrega o
  conteúdo brilhante (centroide 1754 Hz, 54% acima de 1 kHz) — o rótulo
  **guitarra** está com o piano (corr guitarra × piano **0,28**; o piano não está
  no lugar dele).
- O **bass** é o único coerente (centroide 378 Hz, 67% abaixo de 250 Hz) — mas
  com o bumbo/voz vazando.
- **O que isso significa:** o separador é um modelo de **separação de fontes**,
  não de **identidade de instrumento**; os rótulos **não são confiáveis**. Para
  extrair o baixo limpo (o `so_bass`), o motor precisa de **timbre** — envelope
  harmônico, ataque e decaimento —, não da banda. É o mesmo motivo da confusão
  guitarra/piano: mesma região, timbres diferentes. O epic **E-002 (identidade
  de instrumento)** é o dono disso; a parte do **baixo** pode ser medida agora
  contra o `so_bass` (a verdade). **As features (2026-12-04):** o envelope
  harmônico (h2/h3 fortes e próximos), o HNR, o centroide, a sustentação e a
  flatness separam o baixo (h2 −4,5/h3 −3,8; HNR 0,63; cent 229) do bumbo
  (h3−h2 −3,6; sus 0,38), da guitarra (HNR 0,21; cent 1183) e do piano (flat
  0,04; HNR 0,07); o Moises mata o envelope (h2 −30,3; h3 −22,7). O demucs muda
  o timbre: o Base2 vaza (h6 −17,8 × −25) e o Tudo é Teu come o h3 (−15,3 ×
  −3,8). [Feature](../insights/2026-12-04-timbre-do-baixo-as-features.md).

## Medição de 2026-12-03 — o baixo e a inversão (`Bm7`/`G/B`)

O caso do *Tudo é Teu* mediu o baixo **isolado** (`htdemucs_6s`) e o mesmo
trecho nos outros stems:

| stem | 34–36 s | 15–22 s | 47–51 s |
|---|---|---|---|
| **bass** | 33,99–35,62 **A3, 0,17** (ataque = **bumbo**: 40 Hz, croma A/Db); 35,62–37,06 **G1, 0,60**; 37,06–40,87 **G1, 0,72** | **G1, 0,75** | **abstém** |
| **guitar** | **G2, 0,64** | F# (Gb3, 0,58) | **B2, 0,62 → G2, 0,51** |
| other / piano | sem baixo / G3 0,23 (só 36,8+) | — | — |

- O **B2 (125/120 Hz)** do mix em 35,3–35,5 s **não está no contrabaixo isolado**:
  é a **guitarra** (o mesmo B2, 0,62, em 47,7).
- No mix, o `baixo::extrair` lê **G3 (0,38)** — a **guitarra**; no stem do baixo, o
  ataque é **A3, 0,17** (o bumbo), e o baixo firme é **G1**.
- **O `Bm7` e o `G/B` são o mesmo viés:** o B da guitarra lido como raiz/baixo; o
  **G (raiz e baixo, G1 0,60–0,75)** ignorado.
- **Veredito do dono (2026-12-03):** *"o motor não está pronto. A separação de
  ondas e timbres não está correta."* O critério 1/3/4/5 da
  [ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md) fica
  **bloqueado** por este GAP; a nomeação da inversão **não entra como entrega**.
- **O que a correção precisa:** separar o baixo do **bumbo** (porta por
  onset/percusssão) e da **guitarra**; ou um estimador de baixo no mix robusto ao
  bumbo (harmônico + porta de ataque). Validar contra a **linha de baixo de
  referência** do dono. Até lá, o produto **abstém** a inversão (não escreve
  `/B`) e não afirma a raiz pelo baixo.
- **O registro correto (baixista consultado, 2026-12-03):** 4 cordas **E1–G4
  (41–392 Hz)** — o dono tinha dito E2–F4; 5 cordas tem o **Si grave (30,87)** e
  6 cordas o **Dó agudo**. O `baixo.rs` busca em **40–250 Hz**: corta o **agudo
  do baixo** (250–392) e o **Si do 5 cordas**. E a banda não basta: no agudo o
  baixo **é** a guitarra/teclas — o baixista: *"quando as frequências se chocam
  não tem jeito"*. A régua será o par **banda completa × só baixo** que ele vai
  mandar; o *Naves Imperiais* é o caso do G4. Ver
  [insight](../insights/2026-12-03-o-baixista-corrige-o-registro-e-a-colisao.md).
  **Medido nos áudios de 2026-12-03:** o Moises corta 250–400 Hz pela metade
  (10,7% → 5,1%) e atenua trechos a 0,20–0,35 do RMS; a linha do motor muda em
  52% (classe 47,8%) e o tom/compasso mudam (B/2 → E/3). No *Base2*, o só baixo
  vai de **30 a 290 Hz (B0–D4)** — fora da banda 40–250 —, o motor fica firme em
  só **42%** dos trechos e, na banda, a classe coincide em **45,5%** com o só
  baixo. [Medição](../insights/2026-12-03-a-regua-do-baixo-moises-corta-e-a-banda-engana.md).

