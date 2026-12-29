#!/usr/bin/env bash
# Constrói o Android App Bundle (.aab) de release com a mesma assinatura do APK.
#
# A assinatura vem do ambiente (KENTRON_ANDROID_KEYSTORE_FILE,
# KENTRON_ANDROID_KEYSTORE_PASSWORD, KENTRON_ANDROID_KEY_ALIAS e
# KENTRON_ANDROID_KEY_PASSWORD); sem ela o Gradle falha alto. Para teste local
# com a chave de debug, use KENTRON_ANDROID_ALLOW_DEBUG_SIGNING=1 explicitamente.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER="${FLUTTER:-flutter}"

cd "$RAIZ/apps/kentron_app"
# Mesma limpeza do build do APK: o registrante gerado pode citar integration_test
# e o intermediário de jniLibs duplica libapp.so em builds repetidos.
rm -rf build/app/intermediates/merged_jni_libs
# Sobra do build de depuração (o do gate de push) duplica a mesma biblioteca.
rm -rf build/app/generated/jniLibs
rm -f android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java
exec "$FLUTTER" build appbundle --release   --target-platform android-arm64,android-x64   "$@"
