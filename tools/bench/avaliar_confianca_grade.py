#!/usr/bin/env python3
"""Avalia candidatos a sinal de confiança do `GradeRitmica` no golden alinhado.

O escore `confianca` histórica (`forca_pulso × margem_compasso`) não tem skill
no golden: AUC ~0,5, Brier pior que a taxa-base. Este script mede, nos relatórios
do motor com o golden Harmonix alinhado, se cada candidato tem **discriminação**
(AUC sobre as batidas previstas: a batida cai a ≤70 ms de uma anotada?) e se
uma calibração logística **deixa uma faixa de fora por vez** (LOO por faixa)
ainda ganha em Brier.

As features vêm do próprio relatório (`grade_ritmica`):
- `estabilidade_periodo` / `desvio_periodo_relativo`: regularidade dos períodos
  locais (MAD relativo à mediana);
- `margem_nivel`: quanto o nível de tempo escolhido venceu o rival de acento;
- `coerencia_bumbo_caixa`: correlação entre os fluxos grave e de caixa;
- `fase_bumbo_coincide` / `margem_fase_bumbo`: concordância e margem da fase do
  tempo 1 pelo bumbo;
- `escore_compasso`, `margem_compasso`, `forca_pulso`: os campos antigos;
- `acordo_bpm_hint`: proximidade do BPM mediano ao `tempo.bpm` de entrada
  (não é independente do motor: o hint vem do mesmo relatório).

**Não é um calibrador de produto.** A validação é sobre pop ocidental do
Harmonix (26 faixas com áudio, pop ocidental), o LOO é por faixa e a métrica de
calibração repete a confiança da faixa por batida. Um SINAL só vira confiança
exibida se a AUC e o ganho de Brier sobreviverem ao LOO e a nova amostra
(gospel/worship) — sem isso o número fica como diagnóstico.

Uso:
    python3 tools/bench/avaliar_confianca_grade.py --relatorios /tmp/harmonix-rel
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

DIR_TOOLS = Path(__file__).resolve().parents[1]
if str(DIR_TOOLS) not in sys.path:
    sys.path.insert(0, str(DIR_TOOLS))

from regua_estrutura import TOLERANCIA_BATIDA_S  # noqa: E402


def carregar_faixas(golden_path: Path, alinhamento_path: Path) -> tuple[dict, dict]:
    golden = json.loads(golden_path.read_text(encoding="utf-8"))["faixas"]
    alinhamento = {}
    if alinhamento_path.is_file():
        dados = json.loads(alinhamento_path.read_text(encoding="utf-8")).get("faixas") or {}
        for faixa, valor in dados.items():
            alinhamento[faixa] = float(
                valor.get("deslocamento_s", 0.0) if isinstance(valor, dict) else valor
            )
    return golden, alinhamento


def features_da_grade(relatorio: dict) -> dict[str, float]:
    g = relatorio.get("grade_ritmica") or {}
    periodo = [
        float(x)
        for x in (g.get("periodos_locais_s") or [])
        if isinstance(x, (int, float)) and float(x) > 0.0
    ]
    mediana = float(g.get("periodo_mediano_s") or 0.0)
    if periodo and mediana > 0.0:
        ordenados = sorted(periodo)
        meio = len(ordenados) // 2
        med = (
            ordenados[meio]
            if len(ordenados) % 2
            else 0.5 * (ordenados[meio - 1] + ordenados[meio])
        )
        mad = sorted(abs(p - med) / med for p in periodo)
        medio = len(mad) // 2
        desvio_mad = mad[medio] if len(mad) % 2 else 0.5 * (mad[medio - 1] + mad[medio])
        media = sum(periodo) / len(periodo)
        dp = math.sqrt(sum((p - media) ** 2 for p in periodo) / len(periodo))
        cv = dp / media if media > 0 else 0.0
    else:
        desvio_mad = 0.0
        cv = 0.0
    bpm = float(g.get("bpm_mediano") or 0.0)
    hint = float((relatorio.get("tempo") or {}).get("bpm") or 0.0)
    acordo_hint = -abs(math.log(bpm / hint)) if bpm > 0 and hint > 0 else -9.0
    coerencia = g.get("coerencia_bumbo_caixa")
    hier = 1.0 if g.get("fase_bumbo_coincide") else 0.0
    return {
        "confianca_relatorio": float(g.get("confianca") or 0.0),
        "margem_compasso": float(g.get("margem_compasso") or 0.0),
        "escore_compasso": float(g.get("escore_compasso") or 0.0),
        "forca_pulso": float(g.get("forca_pulso") or 0.0),
        "estabilidade_periodo": float(g.get("estabilidade_periodo") or 0.0),
        "desvio_periodo_relativo": float(
            g.get("desvio_periodo_relativo") or desvio_mad
        ),
        "cv_periodo": cv,
        "margem_nivel": float(g.get("margem_nivel") or 0.0),
        "coerencia_bumbo_caixa": float(coerencia) if isinstance(coerencia, (int, float)) else 0.0,
        "tem_coerencia": 1.0 if isinstance(coerencia, (int, float)) else 0.0,
        "fase_bumbo_coincide": hier,
        "margem_fase_bumbo": float(g.get("margem_fase_bumbo") or 0.0),
        "acordo_bpm_hint": acordo_hint,
    }


def avaliar(relatorio: dict, faixa: dict, deslocamento_s: float) -> dict:
    g = relatorio.get("grade_ritmica") or {}
    limite = float(faixa["duracao_s"]) if faixa.get("duracao_s") else None
    estimadas = [float(t) for t in (g.get("batidas_s") or [])]
    if limite is not None:
        estimadas = [t for t in estimadas if t <= limite + 1e-6]
    ref = [float(t) + deslocamento_s for t, _ in faixa.get("beats", [])]
    acertos = [
        1 if ref and min(abs(r - t) for r in ref) <= TOLERANCIA_BATIDA_S else 0
        for t in estimadas
    ]
    return {
        "n": len(estimadas),
        "y": acertos,
        "features": features_da_grade(relatorio),
    }


def auc_pares(amostras: list[dict], nome_feature: str) -> float:
    """AUC ponderada por batida prevista (mesma conta da régua)."""
    pontos = []
    for a in amostras:
        n = a["n"]
        if n <= 0:
            continue
        k = sum(a["y"])
        pontos.append((a["features"][nome_feature], k, n - k))
    num = den = 0.0
    for ci, pos_i, neg_i in pontos:
        if pos_i == 0:
            continue
        for cj, pos_j, neg_j in pontos:
            if neg_j == 0:
                continue
            peso = pos_i * neg_j
            den += peso
            if ci > cj:
                num += peso
            elif ci == cj:
                num += 0.5 * peso
    return num / den if den > 0 else 0.5


def _sigmoid(x: float) -> float:
    if x >= 0:
        return 1.0 / (1.0 + math.exp(-x))
    e = math.exp(x)
    return e / (1.0 + e)


def logistica_loo(amostras: list[dict], nome_feature: str) -> dict:
    """Platt 1D (logística) ajustado com 25 faixas e testado na 26ª."""
    linhas = []
    for i, a in enumerate(amostras):
        n = a["n"]
        if n <= 0:
            continue
        x = a["features"][nome_feature]
        y = a["y"]
        # Agrega por faixa para acelerar: cada batida da faixa tem o mesmo x.
        linhas.append((i, x, sum(y), n))
    if len(linhas) < 3:
        return {"auc": 0.5, "brier": 0.0, "skill": 0.0, "ece": 0.0, "base": 0.0}
    oof = []
    for i_teste in range(len(amostras)):
        treino = [l for l in linhas if l[0] != i_teste]
        if len(treino) < 2:
            continue
        xs = [l[1] for l in treino]
        mu = sum(xs) / len(xs)
        sd = math.sqrt(sum((x - mu) ** 2 for x in xs) / len(xs)) or 1.0
        # gradient descent com peso de cada batida
        a, b = 0.0, 0.0
        for _ in range(400):
            ga = gb = 0.0
            for _, x, k, n in treino:
                z = a * (x - mu) / sd + b
                p = _sigmoid(z)
                ga += (p * n - k) * (x - mu) / sd
                gb += p * n - k
            a -= 0.50 * ga / max(1, sum(l[3] for l in treino))
            b -= 0.50 * gb / max(1, sum(l[3] for l in treino))
            # Direção esperada do sinal é positiva (mais confiança = mais
            # acerto); um sinal com AUC invertida não vira confiança por
            # deixar o coeficiente negativar no ajuste.
            if a < 0.0:
                a = 0.0
        x_teste = amostras[i_teste]["features"][nome_feature]
        p = _sigmoid(a * (x_teste - mu) / sd + b)
        for y in amostras[i_teste]["y"]:
            oof.append((p, float(y)))
    if not oof:
        return {"auc": 0.5, "brier": 0.0, "skill": 0.0, "ece": 0.0, "base": 0.0}
    taxa = sum(y for _, y in oof) / len(oof)
    brier = sum((p - y) ** 2 for p, y in oof) / len(oof)
    base_brier = taxa * (1.0 - taxa)
    # ECE em 10 faixas
    bins = [[0, 0.0, 0.0] for _ in range(10)]
    for p, y in oof:
        idx = min(9, max(0, int(p * 10)))
        bins[idx][0] += 1
        bins[idx][1] += p
        bins[idx][2] += y
    ece = 0.0
    for n_bin, soma_p, soma_y in bins:
        if n_bin:
            ece += (n_bin / len(oof)) * abs(soma_p / n_bin - soma_y / n_bin)
    # AUC com os pontos LOO
    num = den = 0.0
    for i, (pi, yi) in enumerate(oof):
        if yi != 1:
            continue
        for pj, yj in oof:
            if yj != 0:
                continue
            den += 1.0
            if pi > pj:
                num += 1.0
            elif pi == pj:
                num += 0.5
    return {
        "auc": num / den if den else 0.5,
        "brier": brier,
        "skill": 1.0 - brier / base_brier if base_brier > 0 else 0.0,
        "ece": ece,
        "base": taxa,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--golden", default=str(DIR_TOOLS / "fixtures" / "harmonix" / "grade_golden.json"))
    parser.add_argument(
        "--alinhamento",
        default=str(DIR_TOOLS / "fixtures" / "harmonix" / "grade_alinhamento_croma.json"),
    )
    parser.add_argument("--relatorios", required=True)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    golden, alinhamento = carregar_faixas(Path(args.golden), Path(args.alinhamento))
    dir_rel = Path(args.relatorios)
    amostras = []
    for faixa in sorted(golden):
        caminho = dir_rel / f"{faixa}.json"
        if not caminho.is_file():
            continue
        try:
            relatorio = json.loads(caminho.read_text(encoding="utf-8"))
            if not isinstance(relatorio.get("grade_ritmica"), dict):
                continue
            amostras.append(avaliar(relatorio, golden[faixa], alinhamento.get(faixa, 0.0)))
        except (json.JSONDecodeError, KeyError, TypeError, ValueError):
            continue
    if not amostras:
        print("ERRO: nenhuma faixa avaliada", file=sys.stderr)
        return 2
    features = list(amostras[0]["features"])
    # orientação esperada: positivo = mais confiança (para leitura humana)
    orientacao = {
        "desvio_periodo_relativo": -1.0,
        "cv_periodo": -1.0,
        "confianca_relatorio": 1.0,
    }
    resultados = {}
    for nome in features:
        if orientacao.get(nome, 1.0) < 0:
            for a in amostras:
                a["features"][nome] *= -1.0
        auc = auc_pares(amostras, nome)
        loo = logistica_loo(amostras, nome)
        resultados[nome] = {
            "auc": auc,
            "loo_auc": loo["auc"],
            "loo_brier": loo["brier"],
            "loo_skill": loo["skill"],
            "loo_ece": loo["ece"],
            "base": loo["base"],
        }
        if orientacao.get(nome, 1.0) < 0:
            for a in amostras:
                a["features"][nome] *= -1.0
    if args.json:
        print(json.dumps(resultados, ensure_ascii=False, indent=1))
    else:
        print(
            f"{len(amostras)} faixa(s) · {sum(a['n'] for a in amostras)} batida(s) prevista(s) · "
            "AUC ponderada por batida; LOO = Platt 1D por faixa"
        )
        print(f"{'sinal':<26} {'AUC':>5} {'LOO-AUC':>7} {'LOO-Brier':>9} {'skill':>7} {'ECE':>5}")
        for nome, r in resultados.items():
            print(
                f"{nome:<26} {r['auc']:5.3f} {r['loo_auc']:7.3f} "
                f"{r['loo_brier']:9.3f} {r['loo_skill']:+7.3f} {r['loo_ece']:5.3f}"
            )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
