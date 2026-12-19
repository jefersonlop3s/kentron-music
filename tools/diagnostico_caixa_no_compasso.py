#!/usr/bin/env python3
"""Diagnóstico (fora do motor, só leitura): por que a etapa 0 do experimento por compasso reprovou na caixa.

Resultados e leitura em `docs/insights/2026-12-19-compasso-caixa-diagnostico.md`. Este script reproduz as
medições; ele NÃO é um gate (não decide nada, não altera `mir_engine`). Precisa de numpy, scipy, soundfile e
ffmpeg (o Python do sistema não os tem: use um venv com os três pacotes).

Subcomandos (todos com --golden, --alinhamento e --relatorios do Harmonix):
  alinhamento   por faixa: deslocamento do bumbo do ÁUDIO (STFT próprio) até as batidas anotadas, e a latência
                dos ataques do MOTOR (moda da distância até a batida anotada mais próxima). Aponta golden
                desalinhado (|deslocamento| fora de [-100, +150] ms).
  cenarios      etapa 0 refeita: original, compensando a latência, excluindo golden desalinhado, e com um
                segundo diretório de relatórios (`--relatorios-b`, por exemplo o motor com o filtro desligado).
  vazamento     por tempo do compasso: taxa de bumbo e de caixa do motor (com e sem filtro) e a razão backbeat.
  repertorio    (não usa golden nem áudio) sobre relatórios `mir --json` de um repertório: visibilidade da caixa
                nos tempos com e sem bumbo, cobertura da regra por compasso nas faixas em desacordo cartão ×
                grade e comparação do Δ real com o de ataques aleatórios (Poisson) de mesma densidade, sem
                olhar nenhum gabarito.
  espectro      por tempo do compasso: log(energia 2-8 kHz / energia do bumbo) no áudio (mix ou stem `drums.wav`).

Uso:
  python3 tools/diagnostico_caixa_no_compasso.py alinhamento --audio DIR_M4A --wav CACHE ...
  python3 tools/diagnostico_caixa_no_compasso.py --autoteste
"""

from __future__ import annotations

import argparse
import json
import statistics as st
import subprocess
import sys
import tempfile
from pathlib import Path

try:
    import numpy as np
    import soundfile as sf
    from scipy.signal import stft
except ImportError as e:  # pragma: no cover
    sys.exit(f"faltam dependências ({e}): use um venv com numpy, scipy e soundfile")

sys.path.insert(0, str(Path(__file__).resolve().parent))
import experimento_compasso_por_compasso as epc  # noqa: E402

SR = 22050
NPERSEG = 2048
HOP = 256
BANDAS = {"bumbo": (30, 110), "corpo": (150, 450), "crack": (2000, 8000)}
LAT_MEU_STFT_S = 0.058  # medido: o pico do MEU fluxo (janela de 93 ms) chega ~58 ms depois da batida anotada
FALHA_ALINHAMENTO_S = (-0.10, 0.15)


class Erro(Exception):
    pass


def decodificar(m4a: Path, cache: Path) -> Path:
    cache.mkdir(parents=True, exist_ok=True)
    wav = cache / (m4a.stem + ".wav")
    if not wav.exists():
        r = subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(m4a), "-ac", "1", "-ar", str(SR), str(wav)])
        if r.returncode:
            raise Erro(f"ffmpeg falhou em {m4a}")
    return wav


def fluxo(x: "np.ndarray", sr: int) -> tuple["np.ndarray", dict]:
    nper = int(round(NPERSEG * sr / SR))
    hop = int(round(HOP * sr / SR))
    f, t, Z = stft(x, sr, nperseg=nper, noverlap=nper - hop)
    pot = np.abs(Z) ** 2
    saida = {}
    for k, (a, b) in BANDAS.items():
        m = (f >= a) & (f <= b)
        e = pot[m].sum(0)
        d = np.maximum(np.diff(e, prepend=e[0]), 0)
        saida[k] = d / max(float(d.mean()), 1e-12)
    return t, saida


def ler_audio(caminho: Path) -> tuple["np.ndarray", int]:
    x, sr = sf.read(str(caminho))
    return (x.mean(1) if x.ndim > 1 else x), sr


