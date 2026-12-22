#!/usr/bin/env python3
"""Matriz do workflow de release manual (R5/E-014 P1).

Recebe o input `platforms` do `workflow_dispatch` (lista separada por vírgula
ou `all`) e devolve o JSON da matriz do GitHub Actions. Plataforma vazia ou
desconhecida reprova alto em vez de ser descartada em silêncio.

Uso: scripts/release/matriz.py <platforms>
"""
from __future__ import annotations

import json
import sys

# Runners GitHub-hosted (decisão do dono em 2026-12-22): nunca self-hosted.
# Apple em runner Intel x64: os jobs arm64 (`macos-latest`) ficaram 15 min na
# fila por capacidade e foram cancelados ("The job was not acquired by Runner of
# type hosted..."); o build continua arm64 (ADR-0021) por cross-compile.
PLATAFORMAS = {
    "android": {
        "runs_on": "ubuntu-latest",
        "rust_targets": "aarch64-linux-android,x86_64-linux-android",
    },
    "ios": {
        "runs_on": "macos-26-intel",
        "rust_targets": "aarch64-apple-ios",
    },
    "macos": {
        "runs_on": "macos-26-intel",
        "rust_targets": "aarch64-apple-darwin",
    },
    "windows": {
        "runs_on": "windows-latest",
        "rust_targets": "x86_64-pc-windows-msvc",
    },
    "linux": {
        "runs_on": "ubuntu-latest",
        "rust_targets": "x86_64-unknown-linux-gnu",
    },
}


def parse(entrada: str) -> list[dict[str, str]]:
    texto = entrada.strip().lower()
    if not texto:
        raise ValueError("platforms vazio")
    partes = [p.strip() for p in texto.split(",") if p.strip()]
    if not partes:
        raise ValueError("platforms vazio")
    if "all" in partes:
        if len(partes) != 1:
            raise ValueError("use 'all' sozinho ou liste as plataformas")
        escolhidas = list(PLATAFORMAS)
    else:
        desconhecidas = sorted({p for p in partes if p not in PLATAFORMAS})
        if desconhecidas:
            raise ValueError(
                "plataforma desconhecida: "
                + ", ".join(desconhecidas)
                + " (válidas: all, "
                + ", ".join(PLATAFORMAS)
                + ")"
            )
        pedidas = set(partes)
        escolhidas = [p for p in PLATAFORMAS if p in pedidas]
    return [{"platform": p, **PLATAFORMAS[p]} for p in escolhidas]


def main() -> int:
    if len(sys.argv) != 2:
        print("uso: scripts/release/matriz.py <platforms>", file=sys.stderr)
        return 2
    try:
        matriz = parse(sys.argv[1])
    except ValueError as erro:
        print(f"ERRO: {erro}", file=sys.stderr)
        return 1
    print(json.dumps(matriz, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
