#!/usr/bin/env bash
# Prova o gate de segurança (tools/auditoria_seguranca.py) nos DOIS sentidos —
# skills `auditoria-de-seguranca` e `prosa-vira-gate`. Um gate que não reprova o
# caso do incidente (e não libera o caso legítimo vizinho) não protege nada.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
GATE=(python3 tools/auditoria_seguranca.py)
falhas=0
ok()   { printf '✅ %s\n' "$1"; }
erro() { printf '❌ %s\n' "$1" >&2; falhas=1; }

segredo="apps/kentron_app/lib/__prova_seguranca.dart"
limpa() { rm -f "$segredo"; }
trap limpa EXIT

# 1) autoteste dos padrões (casa o sintético, ignora o inofensivo)
"${GATE[@]}" --autoteste || erro "autoteste dos padrões reprovou"

# 2) POSITIVO: um segredo sintético no bundle tem de REPROVAR
printf 'const k = "AKIA%s";\n' "IOSFODNN7EXAMPLE" > "$segredo"
if "${GATE[@]}" >/dev/null 2>&1; then
  erro "o gate LIBEROU um segredo sintético no bundle"
else
  ok "reprovou o segredo sintético no bundle"
fi
limpa

# 3) NEGATIVO: a árvore real passa
if "${GATE[@]}" >/dev/null 2>&1; then
  ok "liberou a árvore real (sem segredo de alto sinal)"
else
  erro "o gate reprovou a árvore real"
fi

# 4) --entrega: sem relatório REPROVA; com relatório, passa (pasta isolada)
tmp="$(mktemp -d)"
if AUDITORIA_DIR="$tmp" "${GATE[@]}" --entrega >/dev/null 2>&1; then
  erro "--entrega liberou SEM relatório"
else
  ok "--entrega exigiu o relatório em docs/audit"
fi
: > "$tmp/relatorio.pdf"
if AUDITORIA_DIR="$tmp" "${GATE[@]}" --entrega >/dev/null 2>&1; then
  ok "--entrega liberou COM relatório"
else
  erro "--entrega reprovou COM relatório"
fi
rm -rf "$tmp"

echo
if [ "$falhas" -eq 0 ]; then
  echo "✅ prova da auditoria de segurança: os dois sentidos conferem."
else
  echo "❌ prova da auditoria de segurança REPROVOU." >&2
fi
exit "$falhas"
