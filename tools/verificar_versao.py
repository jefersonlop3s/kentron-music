#!/usr/bin/env python3
"""Gate de versão da release (R1-D, portão final da ADR-0010).

A versão semântica vive em **três** lugares e nenhum deles confere o outro:

1. `Cargo.toml` (workspace) — o núcleo Rust;
2. `apps/kentron_app/pubspec.yaml` — o app (com `+build` do Flutter);
3. `apps/kentron_app/lib/src/stage/ajustes_page.dart` — a constante `_versao`
   que a tela **mostra** ao usuário.

Duas fontes divergindo é release com número errado na loja ou na tela. O
`AGENTS.md` diz que "a versão semântica é conferida nos dois manifestos antes de
qualquer push de versão" — conferência manual é prosa; isto é o mecanismo.

Sai **0** quando as três concordam, **1** quando divergem, **2** quando não
consegue ler alguma (não inventa).

  uso: tools/verificar_versao.py [--raiz DIR]
       tools/verificar_versao.py --autoteste
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

CARGO = "Cargo.toml"
PUBSPEC = "apps/kentron_app/pubspec.yaml"
DART = "apps/kentron_app/lib/src/stage/ajustes_page.dart"


def sem_build(versao: str) -> str:
    """`0.1.0-alpha.1+1` → `0.1.0-alpha.1` (o `+build` é do Flutter)."""
    return versao.strip().split("+", 1)[0]


def ler_cargo(texto: str) -> str | None:
    """A versão de `[workspace.package]` (o primeiro `version = "…"`)."""
    m = re.search(r'^version\s*=\s*"([^"]+)"', texto, re.MULTILINE)
    return sem_build(m.group(1)) if m else None


def ler_pubspec(texto: str) -> str | None:
    m = re.search(r"^version:\s*([^\s#]+)", texto, re.MULTILINE)
    return sem_build(m.group(1)) if m else None


def ler_dart(texto: str) -> str | None:
    m = re.search(r"const\s+String\s+_versao\s*=\s*'([^']+)'", texto)
    return sem_build(m.group(1)) if m else None


def comparar(versoes: dict[str, str | None]) -> list[str]:
    """Devolve a lista de problemas (vazia = tudo certo)."""
    problemas: list[str] = []
    for nome, valor in versoes.items():
        if valor is None:
            problemas.append(f"{nome}: versão não encontrada (o arquivo mudou de forma?)")
    lidas = {k: v for k, v in versoes.items() if v is not None}
    if len(set(lidas.values())) > 1:
        detalhe = " · ".join(f"{k}={v}" for k, v in lidas.items())
        problemas.append(f"versões divergentes: {detalhe}")
    return problemas


def verificar(raiz: Path) -> int:
    arquivos = {CARGO: ler_cargo, PUBSPEC: ler_pubspec, DART: ler_dart}
    versoes: dict[str, str | None] = {}
    for relativo, leitor in arquivos.items():
        caminho = raiz / relativo
        if not caminho.is_file():
            print(f"ERRO: falta {relativo} — sem ele não há o que conferir", file=sys.stderr)
            return 2
        versoes[relativo] = leitor(caminho.read_text())

    problemas = comparar(versoes)
    if problemas:
        for p in problemas:
            print(f"❌ {p}", file=sys.stderr)
        return 1
    print(f"✅ versão {next(iter(versoes.values()))} igual nos três lugares")
    return 0


def autoteste() -> int:
    """As três leituras e a comparação, nos dois sentidos."""
    falhas = 0
    checagens = 0

    def checar(nome: str, condicao: bool) -> None:
        nonlocal falhas, checagens
        checagens += 1
        if not condicao:
            falhas += 1
            print(f"✘ {nome}")

    checar(
        "cargo lê a versão do workspace",
        ler_cargo('[workspace.package]\nversion = "0.1.0-alpha.1"\n') == "0.1.0-alpha.1",
    )
    checar(
        "pubspec descarta o build",
        ler_pubspec("name: app\nversion: 0.1.0-alpha.1+1\n") == "0.1.0-alpha.1",
    )
    checar(
        "dart lê a constante da tela",
        ler_dart("const String _versao = '0.1.0-alpha.1';\n") == "0.1.0-alpha.1",
    )
    checar("cargo ausente devolve None", ler_cargo("sem versao") is None)
    checar(
        "três iguais passam",
        comparar({"a": "1.2.3", "b": "1.2.3", "c": "1.2.3"}) == [],
    )
    checar(
        "duas divergentes reprovam",
        len(comparar({"a": "1.2.3", "b": "1.2.4", "c": "1.2.3"})) == 1,
    )
    checar(
        "fonte ilegível reprova",
        len(comparar({"a": None, "b": "1.2.3", "c": "1.2.3"})) == 1,
    )
    if falhas == 0:
        print(f"autoteste: {checagens} checagens, todas como esperado")
    return 1 if falhas else 0


def main() -> int:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("--raiz", default=".", help="raiz do repositório")
    ap.add_argument("--autoteste", action="store_true")
    args = ap.parse_args()
    if args.autoteste:
        return autoteste()
    return verificar(Path(args.raiz))


if __name__ == "__main__":
    sys.exit(main())
