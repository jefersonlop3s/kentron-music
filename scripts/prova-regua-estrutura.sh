#!/usr/bin/env bash
# Prova tools/regua_estrutura.py (skills `prova-vira-gate` e
# `disciplina-de-validacao`). A régua mede fronteiras, BPM, compasso, batidas e
# downbeats contra o Harmonix Set; sem áudio + anotação ela **não pode** inventar
# número. Aqui se prova: acerto exato pontua 1,00, deslocamento pontua 0,00,
# relatório ausente sai 2 e faixa fora do conjunto sai 2.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
TOOL=(python3 tools/regua_estrutura.py)
FIX="$ROOT/tools/fixtures/harmonix"
falhas=0
ok()   { printf '✅ %s\n' "$1"; }
erro() { printf '❌ %s\n' "$1" >&2; falhas=1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 1) o autoteste do próprio verificador (36 checagens, nos dois sentidos)
"${TOOL[@]}" --autoteste || erro "autoteste reprovou"

# 2) relatório exato: fronteiras, BPM, compasso, batidas e downbeats iguais → F 1,00
python3 - "$FIX" "$tmp/exato.json" "$tmp/fora.json" "$tmp/extra.json" <<'PY'
import json, sys
from pathlib import Path
fix, exato, fora, extra = (
    Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]), Path(sys.argv[4])
)
segs = []
for linha in (fix / "segments" / "0004_abc.txt").read_text().splitlines():
    t, rotulo = linha.split()[0], " ".join(linha.split()[1:])
    if rotulo != "end":
        segs.append(float(t))
batidas = [float(l.split()[0]) for l in (fix / "beats_and_downbeats" / "0004_abc.txt").read_text().splitlines() if l.strip()]
base = {
    "audio": {"duracao_s": 180.955},
    "sections": [{"inicio_s": t} for t in segs],
    "tempo": {"bpm": 94.0, "batidas_s": batidas},
    "compasso": {"batidas_por_compasso": 4, "inicio_s": 2.666656, "compasso_s": 2.553646},
}
exato.write_text(json.dumps(base))
deslocado = dict(base)
deslocado["sections"] = [{"inicio_s": t + 10.0} for t in segs]
fora.write_text(json.dumps(deslocado))
# relatório de áudio maior que o anotado: seção e batida além do Duration
# (180,955 s do metadata do fixture) não podem contar como falso positivo.
com_sobra = dict(base)
com_sobra["audio"] = {"duracao_s": 200.0}
com_sobra["sections"] = base["sections"] + [{"inicio_s": 200.0}]
com_sobra["tempo"] = {
    "bpm": base["tempo"]["bpm"],
    "batidas_s": batidas + [181.5],
}
extra.write_text(json.dumps(com_sobra))
PY
saida="$("${TOOL[@]}" --harmonix "$FIX" --faixa 0004_abc --relatorio "$tmp/exato.json" 2>&1)"
rc=$?
if [ "$rc" -eq 0 ]; then ok "relatório exato: sai 0"; else erro "relatório exato devia sair 0, veio $rc: $saida"; fi
if grep -q "fronteiras: F 1.00" <<<"$saida"; then ok "fronteiras acertam 1,00"; else erro "fronteiras não deram 1,00: $saida"; fi
if grep -q "BPM: motor 94.0.*acertou" <<<"$saida"; then ok "BPM acerta"; else erro "BPM não acertou: $saida"; fi
if grep -q "compasso: motor 4.*acertou" <<<"$saida"; then ok "compasso acerta"; else erro "compasso não acertou: $saida"; fi
if grep -q "batidas: F 1.00" <<<"$saida"; then ok "batidas acertam 1,00"; else erro "batidas não deram 1,00: $saida"; fi
if grep -q "downbeats: F 1.00" <<<"$saida"; then ok "downbeats acertam 1,00"; else erro "downbeats não deram 1,00: $saida"; fi

# 2b) áudio maior que o anotado: a régua descarta a sobra além do Duration
saida="$("${TOOL[@]}" --harmonix "$FIX" --faixa 0004_abc --relatorio "$tmp/extra.json" 2>&1)"
rc=$?
if [ "$rc" -eq 0 ]; then ok "sobra: sai 0"; else erro "sobra devia sair 0, veio $rc: $saida"; fi
if grep -q "recorte: 1 seção(ões) e 1 batida(s) além da duração anotada" <<<"$saida"; then
  ok "recorte: a régua declara o que descartou"
else
  erro "recorte não foi declarado: $saida"
fi
if grep -q "fronteiras: F 1.00" <<<"$saida" && grep -q "batidas: F 1.00" <<<"$saida"; then
  ok "recorte: sobra não vira falso positivo"
else
  erro "sobra além do Duration contaminou F: $saida"
fi

# 3) deslocado 10 s: as fronteiras erram todas (e o comando continua medindo)
saida="$("${TOOL[@]}" --harmonix "$FIX" --faixa 0004_abc --relatorio "$tmp/fora.json" 2>&1)"
rc=$?
if [ "$rc" -eq 0 ]; then ok "deslocado: ainda mede (sai 0)"; else erro "deslocado devia sair 0, veio $rc"; fi
if grep -q "fronteiras: F 0.00" <<<"$saida"; then ok "deslocado 10 s zera a F"; else erro "deslocado não zerou: $saida"; fi

# 4) sem relatório NÃO inventa: sai 2
"${TOOL[@]}" --harmonix "$FIX" --faixa 0004_abc --relatorio "$tmp/nao-existe.json" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 2 ]; then ok "sem relatório sai 2"; else erro "sem relatório devia sair 2, veio $rc"; fi

# 5) faixa fora do conjunto: sai 2 (o metadata não tem BPM para ela)
"${TOOL[@]}" --harmonix "$FIX" --faixa 9999_nao_existe --relatorio "$tmp/exato.json" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 2 ]; then ok "faixa desconhecida sai 2"; else erro "faixa desconhecida devia sair 2, veio $rc"; fi

# 6) modo lote: resume as faixas presentes e pula as que não têm anotação
mkdir -p "$tmp/rel"
cp "$tmp/exato.json" "$tmp/rel/0004_abc.json"
cp "$tmp/exato.json" "$tmp/rel/9999_nao_existe.json"
saida="$("${TOOL[@]}" --harmonix "$FIX" --lote "$tmp/rel" 2>&1)"
rc=$?
if [ "$rc" -eq 0 ]; then ok "lote: sai 0 com uma faixa anotada"; else erro "lote devia sair 0, veio $rc"; fi
if grep -q "1 faixa(s) · F fronteiras 1.00" <<<"$saida"; then ok "lote: resumo com F 1,00"; else erro "resumo errado: $saida"; fi
if grep -q "9999_nao_existe: sem anotação" <<<"$saida"; then ok "lote: pula faixa sem anotação"; else erro "não pulou a faixa sem anotação: $saida"; fi

# 7) lote sem nenhuma faixa anotada NÃO inventa: sai 2
mkdir -p "$tmp/rel_vazio"
cp "$tmp/exato.json" "$tmp/rel_vazio/9999_nao_existe.json"
"${TOOL[@]}" --harmonix "$FIX" --lote "$tmp/rel_vazio" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 2 ]; then ok "lote vazio sai 2"; else erro "lote vazio devia sair 2, veio $rc"; fi

if [ "$falhas" -ne 0 ]; then
  echo "PROVA DA RÉGUA REPROVOU" >&2
  exit 1
fi
echo "prova da régua de estrutura: todos os casos como esperado"
