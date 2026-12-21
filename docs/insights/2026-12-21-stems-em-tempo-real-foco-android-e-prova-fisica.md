# Stems em tempo real, foco por stem no Android e a prova física em 6 obras (2026-12-21)

**Data:** 2026-12-21
**Origem:** feedback do dono em duas rodadas: (1) *"as stems estão lentas perto do que ocorre na mix na separação no MacOS. Provavelmente acontece com qualquer s.o."* e *"oferecer opção de excluir stems e separar novamente"*; (2) *"Ouvir uma stem de baixo, bateria, teclado ou voz, aparentemente não é possível no app no smartphone. Valide. Se for real, gere um novo bundle e instale no smartphone. Também, aproveite e gere novas stems como teste e2e de 6 músicas no MacOS, adicione a biblioteca do app, e envie com stem, cifra e tudo para o app Android... E veja se está 100% funcional"*.
**Status:** os dois relatos foram reproduzidos/medidos, a causa foi corrigida e validada; a prova física achou ainda dois defeitos de código, também corrigidos. O que ficou aberto está no [PENDING](../PENDING.md) (envio Wi‑Fi dedicado e rótulos semânticos por LLM seguem abertos; não foram tocados aqui).

## 1. Stems lentas: o estéreo não seguia a reamostragem do mono

`stems_onnx::preparar_audio` reamostrava o mono de 48 kHz para 44,1 kHz, mas
quando recebia `estereo: Some` extraía os canais crus e os entregava ao modelo
como se já estivessem em 44,1 kHz. O acervo real é 48 kHz; o conteúdo tocava
**8,84 % mais lento** (48 000 / 44 100) e o final (~8 %) ficava de fora. O
defeito valia para qualquer SO e qualquer taxa diferente de 44,1 kHz.

**Medição (antes e depois):**

| prova | antes | depois |
|---|---|---|
| trecho real de 9 s, soma dos stems × mix no índice de 48 kHz | 0,998 | — |
| o mesmo no tempo real (44,1 kHz) | ~0 | **0,997–0,998** |
| burst em 0,30 s no L / 0,70 s no R (teste unitário) | saía em 0,3265 s / 0,7619 s | 0,30 s / 0,70 s (tolerância 0,01 s) |
| Ousado Amor inteira (703,776 s, 31 036 521 quadros): envelope RMS 50 ms × mix, melhor defasagem | 8,84 % de atraso acumulado | **0 ms** em 10/60/300/600/680 s (corr. 0,56–0,92) |
| separação da gravação inteira | — | 308,9 s em CPU (rel. 5,9 s no trecho de 9 s) |

**Correção:** os dois canais estéreo passam pela mesma `reamostrar` do mono;
a extração usa o comprimento original (não o já reduzido); comprimentos
divergentes viram erro explícito. O `overlap-add` e o modelo não estavam
errados — era a montagem da entrada.

**Cache/regeneração:** como o hash do modelo não muda quando o pipeline muda,
`REVISAO_PIPELINE` subiu para **3** (manifesto e `lerStemsDoCache` recusam
revisões anteriores, inclusive a 2). O `mixdown` derivado dos stems também
passou a incluir a revisão na chave (`chave_do_mixdown`), então um mixdown
antigo não é servido com stems novos. Foi adicionada a ponte `excluir_stems`
(apaga `<biblioteca>/stems/<hash>/`, alvo derivado do sha256 do conteúdo, nunca
de caminho do chamador) e o refazer limpa derivados antigos (`teclado.wav`,
`cordas.wav`, `*_presenca.wav`). No Estudo e na importação há **Excluir stems**
e **Excluir stems e separar novamente** (com confirmação); o Estudo também
oferece **Separar stems** quando não há stems válidos.

## 2. Smartphone: o relato era real, mas por dados antes de ser por código

Inspeção do Motorola edge 50 neo (Android 16, API 36) por `adb`/`run-as`:

