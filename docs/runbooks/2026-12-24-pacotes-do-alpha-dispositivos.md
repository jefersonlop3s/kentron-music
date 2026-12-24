# Pacotes e aparelhos do alpha da banda (E-006, ADR-0070)

**Estado (2026-12-24):** pacotes verificados para o alpha local. O dono decidiu
(ADR-0070) que a banda usa Android e macOS; o **iPhone 8** é alvo por
**sideload**, mas todo teste de iOS é **local no simulador** (o que o simulador
registrar de pronto é o aceitável; sem reescrita de compatibilidade iOS).

## Aparelhos e pré-requisitos

- **Banda (ADR-0070, D2):** Xiaomi Redmi 9T, Xiaomi Redmi Note 10s, Xiaomi Redmi
  Note 11, iPhone 8, Motorola Moto Edge 50 Neo, notebook Lenovo (Ryzen 5 5500,
  20 GB, Windows 11 Pro ou 10 — não é do dono), MacBook Air M5 e MacBook Air M1
  (do dono).
- **Testers:** Xiaomi Redmi Note 14, Blackview Tab 16, Samsung M55.
- **Android (app):** `minSdk 24` (Android 7.0+), `targetSdk 36`, ABI
  **`arm64-v8a`**. Conferir na instalação (`adb install -r`); aparelho 32-bit ou
  Android < 7 não é suportado.
- **macOS:** app **arm64**, alvo mínimo **macOS 13** (MacBook Air M1/M5).
- **iOS:** iPhone 8 por sideload; validação local só no simulador (arm64).
- **Windows:** o alvo existe no app, mas o notebook Lenovo não é do dono; não
  há pacote Windows validado nesta rodada (ver E-014).

## Pacotes construídos e conferidos (2026-12-24, `main` `723bc72f`)

Os artefatos ficam em `build/` (não versionados); o hash registra exatamente o
que foi conferido nesta rodada. **Não são release pública:** os Android daqui
são de teste local e o macOS é ad-hoc sem notarização.

| Pacote | Comando | Tamanho / sha256 | Estado |
|---|---|---|---|
| Android **debug** arm64 (instalar no dev/Motorola) | `./scripts/gate-apk-debug.sh` | `apps/kentron_app/build/app/outputs/flutter-apk/app-debug.apk` — 205,8 MB; `50d56c1d92590b08d61adcbeaac2b3fb81f78b4026db51c635ff80a384ea001e` | ✅ construído e instalado no Motorola (`firstInstallTime` preservado) e aberto |
| Android **release** local, **debug-signed** (só teste) | `KENTRON_ANDROID_ALLOW_DEBUG_SIGNING=1 ./scripts/build-android-apk.sh` | `apps/kentron_app/build/app/outputs/flutter-apk/app-release.apk` — 58,0 MB; `236d50eb9cf862b4df7418f533d8917d575740c91038efd2c6147d0047636d77` | ✅ `apksigner`: v2 válido; `aapt2`: `com.kentron.kentron_app`, versionCode 2, versionName `0.1.0-alpha.2`, target 36, `native-code: arm64-v8a` — **não distribuir** (assinatura de debug; o AAB/APK assinados de release saem do workflow com os secrets `ANDROID_*`) |
| macOS **release** arm64 (ad-hoc) | `flutter config --enable-macos-arm64-only && flutter build macos --release` (depois `flutter config --no-enable-macos-arm64-only`, como o workflow) | `apps/kentron_app/build/macos/Build/Products/Release/kentron_app.app` — 60 MB | ✅ `lipo`: `arm64` no executável e no framework; `verificar_macho_apple.py`: tabela de strings alinhada; `codesign --verify`: ad-hoc válido |
| iOS **simulador** arm64 | `flutter test integration_test/<teste>.dart -d <UDID do simulador>` | não gera IPA | ✅ `sessao_plataforma_test` 2/2 e `agenda_excluir_plataforma_test` 1/1 no **iPhone 18 Pro (iOS 27.2)**; simulador encerrado |
| iOS **aparelho** arm64 — app sem codesign (base para sideload do iPhone 8) | `flutter build ios --release --no-codesign`; IPA montado de `Runner.app` (`Payload/Runner.app`) | `apps/kentron_app/build/ios/iphoneos/Runner.app` (56 MB) e `apps/kentron_app/build/ios/ipa/Kentron-0.1.0-alpha.2-ios-arm64-unsigned.ipa` (20 MB; sha256 `b207c4fd59804a30403583852af79ffd4af46282464486079d688a1f101cc21c`) | ⚠️ **sem assinatura** (não instala sozinho; ferramenta de sideload precisa assinar com a conta Apple do dono) — `lipo`: `arm64` no executável e no framework; build de dispositivo aceito; testes de iOS continuam só no simulador (ADR-0070) |

**Observações de build:**

