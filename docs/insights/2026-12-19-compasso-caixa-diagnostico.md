# Por que a etapa 0 reprovou: o que as medições dizem sobre o detector de caixa (2026-12-19)

**Origem.** A etapa 0 do experimento por compasso (ver [o desenho](2026-12-19-compasso-por-compasso-desenho.md), seção 10) reprovou na caixa (z mediano 0,53, limite 3). O dono escolheu investigar o detector, mas não consegue rotular caixas à mão em muitas faixas. Tudo abaixo é **medido sem rótulo**, só leitura, com `tools/diagnostico_caixa_no_compasso.py` (autoteste com mutação) e o `mir` do repositório. O `mir_engine` **não foi alterado**: a cópia com o filtro desligado era descartável, ficou fora do repositório e já foi removida.

**Material:** as 26 faixas do Harmonix com áudio local; 21 em 4|4 na etapa 0 original, 16 em 4|4 depois de excluir o golden desalinhado. Pop (muita música eletrônica e de bumbo em todo tempo), não o repertório do dono.

## 1. O alinhamento do golden foi parte do problema, mas não a causa

- **6 das 26 faixas têm o golden desalinhado** por 200 a 285 ms (`0001`, `0091`, `0538`, `0565`, `0834`, `0868`): o bumbo do áudio não cai nas batidas anotadas. A tolerância de 35 ms da etapa 0 não tinha como passar nelas.
- **A latência dos ataques do motor é pequena:** mediana de +15 ms no bumbo e +5 ms na caixa em relação às batidas anotadas. Um primeiro achado meu, de que "o áudio fica +55 ms atrás da batida anotada", **era artefato do meu STFT próprio** (janela de 93 ms) e foi **refutado** medindo os timestamps do motor. Fica registrado porque era plausível e estava errado.
- **Refazendo a etapa 0** compensando a latência e excluindo o golden desalinhado: bumbo **4,48 → 8,81** (passa com folga), caixa **0,53 → 0,46** (continua reprovada). A reprovação da caixa **não é artefato de alinhamento**.

## 2. A causa mais forte: o motor é cego à caixa que cai junto do bumbo

O detector de caixa (`crates/mir_engine/src/percussao.rs`) mede o aumento de energia em 150–450 Hz e **descarta todo ataque a menos de 60 ms de um bumbo**, porque o ataque do bumbo vaza para essa banda (a anotação do código: sem o filtro o gabarito de 6 faixas ficava em 5 de 6). Efeito medido, em 16 faixas 4|4 alinhadas:

| tempo do compasso | n (faixa × tempo) | caixa do motor (fração dos compassos) | com ≥ 0,5 |
|---|---|---|---|
| **com bumbo** em ≥ 50% dos compassos | 49 | média **0,07** | **0** |
| sem bumbo | 15 | média **0,39** | 6 |

Dois casos mostram o contraste: em `0342_bangpop` e `0711_heartheartheartbreak` (bumbo nos tempos 1 e 3, caixa livre nos 2 e 4) o motor acha a caixa em 79–85% dos compassos e o z da caixa é 16,6 e 33,0; em `0330`, `0340`, `0344`, `0348`, `0399` (bumbo em todo tempo) a caixa quase some (0,01–0,19).

Conclusão: **o motor só enxerga a caixa onde o bumbo não está.** Isso é estrutural, não ruído. Para o modelo do dono: **6/8 (caixa no 4) e 4/4 (caixa no 3) não coincidem com o bumbo, então o detector os enxerga; o 3/4 dele (caixa em 1, 2 e 3) tem a caixa no 1, junto do bumbo, que o filtro descarta.**

## 3. "Tirar o filtro" parece resolver e não resolve: virou vazamento

Numa cópia descartável sem o filtro (bumbos idênticos nas 26 faixas, caixas **6.169 → 12.463, +102%**), o z da caixa sobe de 0,46 para **4,87** (12 de 16 faixas passam). Mas a **taxa da "caixa" passa a copiar a do bumbo tempo a tempo** (`0113`: bumbo [0,83 0,02 0,82 0,00], caixa [0,93 0,02 0,88 0,03]), e nas 9 faixas de bumbo em todo tempo a razão backbeat (caixa nos tempos 2 e 4 contra 1 e 3) tem mediana **0,95**, que é a assinatura de vazamento puro (1,0), não de caixa. **O z de 4,87 é, em boa parte, o bumbo contado como caixa.** Quem lê só o número concluiria que o filtro era o defeito; o mecanismo mostra que o filtro era uma defesa necessária e que o problema está em separar as duas coisas, não em remover a defesa.