- Biblioteca com 3 obras, mas **só Ousado Amor tinha gravação**;
- o único cache de stems tinha `manifest.json` **sem `revisao`** → ignorado por
  `lerStemsDoCache`;
- Essência da Adoração e Galileu eram cartões de cifra **sem gravação**.

Logo não havia stems válidos para o foco — o player não era o bloqueio. O novo
APK debug arm64 (revisão 3, excluir/re-separar) foi instalado com `-r`
(`firstInstallTime` 2026-12-20 09:03:54 preservado; `lastUpdateTime` 2026-12-21
05:34:07 local).

**Defeitos achados pela prova física (não apareciam nos testes herméticos):**

1. **Restauração não idempotente.** `backup.rs::aplicar` religava o áudio só
   das entradas `audio/` escritas naquela chamada. Reaplicar o mesmo backup com
   áudio igual e `meta.json` em conflito substituído gravava o caminho de
   origem (Mac) e não religava. Agora religa **todo** `audio/<obra>/` do
   manifesto, sempre pelo sha256 da gravação e dentro de `base_dir`. O teste
   estendido prova a reaplicação; a mutação que volta ao filtro antigo reprova
   (`religados: []` vs `["obra-a"]`).
2. **`JustAudioEngine.tocar()` esperava o fim da música.** O contrato do
   `just_audio` diz que `play()` completa ao **pausar/terminar**. No Android,
   aguardá-lo deixava `_trocandoFoco` preso e o seletor de foco desabilitado;
   no teste de integração a reprodução só terminava no timeout. Agora `tocar()`
   dispara o play, acompanha o future longo em segundo plano e reporta erro via
   `FlutterError`; o teste físico mediu **3 ms** para retornar e posição 904 ms
   após 900 ms (antes, a chamada ficava pendurada os 1,5 s do WAV; o teste novo
   exige retorno < 1000 ms).

## 3. Teste e2e físico de 6 obras: dados, backup e foco

**Mac:** 6 obras com stems rev. 3, 6 WAV cada, 44,1 kHz, estéreo, quadros
idênticos à análise: Essência da Adoração (400,42 s), Galileu (314,88 s), Meus
Próprios Meios (292,99 s), Faz Chover (246,62 s), Tudo é teu (244,68 s), Um
Lugar para 2 (284,88 s). As 3 últimas entraram na Biblioteca do Mac (que ficou
com 7 obras: 4 antigas + 3 novas). A separação das 6 rodou em dois grupos
paralelos (76–228 s por obra, ~8 min no total).

**Transferência:** backup de 67 itens / 1,8 GB (6 MP3 + 36 WAV de stems +
manifestos + texto/cifra), criado pelo `backup_criar` real, empurrado ao
celular (6 MB/s pelo proxy local; 5 min de `adb push`), restaurado pelo núcleo
real do Backup no aparelho: primeira aplicação `61 novos / 4 iguais / 2
conflitos`, `63 escritos`, `6 religados`, `4 indexadas`, `0 recusadas`, `0
corrompidas`. As análises JSON (BPM/metrônomo) foram copiadas à parte, porque o
catálogo do Backup não as inclui; o Estudo passou a mostrar 131 BPM em
Essência. O cache de stems de Ousado Amor no celular também foi atualizado para
rev. 3; o ZIP de teste foi removido do aparelho depois.

**Prova no Motorola:** `integration_test/seis_obras_com_stems_plataforma_test.dart`
(com `--dart-define=SEIS_OBRAS=true` e `EXTRA_ID=david-quinlan-5955122f`):

- 6 obras + Ousado = **28/28 focos** (Bateria, Baixo, Teclado, Voz por obra)
  tocaram no `JustAudioEngine` real, posição ~1196–1200 ms;
- a tela do Estudo trocou os 4 focos e gravou cada um em `ajustes.json` sem
  erro; o menu **Ouvir** listou Mix completa/Bateria/Baixo/Voz/Violão-Guitarra/
  Teclado/Outros; capturas do celular mostram "Ouvir Baixo" tocando com a cifra
  e o acorde ativo acompanhando;
