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

## 1.1 Os 4 materiais novos (mesma pasta, 15:14–15:35)

Depois do primeiro lote, o dono acrescentou **4 arquivos**: **2 de violão** (a
classe acústica que faltava) e **2 cadeias de efeito** de guitarra.

| arquivo | conteúdo | duração | pico | canais |
|---|---|---|---|---|
| `Violão_E2.wav` | **notas** (143 eventos, 39% de silêncio, gap 1,42 s) | 225,8 s | **−0,9 dBFS** | áudio só no **L**; R a −83,9 |
| `Violão_C_Am_Fmaj7_G.wav` | **acordes** (C · Am · Fmaj7 · G) | 120,7 s | **0,0 dBFS** (3 amostras no teto) | áudio só no **L**; R a −85,7 |
| `Material_Compressor_EQ_Band_Phaser_Ampli_Clean.wav` | cadeia **compressor + EQ + phaser + amp limpo** | 288,9 s | −4,3 | dual mono (0,999) |
| `Material_Compressor_Distortion_EQ_Band_Phaser_Ampli_Clean.wav` | a mesma cadeia com **distorção** | 334,3 s | **−2,6** | dual mono (0,999) |

**Corpus de violões (revisão de 2026-12-12):** a pasta ganhou **77 m4a** (262
min): **52 demonstrações solo de violão** (nylon e aço, cru × amp, stroke ×
arpejo), **13 falas/aulas**, **1 mix** (02) e **5 piano/teclado** (3 solo; 2 mix
que a triagem pegou). Validação completa de **58** (55 violões + 3 piano). **Regra anterior
(2026-12-08):** 37 `Corda` / **13 `Teclado`** / 8 `Indefinido`; **12 dos 13
`Teclado` eram cordas**. **Regra abstinente (2026-12-12, aplicada):** **37
`Corda` / 1 `Teclado` / 19 `Indefinido`**; **0 cordas → `Teclado`** e **0 piano →
`Corda`**. Os 19 strokes de aço seguem `Corda`; o nylon cru e o arpejo agora
**abstêm**; o nylon com efeito vira `Corda`. **Material
próprio do dono** (publicado), **treino interno**; não se publicam dados nem
nomes de obras; o rótulo é instrumento x (cover/interpretação só com referência).
A fonte é AAC lossy, então o lote próprio segue melhor pelo áudio. Catálogo em
[Corpus de violões](2026-12-12-corpus-de-violaos.md).

**Análise completa do arquivo com distorção/phaser:** em
[Análise do material distortion/phaser](2026-12-12-analise-do-material-distortion-phaser.md).
Resumo: o gate reprova por pico (−2,6 dBFS), mas o defeito maior é o
**master comprimido** — LRA 1,1 LU, **nenhuma janela < −40 dBFS** (a mais baixa
−33,1), hum de 60 Hz **+9 dB** no trecho mais quieto, e o “vocal” de 4,4% é
**vazamento** da guitarra (similaridade espectral 0,769; a cadeia limpa tem
−67,9 dBFS nesse stem). A regra o lê como `Indefinido` (modulação 48; retenção
0,87); a cadeia limpa é `Corda` (20; 0,39). O arquivo é **caso de borda**, não
fonte de treino.

**Informado pelo dono (2026-12-12):** o violão é de **aço** e foi gravado **direto
em linha (DI), sem amplificador**; as duas gravações de violão são **escalas em um
arquivo e os acordes em C maior** no outro. As primeiras levas de guitarra foram
feitas **na mesma performance**; as durações diferentes (108/212/60 s) não
permitem confirmar isso pelo arquivo, então fica como informação, não como
medida.

- Os dois violões têm o **canal direito praticamente mudo** (−84 dBFS): são
  **mono no L**, não estéreo de dois microfones. Se a interface gravou dois
  microfones, o segundo não chegou.
- O violão de acordes tem **3 amostras no teto** (clip digital) e pico 0,0; o de
  notas está a −0,9 dBFS (sem clip, mas sem headroom).
- As duas cadeias são **progressões densas** (600–860 onsets, sem silêncio),
  não escalas de notas; o par limpo × distorção é o mesmo material por cadeias
  diferentes, mas em **performances separadas** (durações diferentes).
- O `Violão_E2` é a **primeira gravação acústica** do E-002: a regra o lê como
  **`Corda`** (flatness 0,0047; modulação 9; retenção 0,44; 82 notas). A
  progressão de violão também: `Corda` (flatness 0,0918; 89 notas).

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

### 2.1 O gate nos 4 novos

