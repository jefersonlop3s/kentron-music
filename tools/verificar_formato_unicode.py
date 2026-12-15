#!/usr/bin/env python3
"""Confere a tabela dos caracteres de formato que um nome de banda ou de aparelho não pode ter.

O núcleo (`crates/band_link/src/codec.rs`, `FORMATO_RECUSADO`) recusa o controle de direção do
texto e as marcas invisíveis (categoria `Cf` do Unicode) num nome, porque um U+202E inverte a ordem
do nome na lista dos outros músicos. O Rust não traz a categoria `Cf` na biblioteca padrão, então a
lista é uma tabela escrita à mão, e a tela (`apps/kentron_app/lib/src/stage/banda_page.dart`,
`formatoRecusadoNoNome`) tem uma cópia para tirar esses caracteres do campo. Três fontes que
precisam dizer a mesma coisa; este gate as confere:

1. a tabela do Rust e a do Dart são **iguais**;
2. as faixas estão em ordem e sem sobreposição;
3. **todo** ponto `Cf` do Unicode do Python está na tabela, **menos** o U+200C e o U+200D, que ficam
   de fora de propósito (emoji composto e escritas persa e indianas dependem deles);
4. nada na tabela é letra, marca, número, pontuação, símbolo ou espaço: só `Cf`, ou ponto ainda não
   atribuído nesta versão do Unicode (a tabela pode estar à frente do Python, nunca atrás).

    python3 tools/verificar_formato_unicode.py             # confere o repositório
    python3 tools/verificar_formato_unicode.py --autoteste # prova que o gate reprova, nos dois sentidos

Quando o Unicode ganha um ponto `Cf` novo, o item 3 reprova com o ponto na mensagem: acrescente a
faixa nas **duas** tabelas.
"""

from __future__ import annotations

import argparse
import re
import sys
import unicodedata
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
RUST = RAIZ / "crates" / "band_link" / "src" / "codec.rs"
DART = RAIZ / "apps" / "kentron_app" / "lib" / "src" / "stage" / "banda_page.dart"

# Ficam de fora de propósito (a justificativa está no comentário da tabela do Rust).
PERMITIDOS = {0x200C, 0x200D}

_FAIXA = re.compile(r"\(\s*0x([0-9A-Fa-f]+)\s*,\s*0x([0-9A-Fa-f]+)\s*\)")


def _tabela(texto: str, inicio: str, rotulo: str) -> list[tuple[int, int]]:
    """As faixas `(0xA, 0xB)` do bloco que começa em `inicio` e vai até o `];`."""
    achado = texto.find(inicio)
    if achado < 0:
        raise SystemExit(f"erro: não achei {rotulo} ({inicio!r})")
    fim = texto.find("];", achado)
    if fim < 0:
        raise SystemExit(f"erro: {rotulo} não termina em '];'")
    bloco = texto[achado:fim]
    return [(int(a, 16), int(b, 16)) for a, b in _FAIXA.findall(bloco)]


def tabela_do_rust(texto: str) -> list[tuple[int, int]]:
    return _tabela(texto, "const FORMATO_RECUSADO", "a tabela do Rust")


def tabela_do_dart(texto: str) -> list[tuple[int, int]]:
    return _tabela(texto, "const List<(int, int)> formatoRecusadoNoNome", "a tabela do Dart")


def _pontos(faixas: list[tuple[int, int]]) -> set[int]:
    return {p for a, b in faixas for p in range(a, b + 1)}