def deslocamento_do_bumbo(t, fl_bumbo, batidas, passo=0.005, alcance=0.30) -> tuple[float, float]:
    melhor, pico, medias = 0.0, -1.0, []
    for s in np.arange(-alcance, alcance + 1e-9, passo):
        idx = np.searchsorted(t, np.asarray(batidas) + s)
        idx = idx[(idx > 0) & (idx < len(t))]
        v = float(fl_bumbo[idx].mean()) if len(idx) else 0.0
        medias.append(v)
        if v > pico:
            melhor, pico = float(s), v
    return melhor, pico / max(float(np.mean(medias)), 1e-9)


def latencia_do_motor(eventos, batidas) -> float:
    b = np.asarray(batidas)
    d = np.array([x - b[np.abs(b - x).argmin()] for x in eventos])
    d = d[np.abs(d) < 0.15]
    if len(d) == 0:
        return float("nan")
    h, ed = np.histogram(d, bins=np.arange(-0.15, 0.1501, 0.01))
    return float(ed[h.argmax()] + 0.005)


def taxa_por_tempo(eventos, inicios, tol=0.05) -> "np.ndarray":
    c = np.zeros(4)
    n = 0
    for a, b in zip(inicios, inicios[1:]):
        n += 1
        for s in range(4):
            tc = a + (b - a) * s / 4
            if any(abs(t - tc) <= tol for t in eventos if a - 0.1 <= t <= b):
                c[s] += 1
    return c / max(n, 1)


def razao_espectral_por_tempo(t, fl, inicios, janela=0.04) -> "np.ndarray":
    por = [[], [], [], []]
    for a, b in zip(inicios, inicios[1:]):
        for s in range(4):
            tc = a + (b - a) * s / 4
            m = (t >= tc - janela) & (t <= tc + janela)
            if m.any():
                por[s].append(np.log((fl["crack"][m].max() + 0.1) / (fl["bumbo"][m].max() + 0.1)))
    return np.array([np.mean(p) if p else np.nan for p in por])


# ---------------------------------------------------------------- dados do Harmonix


def carregar(golden: Path, alinhamento: Path) -> tuple[dict, dict]:
    try:
        g = json.loads(golden.read_text(encoding="utf-8"))["faixas"]
        a = json.loads(alinhamento.read_text(encoding="utf-8"))["faixas"]
    except (OSError, ValueError, KeyError) as e:
        raise Erro(f"golden ou alinhamento ilegível: {e}") from None
    return g, a


def faixas_4_4(g: dict, a: dict, relatorios: Path) -> list[str]:
    return [f for f in sorted(g) if str(g[f].get("compasso")) == "4|4" and f in a and (relatorios / f"{f}.json").exists()]


def inicios_de_compasso(g, a, f, extra=0.0) -> list[float]:
    off = a.get(f, {}).get("deslocamento_s", 0.0) + extra
    return [t + off for t, p in g[f]["beats"] if int(p) == 1]


# ---------------------------------------------------------------- subcomandos


