#!/usr/bin/env python3
"""Lê o registro local das escolhas de compasso e diz o que ele já pode (e não pode) mostrar.

O registro (`<raiz>/feedback/compasso.jsonl`, opt-in em Ajustes) guarda, por decisão do músico, o
que o motor mostrou (`batidas`, `nome`, `alternativas`, `confiavel`, `margem`, `confianca`,
`margem_dobra`) e a escolha (`escolha`, `viu_o_motor`). Esta ferramenta só **conta**; não muda
nenhum limiar do motor. Ela responde:

- quando o motor **decidiu** (`nome` presente): em quanto % o músico escolheu outra coisa?
  Separado por `confiavel` e por faixa de margem — é daí que sairia uma recalibração: se "confiável"
  é contrariado tanto quanto "não confiável", a confiança não separa nada;
- quando o motor **não decidiu**: qual alternativa o músico prefere (e se foi a primeira da lista);
- tudo separado por `viu_o_motor`: escolher depois de ver a sugestão ancora a escolha, então as
  duas populações não se misturam.

O que NÃO é, de propósito: não é gabarito (um anotador, viés de ancoragem, opções fixas) e **não
autoriza** mudar limiar com poucas decisões. Abaixo de `MINIMO` decisões por célula a saída diz
"amostra pequena" em vez de uma taxa que pareça um achado.

Uso:
    python3 tools/ler_registro_de_compasso.py <compasso.jsonl>
    python3 tools/ler_registro_de_compasso.py --autoteste
"""

from __future__ import annotations

import argparse
import json
import math
import sys
import tempfile
from collections import defaultdict
from pathlib import Path

MINIMO = 30
FAIXAS_DE_MARGEM = ((0.0, 0.02), (0.02, 0.05), (0.05, float("inf")))


def ler(caminho: Path) -> tuple[list[dict], int]:
    """Linhas válidas e quantas foram ignoradas (ilegíveis ou de versão desconhecida)."""
    boas, ignoradas = [], 0
    for linha in caminho.read_text(encoding="utf-8").splitlines():
        if not linha.strip():
            continue
        try:
            r = json.loads(linha)
        except json.JSONDecodeError:
            ignoradas += 1
            continue
        if r.get("v") != 1 or not isinstance(r.get("motor"), dict) or "escolha" not in r:
            ignoradas += 1
            continue
        boas.append(r)
    return boas, ignoradas


def wilson(k: int, n: int) -> tuple[float, float]:
    """Intervalo de 95% de Wilson para uma proporção."""
    if n == 0:
        return (0.0, 0.0)
    z = 1.96
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    m = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return (max(0.0, c - m), min(1.0, c + m))


def taxa(k: int, n: int) -> str:
    if n == 0:
        return "—"
    if n < MINIMO:
        return f"{k}/{n} (amostra pequena: nada a concluir)"
    lo, hi = wilson(k, n)
    return f"{k}/{n} = {100 * k / n:.0f}% [IC95% {100 * lo:.0f}–{100 * hi:.0f}%]"


def resumir(registros: list[dict]) -> dict:
    contradiz = defaultdict(lambda: [0, 0])  # (viu, confiavel, faixa) -> [contrariou, total]
    preferida = defaultdict(lambda: [0, 0])  # viu -> [primeira alternativa, total]
    for r in registros:
        m = r["motor"]
        viu = bool(r.get("viu_o_motor"))
        if m.get("nome"):
            faixa = next(
                (f"{a:g}–{b:g}" if b != float("inf") else f"≥{a:g}" for a, b in FAIXAS_DE_MARGEM if a <= float(m.get("margem", 0)) < b),
                "?",
            )
            for chave in ((viu, bool(m.get("confiavel")), "todas"), (viu, bool(m.get("confiavel")), faixa)):
                contradiz[chave][1] += 1
                if r["escolha"] != m["nome"]:
                    contradiz[chave][0] += 1
        else:
            alts = m.get("alternativas") or []
            preferida[viu][1] += 1
            if alts and r["escolha"] == alts[0]:
                preferida[viu][0] += 1
    return {"contradiz": dict(contradiz), "preferida": dict(preferida), "n": len(registros)}


