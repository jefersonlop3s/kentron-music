#!/usr/bin/env bash
# Baixa o modelo ONNX do Basic Pitch (nmp.onnx) da ORIGEM OFICIAL e verifica o hash.
# Uso:  scripts/baixar-peso-basic-pitch.sh
#
# O peso vai para models/weights/basic_pitch/nmp.onnx (fora do git). O download
# usa `.part` e só promove depois de conferir o SHA-256 contra o MANIFEST:
# arquivo truncado nunca fica no caminho canônico. Licença Apache-2.0
# (Copyright 2022 Spotify AB) — ver THIRD_PARTY_NOTICES.md.

set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE"

MODEL_DIR="models/weights/basic_pitch"
MODEL_PATH="$MODEL_DIR/nmp.onnx"

# Hash, tamanho e URL da origem oficial pinada (models/MANIFEST.toml,
# entrada basic_pitch_nmp_onnx; commit dfb20ef5 de spotify/basic-pitch).
EXPECTED="2c3c1d144bfa61ad236e92e169c13535c880469a12a047d4e73451f2c059a0ec"
BYTES="230444"
URL="https://raw.githubusercontent.com/spotify/basic-pitch/dfb20ef559dff1792e11e022f3f0c7008c1dee6d/basic_pitch/saved_models/icassp_2022/nmp.onnx"

if [ -f "$MODEL_PATH" ]; then
    echo "✓ modelo já existe em $MODEL_PATH"
    echo "verificando hash…"
    HASH=$(shasum -a 256 "$MODEL_PATH" | cut -d' ' -f1)
    TAM=$(wc -c < "$MODEL_PATH" | tr -d ' ')
    if [ "$HASH" = "$EXPECTED" ] && [ "$TAM" = "$BYTES" ]; then
        echo "✓ hash e tamanho ok"
        exit 0
    fi
    echo "✗ hash ou tamanho não confere (esperado $EXPECTED/$BYTES, obtido $HASH/$TAM)"
    echo "  baixando novamente…"
    rm -f "$MODEL_PATH"
fi

mkdir -p "$MODEL_DIR"

echo "baixando modelo ONNX (Basic Pitch nmp.onnx, 230 KB)…"
echo "  $URL"
# `-f` reprova em HTTP 4xx/5xx — sem ele, uma página de erro vira "modelo".
curl -fL --retry 3 --retry-delay 2 -o "$MODEL_PATH.part" "$URL"

echo "verificando hash e tamanho…"
HASH=$(shasum -a 256 "$MODEL_PATH.part" | cut -d' ' -f1)
TAM=$(wc -c < "$MODEL_PATH.part" | tr -d ' ')
if [ "$HASH" != "$EXPECTED" ] || [ "$TAM" != "$BYTES" ]; then
    echo "✗ hash ou tamanho não confere" >&2
    echo "  esperado: $EXPECTED ($BYTES bytes)" >&2
    echo "  obtido:   $HASH ($TAM bytes)" >&2
    rm -f "$MODEL_PATH.part"
    exit 1
fi

mv "$MODEL_PATH.part" "$MODEL_PATH"
echo "✓ modelo baixado e verificado: $MODEL_PATH ($BYTES bytes)"
