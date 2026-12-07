#!/usr/bin/env bash
# Constrói o APK de release com os ABIs suportados.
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
exec "$FLUTTER" build apk --release \
  --target-platform android-arm64,android-x64 \
  "$@"
