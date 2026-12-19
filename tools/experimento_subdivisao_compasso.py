#!/usr/bin/env python3
"""Experimento (fora do motor): a SUBDIVISÃO dos ataques de bumbo e caixa como desempate entre o cartão e a grade.

Ideia do dono: quando o cartão diz binário e a grade ternário (ou o inverso), comparar o que cada um
"ouve" em vez de escolher um. Um binário tem um "e" (colcheia em fase 1/2 do pulso) que não cabe no
ternário; o ternário tem a tercina (fases 1/3 e 2/3) e o par caixa × bumbo cai em outros pontos.

O protocolo, o critério de aceite e os limites estão escritos (e foram commitados antes do resultado) em
`docs/insights/2026-12-19-compasso-subdivisao-protocolo-e-resultado.md`. Em resumo:

- só lê relatórios `mir --json`; `mir_engine` não é tocado;
- características (positivo = ternário): `F1` tercina − "e" (todos os ataques), `F2` o mesmo só na caixa,
  `F3` só no bumbo, `F4` periodicidade `r3 − máx(r2, r4)` da contagem de ataques por pulso, `F5` voto de
  maioria de `F1`, `F2`, `F4`;
- limiar aprendido só no treino, validação cruzada deixando um artista de fora (nunca a mesma pasta de
  artista no treino e no teste);
- usada só onde o cartão e a grade discordam; ganhos e perdas contra o cartão, intervalo de 95% por
  bootstrap da diferença pareada, holdout externo no Harmonix;
- aceite exige: acerto da validação cruzada > cartão com limite inferior do intervalo > 0, perdas = 0 no
  desacordo e perdas = 0 no desacordo do Harmonix. Faltando um, o veredito é "não aceito".

Uso:
    python3 tools/experimento_subdivisao_compasso.py --relatorios DIR [--relatorios DIR2] --indice I.json \\
        --respostas gabarito.tsv [--harmonix-golden grade_golden.json --harmonix-relatorios DIR]
    python3 tools/experimento_subdivisao_compasso.py --autoteste
"""

from __future__ import annotations

import argparse
import bisect
import json
import random
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cruzar_gabarito_compasso as cgc  # noqa: E402
import medir_repertorio_compasso as mrc  # noqa: E402

CARACTERISTICAS = ("F1", "F2", "F3", "F4", "F5")
LARG_TERCINA = 0.06
LARG_E = 0.07
BOOTSTRAP = 5000
SEMENTE = 20261219
COMPASSO_GOLDEN = {"4|4": "binario", "2|4": "binario", "6|8": "ternario", "6|4": "ternario", "3|4": "ternario"}


class Erro(Exception):
    pass


# ---------------------------------------------------------------- características


def fases_no_pulso(batidas: list[float], tempos: list[float]) -> list[float]:
    """Fase (0 a 1) de cada ataque dentro do intervalo entre duas batidas consecutivas."""
    out = []
    for t in tempos:
        k = bisect.bisect_right(batidas, t) - 1
        if 0 <= k < len(batidas) - 1 and batidas[k + 1] > batidas[k]:
            out.append((t - batidas[k]) / (batidas[k + 1] - batidas[k]))
    return out


def massa(fases: list[float], centros: list[float], larg: float) -> float | None:
    if not fases:
        return None
    n = sum(any(min(abs(p - c), abs(p - c - 1), abs(p - c + 1)) < larg for c in centros) for p in fases)
    return n / len(fases)


def tercina_menos_e(batidas: list[float], tempos: list[float]) -> float | None:
    fases = fases_no_pulso(batidas, tempos)
    t = massa(fases, [1 / 3, 2 / 3], LARG_TERCINA)
    e = massa(fases, [0.5], LARG_E)
    return None if t is None or e is None else t - e


def periodicidade(batidas: list[float], tempos: list[float]) -> float | None:
    """`r3 − máx(r2, r4)` da contagem de ataques por intervalo de pulso (autocorrelação, média removida)."""
    n = len(batidas) - 1
    if n < 12 or not tempos:
        return None
    dens = [0] * n
    for t in tempos:
        k = bisect.bisect_right(batidas, t) - 1
        if 0 <= k < n:
            dens[k] += 1
    m = sum(dens) / n
    x = [d - m for d in dens]
    var = sum(v * v for v in x)
    if var == 0:
        return None

    def r(lag: int) -> float:
        return sum(x[i] * x[i + lag] for i in range(n - lag)) / var

    return r(3) - max(r(2), r(4))


