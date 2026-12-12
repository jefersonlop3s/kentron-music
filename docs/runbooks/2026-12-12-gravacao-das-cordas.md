# Gravação das cordas para o E-002 — 36 tomadas

**Criado em 2026-12-12, por correção do dono:** o material que fecha o
[E-002](../epics/E-002-identidade-de-instrumento.md) é de **guitarras e violões**,
não de piano/orquestra. O plano de coleta de 2026-12-09 continua valendo para o
container e para os gates; este runbook fixa **o que gravar, como gravar e o que
cada tomada prova**.

**Resultado esperado:** 36 tomadas = **4 classes × 3 registros × 3 gestos**, cada
tomada com **duas captações simultâneas** quando o equipamento permitir. O total
de arquivos fica entre **36 e 72 WAV** de ~68 s (48 kHz/24 bits, mono), ≈ 0,7 GB.

---

## 1. O que a gravação tem de decidir

O E-002 já mediu cinco confundidores: registro, posição da mão/palheta, captação,
produção e o rótulo do sampler. As 36 tomadas existem para **separar o instrumento
desses confundidores**, não para somar minutos:

| pergunta | como as 36 respondem |
|---|---|
| **violão × guitarra** | mesmas notas e mesmos acordes nas quatro classes |
| **nylon × aço** | duas classes acústicas, mesmo gesto e registro |
| **limpa × com efeito** | a mesma guitarra limpa e processada, mesmo conteúdo |
| **o toque muda o rótulo?** | 3 gestos por classe, com pares controlados |
| **o registro muda o rótulo?** | as mesmas 12 notas em grave, médio e agudo |
| **o microfone/sala muda?** | duas captações da **mesma** performance |
| **sampler vira instrumento?** | controle negativo fora do lote (§9) |

**O que estas 36 NÃO provam:** piano/orquestra (não entram neste lote), separação
de mix (o material é fonte isolada) e generalização para gravações de outras
pessoas/salas — isso é o teste de transferência, com o número como critério.

---

## 2. As 4 classes e os 3 gestos

O rótulo é a **pasta** (o gate de chegada já conhece as seis pastas do plano; este
lote usa quatro). O gesto vai no nome do arquivo.

| classe (pasta) | instrumento | gesto 1 | gesto 2 | gesto 3 |
|---|---|---|---|---|
| `violao_nylon` | violão de nylon | dedo, mão na boca | dedo, mão no cavalete | palheta, mão na boca |
| `violao_aco` | violão de aço | dedo, mão na boca | palheta, mão na boca | palheta, mão no cavalete |
| `guitarra_limpa` | guitarra elétrica, limpa | palheta, captador do braço | palheta, captador da ponte | dedo, captador do braço |
| `guitarra_efeito` | a **mesma** guitarra, com pedal | overdrive | distorção | fuzz (ou overdrive + boost) |

Os pares controlados dentro de cada classe:

- **toque:** `violao_aco` gesto 1 × gesto 2 (dedo × palheta, mesma posição);
- **posição:** `violao_aco` gesto 2 × gesto 3 (mesma palheta, boca × cavalete);
- **captador:** `guitarra_limpa` gesto 1 × gesto 2 (mesma palheta, braço × ponte);
- **toque:** `guitarra_limpa` gesto 1 × gesto 3 (mesma posição, palheta × dedo);
- **efeito:** `guitarra_efeito` 3 efeitos, **mesma posição** (ponte) e mesmo gesto;
- **instrumento:** mesma nota/registro entre as quatro classes.

Se faltar uma classe, **não invente**: faça as 36 com as classes existentes,
acrescentando um quarto gesto declarado (ex.: nylon palheta no cavalete; aço dedo
no cavalete; limpa dedo na ponte; efeito com chorus/delay). O que não pode é
repetir a mesma gravação com outro nome.

---

## 3. A tomada: 68 s, sempre o mesmo conteúdo

Uma tomada = um arquivo contínuo. Nada de punch-in. Se uma nota falhar, regrave a
tomada inteira com o mesmo número.

| tempo | o que tocar | detalhe |
|---|---|---|
| **0:00–0:02** | silêncio | room tone; não encoste no instrumento |
| **0:02–0:38** | **12 notas isoladas** do registro | 2 s de som + 1 s de silêncio por nota (60 BPM: 3 batidas) |
| **0:38–0:50** | **4 acordes** | C · Am · Fmaj7 · G, uma palhetada/arpejo e deixar soar 2 s + 1 s de silêncio |
| **0:50–1:06** | **frase de 4 compassos** | arpejos C · Am · Fmaj7 · G, 8 notas por compasso, 60 BPM |
| **1:06–1:08** | **C final** | um acorde de C no tempo 1, deixado soar 2 s |

