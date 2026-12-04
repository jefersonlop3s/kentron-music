#!/usr/bin/env bash
# Experimento de escuta dos stems — ≥20% do repertório.
#
# Para cada MP3 da amostra sistemática (1 a cada 5), separa os **seis stems**
# com o mesmo `htdemucs_6s` do app e grava em `<saida>/stems/<slug>/` junto do
# `analise.json`. O dono ouve o original × cada stem e responde no `LEIA-ME.md`.
#
# Uso:
#   scripts/experimento-stems.sh [raiz] [saida]
#   raiz  = pasta do repertório (padrão ~/Music/MP3)
#   saida = pasta da avaliação (padrão ~/Music/kentron-avaliacao)
#
# Requisitos: `./target/release/mir` (cargo build --release -p mir_engine) e o
# modelo `~/.kentron/library/modelos/htdemucs_6s.onnx` (scripts/baixar-pesos.sh).
set -euo pipefail

raiz="${1:-$HOME/Music/MP3}"
saida="${2:-$HOME/Music/kentron-avaliacao}"
mir="${MIR:-./target/release/mir}"
modelo="${MODELO:-$HOME/.kentron/library/modelos/htdemucs_6s.onnx}"

[[ -x "$mir" ]] || { echo "erro: mir não encontrado/executável em $mir" >&2; exit 1; }
[[ -f "$modelo" ]] || { echo "erro: modelo ausente em $modelo" >&2; exit 1; }
[[ -d "$raiz" ]] || { echo "erro: repertório ausente em $raiz" >&2; exit 1; }

mkdir -p "$saida/stems"

total=$(find "$raiz" -type f -name '*.mp3' | wc -l | tr -d ' ')
amostra=()
while IFS= read -r arq; do
    amostra+=("$arq")
done < <(find "$raiz" -type f -name '*.mp3' | sort | awk 'NR % 5 == 1')
minimo=$(( (total + 4) / 5 ))
if [[ "${#amostra[@]}" -lt "$minimo" ]]; then
    echo "erro: amostra curta (${#amostra[@]} de $total; mínimo $minimo)" >&2
    exit 1
fi

livre_kb=$(df -k "$saida" | awk 'NR==2 {print $4}')
if [[ "${livre_kb:-0}" -lt 5242880 ]]; then
    echo "erro: menos de 5 GiB livres em $saida (tem $((livre_kb / 1024)) MiB)" >&2
    exit 1
fi

: > "$saida/indice.tsv"
feitas=0
for arq in "${amostra[@]}"; do
    base="$(basename "$arq" .mp3)"
    slug="$(printf '%s' "$base" \
        | tr -cs 'A-Za-z0-9' '-' \
        | tr '[:upper:]' '[:lower:]' \
        | sed 's/^-//; s/-$//')"
    [[ -n "$slug" ]] || slug="musica-$feitas"
    destino="$saida/stems/$slug"
    if [[ -d "$destino" && -n "$(ls -A "$destino" 2>/dev/null)" ]]; then
        echo "== $base (já existe, pulando)"
        printf '%s\t%s\t%s\n' "$slug" "$base" "$arq" >> "$saida/indice.tsv"
        feitas=$((feitas + 1))
        continue
    fi
    echo "== [$((feitas + 1))/${#amostra[@]}] $base"
    mkdir -p "$destino"
    "$mir" "$arq" --stems onnx --json > "$destino/analise.json"
    tmp="/tmp/kentron-stems/$base"
    if [[ ! -d "$tmp" ]]; then
        echo "erro: stems não escritos em $tmp" >&2
        exit 1
    fi
    mv "$tmp"/* "$destino"/
    rmdir "$tmp" 2>/dev/null || true
    printf '%s\t%s\t%s\n' "$slug" "$base" "$arq" >> "$saida/indice.tsv"
    feitas=$((feitas + 1))
done

cat > "$saida/LEIA-ME.md" <<'TXT'
# Avaliação dos stems — amostra do repertório

Cada pasta em `stems/` tem os **seis stems** da separação (`vocals.wav`,
`drums.wav`, `bass.wav`, `guitar.wav`, `piano.wav`, `other.wav`), o
`manifest.json` e o `analise.json` (o que o motor viu). O `indice.tsv` tem o
slug, o nome e o caminho do MP3 original.

**O que avaliar**, para cada música (ouvindo o original × cada stem):

1. **baixo** — isola o baixo? Ou vaza voz/bumbo?
2. **guitarra** — é a guitarra? Ou está com o piano?
3. **piano** — tem piano? Ou está mudo?
4. **drums / vocals / other** — o que vaza e o que falta?
5. **comparação** — o que melhora e o que piora em relação ao Moises?
6. **geral** — a separação serve para tocar/estudar? O que precisa melhorar?

A resposta alimenta a próxima rodada da separação/timbre.
TXT

echo "pronto: $feitas músicas em $saida"
