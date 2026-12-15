#!/usr/bin/env bash
# Mede o motor contra o Harmonix Set, faixa por faixa.
#
# O usuário baixa o áudio (o conjunto NÃO distribui); este script só mede. Ele
# **corta cada arquivo à duração anotada** (`Duration` do metadata.csv) antes de
# rodar o motor — o download do YouTube pode trazer cauda/vinheta maior que o
# áudio original que o Harmonix anotou —, guarda o JSON e chama a régua em modo
# lote. Faixa sem áudio é pulada — e o resumo diz quantas entraram. Precisa de
# `ffmpeg` para o corte (sem ele falha alto, não mede pela metade).
#
#   uso: scripts/medir-harmonix.sh --audio ~/Music/harmonix --harmonix ~/harmonixset
#        [--saida /tmp/harmonix-rel] [--selecao tools/fixtures/harmonix/selecao.tsv]
#
# `--harmonix` é o conjunto baixado (só a pasta `dataset/` dele):
#   git clone --depth 1 https://github.com/urinieto/harmonixset
#   --harmonix ~/harmonixset/dataset
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

AUDIO=""
HARMONIX=""
SAIDA="/tmp/harmonix-rel"
SELECAO="$ROOT/tools/fixtures/harmonix/selecao.tsv"

while [ $# -gt 0 ]; do
  case "$1" in
    --audio)   AUDIO="${2:-}"; shift 2 ;;
    --harmonix) HARMONIX="${2:-}"; shift 2 ;;
    --saida)   SAIDA="${2:-}"; shift 2 ;;
    --selecao) SELECAO="${2:-}"; shift 2 ;;
    *) echo "argumento desconhecido: $1" >&2; exit 2 ;;
  esac
done
if [ -z "$AUDIO" ] || [ -z "$HARMONIX" ]; then
  echo "uso: $0 --audio <pasta-do-audio> --harmonix <dataset-do-harmonixset>" >&2
  exit 2
fi
if [ ! -f "$HARMONIX/metadata.csv" ] || [ ! -d "$HARMONIX/segments" ]; then
  echo "ERRO: $HARMONIX não parece o dataset do Harmonix Set (falta metadata.csv ou segments/)" >&2
  exit 2
fi

mkdir -p "$SAIDA"

command -v ffmpeg >/dev/null 2>&1 || {
  echo "ERRO: ffmpeg não encontrado — necessário para cortar o áudio à duração anotada" >&2
  exit 1
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
python3 - "$HARMONIX/metadata.csv" "$TMP/duracoes.tsv" <<'PY'
import csv
import sys

with open(sys.argv[1], newline="", encoding="utf-8") as arquivo, open(
    sys.argv[2], "w", encoding="utf-8"
) as saida:
    for linha in csv.DictReader(arquivo):
        nome = (linha.get("File") or "").strip()
        duracao = (linha.get("Duration") or "").strip()
        if nome:
            saida.write(f"{nome}\t{duracao}\n")
PY

# Compila uma vez; depois cada faixa é só execução.
cargo build -q --release -p mir_engine --bin mir || exit 1
MIR="$ROOT/target/release/mir"

medidas=0
faltando=0
while IFS=$'\t' read -r faixa _compasso _bpm _dur _genero _alinhamento _url; do
  [ "$faixa" = "faixa" ] && continue
  arquivo=""
  for extensao in mp3 m4a wav flac opus webm ogg; do
    if [ -f "$AUDIO/$faixa.$extensao" ]; then arquivo="$AUDIO/$faixa.$extensao"; break; fi
  done
  if [ -z "$arquivo" ]; then
    faltando=$((faltando + 1))
    continue
  fi
  dur="$(awk -F'\t' -v f="$faixa" '$1==f { print $2; exit }' "$TMP/duracoes.tsv")"
  if ! awk -v d="$dur" 'BEGIN { exit !(d ~ /^[0-9]+(\.[0-9]+)?$/ && d + 0 > 0) }'; then
    echo "ERRO: duração anotada ausente/inválida para $faixa: '$dur'" >&2
    exit 1
  fi
  regerar=1
  if [ -s "$SAIDA/$faixa.json" ]; then
    if python3 - "$SAIDA/$faixa.json" "$dur" <<'PY'
import json
import sys

try:
    rel = json.load(open(sys.argv[1], encoding="utf-8"))
    duracao = float(((rel.get("audio") or {}).get("duracao_s")))
except Exception:
    sys.exit(1)
sys.exit(0 if duracao <= float(sys.argv[2]) + 0.5 else 1)
PY
    then
      regerar=0
    else
      echo "  · relatório existente veio de áudio maior que o anotado — regerando"
      rm -f "$SAIDA/$faixa.json"
    fi
  fi
  if [ "$regerar" -eq 1 ]; then
    echo "→ $faixa ($(basename "$arquivo"), cortado em ${dur}s)"
    cortado="$TMP/$faixa.wav"
    if ! ffmpeg -hide_banner -loglevel error -y -i "$arquivo" -t "$dur" \
         -map 0:a:0 -c:a pcm_s16le "$cortado"; then
      echo "  ✘ não consegui cortar o áudio em ${dur}s" >&2
      rm -f "$cortado" "$SAIDA/$faixa.json"
      exit 1
    fi
    if ! "$MIR" "$cortado" --json >"$SAIDA/$faixa.json" 2>"$SAIDA/$faixa.erro"; then
      echo "  ✘ o motor falhou: $(tail -1 "$SAIDA/$faixa.erro")" >&2
      rm -f "$cortado" "$SAIDA/$faixa.json"
      continue
    fi
    rm -f "$cortado"
  fi
  medidas=$((medidas + 1))
done <"$SELECAO"

echo "relatórios: $medidas feito(s), $faltando faixa(s) sem áudio em $AUDIO"
python3 tools/regua_estrutura.py --harmonix "$HARMONIX" --lote "$SAIDA"
