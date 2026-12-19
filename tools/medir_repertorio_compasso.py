#!/usr/bin/env python3
"""Mede como o motor lê o compasso num repertório SEM gabarito e lista onde as duas leituras discordam.

Entrada: relatórios `mir <audio> --json`, um por faixa (`<id>.json`), e um índice opcional
`{id: caminho}` para dar nome às faixas. Para cada faixa compara a leitura do cartão
(`compasso`) com a da `grade_ritmica`, em **família** (binário × ternário), a única coisa que as duas
dizem sem nome:

- cartão: nome `3/4`/`6/8`/`12/8` ou lista de alternativas ternárias → ternário; nome `2/4`/`4/4` ou
  batidas 2/4 → binário; senão `?`;
- grade: 3 e 6 batidas → ternário; 2 e 4 → binário; senão `?`.

Sem gabarito, isto NÃO mede acerto: mede a **taxa de cada leitura** e o **desacordo** entre elas. O
desacordo é a fila de escuta do dono (cada faixa em que o cartão e a grade discordam é onde um dos dois
erra). Quem usar o número como "taxa de erro" está lendo errado.

Uso:
    python3 tools/medir_repertorio_compasso.py --relatorios DIR [--indice indice.json]
    python3 tools/medir_repertorio_compasso.py --autoteste     # prova no sentido negativo
"""

from __future__ import annotations

import argparse
import collections
import json
import sys
import tempfile
from pathlib import Path

TERNARIOS = {"3/4", "6/8", "12/8"}
BINARIOS = {"2/4", "4/4"}


def familia_do_cartao(rel: dict) -> str:
    c = rel.get("compasso") or {}
    leitura = c.get("leitura") or {}
    nome = leitura.get("nome")
    alts = set(leitura.get("alternativas") or [])
    if nome in TERNARIOS or alts & TERNARIOS:
        return "ternario"
    if nome in BINARIOS:
        return "binario"
    batidas = c.get("batidas_por_compasso")
    if batidas == 3:
        return "ternario"
    if batidas in (2, 4):
        return "binario"
    return "?"


def familia_da_grade(rel: dict) -> str:
    batidas = (rel.get("grade_ritmica") or {}).get("batidas_por_compasso")
    if batidas in (3, 6):
        return "ternario"
    if batidas in (2, 4):
        return "binario"
    return "?"


