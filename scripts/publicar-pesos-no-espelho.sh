#!/usr/bin/env bash
# Publica os pesos do separador no espelho próprio (sp-assets) — ADR-0027.
#
# Uso:
#   scripts/publicar-pesos-no-espelho.sh              # ensaio: confere tudo e mostra o que faria
#   scripts/publicar-pesos-no-espelho.sh --publicar   # cria a release e sobe os assets
#
# O upload é ato do dono (é a conta dele que hospeda). Este script não guarda
# credencial: usa a sessão do `gh` já autenticada. Ele confere o SHA-256 do
# arquivo local ANTES de subir e o `digest` que o GitHub reporta DEPOIS — se
# qualquer um divergir, reprova.
#
# O blob de 136 MB NÃO entra no git: vai como asset de release (o GitHub recusa
# arquivo acima de 100 MB por push). O diretório de proveniência no sp-assets é
# versionado à parte (ver docs/runbooks/publicar-pesos-no-espelho.md).

set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE"

REPO="personal-digital-sovereignty/sp-assets"
TAG="demucs-htdemucs-6s-v1"
ARQUIVO="models/weights/htdemucs_6s/htdemucs_6s.onnx"
NOME_ASSET="htdemucs_6s_fp16weights.onnx"
ESPERADO="7ce55792e2231c93fbf92de95f5fd5b3a5e6c89f7db690dfd693e8f1dce56869"
TAMANHO_ESPERADO=136428532

PUBLICAR=0
if [ "${1:-}" = "--publicar" ]; then
    PUBLICAR=1
elif [ -n "${1:-}" ]; then
    echo "uso: $0 [--publicar]" >&2
    exit 2
fi

precisa() {
    command -v "$1" >/dev/null 2>&1 || {
        echo "✗ falta '$1' no PATH: $2" >&2
        exit 127
    }
}

precisa gh "instale o GitHub CLI (https://cli.github.com)"
precisa shasum "esperado no macOS; no Linux use sha256sum e ajuste o script"

if ! gh auth status >/dev/null 2>&1; then
    echo "✗ o 'gh' não está autenticado — rode 'gh auth login' (o upload é ato do dono)" >&2
    exit 1
fi

if [ ! -f "$ARQUIVO" ]; then
    echo "✗ o arquivo não existe: $ARQUIVO" >&2
    echo "  baixe primeiro com: scripts/baixar-pesos.sh --origem" >&2
    exit 1
fi

echo "conferindo o arquivo local…"
HASH=$(shasum -a 256 "$ARQUIVO" | cut -d' ' -f1)
TAMANHO=$(wc -c < "$ARQUIVO" | tr -d ' ')
if [ "$HASH" != "$ESPERADO" ]; then
    echo "✗ sha256 local diverge do registrado (MANIFEST)" >&2
    echo "  esperado: $ESPERADO" >&2
    echo "  obtido:   $HASH" >&2
    exit 1
fi
if [ "$TAMANHO" != "$TAMANHO_ESPERADO" ]; then
    echo "✗ tamanho local diverge ($TAMANHO ≠ $TAMANHO_ESPERADO bytes)" >&2
    exit 1
fi
echo "✓ sha256 e tamanho conferem: $HASH · $TAMANHO bytes"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp THIRD_PARTY_NOTICES.md "$STAGE/THIRD_PARTY_NOTICES.md"
printf '%s  %s\n' "$HASH" "$NOME_ASSET" > "$STAGE/SHA256SUMS"

cat > "$STAGE/NOTES.md" <<'NOTES'
## Pesos do separador de fontes — HT-Demucs 6s (ONNX)

Espelho de distribuição do Kentron Music Hub (ADR-0027). O app baixa este
arquivo no primeiro uso, com comando explícito e SHA-256 conferido.

**Arquivo:** `htdemucs_6s_fp16weights.onnx` — 136.428.532 bytes
**SHA-256:** `7ce55792e2231c93fbf92de95f5fd5b3a5e6c89f7db690dfd693e8f1dce56869`

### Proveniência

- Modelo original: Hybrid Transformer Demucs v4 (`htdemucs_6s`), Meta Platforms,
  Inc. and affiliates — https://github.com/facebookresearch/demucs
- Export ONNX: `StemSplitio/htdemucs-6s-onnx` — https://huggingface.co/StemSplitio/htdemucs-6s-onnx
- Este release é uma **cópia byte a byte** do arquivo do exportador (o SHA-256
  acima é a prova); não houve re-exportação nem conversão.

### Licença e atribuição

MIT — "Copyright (c) Meta Platforms, Inc. and affiliates". O texto integral da
permissão, a atribuição ao exportador e a citação do artigo acompanham este
release em `THIRD_PARTY_NOTICES.md`.

Citação: Rouard, Simon; Massa, Francisco; Défossez, Alexandre.
*Hybrid Transformers for Music Source Separation.* ICASSP, 2023.

Não há vínculo com a Meta nem com o StemSplit; este é um espelho de
disponibilidade, e a origem está registrada acima.
NOTES

echo
echo "o que será publicado em $REPO (tag $TAG):"
echo "  · $NOME_ASSET ($TAMANHO bytes, sha256 $HASH)"
echo "  · THIRD_PARTY_NOTICES.md"
echo "  · SHA256SUMS"

if [ "$PUBLICAR" -ne 1 ]; then
    echo
    echo "ensaio: nada foi enviado. Para publicar de verdade:"
    echo "  $0 --publicar"
    exit 0
fi

echo
echo "criando a release…"
if gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1; then
    echo "✗ a release '$TAG' já existe em $REPO — não sobrescrevo" >&2
    echo "  se for intencional, publique com outra tag (v2) e atualize o MANIFEST" >&2
    exit 1
fi
gh release create "$TAG" --repo "$REPO" \
    --title "Pesos do separador HT-Demucs 6s (ONNX) — v1" \
    --notes-file "$STAGE/NOTES.md" \
    "$STAGE/THIRD_PARTY_NOTICES.md" "$STAGE/SHA256SUMS"

echo "subindo os pesos (136 MB)…"
gh release upload "$TAG" "$ARQUIVO#$NOME_ASSET" --repo "$REPO"

echo "conferindo o que o GitHub reporta…"
REPORTADO=$(gh api "repos/$REPO/releases/tags/$TAG" \
    --jq ".assets[] | select(.name==\"$NOME_ASSET\") | \"\(.digest) \(.size)\"")
DIGEST=$(echo "$REPORTADO" | cut -d' ' -f1)
TAMANHO_REMOTO=$(echo "$REPORTADO" | cut -d' ' -f2)
if [ "$DIGEST" != "sha256:$HASH" ] || [ "$TAMANHO_REMOTO" != "$TAMANHO_ESPERADO" ]; then
    echo "✗ o asset publicado não confere com o local" >&2
    echo "  reportado: $REPORTADO" >&2
    echo "  esperado:  sha256:$HASH $TAMANHO_ESPERADO" >&2
    exit 1
fi

URL="https://github.com/$REPO/releases/download/$TAG/$NOME_ASSET"
echo "✓ asset publicado e conferido pelo digest do GitHub"
echo "  $URL"
echo
echo "próximo passo (ato seu): apontar o app para essa URL no"
echo "models/MANIFEST.toml (campo weights_url) e rodar os gates."
