# Identidade de instrumento — estado consolidado (2026-12-08)

**O que este documento é:** o mapa do E-002 depois da sessão de 2026-12-08 —
decisão de produto, features medidas, o que está implementado, os gaps e o que
falta. Não substitui os docs de cada medição; aponta para eles.

---

## 1. A decisão de produto (o dono)

Três classes:

1. **Piano e/ou violão de nylon** — e, dentro dela, **órgão/pads** (1b).
2. **Guitarra limpa e/ou violão de aço.**
3. **Guitarra elétrica com efeito.**

A regra de produto que já existia continua: **violão × guitarra limpa =
abstenção**; **guitarra processada = "com efeito"**.

## 2. As features e a evidência

| feature | mede | evidência (2026-12-08) |
|---|---|---|
| **ataque** (flatness 0–20 ms) | ruído do ataque | piano/nylon **0,0000–0,0022** × violões **0,0030–0,0062**; o **violão de nylon** quebra (0,0001) |
| **modulação** (excursão de altura) | bend/vibrato | cordas **54–84 cents** × piano **22** × aço sem vibrato **6,4**; **nylon com solo 56** acerta |
| **retenção** (300 ms) | sustenta × decai | órgão **0,88–1,07** × piano **0,34–0,62** — **frágil** com pedal (o piano com pedal chega a 0,94) |
| **centroide + decaimento** | efeito | 4 pedais na mesma guitarra: centroide **722→681→516→425 Hz** (mais ganho, mais escuro); HF **não** ordena |
| **aterrissagem** (efeito) | ganho | dentro da tomada: **5,2×** (OD) e **17×** (distorção) de HF; sem limiar absoluto |

## 3. A regra (implementada)

```
retenção ≥ 0,70                              -> 1b teclado sustentado (órgão/pads)
modulação ≥ 45 cents                         -> 2 corda
ataque > 0,0028                              -> 2 corda
modulação ≤ 35 e ataque ≤ 0,0022             -> 1a piano / nylon
senão                                        -> Indefinido (abstenção)
```

**Medidor:** notas **isoladas** (a seleção faz o número — ver §5); com menos de
**3** notas isoladas, **abstém** (o pedal denso não permite medir decaimento).

**Implementação:** `mir_engine::identidade::classificar_familia` (pura, 11
testes) + `familia(audio)`. **Família 8 de 8** nos arquivos de referência:
piano alemão (1b), Berlin (1a) e órgão (1b) → **classe 1**; escala de aço,
guitarra limpa, com efeitos, nylon com solo e nylon base → **classe 2**.

## 4. Os gaps (declarados)

- **1a × 1b** é frágil: o piano **com pedal** sustenta a energia e cai em 1b
  como o órgão. As duas são **classe 1**, então o produto não muda; separar de
  verdade exige o **tempo de ataque** (piano 20 ms × órgão 700 ms) com janela
  limitada — a tentativa sem limite deu 20.000 ms e foi descartada.
- **Violão de nylon tocando base** (sem bend) cai como teclado — **gap aceito**
  pelo dono.
- **Classe 3** não tem limiar absoluto: o efeito é **relativo à mesma tomada**.
- **Pads não medidos.**
- **Violão de aço × guitarra limpa** não se separam (classe 2 fundida, por
  decisão).

## 5. O aprendizado de método (a lição que ficou)

1. **A seleção do material faz o número.** A mesma feature deu **0,43** em notas
   isoladas e **0,84** em todos os onsets. A divergência Rust × Python era
   seleção, não feature. → skill `medicao-sem-autoengano`, regra 16.
2. **Rótulo de origem não é verdade de treino** — o vídeo que dizia "distorção"
   mediu OD leve. → regra 17.
3. **A precondição se mede no material**: o piso de ruído pelo **mínimo
   espectral**, não pelo percentil de RMS (música contínua engana).