def caracteristicas(rel: dict) -> dict[str, float | None]:
    pc = rel.get("percussao") or {}
    bumbos = sorted(pc.get("bumbos_s") or [])
    caixas = sorted(pc.get("caixas_s") or [])
    batidas = list((rel.get("tempo") or {}).get("batidas_s") or [])
    if len(batidas) < 4:
        return {"F1": None, "F2": None, "F3": None, "F4": None}
    todos = sorted(bumbos + caixas)
    return {
        "F1": tercina_menos_e(batidas, todos),
        "F2": tercina_menos_e(batidas, caixas),
        "F3": tercina_menos_e(batidas, bumbos),
        "F4": periodicidade(batidas, todos),
    }


# ---------------------------------------------------------------- dados


def mapa_de_relatorios(pastas: list[Path]) -> dict[str, Path]:
    out: dict[str, Path] = {}
    for pasta in pastas:
        for arq in pasta.glob("*.json"):
            out.setdefault(arq.stem, arq)
    return out


def grupo_de(caminho: str) -> str:
    p = Path(caminho)
    return p.stem if p.parent.name in ("EstudoMetro", "GabaritoBennett") else p.parent.name


def faixas_com_gabarito(pastas: list[Path], indices: list[Path], respostas: list[Path]) -> list[dict]:
    faixas = cgc.carregar_faixas(pastas, indices)
    gab = cgc.ler_respostas(respostas, faixas)
    arquivos = mapa_de_relatorios(pastas)
    por = {f["caminho"]: f for f in faixas}
    out = []
    for caminho, r in gab.items():
        f = por[caminho]
        arq = next((arquivos[i] for i in f["ids"] if i in arquivos), None)
        if arq is None:
            raise Erro(f"sem relatório para {f['faixa']}")
        rel = json.loads(arq.read_text(encoding="utf-8"))
        out.append(montar(f["faixa"], grupo_de(caminho), r["familia"], rel))
    return out


def montar(nome: str, grupo: str, familia: str, rel: dict) -> dict:
    return {
        "faixa": nome,
        "grupo": grupo,
        "fam": familia,
        "cartao": mrc.familia_do_cartao(rel),
        "grade": mrc.familia_da_grade(rel),
        "f": caracteristicas(rel),
    }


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
        if "compasso" in rel:
            out.append(montar(fid, fid, fam, rel))
    return out


def desacordo(faixas: list[dict]) -> list[dict]:
    return [x for x in faixas if "?" not in (x["cartao"], x["grade"]) and x["cartao"] != x["grade"]]


# ---------------------------------------------------------------- limiar, validação cruzada, estatística


def aprender_limiar(valores: list[float], ternario: list[bool]) -> float:
    """Ponto médio entre valores vizinhos que maximiza o acerto (positivo = ternário); empate: o mais perto de 0."""
    pares = sorted(zip(valores, ternario))
    if not pares:
        return 0.0
    xs = [p[0] for p in pares]
    candidatos = [xs[0] - 1.0] + [(a + b) / 2 for a, b in zip(xs, xs[1:]) if a != b] + [xs[-1] + 1.0]
    melhor, acc_melhor = 0.0, -1.0
    for c in candidatos:
        acc = sum((v > c) == t for v, t in pares) / len(pares)
        if acc > acc_melhor + 1e-12 or (abs(acc - acc_melhor) <= 1e-12 and abs(c) < abs(melhor)):
            melhor, acc_melhor = c, acc
    return melhor


def limiares(treino: list[dict]) -> dict[str, float]:
    out = {}
    for k in ("F1", "F2", "F3", "F4"):
        xs = [(x["f"][k], x["fam"] == "ternario") for x in treino if x["f"].get(k) is not None]
        out[k] = aprender_limiar([a for a, _ in xs], [b for _, b in xs])
    return out


