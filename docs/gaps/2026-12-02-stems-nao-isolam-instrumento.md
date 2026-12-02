# GAP: a separação em stems não isola instrumento — e o player de stems saiu do Estudo

**Data:** 2026-12-02
**Origem:** Uso real do dono: *"canal do piano não toca; a guitarra toca o piano; o baixo é a voz bem grave; a voz é a voz grave e lenta"*
**Severidade:** **Alta** para o Estudo por instrumento (tablatura/partitura); **nenhuma** para o player da gravação
**Status:** **aberto** — o Estudo voltou a tocar **só a gravação**; a separação fica parqueada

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
mínimo o baixo — com **estado visível** na tela. Proposta (a confirmar): o
padrão é **desligado**, porque o juiz deve ouvir a separação crua, e o app
**oferece** ligar quando a separação daquele stem tem confiança baixa. O estado
tem de acompanhar o arquivo exportado (nome/metadados): stem com guia **não**
pode se passar por stem puro.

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
