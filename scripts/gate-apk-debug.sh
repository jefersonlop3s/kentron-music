#!/usr/bin/env bash
# Gate do APK debug arm64 (PENDING "Gate que vê o app"): o defeito de ABI/
# `libc++_shared` chegou à main sem gate. O release continua em
# `scripts/build-android-apk.sh`; aqui o build é debug, só arm64, para o
# pipeline local e o pre-push verem o app inteiro (Rust + native assets +
# Gradle) sem o custo do release.
#
# Repete a limpeza de `merged_jni_libs` do script de release: um build anterior
# pode ter deixado `libkentron_ffi.so` nos dois intermediários e o
# `mergeDebugNativeLibs` reprova com "2 files found with path". Limpar só esse
# diretório evita recompilar o Rust inteiro.
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER="${FLUTTER:-}"
if [[ -z "$FLUTTER" ]]; then
  if command -v flutter >/dev/null 2>&1; then
    FLUTTER="$(command -v flutter)"
  elif [[ -x "$HOME/development/flutter/bin/flutter" ]]; then
    FLUTTER="$HOME/development/flutter/bin/flutter"
  else
    printf 'ERRO: Flutter não encontrado; instale o SDK 3.50.x ou defina FLUTTER.\n' >&2
    exit 1
  fi
fi

cd "$RAIZ/apps/kentron_app"
rm -rf build/app/intermediates/merged_jni_libs
"$FLUTTER" build apk --debug --target-platform android-arm64
APK="build/app/outputs/flutter-apk/app-debug.apk"
if [[ ! -s "$APK" ]]; then
  printf 'ERRO: o build debug terminou sem %s.\n' "$APK" >&2
  exit 1
fi
printf 'APK debug arm64: %s\n' "$APK"