```text
1 aceita(s), 3 reprovada(s)
  ✘ violao_aco/violao_aco_chords_medio_02.wav: 3 amostras no teto (clip digital); pico -0.0 dBFS (> -3)
  ✘ violao_aco/violao_aco_notas_grave_01.wav: pico -0.9 dBFS (> -3)
  ✘ guitarra_efeito/guitarra_efeito_chaindist_04.wav: pico -2.6 dBFS (> -3)
```

- **Só a cadeia limpa passa** (−4,3 dBFS). Os três outros precisam ser
  **regravados com pico em −6 dBFS** (ou menos); atenuar depois não recupera o
  clip das 3 amostras nem o headroom perdido, e o lote oficial não os aceita.
- Os 4 foram analisados **para diagnóstico** (as features de identidade são
  invariantes a nível); eles **não** entram no lote de treino até a regravação.
- O gate **não** olha o balanço dos canais: um estéreo com o R mudo passa como
  "2 canais". Fica registrado como limitação do gate (o arquivo é mono no L).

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

### 3.3 Os 4 novos na regra

| arquivo | família | flatness | modulação | retenção | notas |
|---|---|---|---|---|---|
| violão, notas | **Corda** | 0,0047 | 9 cents | 0,44 | 82 |
| violão, acordes | **Corda** | 0,0918 | 9 | 0,43 | 89 |
| cadeia limpa (compressor/EQ/phaser/amp) | **Corda** | 0,0131 | 20 | 0,39 | 201 |
| cadeia com distorção | **Indefinido** | 0,0257 | 48 | 0,87 | 283 |

- O **violão é `Corda`** — a classe acústica que faltava finalmente tem
  evidência; o par violão × guitarra limpa passa a existir.
- **O violão foi DI, sem amplificador, e ainda assim é `Corda`**; a guitarra
  limpa, também em DI, é `Teclado`. O que separa não é o amplificador: é o ataque
  do piezo do violão, que tem mais ruído de contato que o captador da guitarra
  limpa. O DI não “apaga” o violão.
- Mas a **guitarra limpa continua `Teclado`** (§3): a regra distingue os dois
  **com o rótulo errado** no segundo. O produto queria **abstenção** para
  violão × guitarra limpa, e o que sai é `Corda` × `Teclado`.
- A **cadeia limpa** (compressor + EQ + phaser + amp) vira `Corda`; a **cadeia
  com distorção** vira `Indefinido` (modulação 48, retenção 0,87). O rótulo muda
  com a **produção**, não com o instrumento — a distorção não é “mais corda” que
  a limpa.

### 3.4 A distribuição por nota (e por que um limiar não resolve)

Flatness de ataque por nota (janela de 20 ms no onset, mesma escala do motor):

| arquivo | p10 | **p50** | p90 |
|---|---|---|---|
| piano de sampler | 0,0001 | **0,0009** | 0,0061 |
| piano acústico no microfone | 0,0009 | **0,0074** | 0,1217 |
| guitarra limpa (E2) | 0,0002 | **0,0025** | 0,0154 |
| violão (E2) | 0,0006 | **0,0146** | 0,1314 |
| violão real (escala antiga) | 0,0003 | **0,0432** | 0,1430 |
| violão no microfone (antigo) | 0,0012 | **0,0137** | 0,0816 |
| cadeia limpa | 0,0007 | **0,0080** | 0,0386 |
| cadeia com distorção | 0,0022 | **0,0209** | 0,0518 |

- A **mediana** separa violão (0,0146) de guitarra limpa (0,0025) por **~6×** —
  é o que sustenta o `Corda` do violão.
- Mas o **piano real** fica em **0,0074**, *entre* os dois; o **p90 da guitarra**
  (0,0154) cruza a **mediana do violão**; e o **p10 do violão** (0,0006) está na
  faixa do piano de sampler. **Não existe um limiar único** que separe as três
  classes: é a sobreposição que o épico já tinha medido, agora com o violão
  presente.
- A janela do **agregado** (pico, 20 ms) e a do **protocolo** (ataque, 20 ms)
  não são a mesma; a escolha muda o rótulo da guitarra limpa. Qual é a certa é
  decisão da **ADR-0019**, não um ajuste de limiar com 8 notas.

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

A triagem rodou o separador de 6 stems nas 24 faixas: **24/24 aceitas**, **0
mix**, **0 suspeita**; a fração de voz ficou entre **0,0% e 0,8%** (guitarra
solo). A distribuição de família é a mesma do §3 (15 `Teclado`, 6 `Indefinido`,
3 `Corda`), inclusive na progressão limpa (voz 0,0%, `Teclado`).