def prever(x: dict, lim: dict[str, float]) -> dict[str, str]:
    """Família indicada por cada característica; faltando o dado, vale o cartão (nada muda)."""
    p = {}
    for k in ("F1", "F2", "F3", "F4"):
        v = x["f"].get(k)
        p[k] = x["cartao"] if v is None else ("ternario" if v > lim[k] else "binario")
    votos = [p["F1"], p["F2"], p["F4"]]
    p["F5"] = "ternario" if votos.count("ternario") >= 2 else "binario"
    return p


def validacao_cruzada(todas: list[dict], so_desacordo: bool = False) -> dict[str, dict[str, str]]:
    """Predição de cada faixa EM DESACORDO feita por um limiar que nunca viu o grupo (artista) dela.

    `so_desacordo` (variante exploratória, fora do protocolo): o limiar aprende só nas faixas em desacordo.
    """
    pred: dict[str, dict[str, str]] = {}
    alvos = desacordo(todas)
    for g in sorted({x["grupo"] for x in alvos}):
        treino = [x for x in todas if x["grupo"] != g]
        lim = limiares(desacordo(treino) if so_desacordo else treino)
        for x in alvos:
            if x["grupo"] == g:
                pred[x["faixa"]] = prever(x, lim)
    return pred


def auc(valores_ter: list[float], valores_bin: list[float]) -> float | None:
    if not valores_ter or not valores_bin:
        return None
    return sum((a > b) + 0.5 * (a == b) for a in valores_ter for b in valores_bin) / (len(valores_ter) * len(valores_bin))


def ic_diferenca(acertos_a: list[int], acertos_b: list[int]) -> tuple[float, float]:
    """IC de 95% por bootstrap da diferença pareada de acertos (a − b)."""
    rng = random.Random(SEMENTE)
    n = len(acertos_a)
    difs = []
    for _ in range(BOOTSTRAP):
        idx = [rng.randrange(n) for _ in range(n)]
        difs.append(sum(acertos_a[i] - acertos_b[i] for i in idx) / n)
    difs.sort()
    return difs[int(0.025 * BOOTSTRAP)], difs[int(0.975 * BOOTSTRAP) - 1]


def comparar(alvos: list[dict], pred: dict[str, dict[str, str]], k: str) -> dict:
    acerto_f = [int(pred[x["faixa"]][k] == x["fam"]) for x in alvos]
    acerto_c = [int(x["cartao"] == x["fam"]) for x in alvos]
    ganhos = [x["faixa"] for x, a, c in zip(alvos, acerto_f, acerto_c) if a and not c]
    perdas = [x["faixa"] for x, a, c in zip(alvos, acerto_f, acerto_c) if c and not a]
    ic = ic_diferenca(acerto_f, acerto_c) if alvos else (0.0, 0.0)
    return {"n": len(alvos), "acerto": sum(acerto_f), "cartao": sum(acerto_c), "ganhos": ganhos, "perdas": perdas, "ic": ic}


def executar(todas: list[dict], harmonix: list[dict], so_desacordo: bool = False) -> dict:
    alvos = desacordo(todas)
    pred = validacao_cruzada(todas, so_desacordo)
    lim_final = limiares(alvos if so_desacordo else todas)
    resultado: dict = {"n_todas": len(todas), "n_desacordo": len(alvos), "limiares": lim_final, "por": {},
                       "variante": "limiar aprendido só no desacordo (EXPLORATÓRIA, fora do protocolo)" if so_desacordo else "protocolo"}
    alvos_h = desacordo(harmonix)
    pred_h = {x["faixa"]: prever(x, lim_final) for x in alvos_h}
    for k in CARACTERISTICAS:
        r = comparar(alvos, pred, k)
        if k != "F5":
            ter = [x["f"][k] for x in alvos if x["fam"] == "ternario" and x["f"].get(k) is not None]
            bi = [x["f"][k] for x in alvos if x["fam"] == "binario" and x["f"].get(k) is not None]
            r["auc"] = auc(ter, bi)
        else:
            r["auc"] = None
        h = comparar(alvos_h, pred_h, k) if alvos_h else None
        r["harmonix"] = h
        r["aceita"] = (
            r["acerto"] > r["cartao"] and r["ic"][0] > 0 and not r["perdas"] and (h is None or not h["perdas"])
        )
        resultado["por"][k] = r
    resultado["sempre_binario"] = sum(1 for x in alvos if x["fam"] == "binario")  # referência: a classe majoritária
    resultado["harmonix_n"] = len(harmonix)
    resultado["harmonix_desacordo"] = len(alvos_h)
    # direção do desacordo (descritivo)
    resultado["direcoes"] = {
        "cartão binário × grade ternária": sum(1 for x in alvos if x["cartao"] == "binario"),
        "cartão ternário × grade binária": sum(1 for x in alvos if x["cartao"] == "ternario"),
    }
    return resultado