def texto(res: dict, ignoradas: int) -> str:
    n = res["n"]
    linhas = [f"{n} decisões lidas" + (f" ({ignoradas} linha(s) ignorada(s))" if ignoradas else "")]
    if n < MINIMO:
        linhas.append(f"menos de {MINIMO} decisões no total: o registro ainda não sustenta nenhuma conclusão.")
    linhas.append("— o motor DECIDIU: o músico escolheu outra coisa? (viu o motor · confiável · margem)")
    if not res["contradiz"]:
        linhas.append("  (nenhuma decisão com o motor decidido)")
    for (viu, conf, faixa), (k, t) in sorted(res["contradiz"].items(), key=lambda kv: (kv[0][0], kv[0][1], kv[0][2])):
        linhas.append(f"  viu={'sim' if viu else 'não'} · confiável={'sim' if conf else 'não'} · margem {faixa}: {taxa(k, t)}")
    linhas.append("— o motor NÃO decidiu: o músico escolheu a primeira alternativa da lista?")
    if not res["preferida"]:
        linhas.append("  (nenhuma decisão com o motor em dúvida)")
    for viu, (k, t) in sorted(res["preferida"].items()):
        linhas.append(f"  viu={'sim' if viu else 'não'}: {taxa(k, t)}")
    linhas.append("Lembrete: isto é feedback de um anotador, não gabarito; não autoriza mexer em limiar sozinho.")
    return "\n".join(linhas)


def autoteste() -> int:
    def reg(escolha, nome, conf, margem, viu, alts=()):
        return {
            "v": 1,
            "em": "2026-12-19T00:00:00.000Z",
            "audio": "a" * 64,
            "escolha": escolha,
            "viu_o_motor": viu,
            "motor": {"batidas": 4 if nome else 0, "nome": nome, "alternativas": list(alts), "confiavel": conf, "margem": margem},
        }

    linhas = (
        # 40 decisões com o motor decidido, confiável, margem alta: o músico contraria 10.
        [reg("4/4", "4/4", True, 0.08, True)] * 30
        + [reg("3/4", "4/4", True, 0.08, True)] * 10
        # 3 em margem baixa: amostra pequena.
        + [reg("3/4", "4/4", False, 0.01, False)] * 3
        # 5 em dúvida: 4 escolhem a primeira alternativa.
        + [reg("3/4", None, False, 0.0, True, ("3/4", "6/8"))] * 4
        + [reg("6/8", None, False, 0.0, True, ("3/4", "6/8"))]
    )
    with tempfile.TemporaryDirectory() as t:
        arq = Path(t) / "c.jsonl"
        arq.write_text("\n".join(json.dumps(x) for x in linhas) + "\n{ quebrada\n" + json.dumps({"v": 2, "escolha": "4/4", "motor": {}}) + "\n", encoding="utf-8")
        boas, ign = ler(arq)
    falhas = []
    if len(boas) != 48 or ign != 2:
        falhas.append(f"leitura: {len(boas)} boas / {ign} ignoradas (esperado 48 / 2)")
    res = resumir(boas)
    k, n = res["contradiz"][(True, True, "todas")]
    if (k, n) != (10, 40):
        falhas.append(f"contradição (viu, confiável): {k}/{n} (esperado 10/40)")
    k, n = res["contradiz"][(False, False, "todas")]
    if (k, n) != (3, 3):
        falhas.append(f"contradição (não viu, não confiável): {k}/{n} (esperado 3/3)")
    if res["preferida"][True] != [4, 5]:
        falhas.append(f"primeira alternativa: {res['preferida'][True]} (esperado [4, 5])")
    saida = texto(res, ign)
    if "amostra pequena" not in saida:
        falhas.append("célula com poucas decisões não foi marcada como amostra pequena")
    if "10/40 = 25%" not in saida:
        falhas.append("taxa da célula grande não apareceu")
    lo, hi = wilson(10, 40)
    if not (0.13 < lo < 0.15 and 0.40 < hi < 0.42):
        falhas.append(f"Wilson(10,40) = {lo:.3f}..{hi:.3f}")
    if falhas:
        print("AUTOTESTE REPROVOU:\n  " + "\n  ".join(falhas))
        return 1
    print("autoteste ok (leitura, contradição por célula, preferência, amostra pequena, Wilson)")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("registro", nargs="?", type=Path)
    ap.add_argument("--autoteste", action="store_true")
    a = ap.parse_args()
    if a.autoteste:
        return autoteste()
    if not a.registro:
        ap.error("informe o compasso.jsonl (ou --autoteste)")
    boas, ign = ler(a.registro)
    print(texto(resumir(boas), ign))
    return 0


if __name__ == "__main__":
    sys.exit(main())
