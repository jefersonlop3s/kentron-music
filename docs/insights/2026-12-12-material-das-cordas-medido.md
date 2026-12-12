# Material das cordas — o que chegou e o que ele mede (2026-12-12)

**Fonte:** `~/Music/kentron-registros/` — 26 arquivos entregues pelo dono.
**Lote derivado:** `~/Music/kentron-amostras/lote-cordas-01/` (symlinks; os
originais não foram tocados), com o manifesto do gate de chegada.
**O que este documento é:** a medição do material **como ele chegou**, com o
número de cada gate e da regra de identidade. Não é o roteiro das 36 tomadas
([runbook](../runbooks/2026-12-12-gravacao-das-cordas.md)); é o que foi possível
medir com o que existe.

---

## 1. O que chegou

| grupo | arquivos | conteúdo | duração |
|---|---|---|---|
| notas limpas | **8** | escalas cromáticas de notas isoladas, guitarra elétrica, 3 regiões × captador (braço/ponte/ambos) | 52–66 s |
| progressão limpa | **1** | C · Am · Fmaj7 · G, captador do braço | 108 s |
| efeitos | **15** | a mesma progressão com overdrive, distorção, fuzz, bit fuzz, crunch e big fuzz (com e sem noise gate), em três captações de captador | 60–212 s |
| avulsos | **2** | `01-261206_1337` (RMS −52,4 dBFS, 210 onsets, flatness 0,63 — cara de mix) e `01-261206_1342` (12,5 s, mono, sem rótulo) | 12–70 s |

- **Não há violão** (nylon ou aço) no material; é **só guitarra elétrica**.
- Todos os arquivos são **mono duplicado em estéreo** (correlação L/R = 1,00),
  exceto os dois avulsos, que são mono.
- 48 kHz/24 bits na maioria; dois arquivos em 44,1 kHz (o gate aceita os dois).
- Picos entre −8 e −18 dBFS; RMS entre −18 e −40 dBFS (as notas limpas são as
  mais baixas, −32 a −39; ainda acima do piso de −50).
- **Nenhuma captação simultânea** (DI + amp) e **nenhum rótulo de toque**
  (palheta × dedo) nos nomes; os captadores são performances separadas, não a
  mesma performance em duas captações.

## 2. Gate de chegada (arquivo)

O lote derivado foi montado com os nomes canônicos (o rótulo é o caminho) e
passou no gate:

```text
24 aceita(s), 0 reprovada(s) — manifesto em .../lote-cordas-01/manifest.tsv
```

- 8 notas limpas + 1 progressão limpa em `guitarra_limpa/`;
- 15 efeitos em `guitarra_efeito/`;
- os 2 avulsos ficaram **fora** do lote (um abaixo do piso de RMS; o outro sem
  rótulo e curto demais para o protocolo).
- A triagem musical (fonte × mix) foi rodada no lote; o resultado está no §5.

## 3. A regra de identidade no material

`mir_engine::identidade` foi rodada em cada arquivo do lote (exemplo
`identidade_dump`). O resultado é o **oposto** do esperado para guitarra:

| arquivo (notas limpas) | família | flatness do ataque | modulação | retenção |
|---|---|---|---|---|
| grave, braço | **Indefinido** | 0,0024 | 15 cents | 0,44 |
| grave, ponte | **Teclado** | 0,0011 | 11 | 0,80 |
| médio, braço | **Indefinido** | 0,0024 | 14 | 0,67 |
| médio, ambos | **Corda** | 0,0035 | 13 | 0,63 |
| médio, ponte | **Teclado** | 0,0021 | 13 | 0,45 |
| agudo, braço | **Teclado** | 0,0005 | 2 | 0,52 |
| agudo, ambos | **Teclado** | 0,0013 | 2 | 0,75 |
| agudo, ponte | **Teclado** | 0,0007 | 2 | 0,70 |

