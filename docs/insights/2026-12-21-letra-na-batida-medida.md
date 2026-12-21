# Letra × batida e compasso: o que o ASR sustenta (2026-12-21)

**Data:** 2026-12-21
**Origem:** item 3 do roteiro do dono (2026-12-21) — "alinhar a letra à batida e ao compasso e medir nas gravações reais do acervo"; resíduo de [PENDING](../PENDING.md) *Letra no tempo do canto*, épicos [E-001](../epics/E-001-registro-do-evento-e-alinhamento-metrico.md) e [E-005](../epics/E-005-integracao-do-motor-no-app.md).
**Código:** [`letra_batida.rs`](../../crates/mir_engine/src/letra_batida.rs) (posição na grade, medida contra o acaso, compasso com ambiguidade) e o instrumento [`medir_letra_batida.rs`](../../crates/mir_engine/examples/medir_letra_batida.rs).
**Status:** **medido; resultado negativo para o encaixe no tatum.** Nada foi movido no alinhamento do produto.

---

## A pergunta e o instrumento

O `aderencia::alinhar_por_tempos` posiciona cada linha pelo segundo em que o Whisper situa a palavra. A pergunta: **esses segundos caem na grade rítmica** (batida, tatum, compasso)? Se caíssem, encaixar a palavra no tatum mais próximo e dizer "tempo 3 do compasso 12" seria seguro.

`letra_batida::medir` coloca cada início de palavra na grade e calcula `|desvio| / duração do tatum`. **O acaso vale 0,25** (fase uniforme: a mediana de uma distribuição uniforme em [0; 0,5]); concentração real fica claramente abaixo. A varredura desloca todos os inícios de −0,5 a +0,5 s (para achar um atraso sistemático do ASR) e **compara o mínimo com o de um controle uniforme** do mesmo tamanho — sem o controle, o mínimo de 51 deslocamentos parece achado mesmo no ruído.

**Provas do instrumento (no sentido positivo e no negativo):**
- *Positivo:* inícios colados nos tatums da própria grade (±30 ms) dão mediana relativa **0,068** (Faz chover) e **0,038** (Tudo é teu) — o instrumento enxerga concentração quando ela existe; e `do_audio_a_medida_ve_a_voz_na_grade_e_ve_o_acaso` roda a grade detectada sobre uma bateria sintética de verdade.
- *Negativo:* inícios uniformes dão ≈ 0,25 (teste) e o controle da varredura fica em 0,20–0,23.
- *Mutações reprovadas (6):* sem virar para a batida seguinte, sem a fase do compasso, ambiguidade que nunca avisa, sem a taxa de acaso, sem o viés, e mediana relativa constante.

## O que se mediu

Gravações reais do acervo local (7 obras), `whisper-cli` com o modelo `large-v3-turbo-q5_0` (`-l pt -ojf`, o mesmo contrato do app) e a `grade_ritmica` do motor. Palavras de segmentos repetidos mais de 2 vezes foram descartadas (laço de alucinação; ver abaixo).

| Obra (gravação) | BPM · compasso | Grade confiável | Palavras | Mediana rel. (acaso 0,25) | Mín. da varredura × controle | Frases no tempo 1 |
|---|---|---|---|---|---|---|
| Galileu (Fernandinho) | 117 · 4/4 | sim | 119 | 0,268 | 0,215 × 0,208 | 4/25 |
| Faz chover | 148 · 4/4 | não | 105 | 0,263 | 0,221 × 0,207 | 6/24 |
| Meus próprios meios | 161 · 4/4 | não | 307 | 0,254 | 0,214 × 0,233 | 4/36 |
| Essência da adoração | 131 · 4/4 | sim | 224 | 0,236 | 0,210 × 0,212 | 4/46 |
| Ousado amor | 152 · 3/4 | não | 142 | 0,242 | 0,219 × 0,203 | 8/30 |
| Tudo é teu | 76 · 4/4 | sim | 157 | 0,212 | 0,181 × 0,208 | 2/27 |
| Um lugar para 2 | — | — | 8 | (excluída: laço de alucinação) | — | — |

