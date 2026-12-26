---
name: e2e-android-fisico
description: Como validar, instalar e testar o app em Android físico (Motorola) por adb Wi‑Fi — proxy Perl local quando o macOS bloqueia a LAN, mDNS/porta rançosa, tela desbloqueada e moto_freezer, flutter test integration_test com --no-uninstall, merged_jni_libs duplicado, just_audio.play() que só completa ao pausar/terminar (não aguardar em tocar()), transferência de Backup/stems/áudio/analises com run-as, e como fechar (instalar APK regular, desconectar e limpar). Carregar ao planejar ou rodar E2E no celular físico, ao ver "did not complete"/timeout/device offline num integration_test, ao instalar ou transferir biblioteca/stems para o aparelho, e ao investigar "não toca" no Android.
---

# E2E no Android: emulador por padrão; físico só quando o teste exige

**Regra do dono (2026-12-24):** E2E roda em **emulador/simulador** por padrão —
o celular físico é de uso pessoal do dono, não é dispositivo de desenvolvimento.
O físico só se justifica quando o teste exige **ação humana da qual o projeto
dependa** ou **compatibilidade específica de hardware/SO**. Uma função tratável
e testável em E2E **não obriga** a usar aparelho físico; não declare "falta prova
física" quando o emulador/simulador já exercita o fluxo real (UI + ponte + disco).

Caso de origem do que só o físico pegou (2026-12-21): o dono relatou que não
conseguia ouvir stems no smartphone. A inspeção do Motorola edge 50 neo
(Android 16, API 36) mostrou o dado ausente/antigo; a prova com 6 obras e foco
por stem encontrou dois defeitos reais (`backup.rs` não religava ao reaplicar;
`JustAudioEngine.tocar()` aguardava `just_audio.play()` e prendia o seletor de
foco). O teste que passou em emulador não pegou nenhum dos dois. Ver
[insight](../../../docs/insights/2026-12-21-stems-em-tempo-real-foco-android-e-prova-fisica.md).
Isso justifica o físico para **compatibilidade** (Android real, `just_audio` no
aparelho, dados reais); não é requisito para todo `integration_test`.

## 0. Emulador primeiro (AVD `kentron`, API 36 arm64)

- Subir sem janela: `emulator -avd kentron -no-window -no-audio -no-boot-anim -no-snapshot-save`
  (caminho `$HOME/Library/Android/sdk/emulator/emulator`); espere
  `adb shell getprop sys.boot_completed` = `1` e rode
  `flutter test integration_test/<teste>.dart -d emulator-5554`.
- **Duplicata `libkentron_ffi.so` no build Android:** além de
  `build/app/intermediates/merged_jni_libs`, apague `build/app/generated/jniLibs`
  quando sobrou build release/de outra ABI (medido em 2026-12-24: o Gradle
  juntou `copyJniLibsflutterBuildRelease` antigo com o debug novo). Resolve sem
  `flutter clean`, preservando o cache do Rust.
- **Prova de tela que não apaga:** o AVD `kentron` vem com `stay_on_while_plugged_in=1`
  e tempo de tela no máximo, então a tela **nunca** apaga e qualquer resultado
  passa (medido em 2026-12-25). Antes: `settings put global stay_on_while_plugged_in 0`
  e `settings put system screen_off_timeout 30000`; veja a tela apagar **sem** o
  recurso; abra com ela acesa; amostre `dumpsys power | grep mWakefulness=`; e
  restaure os dois valores. O simulador iOS nunca apaga sozinho: lá se lê
  `isIdleTimerDisabled` do app com `lldb -p <pid>`.
- iOS: `xcrun simctl boot <UDID>` + `xcrun simctl bootstatus <UDID> -b` +
  `flutter test integration_test/<teste>.dart -d <UDID>`.
- Fechar tudo com `scripts/encerrar-dispositivos.sh` e conferir `adb devices` /
  `xcrun simctl list devices booted` vazios (skill `higiene-de-dispositivos`).
- Prova de 2026-12-24: `integration_test/backup_restauracao_plataforma_test.dart`
  passou **2/2** no emulador Android `kentron` **e** 2/2 no simulador iOS
  (iPhone 18 Pro, iOS 27.2), com `BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora`
  — sem aparelho físico.

## 1. Conectar (macOS bloqueia a LAN para shells)

