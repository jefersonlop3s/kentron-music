# Etapa 2 — revalidação de cifras, confiança por ataque, batida/barra e E2E (2026-12-17)

Continuação da ADR-0041/0042 na mesma sessão. Ordem executada: revalidar as
cifras de produto com o binário da rodada 3; fechar a notação polifônica com
o peso real e a confiança por nota; atacar os erros de batida restantes;
testar âncoras para 6|8/6|4 contra 3|4 e 4|4; formalizar a sensibilidade ao
alinhamento; e fechar com regressão e E2E em macOS, Android 16 (emulador
arm64) e iOS 27.2 (simulador iPhone 18 Pro).

## 1. Revalidação do produto (cifras)

Binário release da rodada 3, referências de `tools/bench/referencias/`:

| obra / áudio | básico | centro | tolerante ±0,3 s | sequência | antes (doc 2026-12-16) |
|---|---:|---:|---:|---:|---|
| *Tudo é Teu* (MP3 do acervo) cifras.com.br | 71,0% | 75,5% | 78,7% | 82,4% | 71,1 / 75,5 / 78,7 / 82,4 |
| *Tudo é Teu* CifraClub | 76,7% | 83,0% | 84,8% | 87,1% | 76,8 / 83,0 / 84,8 / 87,1 |
| *Tudo é Teu* bananacifras | 81,6% | 87,9% | 90,3% | 90,3% | 81,7 / 87,9 / 90,3 / 90,3 |
| Hillsong *Take It All* ao vivo (m4a `pjt0t3MJ230`) | **75,0%** | 80,9% | 82,3% (maioria), 84,3 | 85,1% | 75,0 / 80,9 / 84,3 / 85,1 |
| Hillsong *Take It All* estúdio (`X2QXwm1zJ6g`, áudio obtido em webm→AAC) | 57,2% | 58,1% | 67,6% | 74,7% | 58,1 / 59,8 / 69,2 / 73,5 (outro download) |

- *Tudo*: a grade continua 76,0 BPM local, 4/4, 324 batidas; a fase do tempo 1
  pelo bumbo mudou de 2 para 0 e isso alterou uma fronteira de acorde em 0,1
  ponto percentual (os offsets expressivos ficaram 33 push/38 on/18 late,
  mediana −0,09 tatum). Não é regressão material.
- Hillsong ao vivo: número **idêntico** ao documentado, com grade 152,0 BPM,
  4/4. Uma tentativa inicial com o áudio webm/Opus convertido por ffmpeg deu
  76 BPM e 37,2% — foi **o arquivo/stream baixado**, não o código: o binário
  antigo `c1af03e` deu o mesmo resultado no mesmo arquivo; o m4a oficial
  (`-f 140`) dá 152 BPM e 75,0%. O estúdio baixado em webm→AAC dá 57,2% no
  binário antigo e no novo (igual); a diferença de 0,9 ponto para o doc antigo
  é do download/versão, não de regressão de código.

## 2. Notação polifônica: peso real ponta a ponta e confiança por nota

### Peso real pela ponte

`notacao_polifonica_da_analise` foi exercitada de ponta a ponta pelo teste
condicional `notacao_polifonica_transcreve_audio_real_quando_pedido`
(`KENTRON_POLIFONICO_AUDIO=tmp/takefive/WmGFM0j-fus.wav`, peso `nmp.onnx`
real, release): passou em **11,54 s**, devolvendo partitura polifônica de
piano pela ponte, com o peso instalado via `instalar_peso_polifonico` e o
sha256 conferido. Sem a variável de ambiente o teste retorna sem falhar
(CI sem material local).

### Features de confiança por nota e limiar de ataque

`NotaPolifonica` passou a carregar, além de `amplitude`, as features:
`ataque` (ativação de onset no quadro de início), `pico` (máximo de nota) e
`preenchimento` (fração de quadros acima do limiar de quadro). O decoder
`Limiares::medido` subiu o ataque de **0,70 para 0,75** por melhorar o F1 nas
quatro peças do gabarito de amostras reais (SampleTank, perfil medido):

| gabarito | F1 antes (ataque 0,70) | F1 depois (0,75) | precisão → | revocação |
|---|---:|---:|---:|---:|
| A 5/4 (28 notas) | 0,871 | **0,900** | 0,844 | 0,964 |
| B 4/4 (40 notas) | 0,826 | **0,874** | 0,809 | 0,950 |
| C 20 isoladas | 0,818 | **0,837** | 0,783 | 0,900 |
| D 5/4 + ruído (51) | 0,804 | **0,843** | 0,843 | 0,843 |