## 4. O que separa caixa de vazamento no áudio: pouco, e não de forma universal

- **No mix**, a razão de energia 2–8 kHz sobre a do bumbo nos tempos 2/4 contra 1/3 só é maior em **4 de 9** faixas de bumbo em todo tempo (mediana −0,19): nenhum padrão.
- **No stem de bateria** (`--stems onnx`, o modelo `htdemucs_6s` já está no motor), a assinatura aparece **forte em algumas** (`0383` +2,59, `0368` +1,19, `0342` +5,21, `0711` +4,99) e **ao contrário em outras** (`0827` −5,35, `0651` −3,61, `0751` −2,49): nessas a caixa provavelmente está nos tempos que o golden numera como 1 e 3 (inferência minha, não verificada), o que seria **ambiguidade de qual batida é o "1"**, não ausência de caixa. Em módulo, 3 das 9 faixas de bumbo em todo tempo mostram alternância clara entre tempos; as outras 6 ficam abaixo de 0,7.
- **O motor atual aplicado ao stem de bateria** (com o mesmo filtro): nas 10 faixas que ainda têm 30 ou mais caixas no teste, o z da caixa vai de **1,55 (mix) para 3,28 (stem)**, e passam 5 em vez de 4. Ganho real e **modesto**; e **6 das 16 faixas saem do teste** porque o filtro, no stem, apaga quase todas as caixas (`0116`: 236 → 0; `0344`: 40 → 0).

## 5. O que isso diz sobre a ideia do dono

1. **A ideia "bumbo contra caixa no compasso" é testável só onde o bumbo e a caixa não caem juntos.** No repertório do dono isso cobre os modelos que ele descreveu para 6/8 e 4/4; não cobre a caixa no 1 do 3/4 nem o pop de bumbo em todo tempo.
2. **O pop do Harmonix é um mau campo de prova para o modelo do dono**: em 9 de 16 faixas o bumbo está em todos os tempos e a "caixa no 3" não existe; o modelo de 4/4 "bumbo no 1" é exceção ali. Esta etapa 0 mediu, na verdade, a distância entre o pop e o modelo do dono, além da qualidade do detector.
3. **Os dois erros de método que eu quase cometi** (o "+55 ms" e o "tira o filtro") eram plausíveis e foram pegos por uma medição que os refutaria. Fica como lição: o primeiro número bom (4,87) era vazamento.
4. **A faixa do golden anotada como "1" nem sempre é onde o bumbo ou a caixa a colocam** (ambiguidade de batida): a regra por compasso precisa ser **invariante a qual tempo é o 1**, ou depender de uma âncora que não seja o golden.

## 6. Caminhos (nenhum foi tomado; mudar o detector exige proposta própria e A/B contra os compassos acertados)

| | o que é | custo e risco |
|---|---|---|
| **A** | **Abstenção por cobertura:** a regra por compasso só usa tempos em que o bumbo não está e declara "sem evidência" nos outros. Não muda o detector. | Barato, e já coerente com o desenho (a abstenção já existe). Cobertura provavelmente baixa no pop; no repertório do dono, desconhecida. |
| **B** | **Caixa pelo stem de bateria**, separando antes: o motor já tem o modelo. | Ganho medido modesto (z 1,55 → 3,28 em 10 faixas); custa ~80 s por faixa de CPU, não serve para o caminho leve do app. |
| **C** | **Detector de caixa que sobrevive à coincidência**, usando o espectro (2–8 kHz contra o bumbo) em vez de descartar. | Alto: o sinal espectral simples não separa de forma universal (seção 4); é pesquisa, e mexe no motor. |
| **D** | **Medir no repertório do dono** (a lacuna real): rodar este diagnóstico nas músicas dele, sem rótulo, e ver quanto da caixa é visível (seção 2) onde ele tem 6/8 e 4/4. | Barato, e responde se a frente vale a pena antes de qualquer mudança. |

**Recomendação:** D, depois A. B e C só se D mostrar que a caixa visível no repertório do dono é insuficiente.

## 7. O repertório do dono (2026-12-19, sem rótulo e sem olhar acerto)

`diagnostico_caixa_no_compasso.py repertorio` sobre os relatórios `mir --json` já medidos do repertório (280 faixas distintas com percussão e compasso; 240 com cartão binário e 40 ternário). **Nenhum gabarito foi usado e nenhum acerto foi calculado**: a etapa 0 reprovou, e um número de acerto novo seria uma decisão do dono, não um subproduto deste diagnóstico.