- `adb devices` vazio / `No route to host` do shell ≠ aparelho fora da rede: o
  macOS bloqueia Rede Local para processos sem permissão. `ping` e `nc` pelo
  Terminal (via `osascript`) funcionam.
- **Porta certa:** o mDNS do Mac pode anunciar porta velha. `dns-sd -L adb-... _adb-tls-connect._tcp local`
  mostra o IP:porta; se `nc` pelo Terminal dá `Connection refused`, peça ao dono
  a porta exibida em **Opções do desenvolvedor → Depuração sem fio → Endereço
  IP e porta** (o toggle tem de estar ligado e a tela aberta). Não confie só no
  mDNS; a porta muda a cada ativação.
- **Proxy local:** com o IP:porta real, rode
  `perl /private/tmp/adb-proxy.pl 127.0.0.1 <portaLocal> <ip> <porta> &>` pelo
  Terminal (via `osascript -e 'tell application "Terminal" to do script "..."'`),
  então `adb connect 127.0.0.1:<portaLocal>` e use `-s 127.0.0.1:<portaLocal>`.
  O proxy de exemplo tem `can_read(120)`: **corte 120 s mata a conexão no meio
  de teste longo** (o `flutter test` tenta `adb uninstall` e o device fica
  offline). Faça uma cópia com 3600 s para provas longas; não rode dois proxies
  na mesma porta.
- Não deixe proxy nem conexão ao terminar; `adb disconnect 127.0.0.1:<porta>` e
  matar o PID do proxy no fim (o relatório de saída `adb devices` vazio).

## 2. Preparar e diagnosticar o aparelho

- **Dados primeiro.** Antes de acusar o app, leia o estado real:
  `adb -s <dev> shell run-as com.kentron.kentron_app ls -la app_flutter/.kentron/library`
  e `cat` de `library.json`, `<obra>/meta.json` (gravação/hash/caminho),
  `stems/<hash>/manifest.json` (`revisao` tem de ser a atual, ex. 3),
  `ajustes.json`. "Não ouço stem" pode ser obra sem gravação, cache de revisão
  antiga ou só cifra.
- O APK debug é `DEBUGGABLE` → `run-as` lê e escreve os dados privados do app
  (`app_flutter/.kentron/...`). Isso vale para inspecionar, copiar backup e
  remover arquivo de teste; não use para trocar regra de produção.
- **Snapshot antes de restaurar:** salve ao menos `library.json`, `analises/`,
  metadados e `meta.json` das obras e `ajustes.json` (tar pelo `run-as`), para
  poder explicar/reverter. Não faça backup de stems/mixdown se o objetivo for só
  texto (ocupa centenas de MB).
- **Tela desbloqueada é requisito:** `input keyevent KEYCODE_WAKEUP` acorda; se
  `dumpsys window | grep mDreamingLockscreen` mostrar `true`, só o dono
  desbloqueia (PIN/impressão). Peça ao dono para desbloquear e manter a tela
  acesa. Durante a prova, `settings put system screen_off_timeout 1800000`
  (30 min) e **restaure** ao fim (`30000` é um padrão seguro).
- **moto_freezer:** ao bloquear a tela/10 s depois, o Motorola congela o
  processo de teste (`logcat`: `freezing ... adj=900 adjType=cch-empty`) e o
  `flutter test` termina em `did not complete`/timeout sem erro de código. Antes
  de culpar o teste, confira relógio da tela e logcat.

## 3. Rodar `integration_test` no aparelho

- Sempre passe **`--no-uninstall`**:
  `flutter test integration_test/<arquivo>.dart -d 127.0.0.1:<portaLocal> --dart-define=... --no-uninstall`.
  O padrão do `flutter test` é `uninstallApp: true` e remove o app + dados no
  fim/falha (o teste físico restaura a biblioteca e precisa preservá-la).
- No meio do teste, o app **é** o pacote `com.kentron.kentron_app` com os dados
  reais de `app_flutter/.kentron`; testes condicionais usam `--dart-define` (ex.:
  `SEIS_OBRAS=true`) para não exigir o acervo do dono no CI.
- **Gradle "2 files found ... libkentron_ffi.so":** o caminho do `flutter test`
  não limpa `build/app/intermediates/merged_jni_libs` como
  `scripts/gate-apk-debug.sh`; remova essa pasta e também
  `build/app/generated/jniLibs` (resto de build release/ABI antiga) antes do
  build/test — foi o que resolveu no emulador em 2026-12-24.