def cmd_alinhamento(args) -> dict:
    g, a = carregar(args.golden, args.alinhamento)
    out = {}
    for f in sorted(g):
        m4a = args.audio / f"{f}.m4a"
        rel = args.relatorios / f"{f}.json"
        if not m4a.exists() or not rel.exists() or f not in a:
            continue
        x, sr = ler_audio(decodificar(m4a, args.wav))
        t, fl = fluxo(x, sr)
        off = a[f]["deslocamento_s"]
        batidas = [b + off for b, _ in g[f]["beats"]]
        tau, pico = deslocamento_do_bumbo(t, fl["bumbo"], batidas)
        p = json.loads(rel.read_text(encoding="utf-8"))["percussao"]
        out[f] = {"tau_audio_s": tau, "pico": pico, "lat_bumbo_s": latencia_do_motor(p["bumbos_s"], batidas),
                  "lat_caixa_s": latencia_do_motor(p["caixas_s"], batidas), "compasso": str(g[f].get("compasso"))}
        o = out[f]
        print(f"{f[:18]:18s} {o['compasso']:4s} áudio {1000 * tau:+5.0f} ms · motor: bumbo {1000 * o['lat_bumbo_s']:+4.0f} ms caixa {1000 * o['lat_caixa_s']:+4.0f} ms")
    if not out:
        raise Erro("nenhuma faixa com áudio, relatório e alinhamento")
    taus = [v["tau_audio_s"] for v in out.values()]
    falhas = sorted(f for f, v in out.items() if not FALHA_ALINHAMENTO_S[0] <= v["tau_audio_s"] <= FALHA_ALINHAMENTO_S[1])
    print(f"\náudio (meu STFT): mediana {1000 * st.median(taus):+.0f} ms; dentro de ±35 ms: {sum(abs(x) <= 0.035 for x in taus)} de {len(taus)}")
    print(f"motor: latência mediana do bumbo {1000 * st.median(v['lat_bumbo_s'] for v in out.values()):+.0f} ms, da caixa {1000 * st.median(v['lat_caixa_s'] for v in out.values()):+.0f} ms")
    print(f"golden desalinhado (fora de {FALHA_ALINHAMENTO_S[0] * 1000:.0f}..{FALHA_ALINHAMENTO_S[1] * 1000:.0f} ms): {[f[:9] for f in falhas]}")
    return {"por_faixa": out, "falhas": falhas}


def _etapa0_q(golden, pasta, g, lat, excluir):
    with tempfile.TemporaryDirectory() as d:
        al = Path(d) / "al.json"
        al.write_text(json.dumps({"faixas": {k: {"deslocamento_s": lat} for k in g}}), encoding="utf-8")
        base = json.loads(Path(args_global["alinhamento"]).read_text(encoding="utf-8"))["faixas"]
        al.write_text(json.dumps({"faixas": {k: {"deslocamento_s": base.get(k, {}).get("deslocamento_s", 0.0) + lat} for k in g}}), encoding="utf-8")
        r = epc.etapa0(golden, al, pasta)
    return [x for x in r["faixas"] if x["compasso"] == "4|4" and x["z_bumbo"] is not None and x["z_caixa"] is not None and x["faixa"] not in excluir]


args_global: dict = {}


def cmd_cenarios(args, falhas: set[str]) -> None:
    g, _ = carregar(args.golden, args.alinhamento)
    args_global["alinhamento"] = args.alinhamento
    lat = st.median(latencia_do_motor(json.loads((args.relatorios / f"{f}.json").read_text(encoding="utf-8"))["percussao"]["bumbos_s"],
                                      [b + (carregar(args.golden, args.alinhamento)[1].get(f, {}).get("deslocamento_s", 0.0)) for b, _ in g[f]["beats"]])
                    for f in faixas_4_4(g, carregar(args.golden, args.alinhamento)[1], args.relatorios))
    print(f"latência mediana dos bumbos do motor usada na compensação: {1000 * lat:+.0f} ms")
    print(f"\n{'cenário':44s} {'n':>3s} {'z bumbo':>8s} {'z caixa':>8s}  caixas z>=3")
    pastas = [("motor atual", args.relatorios)] + ([("OUTRO motor", args.relatorios_b)] if args.relatorios_b else [])
    for nome, pasta in pastas:
        for cen, l, ex in (("original", 0.0, set()), ("+ latência + excluir desalinhados", lat, falhas)):
            q = _etapa0_q(args.golden, pasta, g, l, ex)
            if not q:
                continue
            print(f"{nome + ', ' + cen:44s} {len(q):3d} {st.median(x['z_bumbo'] for x in q):8.2f} {st.median(x['z_caixa'] for x in q):8.2f}  {sum(x['z_caixa'] >= 3 for x in q)}/{len(q)}")


