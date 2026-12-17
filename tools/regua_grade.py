#!/usr/bin/env python3
"""Régua do `GradeRitmica` contra o Harmonix Set (beat-a-tatum por performance).

O `GradeRitmica` é o relógio expressivo do perfil popular (ADR-0042): batidas
com período local variável, tatum 1/2, compasso/fase. Até 2026-12-16 só havia
validação sintética; esta régua mede o que o motor publica contra **anotações
humanas independentes** de batida e downbeat (Harmonix Set, © 2019 Oriol
Nieto, MIT) por performance.

O que é medido (tolerância **±70 ms**, a janela padrão de avaliação de batida):

- **batida** — F-medida de `grade_ritmica.batidas_s` contra as batidas anotadas;
- **downbeat** — F-medida dos downbeats derivados da própria grade
  (`batida_por_compasso`/`fase_compasso`) contra as anotações `posicao == 1`.
  O compasso é da grade, não da anotação: um 6|8 lido como 3 tempos paga aqui;
- **tatum** — F-medida da grade de subdivisão 1/2 (`batidas_s` + pontos médios
  entre batidas consecutivas) contra o tatum de referência **derivado** das
  batidas anotadas (metade do intervalo até a próxima). É uma grandeza
  derivada, não uma anotação humana independente; está declarado para não
  confundir com os dois primeiros eixos;
- **calibração** — o escore `confianca` é comparado com o evento empírico
  "batida prevista cai a ≤70 ms de uma anotada" (precisão) por faixa de
  confiança: ECE, Brier e ganho sobre a taxa-base. Com o escore bruto atual
  isso mede se ele **tem skill**; um número ruim aqui não vira calibração
  artificial.

As anotações MIT estão em `tools/fixtures/harmonix/grade_golden.json`
(30 faixas da seleção estratificada; o áudio continua fora do repositório,
como manda a regra do projeto). O download cru do YouTube tem silêncio/quadro
de entrada diferente do áudio original que o Harmonix anotou (até ~4 s), o que
desloca a fase de batida/downbeat; por padrão a régua aplica o deslocamento de
fase por inovação de croma de
`tools/fixtures/harmonix/grade_alinhamento_croma.json` (fase relativa à barra;
não resolve o nível de beat nem substitui o alinhamento DTW do conjunto).
`--sem-alinhamento` mede o cru, para comparar.

Uso:
    python3 tools/regua_grade.py --golden tools/fixtures/harmonix/grade_golden.json \
        --relatorios /tmp/harmonix-rel [--alinhamento ARQ | --sem-alinhamento]
    python3 tools/regua_grade.py --golden ... --faixa 0344_beautifullife \
        --relatorio /tmp/harmonix-rel/0344_beautifullife.json
    python3 tools/regua_grade.py --autoteste
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

DIR_TOOLS = Path(__file__).resolve().parent
if str(DIR_TOOLS) not in sys.path:
    sys.path.insert(0, str(DIR_TOOLS))
from regua_estrutura import (  # noqa: E402
    TOLERANCIA_BATIDA_S,
    downbeats_do_compasso,
    f_medida,
)

# Faixas de confiança para a tabela de calibração. O intervalo é fechado no
# inferior e aberto no superior; a última faixa fecha em 1,0.
FAIXAS_CALIBRACAO: tuple[tuple[float, float], ...] = (
    (0.0, 0.02),
    (0.02, 0.05),
    (0.05, 0.10),
    (0.10, 0.20),
    (0.20, 1.0001),
)

# Mesmo critério de `GradeRitmica::confiavel()` (compasso decidido e margem
# mínima do `Compasso`). A régua mede se esse corte separa acerto de erro.
MARGEM_MINIMA_GRADE = 0.06


def derivar_tatum(batidas: list[tuple[float, int]]) -> list[float]:
    """Tatum de referência: cada batida anotada + o ponto médio até a seguinte."""
    tempos = [t for t, _ in batidas]
    if not tempos:
        return []
    saida: list[float] = []
    for a, b in zip(tempos, tempos[1:]):
        saida.append(a)
        saida.append((a + b) * 0.5)
    saida.append(tempos[-1])
    return saida


def tatum_da_grade(grade: dict) -> list[float]:
    """Tatum previsto: batidas + `divisor−1` subdivisões locais em cada intervalo."""
    batidas = [float(t) for t in grade.get("batidas_s") or []]
    periodos = [float(p) for p in grade.get("periodos_locais_s") or []]
    divisor = max(1, int(grade.get("tatum_divisor") or 1))
    saida: list[float] = []
    for i, batida in enumerate(batidas):
        if i < len(periodos) and periodos[i] > 0.0:
            for q in range(divisor):
                saida.append(batida + periodos[i] * q / divisor)
        else:
            saida.append(batida)
    return saida


def downbeats_da_grade(grade: dict, limite_s: float | None = None) -> list[float]:
    """Downbeats previstos pela própria grade: índice alinhado a `fase_compasso`."""
    batidas = [float(t) for t in grade.get("batidas_s") or []]
    if limite_s is not None:
        batidas = [t for t in batidas if t <= limite_s + 1e-6]
    k = max(1, int(grade.get("batidas_por_compasso") or 1))
    fase = int(grade.get("fase_compasso") or 0) % k
    return [t for i, t in enumerate(batidas) if i % k == fase]


def _metrica_f(referencia: list[float], estimada: list[float]) -> dict[str, float]:
    precisao, revocacao, f, acertos = f_medida(
        referencia, estimada, TOLERANCIA_BATIDA_S
    )
    return {
        "referencia": len(referencia),
        "estimadas": len(estimada),
        "acertos": acertos,
        "precisao": precisao,
        "revocacao": revocacao,
        "f": f,
    }


def compasso_legado_confiavel(compasso: dict) -> bool:
    """Espelha `Compasso::grade_confiavel()` para comparar o caminho legado."""
    if compasso.get("forcado"):
        return bool(compasso.get("batidas_por_compasso")) and float(
            compasso.get("compasso_s") or 0.0
        ) > 0.0
    return (
        int(compasso.get("batidas_por_compasso") or 0) > 0
        and float(compasso.get("margem") or 0.0) >= MARGEM_MINIMA_GRADE
        and compasso.get("aviso_de_nivel") is None
        and not bool(compasso.get("metrica_instavel"))
    )


def avaliar_grade(relatorio: dict, faixa: dict, deslocamento_s: float = 0.0) -> dict:
    """Mede um relatório contra a anotação da faixa (sem inventar campo ausente).

    `deslocamento_s` desloca a **referência** (= anotação) para o tempo do
    áudio baixado; é o ajuste de alinhamento do download, não do detector.
    """
    grade = relatorio.get("grade_ritmica")
    if not isinstance(grade, dict):
        raise ValueError("relatório sem grade_ritmica")
    limite = float(faixa["duracao_s"]) if faixa.get("duracao_s") else None
    batidas_ref = [
        (float(t) + deslocamento_s, int(pos)) for t, pos in faixa.get("beats", [])
    ]
    ref_batidas = [t for t, _ in batidas_ref]
    ref_down = [t for t, pos in batidas_ref if pos == 1]

    est_batidas = [float(t) for t in grade.get("batidas_s") or []]
    if limite is not None:
        est_batidas = [t for t in est_batidas if t <= limite + 1e-6]
    est_down = downbeats_da_grade(grade, limite)
    ref_tatum = derivar_tatum(batidas_ref)
    est_tatum = tatum_da_grade(grade)

    metricas_batida = _metrica_f(ref_batidas, est_batidas)
    metricas_down = _metrica_f(ref_down, est_down)
    metricas_tatum = _metrica_f(ref_tatum, est_tatum)

    # Precisão observada por batida prevista: existe batida anotada a ≤70 ms?
    refs = ref_batidas
    batidas_com_acerto = 0
    for t in est_batidas:
        if refs and min(abs(r - t) for r in refs) <= TOLERANCIA_BATIDA_S:
            batidas_com_acerto += 1
    precisao_observada = batidas_com_acerto / len(est_batidas) if est_batidas else 0.0

    confianca = float(grade.get("confianca") or 0.0)
    margem = float(grade.get("margem_compasso") or 0.0)
    escore = float(grade.get("escore_compasso") or 0.0)

    # Caminho legado do `Compasso` (usado pela notação hoje): batidas do
    # `tempo` e downbeats derivados do compasso; serve para comparar a decisão
    # de migrar ou não a notação para a grade expressiva.
    compasso = relatorio.get("compasso") or {}
    tempo = relatorio.get("tempo") or {}
    leg_batidas = [float(t) for t in tempo.get("batidas_s") or []]
    leg_down = downbeats_do_compasso(relatorio)
    leg_metricas_batida = _metrica_f(ref_batidas, leg_batidas)
    leg_metricas_down = _metrica_f(ref_down, leg_down)
    return {
        "alinhamento_s": deslocamento_s,
        "faixa": {
            "duracao_s": limite,
            "compasso_anotado": faixa.get("compasso"),
            "bpm_anotado": faixa.get("bpm"),
            "batidas_anotadas": len(ref_batidas),
            "downbeats_anotados": len(ref_down),
        },
        "grade": {
            "compasso": int(grade.get("batidas_por_compasso") or 0),
            "fase": int(grade.get("fase_compasso") or 0),
            "bpm_mediano": float(grade.get("bpm_mediano") or 0.0),
            "confianca": confianca,
            "margem_compasso": margem,
            "escore_compasso": escore,
            "confiavel": (
                int(grade.get("batidas_por_compasso") or 0) >= 2
                and margem >= MARGEM_MINIMA_GRADE
            ),
        },
        "legado": {
            "compasso": int(compasso.get("batidas_por_compasso") or 0),
            "confiavel": compasso_legado_confiavel(compasso),
            "batidas": leg_metricas_batida,
            "downbeats": leg_metricas_down,
        },
        "batidas": metricas_batida,
        "downbeats": metricas_down,
        "tatum": metricas_tatum,
        "calibracao": {
            "precisao_observada": precisao_observada,
            "batidas_previstas": len(est_batidas),
            "batidas_certas": batidas_com_acerto,
        },
    }


def _faixa_de_confianca(c: float) -> int:
    for i, (lo, hi) in enumerate(FAIXAS_CALIBRACAO):
        if lo <= c < hi:
            return i
    return len(FAIXAS_CALIBRACAO) - 1


def resumir_calibracao(avaliados: list[tuple[str, dict]]) -> dict:
    """ECE/Brier da confiança bruta contra o evento `batida dentro de ±70 ms`.

    A confiança é por faixa; o evento é por batida prevista (mesma probabilidade
    repetida para as batidas daquela faixa). O número diz se o escore bruto já
    ordena/separa acerto, não transforma o escore em probabilidade por decreto.
    """
    bins = [
        {"lo": lo, "hi": hi, "n": 0, "soma_conf": 0.0, "soma_y": 0.0}
        for lo, hi in FAIXAS_CALIBRACAO
    ]
    n_total = 0
    soma_y = 0.0
    soma_brier = 0.0
    for _, r in avaliados:
        c = min(1.0, max(0.0, float(r["grade"]["confianca"])))
        n = int(r["calibracao"]["batidas_previstas"])
        certas = int(r["calibracao"]["batidas_certas"])
        if n <= 0:
            continue
        b = bins[_faixa_de_confianca(c)]
        b["n"] += n
        b["soma_conf"] += c * n
        b["soma_y"] += certas
        n_total += n
        soma_y += certas
        # Brier por batida: certas com y=1, erradas com y=0.
        soma_brier += certas * (1.0 - c) ** 2 + (n - certas) * c**2
    if n_total == 0:
        return {
            "n_batidas": 0,
            "taxa_base": 0.0,
            "brier": 0.0,
            "brier_base": 0.0,
            "skill": 0.0,
            "ece": 0.0,
            "auc": 0.5,
            "faixas": [],
        }
    taxa_base = soma_y / n_total
    brier_base = taxa_base * (1.0 - taxa_base)
    brier = soma_brier / n_total
    ece = 0.0
    faixas = []
    for b in bins:
        if b["n"] == 0:
            faixas.append(
                {
                    "lo": b["lo"],
                    "hi": min(b["hi"], 1.0),
                    "n": 0,
                    "conf_media": None,
                    "observado": None,
                }
            )
            continue
        conf_media = b["soma_conf"] / b["n"]
        observado = b["soma_y"] / b["n"]
        ece += (b["n"] / n_total) * abs(conf_media - observado)
        faixas.append(
            {
                "lo": b["lo"],
                "hi": min(b["hi"], 1.0),
                "n": b["n"],
                "conf_media": conf_media,
                "observado": observado,
            }
        )
    # AUC por par (batida certa, batida errada) ponderado pela contagem prevista
    # de cada faixa-faixa; empate conta 0,5. Mede discriminação, não calibração.
    pontos = []
    for _, r in avaliados:
        c = min(1.0, max(0.0, float(r["grade"]["confianca"])))
        n = int(r["calibracao"]["batidas_previstas"])
        certas = int(r["calibracao"]["batidas_certas"])
        if n > 0 and 0 < certas < n:
            pontos.append((c, certas, n - certas))
        elif n > 0 and certas == n:
            pontos.append((c, n, 0))
        elif n > 0:
            pontos.append((c, 0, n))
    num_auc = 0.0
    den_auc = 0.0
    for ci, pos_i, neg_i in pontos:
        if pos_i == 0:
            continue
        for cj, pos_j, neg_j in pontos:
            if neg_j == 0:
                continue
            peso = pos_i * neg_j
            den_auc += peso
            if ci > cj:
                num_auc += peso
            elif ci == cj:
                num_auc += 0.5 * peso
    auc = num_auc / den_auc if den_auc > 0.0 else 0.5
    skill = 1.0 - brier / brier_base if brier_base > 0.0 else 0.0
    return {
        "n_batidas": n_total,
        "taxa_base": taxa_base,
        "brier": brier,
        "brier_base": brier_base,
        "skill": skill,
        "ece": ece,
        "auc": auc,
        "faixas": faixas,
    }


def resumir(avaliados: list[tuple[str, dict]]) -> dict:
    if not avaliados:
        raise ValueError("nenhuma faixa avaliada")

    def media(campo: str, chave: str | None = None) -> float:
        vals = []
        for _, r in avaliados:
            v = r[campo] if chave is None else r[campo][chave]
            vals.append(float(v))
        return sum(vals) / len(vals)

    confiaveis = [(f, r) for f, r in avaliados if r["grade"]["confiavel"]]
    nao_confiaveis = [(f, r) for f, r in avaliados if not r["grade"]["confiavel"]]
    leg_confiaveis = [(f, r) for f, r in avaliados if r["legado"]["confiavel"]]
    alinhadas = [(f, r) for f, r in avaliados if r["batidas"]["f"] >= 0.5]

    def media_sub(conjunto: list[tuple[str, dict]], campo: str, chave: str) -> float:
        if not conjunto:
            return 0.0
        return sum(float(r[campo][chave]) for _, r in conjunto) / len(conjunto)

    return {
        "faixas": len(avaliados),
        "batida_f": media("batidas", "f"),
        "downbeat_f": media("downbeats", "f"),
        "tatum_f": media("tatum", "f"),
        "confiaveis": {
            "n": len(confiaveis),
            "batida_f": media_sub(confiaveis, "batidas", "f"),
            "downbeat_f": media_sub(confiaveis, "downbeats", "f"),
            "tatum_f": media_sub(confiaveis, "tatum", "f"),
        },
        "nao_confiaveis": {
            "n": len(nao_confiaveis),
            "batida_f": media_sub(nao_confiaveis, "batidas", "f"),
            "downbeat_f": media_sub(nao_confiaveis, "downbeats", "f"),
            "tatum_f": media_sub(nao_confiaveis, "tatum", "f"),
        },
        "legado": {
            "confiaveis": len(leg_confiaveis),
            "batida_f_media": sum(
                float(r["legado"]["batidas"]["f"]) for _, r in avaliados
            )
            / len(avaliados),
            "downbeat_f_media": sum(
                float(r["legado"]["downbeats"]["f"]) for _, r in avaliados
            )
            / len(avaliados),
            "confiavel_batida_f": (
                sum(float(r["legado"]["batidas"]["f"]) for _, r in leg_confiaveis)
                / len(leg_confiaveis)
                if leg_confiaveis
                else 0.0
            ),
            "confiavel_downbeat_f": (
                sum(float(r["legado"]["downbeats"]["f"]) for _, r in leg_confiaveis)
                / len(leg_confiaveis)
                if leg_confiaveis
                else 0.0
            ),
        },
        "alinhadas_beat_f_050": {
            "n": len(alinhadas),
            "confiaveis": sum(1 for _, r in alinhadas if r["grade"]["confiavel"]),
        },
        "calibracao": resumir_calibracao(avaliados),
    }


def diagnostico_residual(
    golden: dict,
    dir_relatorios: Path,
    deslocamentos: dict[str, float] | None = None,
    raio_s: float = 0.25,
    passo_s: float = 0.01,
) -> dict:
    """Sensibilidade ao erro residual de alinhamento (diagnóstico, não métrica principal).

    Para cada faixa procura a defasagem em `±raio_s` (passo `passo_s`) aplicada à
    **referência** que maximiza a batida F. O alinhamento principal (`--alinhamento`)
    não muda; isto mede quanto o número fixo depende do resíduo de fase do croma
    (típico de 0,1–0,25 s quando a inovação harmônica não cai no onset da batida).
    """
    por_faixa: dict[str, dict] = {}
    total = 0.0
    n = 0
    for faixa in sorted(golden["faixas"]):
        caminho = dir_relatorios / f"{faixa}.json"
        if not caminho.is_file():
            continue
        try:
            relatorio = json.loads(caminho.read_text(encoding="utf-8"))
            grade = relatorio["grade_ritmica"]
            dados = golden["faixas"][faixa]
        except (json.JSONDecodeError, KeyError, TypeError):
            continue
        limite = float(dados["duracao_s"]) if dados.get("duracao_s") else None
        estimadas = [float(t) for t in grade.get("batidas_s") or []]
        if limite is not None:
            estimadas = [t for t in estimadas if t <= limite + 1e-6]
        desloc = (deslocamentos or {}).get(faixa, 0.0)
        ref0 = [float(t) + desloc for t, _ in dados.get("beats", [])]
        if not ref0 or not estimadas:
            continue
        melhor = (-1.0, 0.0)
        passos = int(round(raio_s / passo_s))
        for k in range(-passos, passos + 1):
            d = k * passo_s
            _, _, f, _ = f_medida([t + d for t in ref0], estimadas, TOLERANCIA_BATIDA_S)
            if f > melhor[0]:
                melhor = (f, d)
        por_faixa[faixa] = {"batida_f": melhor[0], "deslocamento_residual_s": melhor[1]}
        total += melhor[0]
        n += 1
    return {
        "raio_s": raio_s,
        "passo_s": passo_s,
        "faixas": n,
        "batida_f": total / n if n else 0.0,
        "por_faixa": por_faixa,
    }


def imprimir_faixa(faixa: str, r: dict) -> None:
    b = r["batidas"]
    d = r["downbeats"]
    t = r["tatum"]
    g = r["grade"]
    print(
        f"  {faixa:<26} batida F {b['f']:.2f} ({b['acertos']}/{b['referencia']}) · "
        f"downbeat F {d['f']:.2f} ({d['acertos']}/{d['referencia']}) · "
        f"tatum F {t['f']:.2f} · conf {g['confianca']:.3f} marg {g['margem_compasso']:.3f} "
        f"{'confiável' if g['confiavel'] else 'fraca'}"
    )


def imprimir_resumo(resumo: dict) -> None:
    print(
        f"\n{resumo['faixas']} faixa(s) · F médio batida {resumo['batida_f']:.2f} · "
        f"downbeat {resumo['downbeat_f']:.2f} · tatum(1/2 derivado) {resumo['tatum_f']:.2f} "
        f"(±{TOLERANCIA_BATIDA_S * 1000:.0f} ms)"
    )
    conf = resumo["confiaveis"]
    nao = resumo["nao_confiaveis"]
    print(
        f"confiável (margem ≥ {MARGEM_MINIMA_GRADE:.2f}): {conf['n']} faixa(s) — "
        f"batida {conf['batida_f']:.2f}, downbeat {conf['downbeat_f']:.2f}, tatum {conf['tatum_f']:.2f} · "
        f"fraca: {nao['n']} faixa(s) — batida {nao['batida_f']:.2f}, downbeat {nao['downbeat_f']:.2f}, "
        f"tatum {nao['tatum_f']:.2f}"
    )
    al = resumo["alinhadas_beat_f_050"]
    print(
        f"faixas com batida F ≥ 0,50: {al['n']} · entre elas, confiáveis: {al['confiaveis']}"
    )
    leg = resumo["legado"]
    print(
        f"comparativo legado (Compasso): {leg['confiaveis']} faixa(s) confiável(is) — "
        f"batida F {leg['confiavel_batida_f']:.2f}, downbeat F {leg['confiavel_downbeat_f']:.2f} "
        f"nelas · médias gerais: batida {leg['batida_f_media']:.2f}, downbeat {leg['downbeat_f_media']:.2f}"
    )
    cal = resumo["calibracao"]
    print(
        f"calibração do escore bruto: {cal['n_batidas']} batida(s) prevista(s) · "
        f"taxa-base {cal['taxa_base']:.2f} · Brier {cal['brier']:.3f} "
        f"(base {cal['brier_base']:.3f}, skill {cal['skill']:+.2f}) · ECE {cal['ece']:.3f} · "
        f"AUC {cal['auc']:.3f}"
    )
    for f in cal["faixas"]:
        if f["n"] == 0:
            print(
                f"  conf [{f['lo']:.2f}, {f['hi']:.2f}): n=0"
            )
            continue
        print(
            f"  conf [{f['lo']:.2f}, {f['hi']:.2f}): n={f['n']:4d} · "
            f"conf média {f['conf_media']:.3f} · observado {f['observado']:.3f} "
            f"({f['observado'] * f['n']:.0f}/{f['n']})"
        )


def carregar_golden(caminho: Path) -> dict:
    if not caminho.is_file():
        raise FileNotFoundError(f"golden ausente: {caminho}")
    dados = json.loads(caminho.read_text(encoding="utf-8"))
    if not isinstance(dados.get("faixas"), dict) or not dados["faixas"]:
        raise ValueError("golden sem faixas")
    return dados


def carregar_alinhamento(caminho: Path) -> tuple[dict[str, float], dict]:
    """Lê `grade_alinhamento_croma.json`: `{faixas: {id: {deslocamento_s}}}`."""
    if not caminho.is_file():
        raise FileNotFoundError(f"alinhamento ausente: {caminho}")
    dados = json.loads(caminho.read_text(encoding="utf-8"))
    faixas = dados.get("faixas") or {}
    mapa: dict[str, float] = {}
    for faixa, valor in faixas.items():
        if isinstance(valor, dict):
            mapa[faixa] = float(valor.get("deslocamento_s") or 0.0)
        else:
            mapa[faixa] = float(valor)
    return mapa, dados


def avaliar_faixa(
    golden: dict,
    faixa: str,
    relatorio_path: Path,
    deslocamento_s: float = 0.0,
) -> dict:
    if faixa not in golden["faixas"]:
        raise KeyError(f"faixa {faixa} não está no golden")
    if not relatorio_path.is_file():
        raise FileNotFoundError(f"relatório ausente: {relatorio_path}")
    relatorio = json.loads(relatorio_path.read_text(encoding="utf-8"))
    return avaliar_grade(relatorio, golden["faixas"][faixa], deslocamento_s)


def avaliar_lote(
    golden: dict,
    dir_relatorios: Path,
    imprimir: bool = True,
    deslocamentos: dict[str, float] | None = None,
) -> tuple[list[tuple[str, dict]], int]:
    if not dir_relatorios.is_dir():
        raise FileNotFoundError(f"diretório de relatórios ausente: {dir_relatorios}")
    avaliados: list[tuple[str, dict]] = []
    puladas = 0
    for faixa in sorted(golden["faixas"]):
        caminho = dir_relatorios / f"{faixa}.json"
        if not caminho.is_file():
            puladas += 1
            continue
        try:
            deslocamento = (deslocamentos or {}).get(faixa, 0.0)
            r = avaliar_faixa(golden, faixa, caminho, deslocamento)
        except (json.JSONDecodeError, ValueError):
            puladas += 1
            continue
        avaliados.append((faixa, r))
        if imprimir:
            imprimir_faixa(faixa, r)
    return avaliados, puladas


def autoteste() -> int:
    """Prova a régua nos dois sentidos, sem áudio: acerto = 1, erro = 0."""
    falhas = 0
    checagens = 0

    def checar(nome: str, obtido: object, esperado: object) -> None:
        nonlocal falhas, checagens
        checagens += 1
        if obtido != esperado:
            falhas += 1
            print(f"✘ {nome}: esperado {esperado!r}, veio {obtido!r}")

    batidas = [(0.5 * i, 1 + i % 4) for i in range(16)]
    faixa = {"duracao_s": 8.0, "compasso": "4|4", "bpm": 120.0, "beats": batidas}

    def relatorio(desloc: float = 0.0, fase: int = 0, conf: float = 0.5) -> dict:
        return {
            "grade_ritmica": {
                "batidas_s": [t + desloc for t, _ in batidas],
                "periodos_locais_s": [0.5] * 15,
                "tatum_divisor": 2,
                "batidas_por_compasso": 4,
                "fase_compasso": fase,
                "bpm_mediano": 120.0,
                "confianca": conf,
                "margem_compasso": 0.2,
                "escore_compasso": 0.3,
            }
        }

    exato = avaliar_grade(relatorio(), faixa)
    checar("batida idêntica F 1", exato["batidas"]["f"], 1.0)
    checar("downbeat idêntico F 1", exato["downbeats"]["f"], 1.0)
    checar("tatum derivado idêntico F 1", exato["tatum"]["f"], 1.0)
    checar("precisão observada 1", exato["calibracao"]["precisao_observada"], 1.0)
    checar("confiável pela margem", exato["grade"]["confiavel"], True)

    deslocado = avaliar_grade(relatorio(desloc=0.2), faixa)
    checar("deslocado 200 ms zera batida", deslocado["batidas"]["f"], 0.0)
    checar("deslocado 200 ms zera downbeat", deslocado["downbeats"]["f"], 0.0)
    meio_tatum = avaliar_grade(relatorio(desloc=0.125), faixa)
    checar("deslocado meio tatum zera tatum", meio_tatum["tatum"]["f"], 0.0)

    fase_errada = avaliar_grade(relatorio(fase=1), faixa)
    checar("batida certa preserva batida F 1", fase_errada["batidas"]["f"], 1.0)
    checar("fase errada zera downbeat", fase_errada["downbeats"]["f"], 0.0)

    alinhada = avaliar_grade(relatorio(), faixa, deslocamento_s=0.2)
    checar("deslocamento da referência em 200 ms zera batida", alinhada["batidas"]["f"], 0.0)
    checar("alinhamento fica registrado", alinhada["alinhamento_s"], 0.2)

    sem_grade = avaliar_grade(relatorio(conf=0.0), faixa)
    checar("confiança zero não vira acerto mágico", sem_grade["grade"]["confianca"], 0.0)

    # O resumo de calibração: com confiança 1,0 e acerto total, ECE 0 e Brier 0.
    resumo = resumir([("sint", avaliar_grade(relatorio(conf=1.0), faixa))])
    checar("calibração ECE", round(resumo["calibracao"]["ece"], 6), 0.0)
    checar("calibração Brier", round(resumo["calibracao"]["brier"], 6), 0.0)
    checar("tatum 1/2 de referência tem 31 pontos", len(derivar_tatum(batidas)), 31)
    checar(
        "downbeats da grade",
        len(downbeats_da_grade(relatorio()["grade_ritmica"])),
        4,
    )

    if falhas:
        print(f"autoteste falhou: {falhas}/{checagens}", file=sys.stderr)
        return 1
    print(f"autoteste ok: {checagens} checagens")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--golden",
        default=str(
            DIR_TOOLS / "fixtures" / "harmonix" / "grade_golden.json"
        ),
    )
    parser.add_argument("--relatorios", help="diretório de relatórios JSON do mir")
    parser.add_argument("--faixa", help="id de uma faixa do golden")
    parser.add_argument("--relatorio", help="relatório JSON de uma faixa")
    parser.add_argument(
        "--alinhamento",
        help="JSON de deslocamento de fase do download (default: fixture de croma)",
    )
    parser.add_argument(
        "--sem-alinhamento",
        action="store_true",
        help="mede contra a anotação crua, sem corrigir o offset do download",
    )
    parser.add_argument("--json", action="store_true", help="saída JSON")
    parser.add_argument(
        "--diagnostico-residual",
        action="store_true",
        help="mede a sensibilidade a uma defasagem residual de ±0,25 s por faixa (não muda o alinhamento principal)",
    )
    parser.add_argument("--autoteste", action="store_true")
    args = parser.parse_args(argv)
    if args.autoteste:
        return autoteste()
    try:
        golden = carregar_golden(Path(args.golden))
        mapa_alinhamento: dict[str, float] = {}
        meta_alinhamento: dict = {}
        if not args.sem_alinhamento:
            caminho_alinhamento = Path(
                args.alinhamento
                or (DIR_TOOLS / "fixtures" / "harmonix" / "grade_alinhamento_croma.json")
            )
            if caminho_alinhamento.is_file():
                mapa_alinhamento, meta_alinhamento = carregar_alinhamento(
                    caminho_alinhamento
                )
        if args.relatorios:
            avaliados, puladas = avaliar_lote(
                golden,
                Path(args.relatorios),
                imprimir=not args.json,
                deslocamentos=mapa_alinhamento,
            )
            if not avaliados:
                print(
                    "ERRO: nenhum relatório avaliado — sem grade não há número",
                    file=sys.stderr,
                )
                return 2
            resumo = resumir(avaliados)
            residual = (
                diagnostico_residual(golden, Path(args.relatorios), mapa_alinhamento)
                if args.diagnostico_residual
                else None
            )
            if args.json:
                saida = {
                    "resumo": resumo,
                    "alinhamento": meta_alinhamento,
                    "faixas": {f: r for f, r in avaliados},
                    "puladas": puladas,
                }
                if residual is not None:
                    saida["diagnostico_residual"] = residual
                print(json.dumps(saida, ensure_ascii=False, indent=1))
            else:
                imprimir_resumo(resumo)
                if residual is not None:
                    print(
                        f"diagnóstico residual (±{residual['raio_s']:.2f} s): "
                        f"batida F {residual['batida_f']:.3f} em {residual['faixas']} faixa(s) "
                        "— sensibilidade ao erro de fase do alinhamento, não é a métrica principal"
                    )
            return 0
        if args.faixa and args.relatorio:
            r = avaliar_faixa(
                golden,
                args.faixa,
                Path(args.relatorio),
                mapa_alinhamento.get(args.faixa, 0.0),
            )
            if args.json:
                print(json.dumps({args.faixa: r}, ensure_ascii=False, indent=1))
            else:
                imprimir_faixa(args.faixa, r)
            return 0
        print(
            "ERRO: use --relatorios DIR ou --faixa ID --relatorio ARQ (ou --autoteste)",
            file=sys.stderr,
        )
        return 2
    except (FileNotFoundError, KeyError, ValueError, json.JSONDecodeError) as erro:
        print(f"ERRO: {erro}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
