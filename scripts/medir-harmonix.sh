#!/usr/bin/env bash
# Mede o motor contra o Harmonix Set, faixa por faixa.
#
# O usuário baixa o áudio (o conjunto NÃO distribui); este script só mede. Ele
# roda o motor em cada arquivo presente, guarda o JSON e chama a régua em modo
# lote. Faixa sem áudio é pulada — e o resumo diz quantas entraram.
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
  if [ ! -s "$SAIDA/$faixa.json" ]; then
    echo "→ $faixa ($(basename "$arquivo"))"
    if ! "$MIR" "$arquivo" --json >"$SAIDA/$faixa.json" 2>"$SAIDA/$faixa.erro"; then
      echo "  ✘ o motor falhou: $(tail -1 "$SAIDA/$faixa.erro")" >&2
      rm -f "$SAIDA/$faixa.json"
      continue
    fi
  fi
  medidas=$((medidas + 1))
done <"$SELECAO"

echo "relatórios: $medidas feito(s), $faltando faixa(s) sem áudio em $AUDIO"
python3 tools/regua_estrutura.py --harmonix "$HARMONIX" --lote "$SAIDA"