def cmd_vazamento(args, falhas: set[str]) -> None:
    g, a = carregar(args.golden, args.alinhamento)
    fs = [f for f in faixas_4_4(g, a, args.relatorios) if f not in falhas]
    print("faixa             bumbo t1..t4          | caixa (atual) t1..t4    | caixa (B) t1..t4        razão backbeat B   tipo")
    razoes = {True: [], False: []}
    medias = {"ocupado": [], "livre": []}
    for f in fs:
        ini = inicios_de_compasso(g, a, f, 0.015)
        pa = json.loads((args.relatorios / f"{f}.json").read_text(encoding="utf-8"))["percussao"]
        kb = taxa_por_tempo(pa["bumbos_s"], ini)
        ca = taxa_por_tempo(pa["caixas_s"], ini)
        for s in range(4):
            medias["ocupado" if kb[s] >= 0.5 else "livre"].append(ca[s])
        cb = None
        r = float("nan")
        if args.relatorios_b and (args.relatorios_b / f"{f}.json").exists():
            pb = json.loads((args.relatorios_b / f"{f}.json").read_text(encoding="utf-8"))["percussao"]
            cb = taxa_por_tempo(pb["caixas_s"], ini)
            r = (cb[1] + cb[3]) / max(cb[0] + cb[2], 1e-9)
            razoes[bool(kb.min() >= 0.45)].append(r)
        print(f"{f[:16]:16s} {np.round(kb, 2)} | {np.round(ca, 2)} | {np.round(cb, 2) if cb is not None else '-'}   {r:6.2f}   {'bumbo em todo tempo' if kb.min() >= 0.45 else ''}")
    print(f"\ncaixa do motor atual nos tempos com bumbo (>=0,5 dos compassos): média {np.mean(medias['ocupado']):.2f} (n={len(medias['ocupado'])}, "
          f"{sum(x >= 0.5 for x in medias['ocupado'])} com >=0,5); nos tempos sem bumbo: média {np.mean(medias['livre']):.2f} (n={len(medias['livre'])}, {sum(x >= 0.5 for x in medias['livre'])} com >=0,5)")
    for k, v in razoes.items():
        if v:
            print(f"razão backbeat (t2+t4)/(t1+t3) sem filtro, {'bumbo em todo tempo' if k else 'demais'}: n={len(v)}, mediana {np.median(v):.2f} (vazamento puro daria ~1,0)")


def cmd_espectro(args, falhas: set[str]) -> None:
    g, a = carregar(args.golden, args.alinhamento)
    fs = [f for f in faixas_4_4(g, a, args.relatorios) if f not in falhas]
    difs = []
    for f in fs:
        src = (args.stems / f / "drums.wav") if args.stems else (args.wav / f"{f}.wav")
        if not src.exists():
            continue
        x, sr = ler_audio(src)
        t, fl = fluxo(x, sr)
        ini = inicios_de_compasso(g, a, f, 0.015 + (LAT_MEU_STFT_S - 0.015))
        pa = json.loads((args.relatorios / f"{f}.json").read_text(encoding="utf-8"))["percussao"]
        kb = taxa_por_tempo(pa["bumbos_s"], inicios_de_compasso(g, a, f, 0.015))
        r = razao_espectral_por_tempo(t, fl, ini)
        d = float((r[1] + r[3]) / 2 - (r[0] + r[2]) / 2)
        difs.append((bool(kb.min() >= 0.45), d))
        print(f"{f[:16]:16s} bumbo {np.round(kb, 2)}  log(crack/bumbo) t1..t4 {np.round(r, 2)}  t2/t4 - t1/t3 {d:+.2f} {'[bumbo em todo tempo]' if kb.min() >= 0.45 else ''}")
    for k in (True, False):
        v = [d for c, d in difs if c == k]
        if v:
            print(f"{'bumbo em todo tempo' if k else 'demais'}: n={len(v)}; t2/t4 > t1/t3 em {sum(x > 0 for x in v)}; mediana {np.median(v):+.2f}")


def _poisson(x: dict, semente: int) -> dict:
    import random
    r = random.Random(semente)
    t0, t1 = min(x["bumbos"] + x["caixas"]), max(x["bumbos"] + x["caixas"])
    y = dict(x)
    y["bumbos"] = sorted(r.uniform(t0, t1) for _ in x["bumbos"])
    y["caixas"] = sorted(r.uniform(t0, t1) for _ in x["caixas"])
    return y


