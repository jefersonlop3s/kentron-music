# O timbre do baixo — as features que separam de bumbo, guitarra e piano

**Data:** 2026-12-04
**Origem:** o dono: *"extrair o baixo assim, limpo, precisa de o motor entender de
timbre"* e *"o stem que separa a guitarra está separando o piano"*. Os áudios de
2026-12-03 (*Naves Imperiais* limpo × Moises; *Base2* banda × só baixo — este
último é o baixo **puro**, a verdade).
**Método:** `tools/bench/timbre_do_baixo.py` — envelope harmônico (h2–h6 sobre a
fundamental, dB), HNR (harmônicos/total), flatness, centroide, sustentação
(RMS 300 ms/pico) e espaçamento de onsets, com o F0 do `pyin`.
**Status:** features medidas; o **gate de timbre** é hipótese a calibrar.

---

## 1. A tabela

| arquivo | F0 | h2 | h3 | h4 | h5 | h6 | HNR | flat | cent | sus |
|---|---|---|---|---|---|---|---|---|---|---|
| **so_bass (Base2, verdade)** | 49,3 | **−4,5** | **−3,8** | −9,0 | −17,3 | −25,0 | **0,63** | 0,000 | **229** | **0,63** |
| Base2 bass (demucs) | 34,5 | −1,5 | −5,1 | −10,6 | −14,8 | −17,8 | 0,76 | 0,000 | 368 | 0,74 |
| Base2 drums | 31,4 | −1,2 | −4,8 | −10,5 | −16,7 | −20,1 | 0,76 | 0,001 | **2358** | **0,38** |
| Base2 guitar | 58,6 | **+1,2** | −0,2 | −0,6 | −4,2 | −5,1 | **0,21** | 0,000 | 1183 | 0,59 |
| Base2 piano | 34,3 | +0,9 | +1,4 | +0,5 | +0,1 | −0,5 | **0,23** | **0,040** | **2342** | 0,51 |
| Naves limpo | 69,3 | −7,3 | −6,3 | −10,6 | −16,5 | −16,7 | 0,46 | 0,000 | 787 | 0,85 |
| **Naves Moises** | 62,5 | **−30,3** | **−22,7** | −40,0 | −43,2 | −53,7 | 0,86 | 0,000 | **91** | 0,83 |
| Tudo é Teu bass (demucs) | 49,0 | −8,7 | **−15,3** | −19,1 | −22,7 | −22,8 | 0,87 | 0,000 | 368 | 0,81 |
| Tudo é Teu guitar | 49,0 | **+9,7** | **+11,6** | +11,6 | +4,9 | +7,0 | 0,28 | 0,003 | 1713 | 0,71 |
| Tudo é Teu piano | 49,0 | −2,0 | −2,6 | −3,2 | −2,4 | −2,1 | **0,07** | **0,061** | **2751** | 0,85 |

## 2. O que separa

1. **O corte do Moises é o colapso do envelope harmônico.** O limpo tem h2 −7,3 e
   h3 −6,3; o Moises, **h2 −30,3 e h3 −22,7** (23–24 dB abaixo), com o centroide
   caindo de 787 para **91 Hz**. Ele não "corta um pouco": deixa a fundamental e
   mata o timbre. É o que o baixista ouviu.
2. **A assinatura do baixo:** h2 e h3 **fortes e próximos** (a verdade −4,5/−3,8;
   o limpo −7,3/−6,3), o **centroide baixo** (229/787), o HNR 0,46–0,63 e a
   **sustentação** (0,63). O terceiro harmônico é o que o bumbo perde.
3. **Contra o bumbo:** o **h3−h2** (baixo **+0,7**; drums **−3,6**) e a
   **sustentação** (0,63 × **0,38**). O **HNR não separa** (o bumbo dá 0,76, mais
   que o baixo) — a periodicidade do bumbo engana.
4. **Contra a guitarra:** o **HNR** (0,21–0,28 × 0,63) e o **centroide**
   (1183–1713 × 229), com o h2/h3 **positivos** (os harmônicos acima da
   fundamental).
5. **Contra o piano:** a **flatness** (0,040–0,061 × 0,000), o HNR (0,07–0,23) e
   o centroide (2342–2751).

## 3. O que o nosso separador faz com o timbre

- **Base2** (mesma música da verdade): o bass do demucs é **mais brilhante** que
  a verdade (h5 −14,8 × −17,3; h6 −17,8 × −25,0) e o F0 cai para **34,5 Hz**
  (a verdade 49,3) — ele **vaza** o grave/agudo de outro instrumento.
- **Tudo é Teu**: o bass do demucs é **mais opaco** (h3 **−15,3** × a verdade
  −3,8) — o separador **come** o terceiro harmônico. O timbre não é o do baixo,
  nem quando o rótulo "bass" está certo.
- É a confirmação do que o dono viu: a separação não é **identidade**; o rótulo
  não garante o instrumento, e o conteúdo muda o timbre.

## 4. O gate de timbre (hipótese)

