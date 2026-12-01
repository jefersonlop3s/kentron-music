#!/usr/bin/env bash
# Baixa o modelo ONNX htdemucs_6s da ORIGEM OFICIAL e verifica o hash.
# Uso:  scripts/baixar-pesos.sh
#
# O modelo é colocado em models/weights/htdemucs_6s/htdemucs_6s.onnx e o
# SHA-256 é conferido contra o models/MANIFEST.toml. O download vai para um
# `.part` e só é promovido depois de conferir: arquivo truncado nunca fica no
# caminho canônico.

set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE"

MODEL_DIR="models/weights/htdemucs_6s"
MODEL_PATH="$MODEL_DIR/htdemucs_6s.onnx"

# Hash e URL da origem oficial (models/MANIFEST.toml, entrada htdemucs_6s_onnx).
# Sem espelho próprio: a decisão é baixar do exportador (ADR-0027, emendada em
# 2026-12-01). A origem é um CDN e publica o sha256 como `x-linked-etag`.
EXPECTED="7ce55792e2231c93fbf92de95f5fd5b3a5e6c89f7db690dfd693e8f1dce56869"
URL="https://huggingface.co/StemSplitio/htdemucs-6s-onnx/resolve/main/htdemucs_6s_fp16weights.onnx"

if [ -f "$MODEL_PATH" ]; then
    echo "✓ modelo já existe em $MODEL_PATH"
    echo "verificando hash…"
    HASH=$(shasum -a 256 "$MODEL_PATH" | cut -d' ' -f1)
    if [ "$HASH" = "$EXPECTED" ]; then
        echo "✓ hash ok"
        exit 0
    fi
    echo "✗ hash não confere (esperado $EXPECTED, obtido $HASH)"
    echo "  baixando novamente…"
    rm -f "$MODEL_PATH"
fi

mkdir -p "$MODEL_DIR"

echo "baixando modelo ONNX (htdemucs_6s, fp16, 136 MB)…"
echo "  $URL"
# `-f` reprova em HTTP 4xx/5xx — sem ele, uma página de erro vira "modelo".
curl -fL --retry 3 --retry-delay 2 -o "$MODEL_PATH.part" "$URL"

echo "verificando hash…"
HASH=$(shasum -a 256 "$MODEL_PATH.part" | cut -d' ' -f1)
if [ "$HASH" != "$EXPECTED" ]; then
    echo "✗ hash não confere" >&2
    echo "  esperado: $EXPECTED" >&2
    echo "  obtido:   $HASH" >&2
    rm -f "$MODEL_PATH.part"
    exit 1
fi

mv "$MODEL_PATH.part" "$MODEL_PATH"
echo "✓ modelo baixado e verificado: $MODEL_PATH ($(du -h "$MODEL_PATH" | cut -f1))"
