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

## Adendo — o alinhador forçado (Qwen3-ForcedAligner-0.6B, ADR-0032) também não encaixa na grade (2026-12-21)

**Pergunta:** o alinhador por sílaba/palavra da ADR-0032, que o spike de 2026-12-08 mostrou funcionar, entrega início de palavra que cai na grade de compassos acima do acaso? Se sim, é a fonte de tempo que destrava a letra na batida.

**Método.** Venv isolado em `/private/tmp` (`torch` 2.16, `transformers` 5.27, MPS), modelo `Qwen/Qwen3-ForcedAligner-0.6B-hf` já em cache. Transcrição de entrada = texto do Whisper (sem os trechos que se repetem mais de 2×; `-mc 0` para as duas que entraram em laço), áudio é o **mix** em 16 kHz, cortado em 290 s (o alinhador aceita até 5 min). Saída = um JSON no formato do Whisper (`-ojf`), lido pelo mesmo `medir_letra_batida`. Alinhamento por **palavra** (não por sílaba).

| Gravação (grade) | mediana \|desvio\|/tatum | mínimo da varredura de atraso (deslocamento) | controle uniforme |
|---|---|---|---|
| tudo-e-teu (confiável) | **0,167** | **0,073** (+0,30 s) | 0,226 |
| faz-chover (não confiável) | 0,278 | 0,143 (+0,26 s) | 0,207 |
| meus-proprios-meios (não confiável) | 0,200 | 0,116 (−0,40 s) | 0,210 |
| lyric-video-fernandinho (confiável) | 0,240 | 0,165 (−0,22 s) | 0,220 |
| essencia-da-adoracao (confiável) | 0,291 | 0,176 (−0,36 s) | 0,230 |
| david-quinlan (não confiável) | 0,274 | 0,142 (+0,46 s) | 0,203 |
| um-lugar-para-2 | — | sem palavras (a transcrição filtrada ficou vazia) | — |

**Controle com a estrutura preservada** (só em tudo-e-teu): embaralhar os intervalos entre palavras do próprio alinhamento, mantendo a quantização e a distribuição de intervalos, dá mínimo da varredura de **0,166–0,173**. Esse é o piso honesto da varredura (ela escolhe o melhor de muitos atrasos); o uniforme (0,226) é otimista demais.

**Leitura.**
- **Uma só gravação concentra de verdade:** tudo-e-teu, a 76 bpm com grade confiável, desce a 0,073 contra 0,17 do controle com estrutura. As outras seis ficam entre 0,116 e 0,176, dentro do que o controle embaralhado produz (0,166–0,173) ou pouco abaixo.
- **O atraso que melhor encaixa não é comum:** +0,30, +0,26, −0,40, −0,22, −0,36 e +0,46 s. Não há deslocamento fixo para calibrar, como no Whisper.
- **Resposta à pergunta:** o alinhador forçado **não** é, nestes dados, a fonte de tempo que encaixa a palavra no tatum. Em música lenta com batida marcada ele concentra; nas demais, não se distingue do acaso com a varredura.

**Limites.** Sem verdade de início de palavra cantada; o texto alinhado é do Whisper (com seus erros), não a letra oficial; áudio é o mix, não o stem de voz (o stem pode melhorar o alinhador, não foi medido); alinhamento por palavra, não por sílaba; só 6 músicas, um gênero; o controle embaralhado foi rodado só em 1 das 7; a grade não é confiável em 3 das 6.

**Decisão sugerida.** Não integrar o alinhador para encaixar no tatum. O próximo experimento barato, se o dono quiser seguir, é alinhar sobre o **stem de voz** com a **letra oficial** em 2–3 músicas e repetir a medida; o resto da ADR-0032 (o ataque na sílaba cantada) continua como o spike de 2026-12-08 deixou.

## Adendo 2 — sobre o stem de voz o alinhador forçado concentra na grade nas 4 gravações (2026-12-22)