Um baixo passa quando: **centroide < 900 Hz**, **HNR > 0,40**, **h2 ≥ −12 dB** e
**h3 ≥ −12 dB**, **h3−h2 ≥ −2**, **sustentação > 0,50**, **flatness < 0,01**, e o
**h5/h6 não são nem mortos nem brilhantes** (h5 entre −25 e −10; h6 ≤ −10).

- **Passam:** a verdade e o Naves limpo. O demucs do Base2 passa no h2/h3, mas o
  F0 e o h6 mostram o vazamento — o gate pega o excesso, não o rótulo.
- **Reprovam:** o Moises (h2/h3 mortos), o bumbo (h3−h2 e sustentação), a
  guitarra (HNR/centroide/h2 positivo) e o piano (flatness/HNR/centroide).
- **O demucs do Tudo é Teu reprova no h3** (−15,3): o próprio separador não
  entrega o timbre do baixo.

**Limite declarado:** as features vêm de **duas músicas e quatro stems**; o F0 é
do `pyin` (outro estimador, não a verdade); o Base2 é a verdade, o Tudo é o
demucs sem verdade própria. O gate é **hipótese** até mais referências de baixo
(as do dono) e a validação nota a nota no `so_bass`.

## 5. O próximo

1. **Implementar o gate + a linha por quadro** (não o segmento) e medir no
   `so_bass`: quantas notas passam, com que confiança, e onde o gate rejeita o
   baixo verdadeiro.
2. **A banda 30–400** com a porta de timbre no agudo (onde o baixo é
   guitarra/teclas).
3. **Mais referências de baixo** para calibrar os limiares (as do baixista).
4. **E-002 (identidade de instrumento)** para os rótulos dos stems: o app não
   pode exibir "guitarra" quando o conteúdo é piano.

## 6. A linha implementada e medida (2026-12-04)

O motor ganhou a **banda 30–400 Hz**, o `Timbre` por quadro (h2/h3/centroide), a
**linha** (corridas de quadros com a mesma nota) e o **gate** (HNR ≥ 0,40,
centroide ≤ 900, h2/h3 ≥ −12 dB, h3−h2 ≥ −2, sustentação ≥ 0,50).

Medido no **`so_bass`** (a verdade, 356,75 s analisados):

- **257 notas**, cobrindo **40,7 s de 178,5 s** da verdade (**23%**); duração
  mediana **0,14 s** — a linha está **fragmentada**.
- Contra o `pyin`, **21,2%** de classe certa (17,6% com a oitava).
- O gate **passa os fragmentos**; a confiança (HNR) mediana é **0,42** — no
  limite do 0,40. Ele não é o gargalo.

**O gargalo é o detector, não o gate.** A janela de 4096 a 44,1 kHz dá
**10,77 Hz/bin**; um semitom do baixo em 49 Hz tem **2,9 Hz**, e o 4º harmônico
(11,6 Hz) está no limite. A nota por quadro oscila (classe/oitava) e as corridas
quebram; a linha vira fragmento. O gate, calibrado nas features do Python
(envelope do quadro inteiro), no Rust usa a `tonalidade` da **banda** — margem
fina.

**Próximo:** (1) a janela/análise dedicada ao grave (maior janela ou os
harmônicos) + o tracking (suavização/Viterbi) + a fusão de notas curtas;
(2) recalibrar o gate no próprio Rust contra o `so_bass`; (3) só então a linha —
e a inversão depois dela.

## 7. O experimento da janela e do tracking (2026-12-04)

Tentei as duas peças do plano e **medi** contra o `so_bass`:

| variante | notas | cobertura | classe |
|---|---|---|---|
| **baseline** (4096, per-frame, MIDI) | **257** | **40,7 s** | **21,2%** |
| 8192 (per-frame, MIDI) | 37 | 10,4 s | 20,0% |
| 4096 + Viterbi binário + classe | 195 | 35,6 s | 21,4% |
| 8192 + Viterbi + classe | 19 | 6,6 s | 0,0% |
| 4096 + Viterbi por **classe** (contínuo, oitava pelo grave) | 182 | 34,7 s | 20,8% |

**As variantes pioraram.** A **8192** derruba a cobertura (37 notas/10,4 s): o
`para_cada_pico` (piso de 30% do máximo do quadro) e a janela de 186 ms
cortam/borram o ataque — a nota some. O **Viterbi binário** (candidatos a 1,0 +
penalidade 0,35) fica **pegajoso**: a nota só muda quando a antiga sai da margem,
e a linha vira trechos longos da nota errada (0% no 8192). O **Viterbi por
classe** (emissão contínua, troca de classe 0,35, oitava pelo grave) também
**não bateu** (182 notas/34,7 s/20,8%): o ganho da continuidade não compensa o
que o gate e o detector perdem. **O baseline fica.**

**O próximo:** o Viterbi com a **força da emissão** (não binária) e a **transição
por classe** (a oitava não é troca de nota), com o **onset** (a nota nova paga no
ataque); o **piso** do `para_cada_pico` para a 8192 (ou uma análise dedicada ao
grave); e o gate recalibrado no Rust. O baseline fica até uma variante bater
21,2% / 40,7 s.