- **6 de 8 notas limpas viram `Teclado`**; 1 `Indefinido` e 1 `Corda`.
- A **mesma guitarra** muda de família com o **registro** e com o **captador**
  (grave/braço = Indefinido; médio/ambos = Corda; agudo/qualquer = Teclado). A
  invariância ao registro (aceite b) e ao microfone/captação (aceite c) **não
  se sustenta**.
- `ataque_ms` é **0 em todos** os arquivos: a subida é mais rápida que o quadro
  do envelope, então o ramo de teclado sustentado (≥200 ms) nunca dispara; quem
  decide é a flatness baixa + retenção alta.

### 3.1 Os efeitos

| efeito | família | flatness | modulação | retenção |
|---|---|---|---|---|
| distorção, ambos (3 tomadas) | **Corda** | 0,0038–0,0074 | 14–27 | 0,89–0,92 |
| big fuzz, ponte | Indefinido | 0,0003 | 48 | 0,94 |
| big fuzz + noise gate, ambos | Indefinido | 0,0027 | 37 | 0,92 |
| fuzz, braço | Indefinido | 0,0018 | 39 | 0,92 |
| overdrive, ambos (uma) | Indefinido | 0,0027 | 11 | 0,90 |
| bit fuzz, crunch, distorção braço/ponte, overdrive (8) | **Teclado** | 0,0001–0,0017 | 7–17 | 0,85–0,95 |
| progressão limpa | **Teclado** | 0,0000 | 9 | 0,72 |

**A distorção com os dois captadores é a única que vira `Corda`** — e é o
**efeito** que sobe a flatness, não o instrumento: a mesma guitarra limpa é
`Teclado`. O rótulo está medindo **produção**, não identidade. É a confirmação
direta da lição do épico: o ataque separa **ataque tonal × ruidoso**, e a
distorção é ruidosa.

### 3.2 As referências que já existiam

| arquivo | família | flatness | modulação | retenção |
|---|---|---|---|---|
| piano de sampler (`captura_sampletank_piano`) | **Teclado** | 0,0001 | 8 | 0,37 |
| piano acústico no microfone | **Indefinido** | 0,0024 | 8 | 0,12 |
| violão real, escala C3–C5 | **Corda** | 0,0134 | 7 | 0,48 |
| violão real no microfone | **Corda** | 0,0073 | 64 | 0,37 |
| **guitarra limpa (este lote)** | 6 Teclado / 2 Indefinido / 1 Corda | **0,0000–0,0035** | **2–15** | 0,44–0,95 |

A faixa da guitarra limpa **contém** a do piano de sampler e a do piano real; o
violão real fica acima. Ou seja: a regra separa **violão de verdade** de
guitarra limpa, mas **não separa guitarra limpa de teclado** — e escolhe
`Teclado` em vez de abster. O aceite (e) — abstenção — **falha** no material.

## 4. O teste de transferência (separador)

Dois testes, com o código de saída do `medir-transferencia.py`:

| par | treino | validação (gravação de fora) | mix | oráculo | leitura |
|---|---|---|---|---|---|
| limpa × efeito | +6,22 dB | **+6,55 dB** | +0,01 | +14,21 | **confundido por conteúdo** |
| overdrive × distorção (mesmo conteúdo) | +0,27 dB | **+0,37 dB** | +0,03 | +8,32 | **+0,34 dB sobre o mix: não separa** |

- O +6,55 dB do primeiro par é **notas × acordes**: a validação “limpa” é uma
  escala de notas e a “efeito” é uma progressão de acordes. O modelo aprende a
  diferença de **conteúdo**, não de efeito.
- Quando o conteúdo é o **mesmo** (overdrive × distorção, ambos progressões de
  acordes), a validação cai para **+0,37 dB** contra +0,03 do mix — **0,34 dB de
  ganho**, com oráculo +8,32. Na prática, **o separador não separa os efeitos**.
- Conclusão: o separador não é o caminho para “guitarra limpa × com efeito” neste
  material; e o +6,55 do par limpa × efeito **não** deve ser citado como sucesso.

## 5. Triagem musical (fonte × mix)

