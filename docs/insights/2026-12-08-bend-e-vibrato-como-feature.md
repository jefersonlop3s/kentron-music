# Bend e vibrato como identidade: a ideia é de mão única (2026-12-08)

**Origem:** o dono: *"Piano, as notas são contínuas, mesmo em solo.. nylon tem
bend e vibrato"*. É uma observação de física: o martelo não dobra a corda; a mão
do guitarrista dobra e vibra. Diferente do ataque (que media a mão **e** a
produção), a modulação de altura é **imune a ruído, sala e microfone**.

## Por que ela é estruturalmente **de mão única**

- **Presença de bend/vibrato** ⇒ é instrumento de corda (o piano não tem como).
- **Ausência** ⇒ **não conclui nada**: um piano e uma guitarra sem vibrato são
  indistinguíveis por esta feature.

Isso é **especificidade alta, sensibilidade variável** — o que serve a um gate
que nunca quer chamar guitarra de piano. Não serve para afirmar "é piano".

## As três tentativas (2026-12-08)

**1ª — `pyin`, vibrato periódico:** inconclusiva. Falha em polifonia (nylon e
guitarra ao vivo deram **zero** notas) e a resolução sai em degraus de ~10 cents
(o pedal faz o `pyin` saltar de nota).

**2ª — nota isolada + periodicidade 4,5–7,5 Hz:** separa cordas (43–67%) do
controle de aço (20%), mas **exclui o piano** (com pedal não existe nota isolada)
e **rejeita os bends** (são monotônicos, não periódicos) — a guitarra blues deu
**0%**.

**3ª — excursão de altura (p5–p95 em cents, sem exigir periodicidade):** é a que
decide. Estimador de F0 por autocorrelação com interpolação parabólica (~1 cent),
janela de 0,5 s, ataque descartado (30 ms):

| material | notas | excursão mediana | notas > 50 cents |
|---|---|---|---|
| guitarra LIMPA (Strat Tagima) | 100 | **57,6 cents** | 53% |
| guitarra com efeitos (OD+delay) | 52 | **84,2 cents** | 73% |
| violão NYLON + solo (*November Rain*) | 95 | **56,0 cents** | 53% |
| guitarra blues (Cort CR300) | 88 | **54,4 cents** | 53% |
| **piano acústico alemão** | 78 | **22,5 cents** | 31% |
| **piano SampleTank Berlin Grand** | 97 | **22,1 cents** | 31% |
| violão de aço SEM vibrato (escala) | 34 | **6,4 cents** | 9% |

**Cordas 54–84 cents × piano 22 cents** — separação de **2,5× na mediana**, e o
violão sem vibrato fica em 6,4. **Por nota há sobreposição** (31% das notas de
piano passam de 50 cents, por pedal/polifonia); a decisão é pela **mediana do
arquivo/stem**, como no ataque.

## Por que esta feature é diferente

- **É física, não produção**: a mão dobra e vibra a corda; o martelo não. Não
  depende de ruído, sala, microfone ou pedal.
- **O piano tem 22 cents reais** (cordas em uníssono levemente desafinadas dão
  batimento; o sample reproduz), e é por isso que ele não é zero.
- **De mão única, mas com número**: vibrato/bend **amplo** ⇒ corda; **estreito**
  ⇒ provavelmente piano; no meio, **abster**.

**Proposta de limiar** (a validar com mais arquivos): mediana de excursão
**< 35 cents** ⇒ teclado; **> 45 cents** ⇒ corda; **35–45** ⇒ abstenção.

## O vídeo pedagógico (2026-12-08): sem número novo

Vídeo de 11 min que organiza as famílias (saturação, dinâmica, modulação) e
explica a confusão de nomes — *"nem todo mundo entende a diferença entre
overdrive e distortion"*, *"entre vibrato e trêmulo"*. Ele **confirma o problema**
que medimos (OD 0,117 × distorção 0,108; o rótulo falado erra), mas **não dá
número**: a seção de demonstração é polifônica o bastante para o estimador fino
de F0 degenerar — a "modulação" medida sai **360–480 cents em todas as janelas**,
o que é **salto de nota**, não vibrato. É o mesmo modo de falha da primeira
tentativa, e a mesma regra: **não publicar número de material que o medidor não
sustenta**.

**O que ele vale:** a distinção conceitual que interessa à feature — **vibrato é
modulação de altura, trêmulo é modulação de amplitude** — e a confirmação de que
a confusão de nomes é real e não é do nosso medidor.
