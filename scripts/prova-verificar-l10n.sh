#!/usr/bin/env bash
# Prova o gate de l10n (tools/verificar_l10n.py) nos DOIS sentidos — padrão de
# 2026-12-01 e skills `prosa-vira-gate` / `disciplina-de-validacao`. Um gate que
# não reprova o literal hardcoded (nem libera o dinâmico) não protege nada.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
GATE=(python3 tools/verificar_l10n.py)
falhas=0
ok()   { printf '✅ %s\n' "$1"; }
erro() { printf '❌ %s\n' "$1" >&2; falhas=1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 1) autoteste dos padrões
"${GATE[@]}" --autoteste || erro "autoteste dos padrões reprovou"

# 2) POSITIVO: string de interface hardcoded tem de REPROVAR
cat > "$tmp/ruim.dart" <<'DART'
import 'package:material_ui/material_ui.dart';
Widget a() => const Text('Importar áudio');
Widget b() => const TextField(hintText: 'Cole o ChordPro aqui');
DART
if "${GATE[@]}" --arquivo "$tmp/ruim.dart" >/dev/null 2>&1; then
  erro "o gate LIBEROU string de interface hardcoded"
else
  ok "reprovou a string hardcoded"
fi

# 3) NEGATIVO: texto dinâmico (variável/interpolação) tem de PASSAR
cat > "$tmp/bom.dart" <<'DART'
import 'package:material_ui/material_ui.dart';
Widget a(String titulo) => Text(titulo);
Widget b(String id) => Text('$id');
Widget c(String tom) => const TextField(hintText: tom);
Widget d(String fator) => Text('$fator×'); // `×` não é letra
Widget e() => TextButton(onPressed: null, child: Text('A')); // 1 caractere
DART
if "${GATE[@]}" --arquivo "$tmp/bom.dart" >/dev/null 2>&1; then
  ok "liberou o texto dinâmico"
else
  erro "o gate reprovou texto dinâmico (falso positivo)"
fi

echo
if [ "$falhas" -eq 0 ]; then
  echo "✅ prova do gate de l10n: os dois sentidos conferem."
else
  echo "❌ prova do gate de l10n REPROVOU." >&2
fi
exit "$falhas"
