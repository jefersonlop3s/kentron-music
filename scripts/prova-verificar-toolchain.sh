#!/usr/bin/env bash
# Prova o gate da toolchain nos dois sentidos, em diretório temporário.
#
# Casos: (1) lista correta passa; (2) alvo pedido ausente reprova; (3) raiz e
# crate divergentes reprovam; (4) armv7 listado reprova (o runtime não o suporta).
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

montar() {
  local destino="$1"; shift
  mkdir -p "$destino/crates/kentron_ffi" "$destino/scripts"
  cat >"$destino/scripts/build-android-apk.sh" <<'SH'
flutter build apk --release --target-platform android-arm64,android-x64
SH
  {
    echo '[toolchain]'
    echo 'channel = "1.97.1"'
    echo 'targets = ['
    for alvo in "$@"; do echo "  \"$alvo\","; done
    echo ']'
  } >"$destino/rust-toolchain.toml"
  cp "$destino/rust-toolchain.toml" "$destino/crates/kentron_ffi/rust-toolchain.toml"
}

esperar() {
  local esperado="$1"; shift
  local caso="$1"; shift
  local saida
  set +e
  saida="$(python3 "$RAIZ/tools/verificar_toolchain.py" --raiz "$CASO" 2>&1)"
  local codigo=$?
  set -e
  if { [ "$esperado" = "0" ] && [ "$codigo" -ne 0 ]; } ||
     { [ "$esperado" = "1" ] && [ "$codigo" -eq 0 ]; }; then
    echo "❌ $caso: esperado $esperado, obteve $codigo"
    echo "$saida"
    exit 1
  fi
  echo "✅ $caso"
}

CASO="$TMP/correto"
montar "$CASO" aarch64-apple-darwin aarch64-apple-ios aarch64-linux-android x86_64-linux-android x86_64-apple-ios
esperar 0 "lista correta passa"

CASO="$TMP/faltando"
montar "$CASO" aarch64-apple-darwin aarch64-linux-android
esperar 1 "alvo pedido ausente reprova"

CASO="$TMP/divergente"
montar "$CASO" aarch64-apple-darwin aarch64-linux-android x86_64-linux-android
echo '    "x86_64-apple-ios",' >>"$CASO/crates/kentron_ffi/rust-toolchain.toml"
esperar 1 "raiz e crate divergentes reprovam"

CASO="$TMP/armv7"
montar "$CASO" aarch64-linux-android x86_64-linux-android armv7-linux-androideabi
esperar 1 "armv7 listado reprova"

echo "✅ prova do gate da toolchain: 4 casos"