### 3.1 As 12 notas de cada registro

Toque **nesta ordem**, uma nota por evento, sem legato e sem vibrato intencional
(o vibrato natural da mão é permitido, mas não force):

| registro | notas |
|---|---|
| **grave** | E2 F2 F#2 G2 G#2 A2 A#2 B2 C3 C#3 D3 D#3 |
| **médio** | C4 C#4 D4 D#4 E4 F4 F#4 G4 G#4 A4 A#4 B4 |
| **agudo** | C5 C#5 D5 D#5 E5 F5 F#5 G5 G#5 A5 A#5 B5 |

Se o instrumento não tiver o traste da nota mais aguda, toque a mais aguda
disponível e **anote no log**; não pule o evento (o ritmo da tomada não muda).

### 3.2 Os acordes

Sempre as mesmas posições, em todos os registros e classes:

- **C** — `x32010`
- **Am** — `x02210`
- **Fmaj7** — `x33210`
- **G** — `320003`

Uma palhetada (ou arpejo) por acorde, 2 s de som, 1 s de silêncio. O bloco de
acordes é o material do **separador** (polifonia); o bloco de notas é o material
da **identidade** (nota isolada).

### 3.3 A frase

Quatro compassos a 60 BPM, arpejo de 8 notas por compasso, uma corda por vez:

| compasso | acorde | notas (8) |
|---|---|---|
| 1 | C | C4 E4 G4 C5 G4 E4 C4 E4 |
| 2 | Am | A3 C4 E4 A4 E4 C4 A3 C4 |
| 3 | Fmaj7 | F3 A3 C4 E4 C4 A3 F3 A3 |
| 4 | G | G3 B3 D4 G4 D4 B3 G3 B3 |

Depois, um **C** no tempo 1 do compasso seguinte, deixado soar 2 s. A frase é a
mesma em todas as tomadas — é o que permite comparar toque e instrumento sem
trocar a música.

---

## 4. As duas captações (simultâneas)

Cada tomada grava **duas fontes ao mesmo tempo**, para que a comparação de
captação use exatamente a mesma performance:

| classe | captação A (referência) | captação B (variação) |
|---|---|---|
| `violao_nylon` / `violao_aco` | microfone **perto**: 20–25 cm do 12º traste, levemente fora do eixo da boca | microfone de **sala** a 1,5–2 m, mesma altura; **ou** DI do pickup, se houver |
| `guitarra_limpa` | **DI** na entrada de instrumento, sem pedal | **amp + microfone**: dinâmico a 2–5 cm do falante, fora do centro; **ou** simulador de amp, declarado |
| `guitarra_efeito` | **saída do pedal** (DI), já processada | **amp + microfone** com o mesmo pedal na frente |

Se houver só uma entrada/microfone: grave só a captação A e **declare a limitação**
(a invariância de captação não será medida). Não grave as duas em momentos
diferentes fingindo que são a mesma performance.

**Cadeia:** interface → DAW, 48 kHz/24 bits, **mono por arquivo**, sem efeito no
master. O clique, se usar, só nos fones (nada de vazamento). Sem reverb, delay,
chorus, compressor, EQ ou limiter — exceto na classe `guitarra_efeito`, onde o
efeito **é** o rótulo e precisa ser declarado.

**Nível:** pico entre **−6 e −3 dBFS** na fonte mais forte (acorde). Nunca
normalize, nunca limite. Mesmo ganho de entrada em todas as tomadas da classe.

**Sala:** a mesma para todas as tomadas, sem vento, ar-condicionado, ventilador
ou telefone. Marque a posição do microfone com fita e não mova entre tomadas da
mesma classe.

---

## 5. As 36 tomadas, uma a uma

Cada linha é uma performance; cada performance gera **dois arquivos** (A e B).
O número é global e entra no fim do nome.

### 5.1 `violao_nylon` — 9 tomadas