def cmd_repertorio(pastas: list[Path], nulos: int = 4, trabalhadores: int = 6) -> dict:
    import glob
    from medir_repertorio_compasso import familia_da_grade, familia_do_cartao
    vistos, linhas, alvos = set(), [], []
    for pasta in pastas:
        for arq in sorted(glob.glob(str(pasta / "*.json"))):
            try:
                rel = json.loads(Path(arq).read_text(encoding="utf-8"))
            except ValueError:
                continue
            pc, comp = rel.get("percussao") or {}, rel.get("compasso") or {}
            if not (comp.get("compasso_s") and comp.get("batidas_por_compasso") and pc.get("bumbos_s") is not None):
                continue
            ch = (round(rel["audio"].get("duracao_s", 0), 2), len(pc["bumbos_s"]), len(pc["caixas_s"]))
            if ch in vistos:
                continue
            vistos.add(ch)
            dur, Tc, n = rel["audio"]["duracao_s"], comp["compasso_s"], int(comp["batidas_por_compasso"])
            ns = n if n in (2, 3, 4, 6) else 4
            kb, cx = np.array(pc["bumbos_s"]), np.array(pc["caixas_s"])
            t0, ks = comp.get("inicio_s") or 0.0, max(int((dur - (comp.get("inicio_s") or 0.0)) // Tc), 1)
            oc, sn = np.zeros(ns), np.zeros(ns)
            for k in range(ks):
                for s in range(ns):
                    tc = t0 + k * Tc + s * Tc / ns
                    oc[s] += bool(np.any(np.abs(kb - tc) <= 0.05))
                    sn[s] += bool(np.any(np.abs(cx - tc) <= 0.05))
            oc, sn = oc / ks, sn / ks
            linhas.append({"fam": familia_do_cartao(rel), "caixas_bar": len(cx) / max(1, int(dur / Tc)),
                           "livre": float(sn[oc < 0.2].mean()) if (oc < 0.2).any() else None,
                           "ocup": float(sn[oc >= 0.5].mean()) if (oc >= 0.5).any() else None})
            x = epc._entrada_da_faixa(Path(arq).stem, Path(arq).stem, "?", rel)
            if x and "?" not in (x["cartao"], x["grade"]) and x["cartao"] != x["grade"]:
                alvos.append(x)
    if not linhas:
        raise Erro("nenhum relatório com percussão e compasso")
    print(f"faixas distintas: {len(linhas)}")
    for fam in ("binario", "ternario"):
        q = [l for l in linhas if l["fam"] == fam]
        if q:
            lv = [l["livre"] for l in q if l["livre"] is not None]
            oc = [l["ocup"] for l in q if l["ocup"] is not None]
            print(f"cartão {fam}: {len(q)} faixas; caixas por compasso mediana {st.median(l['caixas_bar'] for l in q):.1f}; "
                  f"caixa em tempo sem bumbo mediana {st.median(lv) if lv else float('nan'):.2f} ({len(lv)} faixas), "
                  f"com bumbo {st.median(oc) if oc else float('nan'):.2f} ({len(oc)} faixas)")
    epc.calcular_janelas(alvos, trabalhadores)
    ok = [x for x in alvos if x["resumo"]["estado"] == "ok"]
    est: dict[str, int] = {}
    for x in alvos:
        est[x["resumo"]["estado"]] = est.get(x["resumo"]["estado"], 0) + 1
    print(f"\nfaixas em desacordo cartão × grade: {len(alvos)}; estados: {est}; cobertura {100 * len(ok) / max(1, len(alvos)):.0f}% (critério v: >= 50%)")
    if not ok:
        return {"alvos": alvos}
    ruido = []
    for k in range(nulos):
        ys = [_poisson(x, 1000 * k + i) for i, x in enumerate(ok)]
        epc.calcular_janelas(ys, trabalhadores)
        ruido += [abs(y["resumo"]["dm"]) for y in ys if y["resumo"]["estado"] == "ok"]
    reais = sorted(abs(x["resumo"]["dm"]) for x in ok)
    q = lambda v, p: sorted(v)[int(p * (len(v) - 1))]  # noqa: E731
    print(f"|Δ| real: quartis {q(reais, .25):.1f} / {q(reais, .5):.1f} / {q(reais, .75):.1f}")
    if ruido:
        p95 = q(ruido, .95)
        print(f"|Δ| de ataques aleatórios de mesma densidade: quartis {q(ruido, .25):.1f} / {q(ruido, .5):.1f} / {q(ruido, .75):.1f}, p95 {p95:.1f}; "
              f"estado ok em {len(ruido)} de {nulos * len(ok)} tentativas")
        print(f"faixas reais com |Δ| acima do p95 do aleatório: {sum(r > p95 for r in reais)} de {len(reais)} (acaso: ~5%)")
    pos = sum(x["resumo"]["dm"] > 0 for x in ok)
    print(f"sinal do Δ: a grade explica melhor em {pos} de {len(ok)}; o cartão em {len(ok) - pos}")
    return {"alvos": alvos, "reais": reais, "ruido": ruido}


# ---------------------------------------------------------------- autoteste


def _sintetico(backbeat: bool, com_bumbo_em_todo_tempo=True, offset=0.0, dur=40.0, sr=SR, seed=7):
    rng = np.random.default_rng(seed)
    n = int(dur * sr)
    x = 0.002 * rng.standard_normal(n)
    T = 2.0
    beats = []
    for c in range(int(dur / T) - 1):
        for s in range(4):
            tb = c * T + s * T / 4 + 0.5
            beats.append((tb, 1 if s == 0 else s + 1))
            t = np.arange(int(0.25 * sr)) / sr
            if com_bumbo_em_todo_tempo or s in (0, 2):
                i0 = int((tb + offset) * sr)
                kick = 0.8 * np.sin(2 * np.pi * 60 * t) * np.exp(-t * 18)
                x[i0:i0 + len(kick)] += kick[: len(x) - i0]
            if backbeat and s in (1, 3):
                i0 = int((tb + offset) * sr)
                ruido = 0.5 * rng.standard_normal(len(t)) * np.exp(-t * 30)
                tom = 0.4 * np.sin(2 * np.pi * 220 * t) * np.exp(-t * 25)
                x[i0:i0 + len(t)] += (ruido + tom)[: len(x) - i0]
    return x, sr, beats


def autoteste() -> int:
    erros: list[str] = []
    # 1. o estimador recupera a DIFERENÇA entre dois deslocamentos conhecidos (a latência absoluta do fluxo
    # depende do ataque do instrumento: o +58 ms do áudio real é empírico, não físico)
    taus = []
    for off in (0.0, 0.12):
        x, sr, beats = _sintetico(False, offset=off)
        t, fl = fluxo(x, sr)
        taus.append(deslocamento_do_bumbo(t, fl["bumbo"], [b for b, _ in beats])[0])
    if abs((taus[1] - taus[0]) - 0.12) > 0.02:
        erros.append(f"o estimador não recuperou a diferença de 120 ms entre dois deslocamentos: {taus}")
    # 2. assinatura espectral: caixa só nos tempos 2 e 4, bumbo em todos
    def difs(backbeat):
        x, sr, beats = _sintetico(backbeat)
        t, fl = fluxo(x, sr)
        ini = [b for b, p in beats if p == 1]
        r = razao_espectral_por_tempo(t, fl, ini)
        return float((r[1] + r[3]) / 2 - (r[0] + r[2]) / 2)
    com, sem = difs(True), difs(False)
    if not (com > 0.8 and com - sem > 0.8):
        erros.append(f"assinatura espectral: com caixa {com:+.2f} (esperado > 0,8), sem caixa {sem:+.2f} (esperado ~0)")
    # 3. mutação: trocar as bandas tem de quebrar o teste 2
    original = dict(BANDAS)
    BANDAS["bumbo"], BANDAS["crack"] = original["crack"], original["bumbo"]
    try:
        com_m = difs(True)
    finally:
        BANDAS.update(original)
    if com_m > 0.8:
        erros.append("a mutação 'bandas trocadas' NÃO foi pega pelo autoteste")
    # 4. taxa por tempo e latência do motor em eventos sintéticos
    ini = [0.0, 2.0, 4.0, 6.0]
    ev = [0.0 + 0.015, 0.5 + 0.015, 1.0 + 0.015, 1.5 + 0.015, 2.015, 2.5 + 0.015]
    tx = taxa_por_tempo(ev, ini)
    if not (abs(tx[0] - 2 / 3) < 1e-9 and abs(tx[1] - 2 / 3) < 1e-9):
        erros.append(f"taxa por tempo errada: {tx}")
    lat = latencia_do_motor(ev, [0.0, 0.5, 1.0, 1.5, 2.0, 2.5])
    if abs(lat - 0.015) > 0.006:
        erros.append(f"latência do motor errada: {lat}")
    # 4b. o Δ de uma bateria estruturada fica bem acima o de ataques aleatórios
    b, c = epc._bateria("binario", seed=11)
    est = epc._faixa_sintetica("e", "binario", "binario", "ternario", b, c)
    alea = _poisson({"bumbos": b, "caixas": c}, 5)
    sal = epc._faixa_sintetica("a", "binario", "binario", "ternario", alea["bumbos"], alea["caixas"])
    if not (est["resumo"]["estado"] == "ok" and (sal["resumo"]["estado"] != "ok" or abs(est["resumo"]["dm"]) > 5 * abs(sal["resumo"]["dm"]))):
        erros.append(f"estruturado não se separa do aleatório: {est['resumo']} contra {sal['resumo']}")
    # 5. entrada inválida para
    try:
        carregar(Path("/nao/existe.json"), Path("/nao/existe2.json"))
        erros.append("golden inexistente não parou")
    except Erro:
        pass
    if erros:
        print("AUTOTESTE REPROVADO:\n  " + "\n  ".join(erros))
        return 1
    print("autoteste ok: deslocamento recuperado com 2 offsets, assinatura espectral com e sem caixa, mutação de bandas pega, taxa por tempo, latência do motor e entrada inválida")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("comando", nargs="?", choices=["alinhamento", "cenarios", "vazamento", "espectro", "repertorio"])
    ap.add_argument("--repertorio", type=Path, action="append", default=[], help="pasta de relatórios `mir --json` (repete)")
    ap.add_argument("--golden", type=Path)
    ap.add_argument("--alinhamento", type=Path)
    ap.add_argument("--relatorios", type=Path, help="relatórios `mir --json` do motor atual")
    ap.add_argument("--relatorios-b", type=Path, help="relatórios de outro motor (por exemplo, sem o filtro de coincidência)")
    ap.add_argument("--audio", type=Path, help="diretório dos .m4a")
    ap.add_argument("--wav", type=Path, default=Path(tempfile.gettempdir()) / "diag-caixa-wav", help="cache dos wav decodificados")
    ap.add_argument("--stems", type=Path, help="diretório com <faixa>/drums.wav (saída de `mir --stems onnx`)")
    ap.add_argument("--autoteste", action="store_true")
    a = ap.parse_args()
    if a.autoteste:
        return autoteste()
    try:
        if a.comando == "repertorio":
            if not a.repertorio:
                ap.error("--repertorio (uma ou mais pastas) é obrigatório em `repertorio`")
            cmd_repertorio(a.repertorio)
            return 0
        if not (a.comando and a.golden and a.alinhamento and a.relatorios):
            ap.error("comando, --golden, --alinhamento e --relatorios são obrigatórios")
        if a.comando == "alinhamento":
            if not a.audio:
                ap.error("--audio é obrigatório em `alinhamento`")
            cmd_alinhamento(a)
            return 0
        if not a.audio:
            ap.error("--audio é obrigatório (para achar o golden desalinhado)")
        falhas = set(cmd_alinhamento(argparse.Namespace(**{**vars(a)}))["falhas"])
        print()
        {"cenarios": cmd_cenarios, "vazamento": cmd_vazamento, "espectro": cmd_espectro}[a.comando](a, falhas)
    except Erro as e:
        print(f"erro: {e}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
