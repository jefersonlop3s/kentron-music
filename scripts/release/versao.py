#!/usr/bin/env python3
"""Imprime a versão semântica do app, sem o `+build` do Flutter.

Fonte: `apps/kentron_app/pubspec.yaml`. O gate `tools/verificar_versao.py`
continua sendo o que prova que os três manifestos concordam; este script só
extrai o valor para o workflow de release comparar com a tag.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
PUBSPEC = RAIZ / "apps" / "kentron_app" / "pubspec.yaml"


def versao() -> str:
    texto = PUBSPEC.read_text(encoding="utf-8")
    m = re.search(r"^version:\s*([^\s#+]+)", texto, re.MULTILINE)
    if not m:
        raise ValueError("versão ausente em apps/kentron_app/pubspec.yaml")
    return m.group(1)


def main() -> int:
    try:
        print(versao())
    except (OSError, ValueError) as erro:
        print(f"ERRO: {erro}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