- **Tatum:** medianas de 0,21 a 0,27 — **o acaso**. Palavras por tempo do compasso: uniformes (ex.: 60/54/65/45).
- **Deslocamento:** o melhor deslocamento muda de música para música (−0,28; +0,42; −0,26; +0,04; −0,44; +0,44 s) e o mínimo fica no nível do controle. **Não há atraso sistemático calibrável** (o resultado da fala sintética, +223 a +373 ms, não se reproduz em voz cantada).
- **Começo de frase no tempo 1:** 28 de 188 (14,9 %), acaso 12,5 % (16,7 % no 3/4). Nenhum sinal.
- **Com `-dtw large.v3.turbo -nfa`** (timestamp por token, o eixo que o PENDING dizia "nunca testado"; `t_dtw` em centésimos de segundo) em 3 obras: medianas 0,239 / 0,256 / 0,239, frases no tempo 1 5 de 105 (4,8 %). **Também o acaso.**

### A voz, por ela mesma (stem de voz, 3 obras)

Os **ataques do próprio stem de voz** (fluxo espectral 200–4000 Hz) caem na grade **acima do acaso**, de leve: fração a menos de ±50 ms do tatum 0,355 × 0,268 (Tudo é teu), 0,617 × 0,482 (Faz chover), 0,556 × 0,437 (Essência). Ou seja: **o cantor está (um pouco) na grade; o ASR não mede isso.** E a palavra do ASR fica a ≤ 100 ms do ataque vocal mais próximo em 62 %, 56 % e 37 % dos casos — o que uma distribuição sem relação daria com ~3–4 ataques por segundo (≈ 50 %).

## Leitura

1. **O timestamp de palavra do Whisper não sustenta encaixe no tatum.** Nem o nativo nem o DTW. O erro (centenas de ms) é do tamanho da subdivisão (200–250 ms nos andamentos medidos). Encaixar à força **fabricaria precisão** — não foi feito.
2. **O compasso inteiro é o que se pode afirmar**, com ressalva: `compasso_da_linha(grade, inicio, incerteza)` devolve o compasso e `ambiguo = true` quando a incerteza alcança o compasso vizinho. Com erro de ~0,3 s e compassos de 1,2–3 s, uma fração relevante das linhas fica ambígua (a tela deve avisar, não esconder).
3. **O gargalo é a fonte do tempo, não a grade nem o posicionador.** A saída que o repositório já mapeou é o alinhador forçado por sílaba ([ADR-0032](../adr/0032-alinhador-de-silaba-cantada.md), [spike de 2026-12-08](2026-12-08-spike-alinhador-de-silaba.md): ganho de 10–200 ms sobre o split, desktop, 0,6B) — decisão do dono; o módulo novo consome qualquer fonte de tempo melhor sem mudança.

## Limites (o que esta medição não prova)

- **Sem verdade de início de palavra** em voz cantada: não separo erro do ASR de rubato/antecipação do cantor. O resultado diz *"o que o ASR devolve não serve para encaixar"*, não *"o cantor está fora do tempo"* (o stem de voz diz o contrário, de leve).
- **A grade tem erro próprio:** 3 das 6 obras têm grade não confiável pelo critério do compasso (e a frente de compasso está congelada, [ADR-0059](../adr/0059-sondagem-e-validacao-de-mudancas-de-compasso.md)). Nas 3 obras de grade confiável o resultado é o mesmo, mas "confiável" é o critério do compasso, não da fase da batida.
- **Amostra:** 6 obras de um acervo de 7, todas gospel/worship em português; DTW em 3; stem de voz em 3. Palavras por obra: 105–307 (a mediana tem erro-padrão ~0,02).
- **Laço de alucinação:** 2 das 7 gravações reproduziram o laço conhecido do Whisper (uma repetiu a mesma frase 412 vezes; outra, "A CIDADE NO BRASIL" por minutos), com `-np -sns` e sem `-mc`. É o problema já mapeado em [PENDING](../PENDING.md) (varredura do `-mc`: valor 16 melhor, não interpolar). Não alterei os argumentos do app — a decisão é do material e está registrada lá —, mas **cada transcrição ao vivo passa por esse risco** e uma delas virou 8 palavras úteis.