def imprimir(r: dict) -> None:
    print(f"[{r['variante']}]")
    print(f"{r['n_todas']} faixas com gabarito; desacordo cartão × grade: {r['n_desacordo']} {r['direcoes']}")
    print(f"Harmonix (holdout): {r['harmonix_n']} faixas, {r['harmonix_desacordo']} em desacordo")
    print("limiares do ajuste final (usados só no holdout):", {k: round(v, 4) for k, v in r["limiares"].items()})
    print(f"referência: dizer sempre 'binário' acerta {r['sempre_binario']}/{r['n_desacordo']} no desacordo; "
          "um acerto igual a isso não prova que a característica separa")
    print()
    for k in CARACTERISTICAS:
        x = r["por"][k]
        a = "—" if x["auc"] is None else f"{x['auc']:.2f}"
        print(f"{k}: AUC {a} · validação cruzada {x['acerto']}/{x['n']} contra o cartão {x['cartao']}/{x['n']} "
              f"· ganhos {len(x['ganhos'])} perdas {len(x['perdas'])} · IC95% da diferença {x['ic'][0]:+.2f} a {x['ic'][1]:+.2f}")
        h = x["harmonix"]
        if h:
            print(f"    Harmonix: {h['acerto']}/{h['n']} contra o cartão {h['cartao']}/{h['n']} · ganhos {len(h['ganhos'])} perdas {len(h['perdas'])}")
        print(f"    veredito: {'CANDIDATA a proposta de motor' if x['aceita'] else 'não aceita'}")
        if x["perdas"]:
            print("    perdas no desacordo:", "; ".join(x["perdas"][:8]) + (" …" if len(x["perdas"]) > 8 else ""))


# ---------------------------------------------------------------- autoteste


def _rel_sintetico(ternario: bool, invertido: bool = False, n_batidas: int = 160) -> dict:
    """Pulso a 0,5 s; ataques em fase 0/1/3/2/3 (ternário) ou 0 e 1/2 (binário); densidade com período 3 ou 4."""
    tern = ternario != invertido
    batidas = [i * 0.5 for i in range(n_batidas)]
    bumbos, caixas = [], []
    for i in range(n_batidas - 1):
        ini = batidas[i]
        if tern:
            if i % 3 == 0:
                bumbos += [ini, ini + 0.5 / 3, ini + 2 * 0.5 / 3]
            else:
                caixas.append(ini + 0.5 / 3 * (1 if i % 2 else 2))
        else:
            if i % 4 in (0, 2):
                bumbos += [ini, ini + 0.25]
            else:
                caixas.append(ini + 0.25)
    return {
        "compasso": {"batidas_por_compasso": 3 if ternario else 4, "nivel_ambiguo": None,
                     "leitura": {"nome": None, "alternativas": []}},
        "grade_ritmica": {"batidas_por_compasso": 3 if ternario else 4},
        "tempo": {"bpm": 120.0, "batidas_s": batidas},
        "percussao": {"bumbos_s": bumbos, "caixas_s": caixas},
    }


def _faixa(nome: str, grupo: str, fam: str, rel: dict, cartao: str, grade: str) -> dict:
    x = montar(nome, grupo, fam, rel)
    x["cartao"], x["grade"] = cartao, grade
    return x