A marcação de baixa confiança (`notas_baixa_confianca`) deixou de usar
`amplitude < 0,5` e passou a contar `ataque < ATAQUE_BAIXA_CONFIANCA` (0,80),
mantendo as notas na partitura. Motivo medido com
`tools/bench/calibrar_polifonia.py` (`medir_polifonia --exportar` nos quatro
gabaritos, LOO por peça, Platt 1D com coeficiente ≥ 0, **depois** do ataque
0,75):

| feature/candidato | AUC LOO | Brier LOO | skill Brier | ECE LOO |
|---|---:|---:|---:|---:|
| `amplitude` | 0,732 | 0,149 | −0,024 | 0,075 |
| **`ataque`** | **0,825** | **0,106** | **+0,273** | **0,065** |
| `pico` | 0,759 | 0,147 | −0,009 | 0,075 |
| `preenchimento` | 0,536 | 0,154 | −0,057 | 0,023 |
| `duracao_s` | 0,726 | 0,135 | +0,069 | 0,053 |
| ataque+pico+preenchimento | 0,808 | 0,117 | +0,193 | 0,071 |
| todas as 5 features | 0,900 | 0,097 | +0,330 | 0,075 |

`ataque` é a melhor feature única e generaliza melhor que a amplitude
(AUC 0,963/0,974/0,867/0,735 por peça A–D; a amplitude cai a 0,561 em D). A
combinação de 5 sobe a AUC para 0,900 mas usa `duracao_s`, cuja escala muda
com a peça; não foi publicada como probabilidade. **Nenhuma probabilidade
calibrada nova**: a decisão é a flag de baixa confiança por ataque, com a
discriminação medida e o limite de que o gabarito é de amostras reais, não
performance humana/mix. O teste do decoder sintético confere `ataque`, `pico`
e `preenchimento`; testes do notacao atualizados.

## 3. Batida restante da `GradeRitmica`: tentativas e decisão

O diagnóstico por `--diagnostico-residual` (novo em `tools/regua_grade.py`,
defasagem ótima em ±0,25 s por faixa; não altera a métrica principal) mostra
que boa parte da batida F baixa é **resíduo do alinhamento de croma**:
`0113` 0,00→0,99 (d=−0,16), `0868` 0,05→0,92 (−0,17), `0538` 0,00→0,96
(−0,25), `0834` 0,10→0,76 (−0,25), `0001` 0,20→0,67 (−0,23). A média de
batida F com essa defasagem é **0,715 (v2) → 0,768 (v7)**; o número fixo
continua 0,60.

Tentativas de melhorar o rastreador local foram medidas em faixas e no golden
e **rejeitadas por não melhorarem o agregado** (mantendo o código da rodada 3):

| hipótese | efeito medido | decisão |
|---|---|---|
| `refinar_grade` com busca ±3% (em vez de ±1%) | nenhum efeito nas faixas testadas (o pico de autocorrelação/curva local voltava ao mesmo período) | rejeitada |
| janela local de 12 s (em vez de 6 s) | melhora `0038` (99,4→95,7 BPM) e `0001` residual, mas troca compasso de `0038` para 6 e piora o golden | rejeitada |
| faixa local ±20% para todas as faixas (eram ±38% quando a base é o pico) | batida F fica 0,60, mas downbeat cai **0,29→0,23** (fase/meter de várias faixas mudam; `0362` 6→3, `0383` 4→6) | rejeitada |
| mediana 5 na curva + rigidez DP 200 | `0038` piora (0,42→0,31) e `0348` troca 3→4; sem ganho agregado | rejeitada |

Fica registrado o mecanismo dos erros restantes: além do resíduo de
alinhamento, `0038`/`0091` têm BPM anotado cerca de 4% acima do período que a
curva local sustenta (áudio/versão ou temperamento), e `0565`/`0348`/`0368`
têm trechos com deslize local de fase no DP (spikes de período em passagens
sem ataque forte) que não foram corrigidos por rigidez/suavização sem custo
em outras faixas. Nenhuma mudança foi mantida para não trocar um número por
regressão silenciosa.

## 4. 6|8/6|4 contra 3|4 e 4|4: âncoras testadas

`0071` (3|4) e `0751` (4|4) continuam lidos com 6 batidas (trade-off já
declarado). Foram testadas duas âncoras independentes antes de decidir:

- **novidade de croma nos downbeats** (contraste fase 6 vs resto, por faixa):
  `0071` 6=0,168 vs 3=0,108; `0751` 6=0,099 vs 4=0,082; `0362` 6=0,067 vs
  3=0,060; `0276` 6=0,161 vs 3=0,188; `0091` 6=0,046 vs 4=0,072 — não separa
  verdadeiro de falso (a mudança harmônica pode cair em meio compasso e a
  janela larga do croma suaviza).