| take | registro | gesto | arquivos |
|---|---|---|---|
| 01 | grave | dedo, boca | `violao_nylon_mic_grave_dedoboca_01.wav` · `violao_nylon_sala_grave_dedoboca_01.wav` |
| 02 | grave | dedo, cavalete | `violao_nylon_mic_grave_dedocavalete_02.wav` · `violao_nylon_sala_grave_dedocavalete_02.wav` |
| 03 | grave | palheta, boca | `violao_nylon_mic_grave_palhetaboca_03.wav` · `violao_nylon_sala_grave_palhetaboca_03.wav` |
| 04 | médio | dedo, boca | `violao_nylon_mic_medio_dedoboca_04.wav` · `violao_nylon_sala_medio_dedoboca_04.wav` |
| 05 | médio | dedo, cavalete | `violao_nylon_mic_medio_dedocavalete_05.wav` · `violao_nylon_sala_medio_dedocavalete_05.wav` |
| 06 | médio | palheta, boca | `violao_nylon_mic_medio_palhetaboca_06.wav` · `violao_nylon_sala_medio_palhetaboca_06.wav` |
| 07 | agudo | dedo, boca | `violao_nylon_mic_agudo_dedoboca_07.wav` · `violao_nylon_sala_agudo_dedoboca_07.wav` |
| 08 | agudo | dedo, cavalete | `violao_nylon_mic_agudo_dedocavalete_08.wav` · `violao_nylon_sala_agudo_dedocavalete_08.wav` |
| 09 | agudo | palheta, boca | `violao_nylon_mic_agudo_palhetaboca_09.wav` · `violao_nylon_sala_agudo_palhetaboca_09.wav` |

### 5.2 `violao_aco` — 9 tomadas

| take | registro | gesto | arquivos |
|---|---|---|---|
| 10 | grave | dedo, boca | `violao_aco_mic_grave_dedoboca_10.wav` · `violao_aco_sala_grave_dedoboca_10.wav` |
| 11 | grave | palheta, boca | `violao_aco_mic_grave_palhetaboca_11.wav` · `violao_aco_sala_grave_palhetaboca_11.wav` |
| 12 | grave | palheta, cavalete | `violao_aco_mic_grave_palhetacavalete_12.wav` · `violao_aco_sala_grave_palhetacavalete_12.wav` |
| 13 | médio | dedo, boca | `violao_aco_mic_medio_dedoboca_13.wav` · `violao_aco_sala_medio_dedoboca_13.wav` |
| 14 | médio | palheta, boca | `violao_aco_mic_medio_palhetaboca_14.wav` · `violao_aco_sala_medio_palhetaboca_14.wav` |
| 15 | médio | palheta, cavalete | `violao_aco_mic_medio_palhetacavalete_15.wav` · `violao_aco_sala_medio_palhetacavalete_15.wav` |
| 16 | agudo | dedo, boca | `violao_aco_mic_agudo_dedoboca_16.wav` · `violao_aco_sala_agudo_dedoboca_16.wav` |
| 17 | agudo | palheta, boca | `violao_aco_mic_agudo_palhetaboca_17.wav` · `violao_aco_sala_agudo_palhetaboca_17.wav` |
| 18 | agudo | palheta, cavalete | `violao_aco_mic_agudo_palhetacavalete_18.wav` · `violao_aco_sala_agudo_palhetacavalete_18.wav` |

### 5.3 `guitarra_limpa` — 9 tomadas

| take | registro | gesto | arquivos |
|---|---|---|---|
| 19 | grave | palheta, braço | `guitarra_limpa_di_grave_palhetabraco_19.wav` · `guitarra_limpa_amp_grave_palhetabraco_19.wav` |
| 20 | grave | palheta, ponte | `guitarra_limpa_di_grave_palhetaponte_20.wav` · `guitarra_limpa_amp_grave_palhetaponte_20.wav` |
| 21 | grave | dedo, braço | `guitarra_limpa_di_grave_dedobraco_21.wav` · `guitarra_limpa_amp_grave_dedobraco_21.wav` |
| 22 | médio | palheta, braço | `guitarra_limpa_di_medio_palhetabraco_22.wav` · `guitarra_limpa_amp_medio_palhetabraco_22.wav` |
| 23 | médio | palheta, ponte | `guitarra_limpa_di_medio_palhetaponte_23.wav` · `guitarra_limpa_amp_medio_palhetaponte_23.wav` |
| 24 | médio | dedo, braço | `guitarra_limpa_di_medio_dedobraco_24.wav` · `guitarra_limpa_amp_medio_dedobraco_24.wav` |
| 25 | agudo | palheta, braço | `guitarra_limpa_di_agudo_palhetabraco_25.wav` · `guitarra_limpa_amp_agudo_palhetabraco_25.wav` |
| 26 | agudo | palheta, ponte | `guitarra_limpa_di_agudo_palhetaponte_26.wav` · `guitarra_limpa_amp_agudo_palhetaponte_26.wav` |
| 27 | agudo | dedo, braço | `guitarra_limpa_di_agudo_dedobraco_27.wav` · `guitarra_limpa_amp_agudo_dedobraco_27.wav` |