4. **Comparar condições iguais**: três vezes a sessão comparou mix × solo,
   tomadas com guitarras diferentes e rótulo × som; todas corrigidas e datadas.
5. **Feature de uma linha quebra**: o cue do efeito mudou de HF para centroide;
   o que sobrevive é sempre **relativo**.

## 6. O que falta / próximos passos

1. **Tempo de ataque com janela limitada** — separa 1a × 1b de verdade.
2. **Classe 3 com contexto ou modelo** — o efeito é relativo; um modelo treinado
   com os pares **medidos** (limpo × processado) é o caminho, com validação por
   arquivo.
3. **Material medido, não nomeado** — pares com corte conhecido, mais de um por
   classe.
4. **Pesquisas oficiais** — o dono vai trazer; avaliar contra o que está medido:
   licença dos pesos, reprodutibilidade, e se a feature proposta sobrevive ao
   material real (as três classes acima são o crivo).

## 7. O teste de atalhos (2026-12-08) — e por que a regra escapa

Inspirado no *Right for the Wrong Reasons*: antes de confiar no material rotulado,
testar se **propriedades triviais** separam as classes (o modelo aprenderia o
atalho, não o timbre). Janelas de 3 s, classe 1 (5 arquivos) × classe 2 (6):

| feature | AUC | leitura |
|---|---|---|
| **RMS (loudness)** | **0,995** | **atalho quase perfeito** — a classe 1 é mais alta |
| **fração de silêncio** | **0,026** (= 0,974 invertido) | **atalho** — a classe 2 tem mais silêncio |
| centroide | 0,388 | fraco |
| **flatness do ataque** | **0,815** | a nossa feature — mais fraca que o atalho **neste dataset** |

**Com loudness normalizada** (cada janela ÷ RMS) e **só janelas com som**
(silêncio ≤ 50%): a flatness do ataque **mantém AUC 0,815**; o silêncio residual
continua separando (0,026).

**Conclusão:**
- O **dataset está confundido**: loudness e silêncio separam mais que o timbre.
  Qualquer **classificador treinado** nele aprende o atalho — é o alerta do paper,
  e ele se aplica ao nosso material.
- A **regra implementada escapa por construção**: usa flatness (invariante à
  escala), modulação (altura) e retenção (razão) — **nenhuma** olha loudness ou
  silêncio absolutos. Por isso o 8/8 não é o atalho.
- Para **treinar** um modelo no futuro: normalizar loudness, igualar a fração de
  silêncio por classe e **validar por arquivo** — senão o número mente.

## 8. O tempo de ataque e a abstenção do órgão (2026-12-08)

Implementado o **tempo de subida** (10%→pico, **limitado a 250 ms**) como a
feature que separa 1a de 1b. Regra: **subida ≥ 200 ms ⇒ 1b** (órgão/pad; a
amostra dá 700 ms, o piano 20 ms). Isso corrige o caso que a retenção enganava:
o **piano com pedal** sustenta (retenção 0,94) mas tem ataque rápido → **1a**.

**A observação do dono fechou o caso do órgão:** o Roland tem **distorção,
modulação e roda** — ataque rápido *e* modulação de 52 cents, como uma guitarra.
Medido: retenção 0,75, modulação 52, ataque 0,0247. O motor agora **abdica**
(modulação alta **com** retenção ≥ 0,60 é ambígua: guitarra com sustain × órgão
com Leslie); as guitarras medidas param em 0,54.

**Resultado nos arquivos de referência:**

| material | família |
|---|---|
| piano alemão (com pedal) | **1a** ✔ (antes caía em 1b) |
| piano Berlin | **1a** ✔ |
| **órgão Roland (roda/distorção)** | **Indefinido** ✔ (abstenção honesta) |
| escala de aço, guitarra limpa, com efeitos, nylon com solo | **2** ✔ (4/4) |

Isto é o que o dado sustenta: **6 acertos e 1 abstenção** — em vez de forçar o
órgão na classe 2.