def conferir(rust: list[tuple[int, int]], dart: list[tuple[int, int]]) -> list[str]:
    """Os erros (lista vazia = tudo certo)."""
    erros: list[str] = []
    if not rust:
        erros.append("a tabela do Rust está vazia")
    if rust != dart:
        so_rust = sorted(_pontos(rust) - _pontos(dart))
        so_dart = sorted(_pontos(dart) - _pontos(rust))
        erros.append(
            "as tabelas do Rust e do Dart divergem"
            f" (só no Rust: {[hex(p) for p in so_rust][:8]}; só no Dart: {[hex(p) for p in so_dart][:8]})"
        )
    for nome, faixas in (("Rust", rust), ("Dart", dart)):
        for a, b in faixas:
            if a > b:
                erros.append(f"{nome}: faixa invertida (0x{a:X}, 0x{b:X})")
        for (_, fim), (inicio, _) in zip(faixas, faixas[1:]):
            if fim >= inicio:
                erros.append(f"{nome}: faixas fora de ordem ou sobrepostas perto de 0x{fim:X}")
    pontos = _pontos(rust)
    for p in sorted(PERMITIDOS & pontos):
        erros.append(f"U+{p:04X} (junção/separador de largura zero) não pode estar na tabela")
    faltando = [
        p
        for p in range(0x110000)
        if unicodedata.category(chr(p)) == "Cf" and p not in PERMITIDOS and p not in pontos
    ]
    if faltando:
        erros.append(
            f"pontos Cf do Unicode {unicodedata.unidata_version} fora da tabela: "
            + ", ".join(f"U+{p:04X}" for p in faltando[:12])
            + (" …" if len(faltando) > 12 else "")
        )
    intrusos = [
        p
        for p in sorted(pontos)
        if unicodedata.category(chr(p)) not in ("Cf", "Cn")
    ]
    if intrusos:
        erros.append(
            "a tabela recusa o que não é formato: "
            + ", ".join(f"U+{p:04X} ({unicodedata.category(chr(p))})" for p in intrusos[:12])
        )
    return erros


def _autoteste() -> int:
    """Prova nos dois sentidos: a tabela boa passa, e cada quebra é pega."""
    rust = tabela_do_rust(RUST.read_text(encoding="utf-8"))
    dart = tabela_do_dart(DART.read_text(encoding="utf-8"))
    if conferir(rust, dart):
        print("autoteste: a base já reprova; conserte antes de provar o gate")
        return 1

    casos = {
        "falta uma faixa de controle de direção": (
            [f for f in rust if f != (0x202A, 0x202E)],
            [f for f in dart if f != (0x202A, 0x202E)],
        ),
        "a junção de largura zero entra na tabela": (
            sorted(rust + [(0x200C, 0x200D)]),
            sorted(dart + [(0x200C, 0x200D)]),
        ),
        "uma letra entra na tabela": (
            sorted(rust + [(0x0041, 0x0041)]),
            sorted(dart + [(0x0041, 0x0041)]),
        ),
        "o Dart perde uma faixa que o Rust tem": (rust, [f for f in dart if f != (0xFEFF, 0xFEFF)]),
        "o Rust perde uma faixa que o Dart tem": ([f for f in rust if f != (0xFEFF, 0xFEFF)], dart),
        "faixa fora de ordem": ([rust[1], rust[0], *rust[2:]], [dart[1], dart[0], *dart[2:]]),
        "tabela vazia": ([], []),
    }
    falhou = False
    for nome, (r, d) in casos.items():
        erros = conferir(r, d)
        if erros:
            print(f"  ok   reprova: {nome}")
        else:
            print(f"  FALHA o gate deixou passar: {nome}")
            falhou = True
    if falhou:
        return 1
    print("autoteste: o gate passa a base e reprova as sete quebras")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("--autoteste", action="store_true", help="prova o gate nos dois sentidos")
    args = parser.parse_args()
    if args.autoteste:
        return _autoteste()

    rust = tabela_do_rust(RUST.read_text(encoding="utf-8"))
    dart = tabela_do_dart(DART.read_text(encoding="utf-8"))
    erros = conferir(rust, dart)
    if erros:
        print("✗ formato Unicode dos nomes: a tabela está errada")
        for e in erros:
            print(f"  - {e}")
        return 1
    print(
        f"✅ formato Unicode dos nomes: Rust e Dart iguais ({len(rust)} faixas, {len(_pontos(rust))} pontos),"
        f" todo Cf do Unicode {unicodedata.unidata_version} coberto (menos U+200C e U+200D)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
