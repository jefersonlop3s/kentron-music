#!/usr/bin/env bash
# Prova tools/ingerir_lote.py nos DOIS sentidos (skills `prova-vira-gate` e
# `disciplina-de-validacao`). A lição que ele mecaniza: o lote anterior entrou
# sem conferência — nome fora da convenção, tomada curta passando por família e
# nível 13 dB abaixo por normalização por pico. O gate tem de REPROVAR cada um
# desses e LIBERAR um lote bom, sem inventar veredito quando não há áudio.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
TOOL=(python3 tools/ingerir_lote.py)
falhas=0
ok()   { printf '✅ %s\n' "$1"; }
erro() { printf '❌ %s\n' "$1" >&2; falhas=1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 1) as regras, pelos bytes, dentro do próprio verificador
"${TOOL[@]}" --autoteste || erro "autoteste pelos bytes reprovou"

# 2) lote limpo: duas pastas, dois arquivos válidos → 0 e manifesto escrito
mkdir -p "$tmp/bom/piano" "$tmp/bom/guitarra_limpa"
python3 - "$tmp/bom" <<'PY'
import array, math, sys, wave
from pathlib import Path
raiz = Path(sys.argv[1])
def tono(caminho, taxa=44100, canais=1, dur=12.0, amp=0.5):
    q = int(taxa * dur)
    a = array.array("h")
    for i in range(q):
        v = int(round(amp * math.sin(2 * math.pi * 220 * i / taxa) * 32767))
        for _ in range(canais):
            a.append(v)
    with wave.open(str(caminho), "wb") as w:
        w.setnchannels(canais); w.setsampwidth(2); w.setframerate(taxa)
        w.writeframes(a.tobytes())
tono(raiz / "piano" / "piano_di_medio_01.wav")
tono(raiz / "guitarra_limpa" / "guitarra_limpa_mic_agudo_02.wav", canais=2, taxa=48000)
PY
"${TOOL[@]}" "$tmp/bom" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 0 ]; then ok "lote limpo passa (rc=0)"; else erro "lote limpo reprovou (rc=$rc)"; fi
if [ -f "$tmp/bom/manifest.tsv" ]; then ok "manifesto escrito"; else erro "faltou o manifesto"; fi
if grep -q "aceita" "$tmp/bom/manifest.tsv"; then ok "manifesto registra 'aceita'"; else erro "manifesto sem veredito"; fi
if [ "$(wc -l <"$tmp/bom/manifest.tsv")" -eq 3 ]; then ok "manifesto: cabeçalho + 2 linhas"; else erro "manifesto com contagem errada"; fi

# 3) cada defeito reprova, um por vez
reprova() {
  local nome="$1" script="$2"
  local dir="$tmp/ruim_$nome"
  mkdir -p "$dir/piano"
  python3 - "$dir" "$script" <<'PY'
import array, math, sys, wave
from pathlib import Path
raiz, variante = Path(sys.argv[1]), sys.argv[2]
destino = raiz / "piano" / ("grave_01.wav" if variante == "nome" else "piano_di_medio_01.wav")
taxa, canais, dur, amp, teto = 44100, 1, 12.0, 0.5, False
if variante == "taxa":  taxa = 96000
if variante == "curta": dur = 5.0
if variante == "pico":  amp = 0.9
if variante == "clip":  amp, teto = 1.5, True
if variante == "mudo":  amp = 0.0005
q = int(taxa * dur)
a = array.array("h")
for i in range(q):
    v = amp if teto else amp * math.sin(2 * math.pi * 220 * i / taxa)
    a.append(max(-32768, min(32767, int(round(v * 32767)))))
with wave.open(str(destino), "wb") as w:
    w.setnchannels(canais); w.setsampwidth(2); w.setframerate(taxa)
    w.writeframes(a.tobytes())
PY
  "${TOOL[@]}" "$dir" >/dev/null 2>&1
  rc=$?
  if [ "$rc" -eq 1 ]; then ok "reprova $nome (rc=1)"; else erro "$nome devia reprovar com rc=1, veio $rc"; fi
  if grep -q "reprovada" "$dir/manifest.tsv" 2>/dev/null; then
    ok "$nome aparece como 'reprovada'"
  else
    erro "$nome não foi marcado no manifesto"
  fi
}
reprova nome nome
reprova taxa taxa
reprova curta curta
reprova pico pico
reprova clip clip
reprova mudo mudo

# 4) lote vazio: NÃO inventa veredito — sai 2
mkdir -p "$tmp/vazio/piano"
"${TOOL[@]}" "$tmp/vazio" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 2 ]; then ok "lote vazio sai 2 (não mediu)"; else erro "lote vazio devia sair 2, veio $rc"; fi

if [ "$falhas" -ne 0 ]; then
  echo "PROVA DA INGESTÃO REPROVOU" >&2
  exit 1
fi
echo "prova da ingestão: todos os casos como esperado"