def autoteste() -> int:
    erros: list[str] = []
    # 1. as características têm o sinal certo e a falta de dado vira None
    b, t = caracteristicas(_rel_sintetico(False)), caracteristicas(_rel_sintetico(True))
    if not (b["F1"] is not None and t["F1"] is not None and b["F1"] < 0 < t["F1"]):
        erros.append(f"F1 sem o sinal esperado: binário {b['F1']}, ternário {t['F1']}")
    if not (b["F4"] is not None and t["F4"] is not None and b["F4"] < t["F4"]):
        erros.append(f"F4 não ordena binário < ternário: {b['F4']} × {t['F4']}")
    if any(v is not None for v in caracteristicas({"tempo": {"batidas_s": []}}).values()):
        erros.append("relatório sem batidas deveria dar tudo None")
    # 2. limiar: separável → acerto total; empate escolhe o mais perto de zero
    lim = aprender_limiar([-2, -1, 1, 2], [False, False, True, True])
    if not (-1 < lim < 1):
        erros.append(f"limiar de dados separáveis fora do vão: {lim}")
    if aprender_limiar([-3, -1, 1, 3], [False, False, True, True]) != 0.0:
        erros.append("empate de limiar não escolheu o mais perto de zero")
    # 3. a validação cruzada não é otimista: rótulos e valores aleatórios têm de ficar perto do acaso
    acs_cv, acs_in = [], []
    for semente in range(8):
        rng = random.Random(semente)
        dados = [{"faixa": f"r{i}", "grupo": f"g{i}", "fam": rng.choice(["binario", "ternario"]),
                  "cartao": "binario", "grade": "ternario", "f": {"F1": rng.random(), "F2": rng.random(),
                                                                    "F3": rng.random(), "F4": rng.random()}}
                 for i in range(40)]
        pred = validacao_cruzada(dados)
        acs_cv.append(sum(pred[x["faixa"]]["F1"] == x["fam"] for x in dados) / 40)
        th = aprender_limiar([x["f"]["F1"] for x in dados], [x["fam"] == "ternario" for x in dados])
        acs_in.append(sum(("ternario" if x["f"]["F1"] > th else "binario") == x["fam"] for x in dados) / 40)
    if sum(acs_cv) / 8 > 0.62:
        erros.append(f"validação cruzada otimista com rótulo aleatório: {sum(acs_cv) / 8:.2f}")
    if sum(acs_in) / 8 < sum(acs_cv) / 8:
        erros.append("o ajuste dentro da amostra deveria ser mais otimista que a validação cruzada")
    # 4. ponta a ponta sintético: o cartão erra todo o desacordo, a característica acerta → candidata; invertida → não
    def conjunto(invertido: bool) -> list[dict]:
        out = []
        for i in range(24):
            ter = i % 2 == 0
            fam = "ternario" if ter else "binario"
            rel = _rel_sintetico(ter, invertido)
            cartao = "binario" if ter else "ternario"  # o cartão erra sempre
            out.append(_faixa(f"s{i}", f"a{i}", fam, rel, cartao, fam))
        return out
    r = executar(conjunto(False), conjunto(False))
    f1 = r["por"]["F1"]
    if not (f1["acerto"] == 24 and f1["cartao"] == 0 and not f1["perdas"] and f1["aceita"]):
        erros.append(f"caso ideal não foi aceito: {f1['acerto']}/{f1['n']} cartão {f1['cartao']} perdas {f1['perdas']}")
    # a mutação "ataques da família trocada": o rótulo diz ternário e os ataques são binários (e vice-versa).
    # O sentido do limiar é fixo (positivo = ternário), então reaprender não conserta: erra tudo e não é aceita.
    rv = executar(conjunto(False), conjunto(False), so_desacordo=True)
    if rv["por"]["F1"]["acerto"] != 24 or "EXPLORATÓRIA" not in rv["variante"]:
        erros.append("a variante do limiar só no desacordo deveria acertar o caso ideal e se declarar exploratória")
    ri = executar(conjunto(True), conjunto(True))
    if ri["por"]["F1"]["acerto"] != 0 or ri["por"]["F1"]["aceita"]:
        erros.append(f"característica contra o rótulo deveria errar tudo e não ser aceita: {ri['por']['F1']['acerto']}/24")
    # 5. perda no desacordo impede o aceite, mesmo com acerto maior e intervalo acima de zero
    misto = conjunto(False)
    for x in misto[:4]:
        x["cartao"] = x["fam"]  # o cartão acerta estas 4...
        x["grade"] = "ternario" if x["fam"] == "binario" else "binario"  # ...e a grade discorda: seguem no desacordo
    for x in misto[:1]:
        x["f"]["F1"] = -x["f"]["F1"]  # a característica erra uma delas: uma perda
        x["f"]["F4"] = -x["f"]["F4"]
    rm = executar(misto, [])
    f1m = rm["por"]["F1"]
    if not (len(f1m["perdas"]) >= 1 and f1m["acerto"] > f1m["cartao"] and f1m["ic"][0] > 0):
        erros.append(f"o caso de perda não se montou: perdas {f1m['perdas']}, {f1m['acerto']} × {f1m['cartao']}, IC {f1m['ic']}")
    elif f1m["aceita"]:
        erros.append("o veredito aceitou com perdas no desacordo (a regra de perdas = 0 não bloqueou)")
    # 6. mutação: fase sempre 0 apaga F1 (não pode separar mais)
    original = globals()["fases_no_pulso"]
    globals()["fases_no_pulso"] = lambda bs, ts: [0.0 for _ in ts]
    try:
        bm = caracteristicas(_rel_sintetico(False))["F1"]
        tm = caracteristicas(_rel_sintetico(True))["F1"]
    finally:
        globals()["fases_no_pulso"] = original
    if bm is not None and tm is not None and bm < 0 < tm:
        erros.append("a mutação (fase sempre 0) NÃO tirou o sinal de F1: o teste não separa")
    # 7. entradas inválidas
    with tempfile.TemporaryDirectory() as d:
        g = Path(d) / "g.json"
        g.write_text("{não é json", encoding="utf-8")
        try:
            faixas_do_harmonix(g, Path(d))
            erros.append("golden ilegível não parou a ferramenta")
        except Erro:
            pass
        g.write_text(json.dumps({"faixas": {"x": {"compasso": "4|4"}, "y": {"compasso": "7|8"}}}), encoding="utf-8")
        (Path(d) / "x.json").write_text(json.dumps(_rel_sintetico(False)), encoding="utf-8")
        (Path(d) / "y.json").write_text(json.dumps(_rel_sintetico(True)), encoding="utf-8")
        got = faixas_do_harmonix(g, Path(d))
        if [x["faixa"] for x in got] != ["x"]:
            erros.append(f"compasso fora do golden (7|8) deveria ser ignorado: {[x['faixa'] for x in got]}")
    if grupo_de("/m/Repertorio/Artista A/Faixa [id].m4a") != "Artista A" or grupo_de("/m/EstudoMetro/billie-jean.m4a") != "billie-jean":
        erros.append("o grupo (artista) foi calculado errado")
    if erros:
        print("AUTOTESTE REPROVADO:\n  " + "\n  ".join(erros))
        return 1
    print("autoteste ok: sinais de F1/F4, limiar, validação cruzada sem otimismo, aceite e perda, mutação e entradas inválidas")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--relatorios", type=Path, action="append", default=[])
    ap.add_argument("--indice", type=Path, action="append", default=[])
    ap.add_argument("--respostas", type=Path, action="append", default=[])
    ap.add_argument("--harmonix-golden", type=Path)
    ap.add_argument("--harmonix-relatorios", type=Path)
    ap.add_argument("--limiar-no-desacordo", action="store_true",
                    help="variante EXPLORATÓRIA, fora do protocolo: o limiar aprende só nas faixas em desacordo")
    ap.add_argument("--autoteste", action="store_true")
    a = ap.parse_args()
    if a.autoteste:
        return autoteste()
    if not (a.relatorios and a.respostas):
        ap.error("--relatorios e --respostas, ou --autoteste")
    try:
        todas = faixas_com_gabarito(a.relatorios, a.indice, a.respostas)
        harm = faixas_do_harmonix(a.harmonix_golden, a.harmonix_relatorios) if a.harmonix_golden and a.harmonix_relatorios else []
        imprimir(executar(todas, harm, a.limiar_no_desacordo))
    except (Erro, cgc.Erro) as e:
        print(f"erro: {e}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