- **Não `await` o `play()` do `just_audio`.** O contrato do `just_audio` diz que
  `play()` só completa ao **pausar/terminar/interromper**; num WAV de 400 s isso
  vira timeout de 15 min. `JustAudioEngine.tocar()` deve iniciar o play e tratar
  o future longo em segundo plano (reportando erro via `FlutterError`); no teste
  use `unawaited(motor.tocar())` + `Future.delayed(900 ms)` + `motor.pausar()`,
  ou meça o retorno de `tocar()` (regressão: < 1000 ms num WAV de 1,5 s) e a
  posição > 0. Não espere `pumpAndSettle` com player tocando (a posição gera
  frames contínuos); use `pump` fixo e `Future.delayed`.
- Teste o caminho real de UI (dropdown, botões) e asserte o efeito persistido
  (`ajustes.json`, arquivo de saída, `gravacao.existe`) — não só que o widget
  apareceu. Se o toque no menu acusar `warnIfMissed`, toque no texto/use o item
  e confirme o estado, não silencie a checagem.
- Ao fim do ciclo, **reinstale o APK regular** com
  `adb install -r apps/kentron_app/build/app/outputs/flutter-apk/app-debug.apk`
  (o `flutter test` instala build de teste), confira `firstInstallTime`
  preservado e `lastUpdateTime` novo, abra o app (`monkey ... LAUNCHER`) e
  confira `dumpsys activity activities | grep mResumedActivity`.

## 4. Transferir Biblioteca, stems, cifra e áudio

- O caminho oficial entre aparelhos é **Backup** (`backup_selecionar` →
  `backup_criar` → ZIP `manifest.json` + itens; `backup_conferir` →
  `backup_aplicar` no destino). O catálogo inclui texto (obra/cifra/revisões),
  agenda, stems e áudio; **não inclui** `analises/` (BPM/metrônomo), nem
  modelos/caches.
- No Mac, marque `texto`+`audio`+`stem` das obras desejadas e crie o ZIP; ele
  comprime texto (deflate) e guarda WAV/MP3 sem compressão. 1,8 GB levou ~5 min
  por `adb push` via proxy (~6 MB/s).
- Para o aparelho: `adb push zip /data/local/tmp/`; `run-as ... cp` para
  `app_flutter/.kentron/backups/` (crie a pasta); confira `sha256sum` dos dois
  lados; remova o `/data/local/tmp/` depois. No destino, `backupConferir` mostra
  `novos/iguais/conflitos/corrompidos`; conflitos de `meta.json` (caminho local ×
  origem) se resolvem substituindo (`substituir` = todos os conflitos) e o
  `aplicar` religa o áudio pelo sha256. Exija `naoReligados` vazio, `recusadas`
  vazio e `foraDoIndice` vazio.
- Copie os JSONs de `analises/<hash>.json` das obras à parte (pb: sem análise o
  Estudo abre sem BPM: "o motor não decidiu"). O `meta.json` restaurado aponta
  para `<docs>/.kentron/library/audio/<obra>/...` no aparelho — confira
  `gravacao.existe`.
- Stem correto é `stems/<hash>/` com os 6 WAV + `manifest.json` de `revisao`
  atual. Para trocar um cache antigo, copie os arquivos novos por `run-as`
  (ou apague o diretório e re-separe); não misture stems sem revisão.
- Depois da validação, remova do aparelho o ZIP de teste (1,8 GB) e confira que
  a Biblioteca lista as obras e os arquivos de áudio existem; deixe o app
  regular aberto na Biblioteca.

## 5. Fechar sem deixar rastro

- Restaure `screen_off_timeout`; pause qualquer player aberto; force-stop ou
  deixe o app na Biblioteca; instale o APK normal; `adb disconnect`, mate o
  proxy, confirme `adb devices` vazio.
- Registre no quadro o hardware, a APK/versão, o `firstInstallTime` preservado,
  quantas obras/arquivos entraram, os tempos medidos e os limites (APK debug ×
  release, sem iOS físico, sem audição subjetiva do agente).
- **Só declare funcional com evidência do aparelho:** posição do player real,
  linhas `ANTES`/`RESTAURAR`/`FOCO OK`/`OBRA OK`, arquivos conferidos e
  capturas, não só o resultado verde do teste.