| | binário (240) | ternário (40) | Harmonix (16, 4\|4) |
|---|---|---|---|
| caixas por compasso (mediana) | 2,5 | 1,7 | n/d |
| caixa do motor em tempo **sem** bumbo (mediana por faixa) | 0,28 (150 faixas com tempos livres) | 0,15 (30) | 0,39 |
| caixa do motor em tempo **com** bumbo | 0,09 (104 faixas) | 0,13 (só 6 faixas têm bumbo marcado) | 0,07 |
| faixas com bumbo em todos os tempos | 27 de 240 (11%) | 0 de 40 | 9 de 16 |

**Leitura honesta:** a caixa **não** é mais visível aqui do que no Harmonix (0,28 e 0,15 contra 0,39 nos tempos livres); o que muda é o **perfil do repertório**: só 11% das faixas têm bumbo em todo tempo (contra 56% no Harmonix) e quase nenhuma faixa ternária tem bumbo nos tempos de caixa. Ou seja, o filtro de coincidência atrapalha **menos** o repertório do dono do que o pop, mas a caixa que sobra continua pouco frequente por tempo. Limites: o compasso usado para cortar os tempos é o do **próprio cartão** (que é a incógnita); e "caixa" é qualquer pico de energia em 150–450 Hz, que no louvor também pega voz, violão e baixo, **sem verificação de que seja caixa**.

**Cobertura da regra por compasso** nas **44** faixas em desacordo cartão × grade do repertório inteiro: **28 com evidência suficiente (64%)** e **16 mistas (36%)**, nenhuma por "poucas janelas". O critério (v), de 50%, seria cumprido.

**Isso é só quantidade de evidência; o teste sem rótulo de que é mais que ruído:** comparando com ataques **aleatórios** de mesma densidade (4 sorteios por faixa), o |Δ| real tem mediana **2,3** contra **0,6** do aleatório (p95 do aleatório 0,9); **26 de 28** faixas reais passam do p95 (acaso: ~5%), e o aleatório só chega ao estado "ok" em 31 de 112 tentativas (28%), contra 64% do real. Sinal do Δ: a grade explica melhor em 11 e o cartão em 17 (o aleatório: 4 de 10), então não há viés grosseiro de lado.

**O que isso permite dizer e o que não:**
- Permite: há **estrutura** nos ataques de bumbo e de "caixa" do repertório em relação às duas hipóteses, bem acima do acaso, e a abstenção funciona (separa o ruído do real).
- **Não** permite: dizer que a estrutura aponta para a família **certa**, nem que ela vem de caixa de verdade. Δ grande mede que uma hipótese encaixa melhor que a outra, e o encaixe pode vir de baixo, violão ou voz.
- A única forma de saber se acerta é rodar a etapa 1 contra o gabarito dele (43 faixas em desacordo, 63 no total). Isso é **desvio do protocolo** (a etapa 0 mandava parar) e as 43 já foram usadas em duas sondagens (o pulso e a razão do nível), então o resultado já nasce com ressalva. A etapa 0 reprovada ficou explicada por três fatores medidos (golden desalinhado, pop de bumbo em todo tempo, filtro de coincidência), mas **explicar não é passar**: reabrir exige decisão do dono.

## Reprodução

```bash
# venv com numpy, scipy e soundfile; ffmpeg no PATH; relatórios do motor atual e do motor sem filtro em duas pastas
python3 tools/diagnostico_caixa_no_compasso.py repertorio --repertorio PASTA_REL [--repertorio OUTRA]   # seção 7; sem golden nem áudio
python3 tools/diagnostico_caixa_no_compasso.py alinhamento|cenarios|vazamento|espectro \
  --golden tools/fixtures/harmonix/grade_golden.json \
  --alinhamento tools/fixtures/harmonix/grade_alinhamento_croma.json \
  --relatorios REL --relatorios-b REL_SEM_FILTRO --audio ~/Music/harmonix [--stems DIR_STEMS]
python3 tools/diagnostico_caixa_no_compasso.py --autoteste
```

Limites desta leitura: faixas de pop e não do repertório do dono; 16 a 21 faixas; "caixa" definida pelo detector, sem verdade de terreno; as razões espectrais usam o meu STFT (a calibração de +58 ms foi empírica no áudio real); o resultado sobre o stem vem de uma tentativa só, com o filtro original.