**Lote 2 (os 4 novos):** 3 aceitas e 1 **suspeita** — a cadeia com distorção deu
**voz 4,4%** (faixa 4–8%, “ouvir antes de aceitar”); o violão de notas 0,7%, o de
acordes 0,0% e a cadeia limpa 0,5%. A distorção precisa de escuta antes de entrar;
o violão está confirmado como fonte isolada.

A triagem confirma o que ela mede — **fonte isolada** — e não transforma o
material em identidade: ela não diz que instrumento é, e a família que ela
imprime é a regra do §3.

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
5. O **violão** (notas e acordes) é lido como **`Corda`** — a classe acústica
   finalmente tem evidência; o par violão × guitarra limpa existe.

**Não prova:**

- **violão × guitarra com o rótulo certo** — há **um** violão e **uma** guitarra;
  o violão sai `Corda`, mas a guitarra limpa sai `Teclado` (falso positivo), e não
  há ≥3 instrumentos reais no mesmo registro;
- **registro agudo** — o arquivo “C5” soa C4–B4; não há C5–B5;
- **invariância ao toque** — não há rótulo de palheta × dedo;
- **invariância à captação** — os violões têm o **R mudo** (mono no L); não há
  DI + amp da mesma performance;
- **controle negativo do sampler na mesma cadeia** — não foi gravado neste lote;
- **identidade de instrumento em geral** — há **dois** instrumentos (violão e
  guitarra), não ≥3 no mesmo registro.

## 7. O que ainda falta (depois dos 4)

1. **Os 3 que o gate reprovou não serão regravados** (decisão do dono): eles
   ficam como **diagnóstico** (canal L; as features são invariantes a nível) e
   **não entram no lote oficial**. O material novo que o dono vai enviar é que
   entra; o gate continua valendo para ele.
2. **Violão em 3 registros e gestos.** Há **um** arquivo de notas (E2) e **um**
   de acordes; o runbook pede 3 registros × 3 gestos por classe. O violão é de
   **aço ou nylon?** O nome não diz; a energia >2 kHz (0,047 nas notas) fica na
   fronteira — confirmar o material antes de rotular a classe.
3. **Cadeias de efeito em notas, não em progressões.** As duas `Material_...`
   são progressões densas (600–860 onsets), úteis ao separador, mas **não** à
   identidade; falta a escala de 12 notas por registro **com cada cadeia**.
4. **Referência limpa de verdade.** A cadeia “limpa” tem compressor + EQ +
   phaser + amp; para isolar o efeito, falta a mesma guitarra **sem pedal**.
5. **Vibrato/bend explícito** — a modulação do material limpo é 2–15 cents; a
   evidência de corda do épico (54–84 cents) veio de bends/vibrato.
6. **Registro agudo de verdade:** C5–B5 **soando** (o “C5” atual soa C4–B4).
7. **Rótulo no nome:** `palheta`/`dedo` e `braço`/`ponte`, como no runbook.
8. **Teclado/piano na mesma cadeia** (mesmo que simples): é o controle negativo
   que falta para calibrar o falso positivo “guitarra limpa = Teclado”. O piano
   real antigo (0,0074 de flatness) já mostra que ele cai **entre** guitarra e
   violão; sem o controle na mesma cadeia, a faixa de abstenção não fecha.

## 8. Próximo passo (o que eu faço com isso)

- **Não** ajustar limiar com 8 notas de uma guitarra: seria ajuste em poucos
  pontos e o número mentiria. A decisão é da **ADR-0019**, com as opções medidas:
  (a) faixa de **abstenção** para a sobreposição guitarra limpa × teclado;
  (b) feature nova (inarmonicidade/decaimento de parciais) que sobreviva ao DI
  limpo; (c) modelo; (d) usar a **fonte** (metadado/separador) em vez de prometer
  identidade pelo timbre.
- Com os 4 novos, o **violão** entra como `Corda` e dá o outro lado que faltava;
  mas a **guitarra limpa continua `Teclado`**, e o **piano real** (0,0074) cai
  entre os dois. A sobreposição é a medida, não um acidente: nenhum limiar único
  separa as três classes.
- O próximo passo concreto é **regravar os 3** que o gate reprovou (violão de
  notas, violão de acordes, cadeia com distorção) com pico em −6 dBFS e os dois
  canais; depois, as **notas** com cada cadeia e os 3 registros do violão.
- O que já está decidido: o rótulo atual **não** pode ser gate de produto para
  guitarra limpa; ele falseia `Teclado` onde deveria abster.