A triagem roda o separador de 6 stems e mede a fração de voz. Como o material é
guitarra solo, o esperado é **aceita**; o resultado por arquivo está em
`/tmp/triagem-lote-cordas.log` (a execução completa leva ~20 min para as 24
faixas). O que já se sabe:

- a primeira faixa (progressão limpa) deu **aceita**, voz **0,0%**, e a família
  medida **Teclado** — a mesma falha do §3;
- a triagem **não** transforma o material em identidade: ela só diz que é fonte
  isolada, não que instrumento é.

## 6. O que este material prova — e o que não prova

**Prova:**

1. O pipeline de chegada funciona nos arquivos do dono: **24/24 aceitos** no gate
   de arquivo, sem clip, sem silêncio, no formato certo.
2. A regra de identidade **não identifica guitarra limpa**: 6 de 8 notas viram
   `Teclado`; a mesma guitarra muda de família com registro e captador.
3. O rótulo `Corda` da distorção é **efeito**, não instrumento; o `Teclado` da
   limpa é **falso positivo**, não abstenção.
4. O separador **não separa overdrive × distorção** no mesmo conteúdo (+0,34 dB
   sobre o mix); o número alto do par limpa × efeito era conteúdo.

**Não prova:**

- **violão × guitarra** — não há violão no material;
- **registro agudo** — o arquivo “C5” soa C4–B4; não há C5–B5;
- **invariância ao toque** — não há rótulo de palheta × dedo;
- **invariância à captação** — não há DI + amp da mesma performance;
- **controle negativo do sampler na mesma cadeia** — não foi gravado neste lote;
- **identidade de instrumento em geral** — há **uma** guitarra, não ≥3
  instrumentos reais no mesmo registro.

## 7. O que os 2 próximos materiais precisam ter

Para os efeitos novos servirem ao E-002 (e não só ao separador):

1. **Notas, não progressões.** O mesmo bloco de **12 notas cromáticas** por
   registro (2 s de som + 1 s de silêncio), em **3 registros** (grave, médio,
   agudo). As progressões de acordes já existem; o que falta é a nota isolada
   com o efeito.
2. **Vibrato/bend explícito.** Uma tomada por efeito com uma nota sustentada e
   **bend/vibrato** de ~2 s. A modulação do material limpo é 2–15 cents; a
   evidência de corda do épico (54–84 cents) veio de bends/vibrato — sem esse
   gesto, a feature não tem sinal.
3. **Duas captações da mesma performance:** DI + amp (ou pedal DI + amp),
   simultâneas. Se só houver uma, declarar; sem isso não se mede invariância à
   captação.
4. **Referência limpa na mesma cadeia:** a mesma guitarra, sem pedal, nas mesmas
   notas e registros.
5. **Registro agudo de verdade:** C5–B5 **soando** (o “C5” atual soa C4–B4).
6. **Rótulo no nome:** `palheta`/`dedo` e `braço`/`ponte`, como no runbook.
7. **Se possível, um teclado/piano na mesma sala e cadeia** (mesmo que simples):
   é o controle negativo que falta para calibrar o falso positivo “guitarra limpa
   = Teclado”. Sem ele, a faixa de abstenção não tem o outro lado.
8. **Violão:** não há nylon; se aparecer um violão de aço emprestado, 9 tomadas
   dele fecham a metade acústica que o material não tem.

## 8. Próximo passo (o que eu faço com isso)

- **Não** ajustar limiar com 8 notas de uma guitarra: seria ajuste em poucos
  pontos e o número mentiria. A decisão é da **ADR-0019**, com as opções medidas:
  (a) faixa de **abstenção** para a sobreposição guitarra limpa × teclado;
  (b) feature nova (inarmonicidade/decaimento de parciais) que sobreviva ao DI
  limpo; (c) modelo; (d) usar a **fonte** (metadado/separador) em vez de prometer
  identidade pelo timbre.
- Com os 2 materiais novos: rodar o gate, a identidade e o par de transferência
  **com o mesmo conteúdo**; comparar com estas linhas de base.
- O que já está decidido: o rótulo atual **não** pode ser gate de produto para
  guitarra limpa; ele falseia `Teclado` onde deveria abster.