### 5.4 `guitarra_efeito` — 9 tomadas

Mesma guitarra da classe anterior, **mesma posição de captador (ponte)**; o que
varia é o efeito. Declare pedal, knobs e ordem da cadeia no log.

| take | registro | efeito | arquivos |
|---|---|---|---|
| 28 | grave | overdrive | `guitarra_efeito_di_grave_od_28.wav` · `guitarra_efeito_amp_grave_od_28.wav` |
| 29 | grave | distorção | `guitarra_efeito_di_grave_dist_29.wav` · `guitarra_efeito_amp_grave_dist_29.wav` |
| 30 | grave | fuzz/boost | `guitarra_efeito_di_grave_fuzz_30.wav` · `guitarra_efeito_amp_grave_fuzz_30.wav` |
| 31 | médio | overdrive | `guitarra_efeito_di_medio_od_31.wav` · `guitarra_efeito_amp_medio_od_31.wav` |
| 32 | médio | distorção | `guitarra_efeito_di_medio_dist_32.wav` · `guitarra_efeito_amp_medio_dist_32.wav` |
| 33 | médio | fuzz/boost | `guitarra_efeito_di_medio_fuzz_33.wav` · `guitarra_efeito_amp_medio_fuzz_33.wav` |
| 34 | agudo | overdrive | `guitarra_efeito_di_agudo_od_34.wav` · `guitarra_efeito_amp_agudo_od_34.wav` |
| 35 | agudo | distorção | `guitarra_efeito_di_agudo_dist_35.wav` · `guitarra_efeito_amp_agudo_dist_35.wav` |
| 36 | agudo | fuzz/boost | `guitarra_efeito_di_agudo_fuzz_36.wav` · `guitarra_efeito_amp_agudo_fuzz_36.wav` |

---

## 6. Antes de gravar: checklist

**Instrumentos**

- [ ] violão de nylon afinado em 440 Hz;
- [ ] violão de aço afinado em 440 Hz;
- [ ] guitarra elétrica (uma basta; o captador é escolhido no gesto);
- [ ] cordas no ponto de uso (nem novas demais, nem mortas) — anote o tempo de uso;
- [ ] palhetas: **uma espessura só** por classe (anote marca/espessura);
- [ ] pedal de overdrive, distorção e fuzz (ou boost) — anote knobs;
- [ ] amp limpo (se houver) e microfone dinâmico.

**Captação**

- [ ] interface com **2 entradas simultâneas** (ou 1 mic + DI do violão);
- [ ] microfone(s), cabos XLR, pedestais, fita para marcar posição;
- [ ] fones para o clique (nunca caixa);
- [ ] DAW em 48 kHz/24 bits, projeto novo, master sem efeito;
- [ ] medidor de pico visível (alvo −6 dBFS no acorde mais forte).

**Sala**

- [ ] sem ar-condicionado, ventilador, telefone ou trânsito;
- [ ] mesma posição para todas as tomadas;
- [ ] instrumento e microfone marcados no chão/pedestal.

---

## 7. Log da sessão (obrigatório)

Grave `sessao.tsv` na raiz do lote, uma linha por **performance** (36 linhas),
com este cabeçalho:

```text
take	classe	captacao_a	captacao_b	registro	gesto	instrumento	cordas	palheta	mic_a	mic_b	amp	pedais	ganho	pico_dbfs	observacoes
```

- `instrumento`: marca/modelo (ex.: "violão Di Giorgio nylon");
- `cordas`: calibre e tempo de uso;
- `mic_a` / `mic_b`: modelo, distância, ângulo;
- `amp`: modelo e canal; `pedais`: modelo, knobs, ordem;
- `pico_dbfs`: o maior pico da tomada (o do acorde);
- `observacoes`: traste que faltou, ruído, corda desafinada, etc.

