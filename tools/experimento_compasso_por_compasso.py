#!/usr/bin/env python3
"""Experimento (fora do motor): bumbo e caixa NO COMPASSO como desempate entre o cartão e a grade.

O desenho, as decisões do dono e o critério de aceite estão em
`docs/insights/2026-12-19-compasso-por-compasso-desenho.md` (fixados ANTES de rodar). Resumo:

- só lê relatórios `mir --json`; `mir_engine` não é tocado;
- cada faixa em desacordo tem duas hipóteses: a do cartão (`compasso.compasso_s`, família do cartão) e a da
  grade (`periodo_mediano_s × batidas_por_compasso`, família da grade); os ataques de bumbo e caixa
  (`percussao`) decidem qual delas explicam melhor a posição, em fração do compasso, em janelas de 8 compassos;
- o encaixe (o "e" binário contra a tercina) é medido só nos ataques EXTRAS (fora de 0 e 1/2, posições que as
  duas grades têm); o acento é bônus que soma e nunca pune; tudo é calibrado contra uma nula de períodos errados;
- há ABSTENÇÃO (poucas janelas com evidência, janelas divididas, margem), e abstenção vale o cartão;
- etapa 0: antes de usar os leitores, os modelos de posição e o detector do motor são validados nos compassos
  reais do Harmonix; se reprovar, o experimento para.

Uso:
    python3 tools/experimento_compasso_por_compasso.py --etapa0 --harmonix-golden G --harmonix-relatorios R \\
        --harmonix-alinhamento A
    python3 tools/experimento_compasso_por_compasso.py --relatorios DIR [--relatorios DIR2] --indice I.json \\
        --respostas gabarito.tsv --harmonix-golden G --harmonix-relatorios R
    python3 tools/experimento_compasso_por_compasso.py --autoteste
"""

from __future__ import annotations

import argparse
import bisect
import json
import math
import random
import statistics as st
import sys
import unicodedata
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cruzar_gabarito_compasso as cgc  # noqa: E402
import experimento_subdivisao_compasso as esc  # noqa: E402
import medir_repertorio_compasso as mrc  # noqa: E402

# ---- constantes fixadas no desenho (mudam só por versão nova dele) ----
TOL_S = 0.035
JANELA_COMPASSOS = 8
MAX_JANELAS = 16
MIN_EXTRAS = 6
MIN_JANELAS = 3
N_FASES = 10
N_NULA = 24
SD_MIN = 0.02
FRACAO_DIVIDIDA = 1 / 3
COBERTURA_MINIMA = 0.5
Z_MIN_ETAPA0 = 3.0
MIN_FAIXAS_ETAPA0 = 10
MIN_ATAQUES_ETAPA0 = 30
SEMENTE = 20261219
BOOTSTRAP = 5000

# grade de encaixe: múltiplos de 1/G (binário: 1/16, inclui 1/8; ternário: 1/12, inclui 1/6)
GRADE = {"binario": 16, "ternario": 12}
# posições admitidas da caixa (do dono + variantes aprovadas por ele)
PADRAO_CAIXA = {"binario": [0.5, 0.25, 0.75], "ternario": [0.0, 1 / 3, 2 / 3, 0.5]}
COMPASSO_GOLDEN = {"4|4": "binario", "2|4": "binario", "6|8": "ternario", "6|4": "ternario", "3|4": "ternario"}

# chaves das mutações do autoteste (o código de produção as lê; o autoteste as vira)
CORRIGIR_ACASO = True
BONUS_PUNE = False


class Erro(Exception):
    pass


LIVRO = Path(__file__).resolve().parent.parent / "docs/insights/2026-12-19-compasso-livro-de-sondagens.md"


def desvio_registrado(desvio: str | None, livro: Path = LIVRO) -> bool:
    """O desvio só vale se o dono o autorizou E ele está escrito no livro de sondagens (ADR-0059, ponto 8)."""
    if not desvio:
        return False
    try:
        return f"**{desvio} ·" in livro.read_text(encoding="utf-8")
    except OSError:
        return False


def pode_continuar(estado_etapa0: str, desvio: str | None, livro: Path = LIVRO) -> bool:
    """Etapa 0 passa: segue. Reprova ou inconclusiva: PARA, salvo desvio registrado no livro."""
    return estado_etapa0 == "passa" or desvio_registrado(desvio, livro)


def _fatores_da_nula() -> list[float]:
    """Fatores de período errados e fixos (log-uniforme em 0,70–1,43, longe de razões racionais simples)."""
    rng = random.Random(SEMENTE)
    proibidas = (0.5, 2 / 3, 0.75, 1.0, 4 / 3, 1.5, 2.0)
    out: list[float] = []
    while len(out) < N_NULA:
        u = math.exp(rng.uniform(math.log(0.70), math.log(1.43)))
        if all(abs(math.log(u / r)) > 0.04 for r in proibidas):
            out.append(u)
    return out


NULA = _fatores_da_nula()


# ---------------------------------------------------------------- estatística da janela


