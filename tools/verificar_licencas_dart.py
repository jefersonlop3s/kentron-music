#!/usr/bin/env python3
"""Gate de licenças das dependências Dart/Flutter (ci-local e pre-push).

O `cargo-deny` cobre só o Rust. O app e o `core_l10n` têm dezenas de pacotes
resolvidos no `pubspec.lock`, e uma dependência nova com licença copyleft ou
sem arquivo de licença não pode entrar por um `flutter pub add` sem ninguém ver.

A fonte é o `.dart_tool/package_config.json` gerado pelo `flutter pub get`: ele
lista todos os pacotes resolvidos (diretos e transitivos) com o `rootUri` real.
Para cada pacote fora do SDK e fora deste repositório, o gate lê o `LICENSE`
(ou `LICENSE.md`/`LICENSE.txt`/`COPYING`), classifica por assinatura e compara
com a lista permitida. Pacote sem licença lida, licença desconhecida ou
copyleft (GPL/LGPL/AGPL/MPL) reprova. Os pacotes do próprio SDK do Flutter
ficam de fora com a razão dita na saída: eles são cobertos pela licença do SDK
(BSD-3-Clause) e o `sky_engine` carrega o arquivo de terceiros inteiro do
engine, que não é um pacote resolvido pelo `pub`.

Sai **0** quando tudo está coberto, **1** quando alguma licença reprova e **2**
quando falta o `package_config.json` ou um `rootUri` não existe (rode
`flutter pub get`; não inventa).

  uso: tools/verificar_licencas_dart.py [--raiz DIR]
       tools/verificar_licencas_dart.py --autoteste
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import tempfile
from pathlib import Path

CONFIGS = (
    "apps/kentron_app/.dart_tool/package_config.json",
    "packages/core_l10n/.dart_tool/package_config.json",
)

PERMITIDAS = frozenset(
    {
        "MIT",
        "BSD-2-Clause",
        "BSD-3-Clause",
        "Apache-2.0",
        "ISC",
        "Unlicense",
        "CC0-1.0",
        "Zlib",
        "SIL-OFL-1.1",
    }
)

# Assinaturas fortes: a ordem não importa porque cada uma devolve um SPDX
# próprio e o arquivo pode declarar mais de uma licença (ex.: MIT + OFL).
def classificar(texto: str) -> set[str]:
    """Devolve o conjunto de licenças reconhecidas no texto (vazio = desconhecida)."""
    t = " ".join(texto.split()).lower()
    achadas: set[str] = set()

    if "gnu affero general public license" in t:
        achadas.add("AGPL")
    if "gnu lesser general public license" in t:
        achadas.add("LGPL")
    if "gnu general public license" in t and "gnu affero general public license" not in t:
        achadas.add("GPL")
    if "mozilla public license" in t and "2.0" in t:
        achadas.add("MPL-2.0")
    if "apache license" in t and "version 2.0" in t:
        achadas.add("Apache-2.0")
    if (
        "permission is hereby granted, free of charge" in t
        and "the software is provided" in t
    ) or "mit license" in t:
        achadas.add("MIT")
    if "redistribution and use in source and binary forms" in t:
        if "neither the name" in t or "may be used to endorse or promote products" in t:
            achadas.add("BSD-3-Clause")
        else:
            achadas.add("BSD-2-Clause")
    if (
        "permission to use, copy, modify, and/or distribute this software for any purpose" in t
        and "with or without fee" in t
    ):
        achadas.add("ISC")
    if (
        "this is free and unencumbered software released into the public domain" in t
    ) or "the unlicense" in t:
        achadas.add("Unlicense")
    if "cc0 1.0 universal" in t:
        achadas.add("CC0-1.0")
    if (
        "this software is provided 'as-is'" in t
        and "the origin of this software must not be misrepresented" in t
    ):
        achadas.add("Zlib")
    if "sil open font license" in t:
        achadas.add("SIL-OFL-1.1")
    return achadas


def licenca_do_pacote(diretorio: Path) -> Path | None:
    for nome in ("LICENSE", "LICENSE.md", "LICENSE.txt", "COPYING", "COPYING.md"):
        caminho = diretorio / nome
        if caminho.is_file():
            return caminho
    return None


def esta_no_sdk(caminho: Path) -> bool:
    """Pacote do SDK do Flutter (inclusive `sky_engine` e os pacotes internos)."""
    partes = caminho.parts
    return "packages" in partes and any(
        nome in caminho.as_posix() for nome in ("/flutter/packages/", "/flutter/bin/cache/pkg/")
    )


def verificar_config(caminho: Path, raiz: Path) -> tuple[int, list[str]]:
    """Confere um package_config. Devolve (erro, linhas de saída)."""
    linhas: list[str] = []
    if not caminho.is_file():
        return 2, [f"ERRO: falta {caminho} — rode `flutter pub get` antes do gate"]
    try:
        cfg = json.loads(caminho.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return 2, [f"ERRO: {caminho} ilegível: {exc}"]

    problemas: list[str] = []
    contagem: dict[str, int] = {}
    sdk: list[str] = []
    locais: list[str] = []
    for pacote in cfg.get("packages", []):
        nome = pacote.get("name", "?")
        uri = pacote.get("rootUri", "")
        if not isinstance(uri, str) or not uri:
            problemas.append(f"{nome}: rootUri ausente no package_config")
            continue
        if uri.startswith("file://"):
            base = Path(uri[len("file://") :])
        else:
            base = (caminho.parent / uri).resolve()
        if not base.is_dir():
            problemas.append(f"{nome}: rootUri não existe ({base}) — rode `flutter pub get`")
            continue
        # Pacote deste próprio repositório: o outro config o confere quando é
        # biblioteca; o app e o core_l10n não são dependências externas.
        try:
            base.relative_to(raiz)
            locais.append(nome)
            continue
        except ValueError:
            pass
        if esta_no_sdk(base):
            sdk.append(nome)
            continue
        arquivo = licenca_do_pacote(base)
        if arquivo is None:
            problemas.append(f"{nome}: sem LICENSE em {base}")
            continue
        texto = arquivo.read_text(encoding="utf-8", errors="replace")
        achadas = classificar(texto)
        if not achadas:
            problemas.append(f"{nome}: licença desconhecida em {arquivo}")
            continue
        ruins = sorted(l for l in achadas if l not in PERMITIDAS)
        if ruins:
            problemas.append(f"{nome}: licença não permitida: {', '.join(ruins)} ({arquivo})")
            continue
        for lic in sorted(achadas):
            contagem[lic] = contagem.get(lic, 0) + 1

    total = sum(contagem.values())
    resumo = " · ".join(f"{lic}: {n}" for lic, n in sorted(contagem.items()))
    linhas.append(
        f"{caminho.relative_to(raiz) if caminho.is_relative_to(raiz) else caminho}: "
        f"{total} pacote(s) externos cobertos{(' — ' + resumo) if resumo else ''}; "
        f"{len(sdk)} do SDK ({', '.join(sorted(set(sdk)))}); "
        f"{len(locais)} locais ({', '.join(sorted(set(locais)))})"
    )
    if problemas:
        return 1, linhas + [f"❌ {p}" for p in problemas]
    return 0, linhas


def verificar(raiz: Path) -> int:
    rc = 0
    for rel in CONFIGS:
        codigo, linhas = verificar_config(raiz / rel, raiz.resolve())
        for linha in linhas:
            print(linha, file=sys.stderr if codigo and linha.startswith("❌") else sys.stdout)
        if codigo > rc:
            rc = codigo
    if rc == 0:
        print("✅ licenças Dart/Flutter dentro da lista permitida")
    return rc


def autoteste() -> int:
    """Classificação e o caminho de reprovação, nos dois sentidos."""
    falhas = 0
    checagens = 0

    def checar(nome: str, condicao: bool) -> None:
        nonlocal falhas, checagens
        checagens += 1
        if not condicao:
            falhas += 1
            print(f"✘ {nome}")

    mit = "MIT License\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software. THE SOFTWARE IS PROVIDED \"AS IS\"."
    bsd3 = "Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met: Neither the name of Google LLC nor the names of its contributors may be used to endorse or promote products derived from this software."
    bsd2 = "Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met: Redistributions of source code must retain the above copyright notice."
    apache = "Apache License\nVersion 2.0, January 2004"
    gpl = "GNU GENERAL PUBLIC LICENSE\nVersion 3, 29 June 2007"
    lgpl = "GNU LESSER GENERAL PUBLIC LICENSE\nVersion 2.1"
    agpl = "GNU AFFERO GENERAL PUBLIC LICENSE\nVersion 3"
    mpl = "Mozilla Public License Version 2.0"
    ofl = "SIL Open Font License Version 1.1"
    isc = "Permission to use, copy, modify, and/or distribute this software for any purpose with or without fee is hereby granted."
    unlicense = "This is free and unencumbered software released into the public domain."

    checar("MIT reconhecida", classificar(mit) == {"MIT"})
    checar("BSD-3-Clause reconhecida", classificar(bsd3) == {"BSD-3-Clause"})
    checar("BSD-2-Clause reconhecida", classificar(bsd2) == {"BSD-2-Clause"})
    checar("Apache-2.0 reconhecida", classificar(apache) == {"Apache-2.0"})
    checar("ISC reconhecida", classificar(isc) == {"ISC"})
    checar("Unlicense reconhecida", classificar(unlicense) == {"Unlicense"})
    checar("OFL reconhecida", classificar(ofl) == {"SIL-OFL-1.1"})
    checar("GPL detectada", "GPL" in classificar(gpl))
    checar("LGPL detectada", "LGPL" in classificar(lgpl))
    checar("AGPL detectada", "AGPL" in classificar(agpl))
    checar("MPL detectada", "MPL-2.0" in classificar(mpl))
    checar("texto desconhecido não vira licença", classificar("todos os direitos reservados") == set())
    checar("MIT permitida", {"MIT"} <= PERMITIDAS)
    checar("GPL não permitida", "GPL" not in PERMITIDAS)
    checar("AGPL não permitida", "AGPL" not in PERMITIDAS)
    checar("MPL não permitida", "MPL-2.0" not in PERMITIDAS)

    # Síntese de config completa: um pacote MIT passa; um GPL reprova; um sem
    # LICENSE reprova; um pacote local e do SDK não entram na conta.
    with tempfile.TemporaryDirectory(prefix="kentron-licencas-") as tmp:
        base = Path(tmp)
        raiz = base / "repo"
        pc = base / "pub-cache"
        (pc / "mit-1.0.0").mkdir(parents=True)
        (pc / "mit-1.0.0" / "LICENSE").write_text(mit, encoding="utf-8")
        (raiz / "packages" / "local").mkdir(parents=True)
        (raiz / "apps" / "app" / ".dart_tool").mkdir(parents=True)
        cfg = raiz / "apps" / "app" / ".dart_tool" / "package_config.json"
        cfg.write_text(
            json.dumps(
                {
                    "configVersion": 2,
                    "packages": [
                        {"name": "mit", "rootUri": (pc / "mit-1.0.0").as_uri()},
                        {"name": "local", "rootUri": (raiz / "packages" / "local").as_uri()},
                    ],
                }
            ),
            encoding="utf-8",
        )
        codigo, _ = verificar_config(cfg, raiz)
        checar("config só com MIT passa", codigo == 0)

        (pc / "gpl-1.0.0").mkdir()
        (pc / "gpl-1.0.0" / "LICENSE").write_text(gpl, encoding="utf-8")
        (pc / "sem-1.0.0").mkdir()
        dados = json.loads(cfg.read_text())
        dados["packages"] += [
            {"name": "gpl", "rootUri": (pc / "gpl-1.0.0").as_uri()},
            {"name": "sem", "rootUri": (pc / "sem-1.0.0").as_uri()},
        ]
        cfg.write_text(json.dumps(dados), encoding="utf-8")
        codigo, linhas = verificar_config(cfg, raiz)
        texto_saida = "\n".join(linhas)
        checar("config com GPL e sem licença reprova", codigo == 1)
        checar("GPL aparece no motivo", "licença não permitida: GPL" in texto_saida)
        checar("ausência de LICENSE aparece no motivo", "sem LICENSE" in texto_saida)

    if falhas == 0:
        print(f"autoteste: {checagens} checagens, todas como esperado")
    else:
        print(f"autoteste: {falhas} falha(s) de {checagens}", file=sys.stderr)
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