O log é o que permite repetir a medição depois; sem ele, uma tomada boa vira
arquivo anônimo.

---

## 8. Onde entregar

```text
~/Music/kentron-amostras/lote-cordas-01/
  violao_nylon/     (18 WAV: 9 tomadas × A+B)
  violao_aco/       (18 WAV)
  guitarra_limpa/   (18 WAV)
  guitarra_efeito/  (18 WAV)
  sessao.tsv
```

- WAV PCM, sem zipar, sem renomear depois;
- se só houver a captação A: 9 WAV por classe (36 no total), e o log declara;
- me diga o caminho quando terminar.

---

## 9. Controle negativo (fora do lote)

Para o aceite (d) do épico — “o sampler da mesma família deve ser rotulado
**sintético**, não como o instrumento” — grave **2 tomadas** do SampleTank
(`Steel String` e nylon) **pelo alto-falante, no mesmo microfone e na mesma
sala**, com o mesmo protocolo. Guarde em:

```text
~/Music/kentron-amostras/controle-sampler/
  sampler_steel_mic_medio_01.wav
  sampler_nylon_mic_medio_02.wav
```

Elas **não entram** nas pastas de treino; servem só para a prova negativa.

---

## 10. O que eu faço quando o lote chegar

1. **Gate de chegada (arquivo, imediato):**
   `python3 tools/ingerir_lote.py ~/Music/kentron-amostras/lote-cordas-01`
   — confere pasta/nome, WAV PCM, 44,1/48 kHz, ≥ 10 s, pico ≤ −3 dBFS, sem clip
   e RMS ≥ −50 dBFS; escreve `manifest.tsv` e reprova o lote se um arquivo falhar.
2. **Gate musical (fonte × mix):**
   `python3 tools/triagem_amostras.py --lote ... --separar`
   — como as tomadas são solo, o esperado é **aceita**; se alguma cair como mix,
   ouço antes de descartar.
3. **Split por gravação, nunca por recorte:** as tomadas de **gesto 3** de cada
   classe (03, 06, 09 · 12, 15, 18 · 21, 24, 27 · 30, 33, 36) ficam **fora do
   treino** — 12 performances / 24 arquivos — e as de gesto 1–2 treinam (24
   performances / 48 arquivos). Nenhum pedaço de uma tomada de validação entra no
   treino.
4. **Teste que decide:** `scripts/medir-transferencia.py` treina nas gravações de
   treino e valida nas de gesto 3; **o código de saída é o critério** (0 = passou
   de 0 dB; 1 = não passou; 2 = não deu para medir). Pares: nylon × aço, aço ×
   guitarra limpa, limpa × efeito.
5. **Regra de identidade:** rodo `mir_engine::identidade` nas tomadas de validação
   e reporto família, flatness de ataque, retenção e vibrato — com a **faixa de
   abstenção** onde a evidência não fecha.
6. **Relatório no épico:** o que passou, o que não passou e o que o lote **não**
   prova. Se a validação ficar ≤ 0 dB, a conclusão é **mais gravações** (outra
   sala, outro instrumento, outro dia), não mais ajuste no mesmo material.

---

## 11. Critério de sucesso (declarado antes de gravar)

- **Arquivo:** 36 performances aceitas no gate de chegada (ou 72 arquivos, se A+B).
- **Música:** todas aceitas como fonte isolada na triagem.
- **Generalização:** validação em gesto 3 **> 0 dB** nos três pares de classes.
- **Abstenção:** nylon que não fecha fica como **abstenção**, não como palpite.
- **Negativo:** o sampler é rotulado **sintético**, nunca como violão de aço.

Se o lote passar em tudo, o E-002 sai da fase de material e entra na ADR-0019 com
número; se não passar, o número diz **quanto** material falta.

---

## 12. O que não fazer

- Não usar backtrack, playalong, loop ou música ao fundo — é o defeito que
  contaminou o lote anterior.
- Não gravar música inteira: o conteúdo é o protocolo do §3.
- Não usar reverb/delay fora da classe `guitarra_efeito`.
- Não comprimir, limitar, normalizar, aplicar EQ ou redução de ruído.
- Não clipar (pico > −3 dBFS) nem gravar baixo demais (RMS < −50 dBFS).
- Não mudar microfone, ganho, cordas ou palheta no meio de uma classe.
- Não renomear os arquivos depois: o nome é o rótulo.
- Não misturar o controle do sampler nas pastas de treino.
