#!/usr/bin/env python3
"""Mede features de confiança por nota do Basic Pitch em LOO por gabarito.

Consome os JSON exportados por `medir_polifonia ... --exportar <arquivo>` nos
quatro gabaritos A–D (amostras reais de piano do SampleTank, fora do repo) e
responde, para cada feature (`amplitude`, `ataque`, `pico`, `preenchimento`,
`duracao_s`), se ela separa nota certa (TP) de errada (FP):

- AUC univariada (por peça e agregada);
- Platt 1D (logística com coeficiente restrito a ≥0) ajustado nas outras três
  peças e testado na quarta — LOO por gabarito;
- Brier, skill sobre a taxa-base e ECE das probabilidades OOF.

O resultado empírico é o que está em `docs/insights/2026-12-17-etapa-2-cifras-nota-batida-e-e2e.md`:
`ataque` tem LOO-AUC 0,825 e skill Brier +0,273 (ECE 0,065), superando a
amplitude (AUC 0,732/skill -0,024), `pico` (0,759/-0,009) e `preenchimento`
(0,536/-0,057). A união das cinco features (com `duracao_s`, dependente da
peça) sobe a AUC 0,900/skill +0,330, mas não é publicada como probabilidade.
Não é limiar universal de mix/performance.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

FEATURES = ("amplitude", "ataque", "pico", "preenchimento", "duracao_s")
PECAS = {"bench": "A (5/4)", "bench_b": "B (4/4)", "bench_c": "C (isoladas)", "bench_d": "D (5/4+ruído)"}


def sigm(x: float) -> float:
    if x >= 0:
        return 1.0 / (1.0 + math.exp(-x))
    e = math.exp(x)
    return e / (1.0 + e)


def auc(pairs: list[tuple[float, int]]) -> float:
    num = den = 0.0
    for pi, yi in pairs:
        if yi != 1:
            continue
        for pj, yj in pairs:
            if yj != 0:
                continue
            den += 1.0
            if pi > pj:
                num += 1.0
            elif pi == pj:
                num += 0.5
    return num / den if den else 0.5


def metricas(pairs: list[tuple[float, int]]) -> tuple[float, float, float, float, float]:
    if not pairs:
        return 0.0, 0.0, 0.0, 0.0, 0.5
    base = sum(y for _, y in pairs) / len(pairs)
    brier = sum((p - y) ** 2 for p, y in pairs) / len(pairs)
    bb = base * (1.0 - base)
    bins: list[list[tuple[float, int]]] = [[] for _ in range(10)]
    for p, y in pairs:
        bins[min(9, max(0, int(p * 10)))].append((p, y))
    ece = 0.0
    for b in bins:
        if b:
            ece += len(b) / len(pairs) * abs(
                sum(p for p, _ in b) / len(b) - sum(y for _, y in b) / len(b)
            )
    return base, brier, (1.0 - brier / bb) if bb > 0 else 0.0, ece, auc(pairs)


def treinar(linhas: list[dict], fs: tuple[str, ...]) -> tuple[dict, dict, list[float], float]:
    n = len(linhas)
    mus = {f: sum(r[f] for r in linhas) / n for f in fs}
    sds = {
        f: math.sqrt(sum((r[f] - mus[f]) ** 2 for r in linhas) / n) or 1.0 for f in fs
    }
    w = [0.0] * len(fs)
    b = 0.0
    for _ in range(800):
        gw = [0.0] * len(fs)
        gb = 0.0
        for r in linhas:
            z = b + sum(
                w[i] * (r[fs[i]] - mus[fs[i]]) / sds[fs[i]] for i in range(len(fs))
            )
            p = sigm(z)
            y = 1 if r["acerto"] else 0
            for i, f in enumerate(fs):
                gw[i] += (p - y) * (r[f] - mus[f]) / sds[f]
            gb += p - y
        for i in range(len(fs)):
            w[i] -= 0.8 * gw[i] / n
            w[i] = max(0.0, w[i])
        b -= 0.8 * gb / n
    return mus, sds, w, b


def prever(r: dict, model: tuple[dict, dict, list[float], float], fs: tuple[str, ...]) -> float:
    mus, sds, w, b = model
    z = b + sum(w[i] * (r[fs[i]] - mus[fs[i]]) / sds[fs[i]] for i in range(len(fs)))
    return sigm(z)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--notas", help="diretório com bench.json, bench_b.json, bench_c.json e bench_d.json")
    args = ap.parse_args()
    if not args.notas:
        ap.error("--notas DIR é obrigatório")
    pasta = Path(args.notas)
    pecas: dict[str, list[dict]] = {}
    for nome in PECAS:
        caminho = pasta / f"{nome}.json"
        if not caminho.is_file():
            raise SystemExit(f"ERRO: falta {caminho} (exporte com medir_polifonia --exportar)")
        pecas[nome] = json.loads(caminho.read_text(encoding="utf-8"))
    print("Pecas:", ", ".join(f"{PECAS[k]}={len(v)} notas previstas" for k, v in pecas.items()))
    print("\nUnivariadas por peca:")
    for f in FEATURES:
        print(f"  {f}")
        for k, rows in pecas.items():
            pairs = [(r[f], 1 if r["acerto"] else 0) for r in rows]
            _, _, skill, ece, a = metricas(pairs)
            print(f"    {PECAS[k]:<14} AUC {a:.3f} skill {skill:+.3f} ECE {ece:.3f}")
    print("\nLOO por gabarito (Platt 1D, coeficiente >= 0):")
    conjuntos = [
        ("amplitude",),
        ("ataque",),
        ("pico",),
        ("preenchimento",),
        ("duracao_s",),
        ("amplitude", "ataque"),
        ("ataque", "pico", "preenchimento"),
        ("amplitude", "ataque", "pico", "preenchimento", "duracao_s"),
    ]
    for fs in conjuntos:
        oof: list[tuple[float, int]] = []
        for teste in PECAS:
            treino = [r for k, rows in pecas.items() if k != teste for r in rows]
            model = treinar(treino, fs)
            for r in pecas[teste]:
                oof.append((prever(r, model, fs), 1 if r["acerto"] else 0))
        _, brier, skill, ece, a = metricas(oof)
        print(
            f"  {'+'.join(fs):<55} AUC {a:.3f} Brier {brier:.3f} skill {skill:+.3f} ECE {ece:.3f}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
