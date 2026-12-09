# Avaliação do refino por resíduo (`refinar_stems.py`) — 2026-12-09

**Proposta do dono (insight):** recalcular o resíduo `R = mix − voz − bateria −
baixo`, redistribuí-lo entre as stems fracas por **máscaras de Wiener**, usando as
estimativas apenas como **guia** (curta + 2 s), de modo que a soma volte a ser
exatamente a mix. Relato de **+3 dB de SDR** num teste sintético (cortes de
200 ms, troca de energia, vazamento e 1.105 amostras de desalinhamento).

## 1. O teste que faltava: verdade conhecida

Mistura sintética de **piano C8 + guitarra** (fontes isoladas, 20 s), separada
pelo `htdemucs_6s`; `drums/bass/vocals` como stems "boas", `piano/guitar/other`
como fracas. SDR contra a fonte verdadeira:

| stem | cru | refino (guia 2 s) | refino (`λ=0`) | mix | oráculo |
|---|---|---|---|---|---|
| teclado (piano) | +5,73 | +5,80 | **+6,22** | +0,36 | +12,63 |
| cordas (guitarra) | **+8,03** | +6,47 | +6,83 | −0,19 | +12,33 |

**O refino não melhora o conjunto:** o piano ganha no máximo **+0,49 dB** e a
guitarra **perde 1,2–1,56 dB** — uma stem que já era a melhor estimativa.

## 2. O teste de nulidade, como está, não testa nada

O script soma o erro de volta em `outros` **antes** de medir:

```python
saida["outros"] += residuo - sum(saida.values())
```

Com isso o "pico −331 dBFS" é o erro de ponto flutuante do próprio fechamento.
Medindo a soma **sem** esse ajuste: **−47,1 dBFS** — pequena, mas real. É o
mesmo defeito de método que o projeto já conhece: um teste que não pode falhar
não é teste.

## 3. Por que não melhora aqui

1. **O defeito é outro.** O guia de 2 s preenche **buracos no tempo** (cortes).
   O nosso defeito medido é **filtragem**: o piano perde 2–16 kHz, o órgão perde
   1–4 kHz. Desligar o guia longo melhora o resultado — confirmação de que ele
   não tem o que preencher e só borra.
2. **A re-mascaragem é limitada pelo guia.** A saída sai do mix pelas máscaras da
   estimativa; ela não pode **exceder** a qualidade do guia. Para a guitarra, o
   próprio stem do modelo já era o melhor; re-mascarar só trouxe vazamento do
   piano.
3. **As stems "boas" não são limpas.** Medido antes: ataque de guitarra vai para
   `drums` (9–21%) e o órgão para `bass` (46%). O resíduo tem buracos — mas o
   teste **sem subtrair** deu o mesmo número, então esse não foi o fator
   dominante neste caso.

## 4. Modelos propostos: pesquisa, não produto

O próprio insight declara os pesos do **BS-RoFormer SW** como
**CC-BY-NC-SA-4.0** — **NC**, fora do produto pela regra do projeto. O
**Mega 53** e o `becruily/mel-band-roformer-guitar` precisam da mesma checagem
antes de qualquer adoção; os SDR citados são do site deles, não medidos aqui.

## 5. Conclusão

- **Não adotar** o `refinar_stems.py` como está: ele ataca **cortes no tempo**, e
  o nosso defeito é **resposta em frequência**; no nosso material ele **custa**
  SDR na melhor stem.
- **O que já funciona** para o nosso defeito é a **compensação de presença**
  (A/B em nível igual, 3/3 nas músicas com teclado) e o **ganho por stem**.
- **O que daria ganho de verdade** é um **separador melhor** (licenciado) — o
  refino não substitui isso.

**Se ainda quisermos testar o refino em música real**, o caminho honesto é: usar
como guia um modelo **diferente** do que gerou as stems (senão é re-mascarar a
mesma estimativa), com `--lambda-longo 0`, e medir contra o MoisesDB (que tem
guitarra separada em violão/clean/distorcida e teclado em órgão/synth) — nunca
contra um sintético desenhado para o método passar.