- o app regular foi reinstalado (`adb install -r`) e aberto na Biblioteca com
  **7 músicas**; a instalada é debug arm64 (não release).

## 4. O que a prova física ensinou ao harness (virou skill)

- **O dado do aparelho é parte do diagnóstico.** Antes de acusar player/app,
  inspecionar `run-as` (biblioteca, `meta.json`, `stems/<hash>/manifest.json`,
  `ajustes.json`). O relato "não ouço stem" era ausência/versão antiga de stems.
- **Tela bloqueada congela o app.** No Motorola, `moto_freezer` congela o
  processo de teste depois do bloqueio (`freezing ... adj=900
  adjType=cch-empty` no logcat); o teste fica "did not complete" sem erro.
  Desbloquear com o dono, manter a tela acesa e conferir `mDreamingLockscreen`.
- **Proxy de depuração sem timeout de 120 s.** O proxy Perl local lançado via
  Terminal precisa de timeout maior que a prova (3600 s); senão a conexão cai
  no meio do teste e o próprio `flutter test` tenta `adb uninstall`.
- **`flutter test integration_test/...` desinstala por padrão.** Usar
  `--no-uninstall`: sem isso o app e seus dados são removidos ao fim (ou na
  falha); também limpar `build/app/intermediates/merged_jni_libs` quando o
  Gradle acusar dois `libkentron_ffi.so`.
- **Teste com `play()` não se `await`a.** `just_audio.play()` só completa ao
  pausar/terminar; no teste usar `unawaited(tocar())` + medir posição e pausar,
  ou medir o tempo de retorno de `tocar()`. Um `await motor.tocar()` num WAV
  longo/arquivo de 400 s vira timeout de 15 min.
- **Backup não leva análises.** O catálogo do Backup (ADR-0034) carrega texto,
  agenda, stems e áudio; BPM/análise é cache separado em
  `library/analises/<hash>.json` — copiar à parte se o Estudo precisar do
  metrônomo no aparelho novo.

## 5. Provas e limites

- `cargo test --workspace` **1017 verdes (4 ignorados)**; `cargo clippy
  --workspace --all-targets -D warnings` e `cargo fmt --check` verdes;
  `flutter analyze` limpo; `flutter test` **1118 verdes (6 pulados)**.
- `mir --stems onnx` real: trecho de 9 s e Ousado Amor inteira (703,776 s);
  testes `stems_onnx` 7, `mixdown` 6, `kentron_ffi` 247 verdes (1 ignorado).
- Auditoria de segurança: [stems rev. 3](../audit/2026-12-21-stems-revisao-3-e-exclusao.pdf)
  (N-32 informativo: mixdowns antigos locais) e [restauração/foco Android](../audit/2026-12-21-restauracao-idempotente-e-foco-android.pdf)
  (0 crítico/alto/médio/baixo/informativo novo; N-32 segue).
- **Limites declarados:** APK debug arm64; iOS físico/release não testados;
  o agente não fez audição subjetiva (posição do player e alinhamento dos stems
  por correlação); mixdowns antigos de Ousado no celular permanecem como
  arquivos órfãos locais (N-32); envio Wi‑Fi dedicado do PC à banda continua no
  PENDING — esta transferência foi Backup local + `adb`.

## Encaminhamento

- Aprendizados convertidos em: novo skill [e2e-android-fisico](../../.agents/skills/e2e-android-fisico/SKILL.md)
  (instalar/testar/transferir em aparelho físico, `just_audio.tocar`, backup)
  e atualizações de `separador-onnx-em-rust` (estéreo 48 kHz + revisão/cache)
  e `dado-derivado-e-regeneracao` (cache derivado carrega a revisão da fonte;
  relink de restauração reaplicada).
- Experimental/aberto: envio dedicado de stems por Wi‑Fi (PENDING) e rótulos
  semânticos de seção por LLM (PENDING) não foram tocados.
