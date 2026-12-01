#!/usr/bin/env bash
# Roda o app no **macOS desktop** com o núcleo Rust funcionando.
#
# Por que existe: o pipeline de *native assets* do Flutter entrega, para o
# `.framework` do `kentron_ffi`, um binário que o dyld **recusa** com
# `mis-aligned LINKEDIT string pool` (medido em 2026-12-01, macOS e iOS). O
# artefato do pipeline tem 31,7 MB; o dylib que o próprio cargo gera tem ~48 MB
# e é válido. As etapas isoladas do pipeline (strip -x -S, install_name_tool,
# lipo, codesign) **não** reproduzem o defeito — por isso o conserto é: pegar o
# dylib do cargo, pôr no framework, reassinar. É paliativo declarado: a causa
# raiz fica para a investigação do artefato do Flutter (ver PENDING).
#
# Uso: scripts/rodar-macos.sh [--release]
set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE"

MODO="debug"
PERFIL="debug"
PASTA="Debug"
if [ "${1:-}" = "--release" ]; then
    MODO="release"
    PERFIL="release"
    PASTA="Release"
elif [ -n "${1:-}" ]; then
    echo "uso: $0 [--release]" >&2
    exit 2
fi

echo "1/4 · construindo o app ($MODO)…"
if [ "$MODO" = "release" ]; then
    (cd apps/kentron_app && flutter build macos --release)
    CARGO_PERFIL="--release"
else
    (cd apps/kentron_app && flutter build macos --debug)
    CARGO_PERFIL=""
fi

echo "2/4 · construindo o núcleo para apple-darwin ($MODO)…"
cargo build -p kentron_ffi --target aarch64-apple-darwin $CARGO_PERFIL

DYLIB="target/aarch64-apple-darwin/$PERFIL/libkentron_ffi.dylib"
if [ ! -f "$DYLIB" ]; then
    echo "✗ o dylib não existe em $DYLIB" >&2
    exit 1
fi

APP="apps/kentron_app/build/macos/Build/Products/$PASTA/kentron_app.app"
FW="$APP/Contents/Frameworks/kentron_ffi.framework/Versions/A/kentron_ffi"
if [ ! -f "$FW" ]; then
    echo "✗ o framework não existe em $FW" >&2
    exit 1
fi

echo "3/4 · substituindo o binário do framework e reassinando…"
cp "$DYLIB" "$FW"
xcrun install_name_tool -id @rpath/kentron_ffi.framework/kentron_ffi "$FW"
codesign --force --sign - "$FW"
codesign --force --deep --sign - "$APP" >/dev/null

echo "4/4 · abrindo o app (stdout/stderr capturados)…"
LOG="/tmp/kentron-app.log"
: > "$LOG"
# Abrir o binário direto (em vez de `open`) é o que preserva o lado Dart: os
# `print`/`debugPrint` do app e os `eprintln` do núcleo não vão para o log
# unificado — vão para o stdout/stderr do processo.
nohup "$APP/Contents/MacOS/kentron_app" > "$LOG" 2>&1 &
echo "✓ app aberto a partir de $APP"
echo "  log do app (Dart + núcleo): $LOG"
echo "  acompanhe com: tail -f $LOG"
