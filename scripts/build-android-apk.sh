#!/usr/bin/env bash
# Constrói o APK de release com os ABIs suportados.
#
# Assinatura: o Gradle lê KENTRON_ANDROID_KEYSTORE_FILE/PASSWORD/ALIAS/KEY_PASSWORD
# do ambiente (o workflow decodifica os secrets em $RUNNER_TEMP). Sem eles o
# release falha alto; KENTRON_ANDROID_ALLOW_DEBUG_SIGNING=1 é só para teste local.
#
# **Por que a lista é explícita:** o Flutter, sem `--target-platform`, pede
# armv7 + arm64 + x64; o ONNX Runtime (`ort-sys`) não publica binário para
# armv7 e o build aborta (medido em 2026-12-06). O app é arm64 (aparelho) e
# x86_64 (emulador) — ver a emenda da ADR-0008.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER="${FLUTTER:-flutter}"

cd "$RAIZ/apps/kentron_app"
# Build repetido do release duplica `libapp.so` nos intermediários do Gradle
# (`mergeReleaseNativeLibs`: merged_jni_libs × copyJniLibsflutterBuildRelease)
# e o build falha. Limpar só esse diretório resolve; `flutter clean` inteiro
# recompilaria o Rust à toa (medido em 2026-12-06).
rm -rf build/app/intermediates/merged_jni_libs
# Sobra do build de depuração (o do gate de push) duplica a mesma biblioteca.
rm -rf build/app/generated/jniLibs
# O registrante é GERADO e o último `flutter test` (integration_test, dev
# dependency) o deixou citando `integration_test`, que não existe no release.
# Apagar força o Flutter a reescrevê-lo para o build de produção.
rm -f android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java
exec "$FLUTTER" build apk --release \
  --target-platform android-arm64,android-x64 \
  "$@"
