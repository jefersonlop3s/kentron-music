#!/usr/bin/env python3
"""Texto de "Novidades" da Google Play para uma versão do app.

Fonte: `store/google-play/novidades/<versão>.pt-BR.txt`, um arquivo por versão,
para uma versão nova nunca sair com o texto da anterior. O `play-publish.yml`
envia esse texto quando o campo `notes` vem vazio, e a CI reprova a versão que
não tem o arquivo.

  uso: novidades.py [--versao X] [--raiz DIR]
       novidades.py --autoteste

Sai 0 e imprime o texto; sai 1 se o arquivo falta, está vazio ou passa do limite.
"""
from __future__ import annotations

import argparse
import re
import sys
import tempfile
from pathlib import Path

LIMITE = 500  # por idioma, regra da Play


def caminho(raiz: Path, versao: str) -> Path:
    return raiz / "store" / "google-play" / "novidades" / f"{versao}.pt-BR.txt"


def versao_do_app(raiz: Path) -> str:
    texto = (raiz / "apps" / "kentron_app" / "pubspec.yaml").read_text(encoding="utf-8")
    m = re.search(r"^version:\s*([^\s#+]+)", texto, re.MULTILINE)
    if not m:
        raise ValueError("versão ausente em apps/kentron_app/pubspec.yaml")
    return m.group(1)


def ler(raiz: Path, versao: str) -> str:
    arquivo = caminho(raiz, versao)
    if not arquivo.is_file():
        raise ValueError(f"falta o texto de novidades: {arquivo.relative_to(raiz)}")
    texto = arquivo.read_text(encoding="utf-8").strip()
    if not texto:
        raise ValueError(f"texto de novidades vazio: {arquivo.relative_to(raiz)}")
    if len(texto) > LIMITE:
        raise ValueError(f"novidades com {len(texto)} caracteres; a Play aceita {LIMITE}")
    return texto


def autoteste() -> int:
    casos = [("texto válido", "• ok\n", True), ("no limite", "a" * LIMITE, True),
             ("acima do limite", "a" * (LIMITE + 1), False), ("vazio", " \n", False),
             ("ausente", None, False)]
    falhas = 0
    for nome, conteudo, passa in casos:
        with tempfile.TemporaryDirectory() as pasta:
            raiz = Path(pasta)
            if conteudo is not None:
                caminho(raiz, "1.0.0").parent.mkdir(parents=True)
                caminho(raiz, "1.0.0").write_text(conteudo, encoding="utf-8")
            try:
                ler(raiz, "1.0.0")
                passou = True
            except ValueError:
                passou = False
        if passou != passa:
            falhas += 1
            print(f"FALHOU: {nome}", file=sys.stderr)
    print(f"autoteste: {len(casos)} casos, {falhas} falha(s)")
    return 1 if falhas else 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Novidades da versão para a Google Play")
    parser.add_argument("--versao", help="padrão: a do pubspec.yaml")
    parser.add_argument("--raiz", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--autoteste", action="store_true")
    args = parser.parse_args(argv)
    if args.autoteste:
        return autoteste()
    try:
        print(ler(args.raiz, args.versao or versao_do_app(args.raiz)))
    except (OSError, ValueError) as erro:
        print(f"ERRO: {erro}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