def medir(relatorios: Path, indice: dict) -> dict:
    linhas = []
    for arq in sorted(relatorios.glob("*.json")):
        try:
            rel = json.loads(arq.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if "compasso" not in rel:
            continue
        c = rel.get("compasso") or {}
        leitura = c.get("leitura") or {}
        linhas.append(
            {
                "id": arq.stem,
                "faixa": Path(indice.get(arq.stem, arq.stem)).stem,
                "cartao": familia_do_cartao(rel),
                "grade": familia_da_grade(rel),
                "nome": leitura.get("nome"),
                "batidas_cartao": c.get("batidas_por_compasso"),
                "batidas_grade": (rel.get("grade_ritmica") or {}).get("batidas_por_compasso"),
                "ambiguo": bool(c.get("nivel_ambiguo")),
                "alternativas": leitura.get("alternativas") or [],
            }
        )
    n = len(linhas)
    discordam = [x for x in linhas if "?" not in (x["cartao"], x["grade"]) and x["cartao"] != x["grade"]]
    return {
        "faixas": n,
        "cartao": dict(collections.Counter(x["cartao"] for x in linhas)),
        "grade": dict(collections.Counter(x["grade"] for x in linhas)),
        "nomes": dict(collections.Counter(x["nome"] or "sem nome" for x in linhas)),
        "batidas_cartao": dict(collections.Counter(x["batidas_cartao"] for x in linhas)),
        "batidas_grade": dict(collections.Counter(x["batidas_grade"] for x in linhas)),
        "ambiguos": sum(1 for x in linhas if x["ambiguo"]),
        "discordam": discordam,
        "linhas": linhas,
    }


def imprimir(r: dict) -> None:
    n = max(1, r["faixas"])
    print(f"{r['faixas']} faixas")
    for chave in ("cartao", "grade", "nomes", "batidas_cartao", "batidas_grade"):
        partes = ", ".join(f"{k}: {v} ({100 * v / n:.0f}%)" for k, v in sorted(r[chave].items(), key=lambda kv: -kv[1]))
        print(f"{chave:15s} {partes}")
    print(f"declaradas ambíguas pelo cartão: {r['ambiguos']} ({100 * r['ambiguos'] / n:.0f}%)")
    print(f"cartão e grade discordam na família: {len(r['discordam'])} ({100 * len(r['discordam']) / n:.0f}%)")
    for x in sorted(r["discordam"], key=lambda x: x["faixa"]):
        print(f"  - {x['faixa']}: cartão {x['cartao']} ({x['nome'] or x['batidas_cartao']}) × grade {x['grade']} ({x['batidas_grade']})")


def _rel(nome=None, alts=(), batidas=4, grade=None, amb=None) -> dict:
    return {
        "compasso": {"batidas_por_compasso": batidas, "nivel_ambiguo": amb, "leitura": {"nome": nome, "alternativas": list(alts)}},
        "grade_ritmica": {"batidas_por_compasso": grade},
    }


def autoteste() -> int:
    casos = {
        "a": _rel("3/4", ["3/4", "6/8"], 3, 6),  # ternário × ternário
        "b": _rel(None, [], 4, 6),  # cartão binário × grade ternária: discorda
        "c": _rel("4/4", [], 4, 4),  # binário × binário
        "d": _rel("2/4", [], 2, 3, "ambíguo"),  # binário × ternário: discorda
        "e": _rel(None, [], 5, None),  # nenhum lê: não conta como discordância
        "f": _rel(None, ["3/4", "6/8"], 4, 4),  # alternativas ternárias × grade binária: discorda
    }
    esperado_discordam = {"b", "d", "f"}
    with tempfile.TemporaryDirectory() as d:
        for k, v in casos.items():
            (Path(d) / f"{k}.json").write_text(json.dumps(v), encoding="utf-8")
        (Path(d) / "lixo.json").write_text("{não é json", encoding="utf-8")
        (Path(d) / "sem_compasso.json").write_text("{}", encoding="utf-8")
        r = medir(Path(d), {"a": "/x/Faixa A.m4a"})
    erros = []
    if r["faixas"] != 6:
        erros.append(f"faixas {r['faixas']} != 6 (arquivo inválido ou sem compasso entrou na conta)")
    if {x["id"] for x in r["discordam"]} != esperado_discordam:
        erros.append(f"discordam {sorted(x['id'] for x in r['discordam'])} != {sorted(esperado_discordam)}")
    if r["ambiguos"] != 1:
        erros.append(f"ambíguos {r['ambiguos']} != 1")
    if r["cartao"].get("ternario") != 2 or r["cartao"].get("binario") != 3 or r["cartao"].get("?") != 1:
        erros.append(f"famílias do cartão erradas: {r['cartao']}")
    if next(x for x in r["linhas"] if x["id"] == "a")["faixa"] != "Faixa A":
        erros.append("o índice não deu nome à faixa")
    # sentido negativo: se a leitura da grade fosse trocada, o desacordo teria de mudar
    original = globals()["familia_da_grade"]
    globals()["familia_da_grade"] = lambda rel: "ternario"
    try:
        with tempfile.TemporaryDirectory() as d:
            for k, v in casos.items():
                (Path(d) / f"{k}.json").write_text(json.dumps(v), encoding="utf-8")
            trocado = medir(Path(d), {})
    finally:
        globals()["familia_da_grade"] = original
    if {x["id"] for x in trocado["discordam"]} == esperado_discordam:
        erros.append("a mutação (grade sempre ternária) NÃO mudou o desacordo: o teste não separa")
    if erros:
        print("AUTOTESTE REPROVADO:\n  " + "\n  ".join(erros))
        return 1
    print("autoteste ok: contagem, índice, entradas inválidas e a mutação da grade separam")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--relatorios", type=Path)
    ap.add_argument("--indice", type=Path)
    ap.add_argument("--autoteste", action="store_true")
    a = ap.parse_args()
    if a.autoteste:
        return autoteste()
    if not a.relatorios:
        ap.error("--relatorios ou --autoteste")
    indice = json.loads(a.indice.read_text(encoding="utf-8")) if a.indice else {}
    imprimir(medir(a.relatorios, indice))
    return 0


if __name__ == "__main__":
    sys.exit(main())
