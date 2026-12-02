#!/usr/bin/env bash
# Roda o app no **macOS desktop**.
#
# HISTÓRICO: até 2026-12-02 este script existia para **contornar** um framework
# inválido — o pipeline de native assets entregava o núcleo com a tabela de
# strings do Mach-O desalinhada e o dyld recusava com
# `mis-aligned LINKEDIT string pool`. O contorno substituía o binário do
# framework pelo dylib do cargo e reassinava.
#
# CAUSA RAIZ ENCONTRADA (2026-12-02): o `strip = "debuginfo"` que o Cargo aplica
# por padrão no release deixava o `LC_SYMTAB.stroff` ≡ 4 (mod 8) nesta toolchain
# (Rust 1.97.1 + Xcode 27.2). O conserto está em `[profile.release] strip = "none"`
# no `Cargo.toml`, e o gate `tools/verificar_macho_apple.py` impede a volta.
# **O contorno não é mais necessário** — este script agora só constrói, verifica
# e abre.
#
# Uso: scripts/rodar-macos.sh [--release]
set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE"

MODO="debug"
PASTA="Debug"
CFG="debug"
if [ "${1:-}" = "--release" ]; then
    MODO="release"
    PASTA="Release"
    CFG="release"
elif [ -n "${1:-}" ]; then
    echo "uso: $0 [--release]" >&2
    exit 2
fi

echo "1/3 · construindo o app ($MODO)…"
(cd apps/kentron_app && flutter build macos "--$CFG")

APP="apps/kentron_app/build/macos/Build/Products/$PASTA/kentron_app.app"
FW="$APP/Contents/Frameworks/kentron_ffi.framework/Versions/A/kentron_ffi"
if [ ! -f "$FW" ]; then
    echo "✗ o framework não existe em $FW" >&2
    exit 1
fi

echo "2/3 · verificando o Mach-O (tabela de strings alinhada)…"
if ! python3 tools/verificar_macho_apple.py "$FW"; then
    echo "✗ o framework saiu inválido — veja" \
        "docs/gaps/2026-12-01-framework-native-assets-invalido.md" >&2
    exit 1
fi

echo "3/3 · abrindo o app (stdout/stderr capturados)…"
LOG="/tmp/kentron-app.log"
: > "$LOG"
# Abrir o binário direto (em vez de `open`) é o que preserva o lado Dart: os
# `print`/`debugPrint` do app e os `eprintln` do núcleo não vão para o log
# unificado — vão para o stdout/stderr do processo.
nohup "$APP/Contents/MacOS/kentron_app" > "$LOG" 2>&1 &
echo "✓ app aberto a partir de $APP"
echo "  log do app (Dart + núcleo): $LOG"
echo "  acompanhe com: tail -f $LOG"
