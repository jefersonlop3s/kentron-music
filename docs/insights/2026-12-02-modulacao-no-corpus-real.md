# O mapa de tons no nosso corpus: a cantata funciona, o laço não (2026-12-02)

**Data:** 2026-12-02
**Origem:** script `modulacao.py` e o estudo de subidas de tom do dono; pedido de
testar no material que temos (blues, rock, gospel) — não só na cantata.
**Scripts:** `tools/bench/modulacao.py` (do dono) + `tools/bench/corpus_modulacao.py`.
**Status:** medição; **não há anotação de seção nem verdade de tom** no nosso
acervo — os mapas são **candidatos**, não veredito.

---

## O demo se reproduz

Os **7/7 casos sintéticos** do dono rodam como ele descreveu: subida de +1 e +2,
tonicização (2 compassos, sem modulação), modulação com material novo, relativo
menor, ruído 0,35. A afinação por seção também: −25 → −24,4; +30 → +30,2 cents.

## O que acontece no nosso material

**Nas duas faixas sem mudança de tom, o mapa acerta:**

| faixa | seções | mapa |
|---|---|---|
| Rendido Estou | 1 | D maior (c.1–64) |
| Tudo é Teu | 1 | G maior (c.1–40) |

**Nas faixas com material mais variado, ele **sobre-segmenta** e transforma o
laço harmônico em "modulação":**

| faixa | seções | o que o mapa diz |
|---|---|---|
| Agnus Dei | 7 | C → Am (5 c.) → C → G (5 c.) → C → F → F lídio → C |
| Faz Chover | 5 | G (4 c.) → D → A mixolídio → E → C#m |
| Great Flood (blues) | 6 | G → C → G → C → G → G |
| Just 'Cos… | 6 | B → A → B → D → B → E |
| Get Back My Tomorrow | 2 | E dórico → E blues maior |

O padrão é claro: **o `I–IV–V` do blues vira "modulação"** (G → C → G), e as
seções têm 4–7 compassos. A confiança do tom por bloco fica em **0,10–0,30** e a
`chegada` em **0,26–0,43**.

## O diagnóstico

1. **A novidade tonal (limiar 0,6) dispara a cada troca de acorde** num mix
   estático — não só na fronteira de seção.
2. **O tom de um bloco de 4–7 compassos é ruído**: o croma é do mix inteiro e a
   confiança fica abaixo de 0,3 em quase todo bloco.
3. **A `chegada` é calculada e não é portão.** O doc do dono diz que a mudança se
   valida por "duração mínima **e** cadência de chegada"; o código só **reporta**
   a chegada — não aceita nem rejeita. E, neste material, ela é baixa até nas
   faixas sem modulação (0,26–0,43), então **não serve de portão como está**.
4. **A chave pós-corte não tem persistência**: o caminho faz G → C → G → C, que é
   o laço, não uma mudança que se sustenta.

## O que funcionou

- **O deslocamento entre seções repetidas** é o sinal robusto: nas repetições
  reais, `score` **0,84–0,98** e margem **0,4–0,8** (Agnus +5; Faz Chover +2).
- **Os alertas M01/M02/M03 trabalham**: marcaram as seções de 4–7 compassos como
  "pode ser excursão", a confiança baixa como "pouca confiança" e a divergência
  entre o deslocamento da repetição e o intervalo entre tons como "um dos dois
  tons está errado". É o que impede o mapa de mentir com cara de certeza.

## O que eu mudaria

1. **Portão de persistência**: um tom novo só vale se sobreviver a **≥ 8
   compassos** e não voltar ao anterior em menos de 8 (hoje 4 basta, e o caminho
   flipa).
2. **Portão pela repetição**: para cantata, a subida **repete uma seção
   transposta**; o laço do blues não repete — usar o `score` da repetição como
   condição, não só como enfeite.
3. **A `chegada` precisa de outra definição** neste material (a última janela
   contém o `V` do laço): medir a chegada **na tônica depois do V**, não a massa
   dos últimos 2 compassos.
4. **Para blues/jazz**, o módulo só ajuda depois disso — hoje ele devolve o
   próprio laço como mapa.

## Limites

- **Sem anotação de seção** no acervo: não dá para dizer que o Agnus "tem 7
  seções" nem que a subida +5 é falsa. O mapa é candidato.
- O chroma é do mix (sem stems); a cantata real (coro) também não foi testada —
  o dono diz que não tem o caso no repertório.