- `flutter build ios --simulator --debug` genérico (sem `-d <simulador>`)
  falha neste Flutter/Xcode tentando `x86_64-apple-ios`, alvo sem prebuilt do
  `ort-sys` (mesmo limite já registrado na ADR-0008); a validação de iOS é pelo
  teste de integração no simulador arm64, que compila e roda. Já
  `flutter build ios --release --no-codesign` (aparelho `arm64`) compila
  (58,5 MB `Runner.app`, `arm64`), e o `.ipa` acima é só o empacotamento desse
  app **sem assinatura** para o sideload futuro; nenhum teste em iPhone físico
  foi feito (decisão do dono: simulador).
- `flutter build macos --release` sem `enable-macos-arm64-only` tenta
  `x86_64-apple-darwin` e falha no validador da toolchain; o workflow de release
  liga `enable-macos-arm64-only` antes do build (foi o que se fez localmente,
  com a configuração restaurada em seguida).
- `app-release.apk` local está assinado com a chave de debug (apenas para
  inspeção/teste); o pacote de testadores/Play continua vindo do workflow
  `release.yml`/`play-publish.yml`.

## Instalar nos aparelhos

- **Android (Motorola/Redmi/Blackview/Samsung):**
  `adb install -r build/app/outputs/flutter-apk/app-debug.apk` (dev/teste) ou
  `adb install -r build/app/outputs/flutter-apk/app-release.apk` (release local
  debug-signed). Sem `adb`: copiar o APK e abrir com "instalar de fontes
  desconhecidas". Para não perder dados: `-r` preserva o pacote; conferir
  `firstInstallTime` antes/depois quando o aparelho tiver biblioteca.
- **macOS (MacBook Air M1/M5):** abrir `kentron_app.app` (ou copiar o bundle
  para `/Applications`). Como é ad-hoc **sem Developer ID/notarização**, o
  macOS pode pedir permissão em Preferências do Sistema > Privacidade e
  Segurança (ou remover quarentena se veio por download: `xattr -dr
  com.apple.quarantine kentron_app.app`). Não é release pública.
- **iPhone 8:** alvo por sideload; o teste de iOS é só no simulador, sem
  reescrita de compatibilidade. Nesta rodada foi gerado o **IPA arm64 sem
  assinatura** (tabela acima); falta o dono assinar/instalar com a ferramenta
  de sideload e a conta Apple (não é bloqueio de qualidade do alpha).

## Provas desta rodada (aparelhos virtuais/físicos)

- **Motorola edge 50 neo (Android 16/API 36, USB):**
  `integration_test/agenda_excluir_plataforma_test.dart` **1/1**
  (`AGENDA_EXCLUIR_OK evento_removido=culto-teste`), com o build regular
  reinstalado (`firstInstallTime` 2026-12-22 23:23:44 preservado,
  `screen_off_timeout` 1800000 ms intacto, dados do dono preservados).
- **Votação do âncora endurecida em LAN real:** `integration_test/votacao_lan_plataforma_test.dart`
  no **Motorola** (`192.168.6.115:40488`) × **macOS** (dois nós em
  `192.168.6.130:40489/40490`), três chaves X25519, votos 2×1: os três nós
  apuraram `eleito=84d9d9af… votos=3 quorum=2 presentes=3 candidatos=2`; a ponta
  macOS rodou pelo Terminal (permissão de Rede Local). Rodou verde após o
  endurecimento de `INICIO`/líder/reconstrução de 2026-12-24.
- **iOS Simulator (iPhone 18 Pro, iOS 27.2):** `sessao_plataforma_test` **2/2**
  e `agenda_excluir_plataforma_test` **1/1** (`AGENDA_EXCLUIR_OK`); simulador
  desligado ao fim (`xcrun simctl list devices booted` vazio).
- **Android release local:** `apksigner verify` OK (v2), `aapt2` confirma
  arm64-v8a/versionCode 2/target 36; **macOS release:** `arm64`, Mach-O
  alinhado, ad-hoc válido.

## Limites / pendências

- **iPhone 8 físico:** só sideload; nenhum teste em iPhone físico (decisão do
  dono: simulador local); o sideload não foi gerado.
- **Aparelhos da banda/testers:** só o Motorola foi testado nesta rodada; os
  Redmi/Blackview/Samsung e os MacBooks precisam de instalação e conferência em
  cada aparelho. A compatibilidade Android é `minSdk 24` + `arm64-v8a`.
- **Provas físicas ainda a agendar:** dois celulares + Wi-Fi com isolamento de
  clientes (segundo Android a ver com familiares), duas bandas reais na LAN
  (ADR-0063) e o ensaio do alpha com a banda (F5.9).
- **iOS build genérico** `flutter build ios --simulator` continua pedindo
  `x86_64-apple-ios`; usar o teste de integração no simulador arm64 (registro
  ADR-0008/ADR-0070).
- **Duas bandas na LAN (ADR-0063):** o teste `duas_bandas_lan_plataforma_test.dart`
  passou com host e convidado em dois processos macOS na interface
  `192.168.6.130` (`DUAS_BANDAS_LAN_OK`); a rodada com o Motorola como convidado
  físico fica para quando ele estiver conectado (o aparelho desconectou antes).