- **consistência de fase do acento em blocos** (blocos de 8 compassos):
  `0071` k6=7/15 blocos, `0751` 1/5, `0362` 5/10, `0276` 5/19, `0091` 3/9 —
  também não separa.

Decisão: manter a guarda de margem ≥ 0,06 e o trade-off documentado; não
ajustar limiar absoluto ao golden. Separar 6 de 3|4/4|4 exige uma feature de
subdivisão/barra (padrão de bumbo×caixa ou harmonia em resolução maior) que
não está validada neste material.

## 5. Alinhamento de fase: diagnóstico, não circularidade

`tools/regua_grade.py --diagnostico-residual` calcula a defasagem ótima em
±0,25 s por faixa e imprime a batida F correspondente (alinhado v7: **0,768**;
principal **0,60**). O alinhamento principal `grade_alinhamento_croma.json`
**não** foi alterado: realinhar a referência pelo detector violaria a regra 23
de `medicao-sem-autoengano` (o croma é independente do fluxo grave/caixa do
modelo). A tentativa de usar onset de banda larga como âncora de fase foi
rejeitada por medição: em `0113` a fase de onset de banda larga é 0,10 s
enquanto o primeiro som/grade estão em 0,232 s; em `0868` a fase varia com o
conteúdo melódico (0,04–0,27 s). O caminho correto para fechar o instrumento
segue sendo o DTW oficial sobre o áudio original (não distribuído) ou uma
âncora de fase independente validada em material gospel/worship.

## 6. E2E e regressão

- **macOS desktop:** `smoke_plataforma_test` 1/1; `motor_e2e_test` 4/4 (Dart →
  FFI → Rust → disco); build macOS debug concluiu (`Failed to foreground app;
  open returned 1` é só a janela do app no teste, os testes passaram).
- **Android 16 (emulador arm64 `emulator-5554`):** `smoke_plataforma_test`
  1/1; `motor_e2e_test` 4/4; `sessao_plataforma_test` 2/2;
  `links_audio_plataforma_test` 1/1; `agenda_escala_plataforma_test` 1/1;
  `estudo_audio_plataforma_test` 1/1 (player `posicao=1506 ms`);
  `mesh_multicast_test` 1/1 (`sessao=s1 indice=1 emSync=1`) — **11/11**.
  A primeira tentativa de Gradle falhou com `lib/arm64-v8a/libkentron_ffi.so`
  duplicado nos intermediários (`merged_jni_libs` ×
  `copyJniLibsflutterBuildDebug`); limpar
  `apps/kentron_app/build/app/intermediates/merged_jni_libs` (o mesmo remédio
  do `scripts/build-android-apk.sh`) resolveu; não é defeito de código.
- **iOS 27.2 (simulador iPhone 18 Pro arm64):** `smoke_plataforma_test` 1/1;
  `motor_e2e_test` 4/4; `sessao_plataforma_test` 2/2;
  `links_audio_plataforma_test` 1/1; `agenda_escala_plataforma_test` 1/1;
  `estudo_audio_plataforma_test` 1/1 (player `posicao=1500 ms`);
  `memoria_ios_test` 1/1 (`IOS_SIMULADOR=true`); `mesh_multicast_test` 1/1 no
  retry isolado (na primeira fila o log veio contaminado com uma execução de
  `app_e2e_test`, que é de macOS e grava capturas em `build/e2e`). Xcode build
  58 s na primeira vez; depois 9,6–14,4 s.
- **macOS E2E completo:** `app_e2e_test` 1/1 com 12 capturas (`01-inicial` a
  `12-inicio`) e `pesos_e_stems_real_test`/`motor_real_test` não solicitados por
  precisarem de variáveis (`REAL_AUDIO`, peso) — os testes de peso real foram
  exercitados pelo teste condicional da ponte (Take Five/nmp.onnx) e os E2E de
  dispositivo rodam os testes acima.
- Testes de regressão completos desta rodada: `mir_engine` **319** (2
  ignorados), `kentron_ffi` **211** (1 ignorado, inclui o teste real
  condicional), Flutter **861** (5 pulados); `flutter analyze`, clippy, fmt,
  `regua_grade --autoteste` 17, `check_arb`, `verificar_l10n`, refs/ADR/docs
  e auditoria de segurança limpos; E2E adicionais e encerramento de
  dispositivos registrados no quadro.
- **Encerramento de dispositivos:** `scripts/encerrar-dispositivos.sh` reprovou
  no `set -u` do bash 3.2 porque `$serial…` era lido como nome de variável
  (UTF-8 multibyte em nome de variável); corrigido para `${serial}…` e o script
  passou a encerrar Android e iOS (`adb devices` e `simctl list devices booted`
  vazios).
