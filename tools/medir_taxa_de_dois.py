#!/usr/bin/env python3
"""Mede a taxa de "2 batidas" do compasso contra o compasso anotado (PENDING: ambiguidade 2 × 4).

O que mede, por faixa do Harmonix (`tools/fixtures/harmonix/grade_golden.json`, MIT): o compasso que o
motor publicou (`compasso.batidas_por_compasso` e `grade_ritmica.batidas_por_compasso` do relatório
`mir --json`) contra o anotado (`4|4`, `3|4`, `6|8`, ...). Conta:

- quantas faixas saíram em **2 batidas** em cada leitura;
- quantas dessas eram **4/4 de verdade** (erro de oitava do tempo, que o PENDING pedia para separar de
  um binário real) e quantas eram de outro compasso;
- quantas vieram **declaradas ambíguas** (`nivel_ambiguo`) — o motor admitir a dúvida não é o mesmo
  que errar calado.

O que NÃO mede: precisão de downbeat/fase (isso é `tools/regua_grade.py`) nem nada do que o relatório
não traz. A taxa só vale para o motor que gerou os relatórios: a saída diz a data dos arquivos para
que ninguém leia um número velho como atual. Para medir o motor de hoje é preciso gerar relatórios
novos com `mir <audio> --json` (o áudio do Harmonix fica fora do repositório).

Uso:
    python3 tools/medir_taxa_de_dois.py --relatorios /tmp/harmonix-rel
    python3 tools/medir_taxa_de_dois.py --autoteste     # prova no sentido negativo
"""

from __future__ import annotations

import argparse
import datetime
import json
import sys
import tempfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
GOLDEN = RAIZ / "tools" / "fixtures" / "harmonix" / "grade_golden.json"


def batidas_do_anotado(rotulo: str) -> int:
    """`4|4` → 4, `3|4` → 3, `6|8` → 6, `6|4` → 6 (o numerador é o que o motor chama de batidas)."""
    numerador = rotulo.split("|")[0]
    if not numerador.isdigit():
        raise ValueError(f"compasso anotado ilegível: {rotulo!r}")
    return int(numerador)


def medir(relatorios: Path, golden: dict) -> dict:
    faixas = golden["faixas"]
    linhas = []
    datas = []
    for arq in sorted(relatorios.glob("*.json")):
        nome = arq.stem
        if nome not in faixas:
            continue
        rel = json.loads(arq.read_text(encoding="utf-8"))
        datas.append(arq.stat().st_mtime)
        c = rel.get("compasso") or {}
        gr = rel.get("grade_ritmica") or {}
        linhas.append(
            {
                "faixa": nome,
                "anotado": faixas[nome]["compasso"],
                "motor": c.get("batidas_por_compasso"),
                "grade": gr.get("batidas_por_compasso"),
                "ambiguo": c.get("nivel_ambiguo") is not None,
            }
        )
    n = len(linhas)
    dois = [x for x in linhas if x["motor"] == 2]
    return {
        "n": n,
        "linhas": linhas,
        "datas": (min(datas), max(datas)) if datas else None,
        "motor_dois": len(dois),
        "motor_dois_em_4": sum(1 for x in dois if batidas_do_anotado(x["anotado"]) == 4 and x["anotado"].endswith("|4")),
        "motor_dois_outro": sum(1 for x in dois if not (batidas_do_anotado(x["anotado"]) == 4 and x["anotado"].endswith("|4"))),
        "motor_dois_ambiguo": sum(1 for x in dois if x["ambiguo"]),
        "grade_dois": sum(1 for x in linhas if x["grade"] == 2),
        "acerto_motor": sum(1 for x in linhas if x["motor"] == batidas_do_anotado(x["anotado"])),
        "acerto_grade": sum(1 for x in linhas if x["grade"] == batidas_do_anotado(x["anotado"])),
    }


def relatorio(m: dict) -> str:
    n = m["n"]
    if n == 0:
        return "nenhuma faixa casou com o golden: nada medido"
    d0, d1 = (datetime.date.fromtimestamp(t).isoformat() for t in m["datas"])
    return "\n".join(
        [
            f"{n} faixas · relatórios de {d0}" + (f" a {d1}" if d1 != d0 else "") + " (vale só para o motor desse dia)",
            f"compasso do motor em 2 batidas: {m['motor_dois']}/{n} ({100 * m['motor_dois'] / n:.0f}%)",
            f"  das quais 4/4 anotado (erro de oitava do tempo): {m['motor_dois_em_4']}",
            f"  das quais outro compasso: {m['motor_dois_outro']}",
            f"  das quais declaradas ambíguas pelo motor: {m['motor_dois_ambiguo']}",
            f"grade rítmica em 2 batidas: {m['grade_dois']}/{n}",
            f"acerto do número de batidas — compasso: {m['acerto_motor']}/{n} · grade: {m['acerto_grade']}/{n}",
        ]
    )


def autoteste() -> int:
    """Relatórios sintéticos com resposta conhecida; a medição tem de acusar cada caso."""
    golden = {
        "faixas": {
            "a": {"compasso": "4|4"},
            "b": {"compasso": "4|4"},
            "c": {"compasso": "3|4"},
            "d": {"compasso": "6|8"},
        }
    }
    rels = {
        "a": {"compasso": {"batidas_por_compasso": 2, "nivel_ambiguo": "x"}, "grade_ritmica": {"batidas_por_compasso": 4}},
        "b": {"compasso": {"batidas_por_compasso": 4, "nivel_ambiguo": None}, "grade_ritmica": {"batidas_por_compasso": 4}},
        "c": {"compasso": {"batidas_por_compasso": 2, "nivel_ambiguo": None}, "grade_ritmica": {"batidas_por_compasso": 2}},
        "d": {"compasso": {"batidas_por_compasso": 3}, "grade_ritmica": {"batidas_por_compasso": 6}},
        "fora": {"compasso": {"batidas_por_compasso": 2}},
    }
    with tempfile.TemporaryDirectory() as t:
        for k, v in rels.items():
            (Path(t) / f"{k}.json").write_text(json.dumps(v), encoding="utf-8")
        m = medir(Path(t), golden)
    esperado = {
        "n": 4,
        "motor_dois": 2,
        "motor_dois_em_4": 1,
        "motor_dois_outro": 1,
        "motor_dois_ambiguo": 1,
        "grade_dois": 1,
        "acerto_motor": 1,
        "acerto_grade": 3,
    }
    falhas = [f"{k}: esperado {v}, veio {m[k]}" for k, v in esperado.items() if m[k] != v]
    # No sentido negativo: um golden com compasso ilegível tem de estourar, não virar zero calado.
    try:
        batidas_do_anotado("??")
    except ValueError:
        pass
    else:
        falhas.append("compasso anotado ilegível não estourou")
    if falhas:
        print("AUTOTESTE REPROVOU:\n  " + "\n  ".join(falhas))
        return 1
    print("autoteste ok (6 contagens e a recusa do rótulo ilegível)")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--relatorios", type=Path)
    ap.add_argument("--golden", type=Path, default=GOLDEN)
    ap.add_argument("--autoteste", action="store_true")
    a = ap.parse_args()
    if a.autoteste:
        return autoteste()
    if not a.relatorios:
        ap.error("--relatorios é obrigatório (ou --autoteste)")
    golden = json.loads(a.golden.read_text(encoding="utf-8"))
    print(relatorio(medir(a.relatorios, golden)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