**O que mudou:** o mesmo alinhador, o mesmo texto do Whisper, mas o áudio é o **stem de voz** da biblioteca (`vocals.wav`), cortado em 290 s. Só 4 gravações têm stem; `tudo-e-teu` e `um-lugar-para-2` ficaram de fora. A letra oficial não foi testada (só 2 cifras têm letra e ambas passam do limite de 5 min do alinhador).

| Gravação (grade) | mínimo da varredura no **stem** | mínimo no mix | controle embaralhado, 3 sementes (stem) | atraso do mínimo | atraso módulo o tatum |
|---|---|---|---|---|---|
| essencia-da-adoracao (confiável) | **0,052** | 0,176 | 0,187–0,204 | +0,28 s | +0,05 s |
| meus-proprios-meios (não confiável) | **0,097** | 0,116 | 0,198–0,205 | −0,36 s | +0,01 s |
| lyric-video-fernandinho (confiável) | **0,122** | 0,165 | 0,181–0,195 | +0,40 s | +0,14 s |
| faz-chover (não confiável) | **0,129** | 0,143 | 0,168–0,204 | −0,18 s | +0,02 s |

**Leitura.**
- **Nas 4 gravações o mínimo real fica abaixo de qualquer um dos 12 controles embaralhados** (que a mesma varredura confunde entre 0,17 e 0,205). No mix só 1 de 6 se destacava; no stem, 4 de 4. A diferença vem do áudio de entrada, não do texto nem da grade.
- **A concentração é de tamanho útil:** na essencia a mediana cai a 0,052 do tatum (cerca de 12 ms), em meus-proprios-meios a 0,097 (cerca de 18 ms).
- **O atraso bruto da varredura varia (de −0,36 a +0,40 s), mas é ambíguo por construção:** um deslocamento de um tatum inteiro não muda nada. Módulo o tatum, a fase fica entre +0,01 e +0,05 s em 3 de 4 (lyric-video: +0,14 s). Isso sugere um desvio pequeno e consistente do alinhador, não um atraso por música, mas 4 pontos e um outlier não fecham uma constante.
- Isto **inverte** o veredito do adendo anterior só para o áudio certo: o limite não era o alinhador, era alinhar sobre o mix.

**Limites.** Texto vindo do Whisper (com seus erros); sem verdade de início de palavra cantada, então concentração na grade não prova acerto da palavra; 4 gravações de um gênero; 2 delas com grade não confiável; stems vêm do separador do app (qualidade varia); alinhamento por palavra; o desvio de fase não é calibrado em constante; a varredura escolhe o melhor de 51 atrasos (daí os controles embaralhados como piso).

**O que isto autoriza e o que não.** Autoriza tratar o alinhador sobre o stem como candidato real a fonte de tempo para a letra na batida e a gastar o próximo passo em: (1) repetir com a **letra oficial** em janelas de 5 min, (2) estimar a fase **por música** a partir do próprio alinhamento (fase circular média módulo o tatum) e medir se ela basta sem constante global, (3) só então levar ao pipeline. **Não autoriza** encaixar no tatum no app: o alinhador é runtime desktop (Transformers, 0,6B) e ainda não há prova de acerto da palavra.

## Adendo 3 — a letra oficial não serviu de entrada: inconclusivo (2026-12-22)

**Pergunta:** o resultado do adendo 2 (alinhador sobre o stem concentra na grade) se mantém quando o texto é a **letra oficial** em vez do texto do Whisper?

**O que havia de letra utilizável.** Só 2 cifras da biblioteca trazem letra (essencia-da-adoracao, david-quinlan) e ambas passam do limite de 5 min do alinhador (400 s e 703 s). A pasta `~/Music/Letras` tem PDFs; um deles, *Tudo é Teu*, tem a música inteira em ordem e cabe em uma janela (244 s, com stem na biblioteca).