def ajuste(bumbos: list[float], caixas: list[float], T: float, familia: str, tol_s: float | None = None):
    """Melhor `A = encaixe + bônus` sobre as fases candidatas; None se nenhuma fase tem evidência suficiente."""
    tol_s = TOL_S if tol_s is None else tol_s
    todos = bumbos + caixas
    if not bumbos or not todos or T <= 0:
        return None
    tol_f = tol_s / T
    G = GRADE[familia]
    padrao = PADRAO_CAIXA[familia]
    acaso_grade = (G - 2) * 2 * tol_f / max(1e-9, 1 - 4 * tol_f) if CORRIGIR_ACASO else 0.0
    acaso_padrao = len(padrao) * 2 * tol_f
    passo = max(1, len(bumbos) // N_FASES)
    melhor = None
    for fase in bumbos[::passo][:N_FASES]:
        ext = hit = 0
        for t in todos:
            p = ((t - fase) / T) % 1.0
            if min(p, 1.0 - p) <= tol_f or abs(p - 0.5) <= tol_f:
                continue
            ext += 1
            x = p * G
            if abs(x - round(x)) / G <= tol_f:
                hit += 1
        if ext < MIN_EXTRAS:
            continue
        enc = hit / ext - acaso_grade
        b = 0.0
        if caixas:
            dentro = 0
            compassos_com = set()
            for t in caixas:
                p = ((t - fase) / T) % 1.0
                if any(min(abs(p - c), 1.0 - abs(p - c)) <= tol_f for c in padrao):
                    dentro += 1
                    compassos_com.add(math.floor((t - fase) / T))
            if BONUS_PUNE:  # mutação do autoteste: pune o que está fora do padrão
                frac = dentro / len(caixas)
                b = frac - (1 - frac)
            else:
                # bônus por COMPASSO com pelo menos uma caixa no padrão: caixa fora do padrão (virada, fantasma,
                # deslocamento proposital) não entra na conta, então não pode baixar nada
                n_comp = max(1, math.ceil((max(todos) - min(todos)) / T))
                por_compasso = len(caixas) / n_comp
                acaso = min(1.0, acaso_padrao * por_compasso)
                b = max(0.0, len(compassos_com) / n_comp - acaso)
        a = enc + b
        if melhor is None or a > melhor[0]:
            melhor = (a, ext)
    return melhor


def z_da_hipotese(bumbos: list[float], caixas: list[float], T: float, familia: str):
    """z do ajuste contra a nula de períodos errados; None se não há evidência."""
    a0 = ajuste(bumbos, caixas, T, familia)
    if a0 is None:
        return None
    vals = []
    for u in NULA:
        a = ajuste(bumbos, caixas, T * u, familia)
        if a is not None:
            vals.append(a[0])
    if len(vals) < 8:
        return None
    mu = sum(vals) / len(vals)
    sd = max(st.pstdev(vals), SD_MIN)
    return (a0[0] - mu) / sd, a0[1]


def janelas_da_faixa(bumbos, caixas, Tc, Tg, fam_c, fam_g):
    """Para cada janela de 8 compassos (do cartão): (z do cartão, z da grade), cada um None se sem evidência."""
    todos = sorted(bumbos + caixas)
    if not todos or Tc <= 0 or Tg <= 0:
        return []
    W = JANELA_COMPASSOS * Tc
    ini = todos[0]
    n = int((todos[-1] - ini) // W)
    ks = list(range(n))
    if len(ks) > MAX_JANELAS:
        ks = [ks[int(i * len(ks) / MAX_JANELAS)] for i in range(MAX_JANELAS)]
    out = []
    for k in ks:
        a, b = ini + k * W, ini + (k + 1) * W
        bm = [t for t in bumbos if a <= t < b]
        cx = [t for t in caixas if a <= t < b]
        out.append((z_da_hipotese(bm, cx, Tc, fam_c), z_da_hipotese(bm, cx, Tg, fam_g)))
    return out


def resumo_da_faixa(janelas) -> dict:
    """Independe da margem `m`: quantas janelas com evidência, a mediana de Δ e se as janelas se dividem."""
    ev = [(zc[0], zg[0]) for zc, zg in janelas if zc is not None and zg is not None]
    if len(ev) < MIN_JANELAS:
        return {"estado": "poucas janelas", "n": len(ev), "dm": None}
    d = [g - c for c, g in ev]
    dm = st.median(d)
    contra = sum(1 for x in d if (x > 0) != (dm > 0)) / len(d)
    if contra > FRACAO_DIVIDIDA:
        return {"estado": "mista", "n": len(ev), "dm": dm}
    return {"estado": "ok", "n": len(ev), "dm": dm}


def prever(x: dict, m: float) -> tuple[str, str]:
    """(família prevista, destino): destino 'decide' ou o motivo da abstenção. Abstenção = cartão."""
    r = x["resumo"]
    if r["estado"] != "ok":
        return x["cartao"], r["estado"]
    dm = r["dm"]
    if abs(dm) <= m:
        return x["cartao"], "margem"
    return (x["grade"] if dm > m else x["cartao"]), "decide"


def aprender_m(treino: list[dict]) -> float:
    """Margem de maior acerto no treino; empate: a MAIOR (mais conservadora). Só m >= 0."""
    dms = sorted({abs(x["resumo"]["dm"]) for x in treino if x["resumo"]["estado"] == "ok"})
    candidatos = [0.0] + [(a + b) / 2 for a, b in zip(dms, dms[1:])] + ([dms[-1] + 1.0] if dms else [1.0])
    melhor, acc_melhor = 0.0, -1.0
    for m in candidatos:
        acc = sum(prever(x, m)[0] == x["fam"] for x in treino) / max(1, len(treino))
        if acc > acc_melhor + 1e-12 or (abs(acc - acc_melhor) <= 1e-12 and m > melhor):
            melhor, acc_melhor = m, acc
    return melhor


def validacao_cruzada(faixas: list[dict]) -> dict[str, tuple[str, str]]:
    pred: dict[str, tuple[str, str]] = {}
    for g in sorted({x["grupo"] for x in faixas}):
        m = aprender_m([x for x in faixas if x["grupo"] != g])
        for x in faixas:
            if x["grupo"] == g:
                pred[x["faixa"]] = prever(x, m)
    return pred


# ---------------------------------------------------------------- dados


def _trabalho(args):
    bumbos, caixas, Tc, Tg, fam_c, fam_g = args
    return janelas_da_faixa(bumbos, caixas, Tc, Tg, fam_c, fam_g)


def _entrada_da_faixa(nome: str, grupo: str, familia: str, rel: dict) -> dict | None:
    pc = rel.get("percussao") or {}
    comp = rel.get("compasso") or {}
    gr = rel.get("grade_ritmica") or {}
    Tc = comp.get("compasso_s")
    per, bpc = gr.get("periodo_mediano_s"), gr.get("batidas_por_compasso")
    if not (Tc and per and bpc):
        return None
    return {
        "faixa": nome, "grupo": grupo, "fam": familia,
        "cartao": mrc.familia_do_cartao(rel), "grade": mrc.familia_da_grade(rel),
        "bumbos": sorted(pc.get("bumbos_s") or []), "caixas": sorted(pc.get("caixas_s") or []),
        "Tc": float(Tc), "Tg": float(per) * int(bpc),
    }


def calcular_janelas(entradas: list[dict], trabalhadores: int) -> None:
    alvos = [x for x in entradas if "?" not in (x["cartao"], x["grade"]) and x["cartao"] != x["grade"]]
    tarefas = [(x["bumbos"], x["caixas"], x["Tc"], x["Tg"], x["cartao"], x["grade"]) for x in alvos]
    if trabalhadores > 1 and len(tarefas) > 1:
        with ProcessPoolExecutor(trabalhadores) as ex:
            resultados = list(ex.map(_trabalho, tarefas))
    else:
        resultados = [_trabalho(t) for t in tarefas]
    for x, r in zip(alvos, resultados):
        x["janelas"] = r
        x["resumo"] = resumo_da_faixa(r)


def faixas_do_gabarito(pastas, indices, respostas) -> list[dict]:
    faixas = cgc.carregar_faixas(pastas, indices)
    gab = cgc.ler_respostas(respostas, faixas)
    arquivos = esc.mapa_de_relatorios(pastas)
    por = {f["caminho"]: f for f in faixas}
    out = []
    for caminho, r in gab.items():
        f = por[caminho]
        arq = next((arquivos[i] for i in f["ids"] if i in arquivos), None)
        if arq is None:
            raise Erro(f"sem relatório para {f['faixa']}")
        x = _entrada_da_faixa(f["faixa"], esc.grupo_de(caminho), r["familia"], json.loads(arq.read_text(encoding="utf-8")))
        if x:
            out.append(x)
    return out


def faixas_do_harmonix(golden: Path, pasta: Path) -> list[dict]:
    try:
        dados = json.loads(golden.read_text(encoding="utf-8"))["faixas"]
    except (OSError, ValueError, KeyError) as e:
        raise Erro(f"golden ilegível: {golden}: {e}") from None
    out = []
    for fid, info in sorted(dados.items()):
        fam = COMPASSO_GOLDEN.get(str(info.get("compasso")))
        arq = pasta / f"{fid}.json"
        if fam is None or not arq.exists():
            continue
        try:
            rel = json.loads(arq.read_text(encoding="utf-8"))
        except ValueError:
            continue
        x = _entrada_da_faixa(fid, fid, fam, rel) if "compasso" in rel else None
        if x:
            out.append(x)
    return out


# ---------------------------------------------------------------- etapa 0 (modelos e detector, sem os leitores)

NULA_ETAPA0 = [i / 24 for i in range(1, 24) if all(abs(i / 24 - q) > 0.04 for q in (0, 0.25, 0.5, 0.75, 1.0))]


def _fracao_nas_posicoes(pares: list[tuple[float, float]], posicoes: list[float], deslocamento: float = 0.0) -> float | None:
    """`pares` = (fase 0–1 dentro do compasso, duração do compasso em s). Fração a TOL_S de alguma posição."""
    if not pares:
        return None
    n = 0
    for p, L in pares:
        for c in posicoes:
            d = abs(((p - (c + deslocamento)) + 0.5) % 1.0 - 0.5)
            if d * L <= TOL_S:
                n += 1
                break
    return n / len(pares)


def z_de_posicoes(pares: list[tuple[float, float]], posicoes: list[float]) -> float | None:
    f = _fracao_nas_posicoes(pares, posicoes)
    if f is None:
        return None
    nulos = [_fracao_nas_posicoes(pares, posicoes, u) for u in NULA_ETAPA0]
    nulos = [v for v in nulos if v is not None]
    if len(nulos) < 8:
        return None
    return (f - sum(nulos) / len(nulos)) / max(st.pstdev(nulos), 0.01)


def fases_nos_compassos_reais(tempos: list[float], inicios: list[float]) -> list[tuple[float, float]]:
    """Fase de cada ataque dentro do compasso REAL (golden); descarta compasso de duração anômala."""
    if len(inicios) < 3:
        return []
    mediana = st.median(b - a for a, b in zip(inicios, inicios[1:]))
    out = []
    for t in tempos:
        k = bisect.bisect_right(inicios, t) - 1
        if 0 <= k < len(inicios) - 1:
            L = inicios[k + 1] - inicios[k]
            if 0.5 * mediana <= L <= 1.5 * mediana:
                out.append(((t - inicios[k]) / L, L))
    return out


def etapa0(golden: Path, alinhamento: Path | None, pasta: Path) -> dict:
    try:
        dados = json.loads(golden.read_text(encoding="utf-8"))["faixas"]
    except (OSError, ValueError, KeyError) as e:
        raise Erro(f"golden ilegível: {golden}: {e}") from None
    desl = {}
    if alinhamento:
        try:
            desl = {k: v.get("deslocamento_s", 0.0) for k, v in json.loads(alinhamento.read_text(encoding="utf-8"))["faixas"].items()}
        except (OSError, ValueError, KeyError) as e:
            raise Erro(f"alinhamento ilegível: {alinhamento}: {e}") from None
    por_faixa = []
    for fid, info in sorted(dados.items()):
        arq = pasta / f"{fid}.json"
        comp = str(info.get("compasso"))
        if comp not in COMPASSO_GOLDEN or not arq.exists():
            continue
        try:
            rel = json.loads(arq.read_text(encoding="utf-8"))
        except ValueError:
            continue
        pc = rel.get("percussao") or {}
        off = float(desl.get(fid, 0.0))
        inicios = [float(t) + off for t, pos in info.get("beats", []) if int(pos) == 1]
        bumbos, caixas = sorted(pc.get("bumbos_s") or []), sorted(pc.get("caixas_s") or [])
        pb = fases_nos_compassos_reais(bumbos, inicios)
        pcx = fases_nos_compassos_reais(caixas, inicios)
        if comp in ("4|4", "2|4"):
            pos_caixa = PADRAO_CAIXA["binario"]
        elif comp == "6|8":
            pos_caixa = [0.5]
        else:  # 3|4 e 6|4: só reportado
            pos_caixa = PADRAO_CAIXA["ternario"]
        por_faixa.append({
            "faixa": fid, "compasso": comp, "n_bumbos": len(pb), "n_caixas": len(pcx),
            "z_bumbo": z_de_posicoes(pb, [0.0]) if len(pb) >= MIN_ATAQUES_ETAPA0 else None,
            "z_caixa": z_de_posicoes(pcx, pos_caixa) if len(pcx) >= MIN_ATAQUES_ETAPA0 else None,
        })
    q44 = [x for x in por_faixa if x["compasso"] == "4|4" and x["z_bumbo"] is not None and x["z_caixa"] is not None]
    r = {"faixas": por_faixa, "n_44": len(q44)}
    if len(q44) < MIN_FAIXAS_ETAPA0:
        r.update(estado="inconclusiva", motivo=f"só {len(q44)} faixas 4|4 com ataques suficientes (mínimo {MIN_FAIXAS_ETAPA0})")
        return r
    zb, zc = st.median(x["z_bumbo"] for x in q44), st.median(x["z_caixa"] for x in q44)
    r.update(z_bumbo=zb, z_caixa=zc)
    if zb >= Z_MIN_ETAPA0 and zc >= Z_MIN_ETAPA0:
        r["estado"] = "passa"
    else:
        r["estado"] = "reprova"
        r["motivo"] = f"mediana de z: bumbo {zb:.2f}, caixa {zc:.2f} (mínimo {Z_MIN_ETAPA0})"
    return r


def imprimir_etapa0(r: dict) -> None:
    print(f"ETAPA 0 (modelos de posição e detector nos compassos reais do Harmonix): {r['estado'].upper()}")
    print(f"  faixas 4|4 usadas: {r['n_44']}")
    if "z_bumbo" in r:
        print(f"  mediana do z do bumbo em 0: {r['z_bumbo']:.2f} · da caixa nas posições do 4/4: {r['z_caixa']:.2f} (limite {Z_MIN_ETAPA0})")
    if r.get("motivo"):
        print(f"  motivo: {r['motivo']}")
    for x in r["faixas"]:
        zb = "—" if x["z_bumbo"] is None else f"{x['z_bumbo']:.1f}"
        zc = "—" if x["z_caixa"] is None else f"{x['z_caixa']:.1f}"
        print(f"    {x['faixa']:28s} {x['compasso']}  bumbos {x['n_bumbos']:4d} z {zb:>6s} | caixas {x['n_caixas']:4d} z {zc:>6s}")


# ---------------------------------------------------------------- etapas 1 e 2 e veredito


def comparar(alvos: list[dict], pred: dict[str, tuple[str, str]]) -> dict:
    a_f = [int(pred[x["faixa"]][0] == x["fam"]) for x in alvos]
    a_c = [int(x["cartao"] == x["fam"]) for x in alvos]
    ganhos = [x["faixa"] for x, a, c in zip(alvos, a_f, a_c) if a and not c]
    perdas = [x["faixa"] for x, a, c in zip(alvos, a_f, a_c) if c and not a]
    decidiu = sum(1 for x in alvos if pred[x["faixa"]][1] == "decide")
    motivos: dict[str, int] = {}
    for x in alvos:
        d = pred[x["faixa"]][1]
        motivos[d] = motivos.get(d, 0) + 1
    ic = esc.ic_diferenca(a_f, a_c) if alvos else (0.0, 0.0)
    return {"n": len(alvos), "acerto": sum(a_f), "cartao": sum(a_c), "ganhos": ganhos, "perdas": perdas,
            "cobertura": decidiu / len(alvos) if alvos else 0.0, "motivos": motivos, "ic": ic,
            "sempre_binario": sum(1 for x in alvos if x["fam"] == "binario")}


def executar(faixas: list[dict], harmonix: list[dict], rush_ok: bool) -> dict:
    alvos = [x for x in faixas if "resumo" in x]
    pred = validacao_cruzada(alvos)
    m_final = aprender_m(alvos)
    r1 = comparar(alvos, pred)
    alvos_h = [x for x in harmonix if "resumo" in x]
    pred_h = {x["faixa"]: prever(x, m_final) for x in alvos_h}
    r2 = comparar(alvos_h, pred_h) if alvos_h else None
    quatro = ("Desde os confins", "Em Fervente Oração (Acústico", "Colossenses 1", "Ele Vem (Ao")
    listadas = []
    for x in alvos:
        if any(unicodedata.normalize("NFC", x["faixa"]).startswith(unicodedata.normalize("NFC", q)) for q in quatro):
            listadas.append((x["faixa"], x["fam"], x["cartao"], pred[x["faixa"]], x["resumo"]))
    criterios = {
        "ii acerto > cartão e > sempre binário, IC>0": r1["acerto"] > r1["cartao"] and r1["acerto"] > r1["sempre_binario"] and r1["ic"][0] > 0,
        "iii perdas = 0 no desacordo": not r1["perdas"],
        "iv perdas = 0 no Harmonix": r2 is None or not r2["perdas"],
        "v cobertura >= metade": r1["cobertura"] >= COBERTURA_MINIMA,
        "vi faixa Rush sintética não decidida": rush_ok,
    }
    return {"n": len(alvos), "m": m_final, "r1": r1, "r2": r2, "criterios": criterios, "quatro": listadas,
            "aceita": all(criterios.values())}


def imprimir(r: dict, e0: dict | None) -> None:
    r1, r2 = r["r1"], r["r2"]
    print(f"\nETAPA 1: {r['n']} faixas em desacordo com gabarito; margem aprendida (ajuste final) m = {r['m']:.2f}")
    print(f"  validação cruzada por artista: {r1['acerto']}/{r1['n']} contra o cartão {r1['cartao']}/{r1['n']} "
          f"e 'sempre binário' {r1['sempre_binario']}/{r1['n']}")
    print(f"  ganhos {len(r1['ganhos'])} · perdas {len(r1['perdas'])} · IC95% da diferença {r1['ic'][0]:+.2f} a {r1['ic'][1]:+.2f}")
    print(f"  cobertura (decidiu, sem abstenção): {100 * r1['cobertura']:.0f}% · destinos: {r1['motivos']}")
    if r1["perdas"]:
        print("  perdas:", "; ".join(r1["perdas"][:8]) + (" …" if len(r1["perdas"]) > 8 else ""))
    if r1["ganhos"]:
        print("  ganhos:", "; ".join(r1["ganhos"][:8]) + (" …" if len(r1["ganhos"]) > 8 else ""))
    print("  as quatro ternárias que o cartão lê certo e a grade como binário (listadas, sem exigir que passem):")
    for nome, fam, cart, (fp, destino), res in r["quatro"]:
        print(f"    {nome[:44]:44s} verdade {fam}, cartão {cart} -> previsto {fp} ({destino}; janelas com evidência {res['n']}, Δ {res['dm'] if res['dm'] is None else round(res['dm'], 2)})")
    if r2:
        print(f"ETAPA 2 (holdout Harmonix, só o desacordo): {r2['acerto']}/{r2['n']} contra o cartão {r2['cartao']}/{r2['n']}"
              f" · ganhos {len(r2['ganhos'])} perdas {len(r2['perdas'])} · cobertura {100 * r2['cobertura']:.0f}%")
    print("\nCRITÉRIOS DE ACEITE (desenho, seção 6):")
    print(f"  i   etapa 0: {e0['estado'] if e0 else 'não rodada'}")
    for k, v in r["criterios"].items():
        print(f"  {k}: {'sim' if v else 'NÃO'}")
    print(f"VEREDITO: {'CANDIDATA a proposta de motor (ainda exige A/B no golden e decisão do dono)' if r['aceita'] and e0 and e0['estado'] == 'passa' else 'não aceita'}")


# ---------------------------------------------------------------- sintéticos e autoteste


def _bateria(tipo: str, n_compassos: int = 48, T: float = 2.4, jitter: float = 0.006, extras: bool = True, seed: int = 1):
    """Bumbo e caixa sintéticos. tipo: 'binario' (4/4: bumbo 0, caixa 1/2, extras no 'e'), 'ternario' (6/8: bumbo 0,
    caixa 1/2, extras nas tercinas), 'tres' (3/4: bumbo 0, caixa 0, 1/3, 2/3), 'sete' (7/8: posições k/7)."""
    rng = random.Random(seed)
    bumbos: list[float] = []
    caixas: list[float] = []

    def j() -> float:
        return rng.gauss(0, jitter)

    for c in range(n_compassos):
        base = c * T
        if tipo == "sete":
            for k in (0, 2, 4):
                bumbos.append(base + T * k / 7 + j())
            for k in (1, 3, 5, 6):
                caixas.append(base + T * k / 7 + j())
            continue
        bumbos.append(base + j())
        if tipo == "tres":
            for q in (0.0, 1 / 3, 2 / 3):
                caixas.append(base + T * q + j())
        else:
            caixas.append(base + T * 0.5 + j())
        if extras:
            if tipo == "binario":
                bumbos.append(base + T * 1 / 8 + j())
                bumbos.append(base + T * 5 / 8 + j())
                caixas.append(base + T * 3 / 8 + j())
            elif tipo == "ternario":
                bumbos.append(base + T / 6 + j())
                bumbos.append(base + T * 2 / 3 + j())
                caixas.append(base + T / 3 + j())
    return sorted(bumbos), sorted(caixas)


def _faixa_sintetica(nome, fam, cart, grade, bumbos, caixas, T=2.4, grupo=None) -> dict:
    x = {"faixa": nome, "grupo": grupo or nome, "fam": fam, "cartao": cart, "grade": grade, "bumbos": bumbos,
         "caixas": caixas, "Tc": T, "Tg": T}
    x["janelas"] = janelas_da_faixa(bumbos, caixas, T, T, cart, grade)
    x["resumo"] = resumo_da_faixa(x["janelas"])
    return x


def _base_acento(seed: int = 13):
    """4/4 em que as caixas só estão em 1/2 (padrão) e os 'extras' vêm dos bumbos; mais um lote de caixas fora do
    padrão (no 'e', 3/8). Serve para provar que caixa fora do padrão não baixa o ajuste."""
    rng = random.Random(seed)
    T = 2.4
    bumbos, caixas, ruido = [], [], []
    for c in range(48):
        base = c * T
        bumbos += [base + rng.gauss(0, 0.006), base + T / 8 + rng.gauss(0, 0.006), base + T * 5 / 8 + rng.gauss(0, 0.006)]
        caixas.append(base + T / 2 + rng.gauss(0, 0.006))
        if c % 6 != 5:
            ruido.append(base + T * 3 / 8 + rng.gauss(0, 0.006))
    return sorted(bumbos), sorted(caixas), sorted(caixas + ruido)


def teste_rush() -> bool:
    """Critério (vi): 7/8 e compasso que muda no meio não podem ser DECIDIDOS (tem de haver abstenção)."""
    b7, c7 = _bateria("sete", seed=3)
    x7 = _faixa_sintetica("rush7", "binario", "binario", "ternario", b7, c7)
    misto_b = _bateria("binario", n_compassos=24, seed=4)
    misto_t = _bateria("ternario", n_compassos=24, seed=5)
    desloc = 24 * 2.4
    bb = misto_b[0] + [t + desloc for t in misto_t[0]]
    cc = misto_b[1] + [t + desloc for t in misto_t[1]]
    xm = _faixa_sintetica("rushmisto", "binario", "binario", "ternario", bb, cc)
    return prever(x7, 0.5)[1] != "decide" and prever(xm, 0.5)[1] != "decide"


def autoteste() -> int:
    global CORRIGIR_ACASO, BONUS_PUNE, TOL_S, GRADE
    erros: list[str] = []
    # 1. a hipótese certa vence a errada, nos dois sentidos, com extras
    for tipo, cart, grade in (("binario", "binario", "ternario"), ("ternario", "binario", "ternario")):
        b, c = _bateria(tipo, seed=11)
        x = _faixa_sintetica(tipo, tipo, cart, grade, b, c)
        r = x["resumo"]
        if r["estado"] != "ok":
            erros.append(f"{tipo}: estado {r['estado']} (janelas com evidência {r['n']})")
            continue
        esperado_grade = tipo == "ternario"
        if (r["dm"] > 0) != esperado_grade or abs(r["dm"]) < 8:
            erros.append(f"{tipo}: Δ {r['dm']:.2f} favorece o lado errado ou é fraco demais (< 8)")
    # 2. sem ataques extras não há evidência: abstenção, nunca palpite
    b, c = _bateria("binario", extras=False, seed=12)
    x = _faixa_sintetica("semextras", "binario", "binario", "ternario", b, c)
    if prever(x, 0.5)[1] != "poucas janelas":
        erros.append(f"bateria só com bumbo no 1 e caixa no 3 deveria abster por falta de evidência: {prever(x, 0.5)}")
    # 3. a faixa Rush sintética (7/8 e métrica que muda) não é decidida
    if not teste_rush():
        erros.append("a faixa Rush sintética (7/8 ou métrica que muda) foi decidida")
    # 4. acento nunca pune: ataques de caixa fora do padrão não podem baixar o ajuste
    b, c, c_ruido = _base_acento()
    base = ajuste(b, c, 2.4, "binario")
    com = ajuste(b, c_ruido, 2.4, "binario")
    if base is None or com is None:
        erros.append("ajuste sintético sem resultado")
    elif com[0] < base[0] - 0.12:
        erros.append(f"caixa fora do padrão baixou o ajuste ({base[0]:.2f} -> {com[0]:.2f}): o acento não pode punir")
    # 5. encaixe sem acaso: ataques aleatórios têm de ficar perto de zero nas duas grades
    rng = random.Random(21)
    aleat = sorted(rng.uniform(0, 2.4 * 48) for _ in range(2000))
    aa = [ajuste(aleat[::2], aleat[1::2], 2.4, f) for f in ("binario", "ternario")]
    if any(a is None or abs(a[0]) > 0.12 for a in aa):
        erros.append(f"aleatório devia dar ajuste ~0 nas duas grades: {aa}")
    # 6. etapa 0: posições conhecidas dão z alto; embaralhadas, não
    pares = [(0.0, 2.4)] * 40 + [(0.5, 2.4)] * 40 + [(0.13, 2.4)] * 10
    z_bom = z_de_posicoes(pares, [0.0, 0.5])
    if z_bom is None or z_bom < Z_MIN_ETAPA0:
        erros.append(f"etapa 0: z de posições certas {z_bom}")
    # 7. validação cruzada sem otimismo (rótulo e Δ aleatórios por artista)
    acs = []
    for semente in range(8):
        rg = random.Random(semente)
        dados = [{"faixa": f"r{i}", "grupo": f"g{i}", "fam": rg.choice(["binario", "ternario"]),
                  "cartao": "binario", "grade": "ternario",
                  "resumo": {"estado": "ok", "n": 8, "dm": rg.uniform(-3, 3)}} for i in range(40)]
        pr = validacao_cruzada(dados)
        acs.append(sum(pr[x["faixa"]][0] == x["fam"] for x in dados) / 40)
    if sum(acs) / 8 > 0.65:
        erros.append(f"validação cruzada otimista com Δ aleatório: {sum(acs) / 8:.2f}")
    # 8. entradas inválidas
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        g = Path(d) / "g.json"
        g.write_text("{não é json", encoding="utf-8")
        for fn in (lambda: faixas_do_harmonix(g, Path(d)), lambda: etapa0(g, None, Path(d))):
            try:
                fn()
                erros.append("golden ilegível não parou a ferramenta")
            except Erro:
                pass
    # 9. a parada da etapa 0 só cede a desvio REGISTRADO no livro
    import tempfile as _tf
    with _tf.TemporaryDirectory() as d:
        liv = Path(d) / "livro.md"
        liv.write_text("**D1 · 2026-12-19 · autorizado**", encoding="utf-8")
        casos = [("passa", None, True), ("reprova", None, False), ("reprova", "D9", False), ("reprova", "D1", True),
                 ("inconclusiva", "D1", True), ("inconclusiva", None, False)]
        for est, dv, esperado in casos:
            if pode_continuar(est, dv, liv) != esperado:
                erros.append(f"pode_continuar({est!r}, {dv!r}) deveria ser {esperado}")
        if desvio_registrado("D1", Path(d) / "nao-existe.md"):
            erros.append("livro inexistente não pode registrar desvio")
    # ---- mutações: cada uma tem de QUEBRAR pelo menos um dos testes acima
    def sobrevive(nome: str, mutar, desfazer, teste) -> None:
        mutar()
        try:
            if teste():  # o teste devolve 'saudável': sob mutação ele TEM de reprovar
                erros.append(f"a mutação '{nome}' NÃO foi pega pelo autoteste")
        finally:
            desfazer()

    def _ok_direcao() -> bool:
        b, c = _bateria("binario", seed=11)
        r = _faixa_sintetica("m", "binario", "binario", "ternario", b, c)["resumo"]
        b2, c2 = _bateria("ternario", seed=11)
        r2 = _faixa_sintetica("m2", "ternario", "binario", "ternario", b2, c2)["resumo"]
        return r["estado"] == "ok" and r2["estado"] == "ok" and r["dm"] < -8 and r2["dm"] > 8

    def _ok_acaso() -> bool:
        aa2 = [ajuste(aleat[::2], aleat[1::2], 2.4, f) for f in ("binario", "ternario")]
        return all(a is not None and abs(a[0]) <= 0.12 for a in aa2)

    def _ok_acento() -> bool:
        b, c, c_r = _base_acento()
        a0, a1 = ajuste(b, c, 2.4, "binario"), ajuste(b, c_r, 2.4, "binario")
        return a0 is not None and a1 is not None and a1[0] >= a0[0] - 0.12

    def _ok_tol() -> bool:
        return _ok_direcao()

    def _ok_parada() -> bool:
        with _tf.TemporaryDirectory() as d:
            liv = Path(d) / "livro.md"
            liv.write_text("**D1 · x**", encoding="utf-8")
            return not pode_continuar("reprova", None, liv) and not pode_continuar("reprova", "D9", liv)

    _desvio_orig = desvio_registrado
    sobrevive("desvio aceito sem estar no livro", lambda: globals().__setitem__("desvio_registrado", lambda d, l=LIVRO: bool(d)),
              lambda: globals().__setitem__("desvio_registrado", _desvio_orig), _ok_parada)
    orig_grade = dict(GRADE)
    sobrevive("tirar a correção do acaso", lambda: globals().__setitem__("CORRIGIR_ACASO", False),
              lambda: globals().__setitem__("CORRIGIR_ACASO", True), _ok_acaso)
    sobrevive("acento que pune o ataque fora do padrão", lambda: globals().__setitem__("BONUS_PUNE", True),
              lambda: globals().__setitem__("BONUS_PUNE", False), _ok_acento)
    sobrevive("tolerância colapsada (0,5 ms)", lambda: globals().__setitem__("TOL_S", 0.0005),
              lambda: globals().__setitem__("TOL_S", 0.035), _ok_tol)
    sobrevive("grades binária e ternária trocadas", lambda: GRADE.update({"binario": 12, "ternario": 16}),
              lambda: GRADE.update(orig_grade), _ok_direcao)
    if erros:
        print("AUTOTESTE REPROVADO:\n  " + "\n  ".join(erros))
        return 1
    print("autoteste ok: direção dos dois lados, abstenção sem extras, faixa Rush sintética, acento que não pune, "
          "acaso corrigido, etapa 0, validação cruzada sem otimismo, entradas inválidas, a parada da etapa 0 e 5 mutações")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--relatorios", type=Path, action="append", default=[])
    ap.add_argument("--indice", type=Path, action="append", default=[])
    ap.add_argument("--respostas", type=Path, action="append", default=[])
    ap.add_argument("--harmonix-golden", type=Path)
    ap.add_argument("--harmonix-relatorios", type=Path)
    ap.add_argument("--harmonix-alinhamento", type=Path)
    ap.add_argument("--etapa0", action="store_true", help="roda só a etapa 0")
    ap.add_argument("--trabalhadores", type=int, default=6)
    ap.add_argument("--pos-desvio", metavar="ID", help="id de um desvio autorizado pelo dono e registrado no livro de sondagens (ex.: D1)")
    ap.add_argument("--autoteste", action="store_true")
    a = ap.parse_args()
    if a.autoteste:
        return autoteste()
    try:
        if not (a.harmonix_golden and a.harmonix_relatorios):
            ap.error("--harmonix-golden e --harmonix-relatorios (a etapa 0 precisa deles)")
        e0 = etapa0(a.harmonix_golden, a.harmonix_alinhamento, a.harmonix_relatorios)
        imprimir_etapa0(e0)
        if a.etapa0:
            return 0
        if not pode_continuar(e0["estado"], a.pos_desvio):
            motivo = (f" (o desvio {a.pos_desvio!r} não está registrado no livro de sondagens)" if a.pos_desvio else "")
            print(f"\nA etapa 0 não passou: o experimento PARA aqui (desenho, seção 6; ADR-0059, ponto 5){motivo}.")
            return 0
        if e0["estado"] != "passa":
            print(f"\n*** PÓS-DESVIO {a.pos_desvio} (ADR-0059, ponto 8): a etapa 0 {e0['estado'].upper()}; os números abaixo "
                  "NÃO podem ser aceitos como validação e o veredito é 'não aceito' por construção. ***")
        if not (a.relatorios and a.respostas):
            ap.error("--relatorios e --respostas para as etapas 1 e 2")
        faixas = faixas_do_gabarito(a.relatorios, a.indice, a.respostas)
        harm = faixas_do_harmonix(a.harmonix_golden, a.harmonix_relatorios)
        calcular_janelas(faixas, a.trabalhadores)
        calcular_janelas(harm, a.trabalhadores)
        imprimir(executar(faixas, harm, teste_rush()), e0)
    except (Erro, cgc.Erro) as e:
        print(f"erro: {e}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