**Resultado.**
- **essencia-da-adoracao:** cortar em janelas exigia casar cada linha oficial com um trecho do Whisper por semelhança de texto; só **12 de 47 linhas** casaram, e a janela 1 saiu degenerada (palavras empilhadas em 79,44 s). Descartada.
- **tudo-e-teu (PDF, 316 palavras):** o alinhador devolveu **205 de 316** palavras sem duração no stem (**190 de 316** no mix), e a última palavra cai em 153 s (stem) e 183 s (mix) numa gravação de 244 s. A ordem e as repetições do PDF não batem com o que foi cantado, e o alinhador forçado **não se abstém**: empilha o que sobra.
- As medidas contra a grade dessa execução (mínimo da varredura 0,130 no stem e 0,082 no mix contra 0,16–0,22 dos controles) saem de palavras empilhadas e **não valem como evidência**.

**Leitura.** Alinhamento forçado exige texto na **mesma ordem e com as mesmas repetições** da gravação. A letra do papel não cumpre isso sem uma etapa de conferência. Usar o texto do Whisper (adendo 2) evita o problema porque descreve o que foi cantado, ao custo dos erros de transcrição. O adendo 2 continua sendo a melhor evidência (4 de 4 sobre o stem).

**O que falta e quem decide.**
1. Uma letra **na ordem cantada** de 2–3 músicas com stem (o dono marca a ordem das seções, ou a cifra já traz as repetições escritas) — com isso o teste é limpo.
2. Janelas de até 5 min com ancoragem confiável entre texto e áudio para as músicas longas.
3. Um critério de abstenção no pipeline (palavras sem duração, final antecipado) antes de qualquer uso no produto.

## Adendo 4 — o casamento falhou, não o Whisper: o texto cobre 80–83% da letra oficial (2026-12-22)

**Pergunta do dono:** os "12 de 47 linhas" do adendo 3 são limite do Whisper e do modelo?

**Medido** na *Essência da Adoração* (400 s, letra oficial da cifra da biblioteca, 291 palavras): `whisper-cli -l pt -np -sns -mc 0` sobre o **mix** e sobre o **stem de voz**, com o modelo `large-v3-turbo-q5_0` (o do app) e o `large-v3-turbo` completo (f16). Pontuação = palavras da letra oficial encontradas em ordem no texto (`difflib`, sem `autojunk`).

| Entrada | Modelo | Palavras | Cobre a oficial | Precisão |
|---|---|---|---|---|
| mix | q5_0 | 298 | 0,80 | 0,79 |
| mix | completo | 298 | 0,33 | 0,33 |
| **stem** | q5_0 | 296 | **0,81** | 0,80 |
| **stem** | completo | 291 | **0,83** | 0,83 |

**Leitura.**
- O Whisper **acerta cerca de 80%** da letra nesta música com o modelo do app; o stem acrescenta pouco (0,80 → 0,81) e o modelo completo, mais um pouco (0,83). **Não era o modelo nem o áudio**: o "12 de 47" era do meu casamento por semelhança de linha (guloso, limiar 0,5) e do filtro que descartava trechos repetidos mais de 3× (derrubava o refrão).
- O resultado "mix + modelo completo = 0,33" tem a mesma contagem de palavras e cobertura baixa: o texto saiu em outra ordem ou com trechos trocados. Um caso isolado, **não investigado**; fica como aviso de que o modelo completo não é mais seguro que o q5_0.
- Uma amostra, uma música; a letra oficial pode divergir do cantado (backing, repetições); sem WER por palavra com alinhamento temporal.

**Consequência.** O caminho barato já existe: transcrever (o stem melhora um pouco) e alinhar o **texto do Whisper** (adendo 2), sem precisar da letra de papel. A letra oficial só entra como correção do texto, em outra etapa.


## Adendo 5 — a amostra de estúdio inédita corrige os adendos 2 e 4 (2026-12-22)

Em 5 faixas de estúdio fora da amostra de ajuste ([insight](2026-12-22-acerto-de-transcricao-em-estudio.md)): o stem **não** melhora o texto do Whisper (cobertura 0,863 contra 0,901 no mix) e o alinhador sobre o stem concentra na grade em 1 de 5, não em 4 de 4. Vale o número da amostra inédita.
