#!/usr/bin/env python3
"""Régua do Harmonix Set: fronteiras de estrutura, BPM e compasso (legado e GradeRitmica).

O projeto mede andamento, compasso e estrutura **no próprio material**, sem
verdade externa. O [Harmonix Set](https://github.com/urinieto/harmonixset)
(© 2019 Oriol Nieto, **MIT**) tem 912 faixas de pop com batidas, downbeats,
compasso e **segmentos funcionais** anotados à mão — é a régua que falta.

O que se compara aqui, e **só** isto:

1. **Fronteiras de estrutura** — F-medida com tolerância (padrão **3 s**, a
   janela da avaliação de estrutura). O motor rotula por **repetição** (A, B, C)
   e o conjunto por **função** (verso/refrão): comparar rótulo com rótulo mediria
   vocabulário, não detector. A fronteira é a grandeza comum.
2. **BPM** — erro relativo com **dobra** declarada: acertar 94 como 188 não é
   erro de andamento, é oitava; por isso o teste aceita ×1, ×2 e ÷2 e diz qual.
3. **Compasso** — `batidas_por_compasso` do motor contra o **comprimento do
   compasso em semínimas** (`numerador × 4 / denominador`: `4|4` → 4, `6|8` → 3).
   A unidade importa: a batida do motor é a **semínima** (medido em 2026-12-09 no
   `0362_crazygirl`: `periodo_s` 0,793 s = 75,7 por minuto, e `bpm` 151,3 = o
   **dobro** — o conjunto conta colcheias no 6|8). Comparar 3 com 6 seria
   comparar unidades diferentes.
4. **Batidas e downbeats** — F-medida com **±70 ms** (a janela padrão de
   avaliação de batida). Os downbeats do motor são **derivados** do compasso
   (`inicio_s` + k × `compasso_s`), não de um detector próprio — o número diz
   isso.
5. **`GradeRitmica` (ADR-0042), em segunda leitura** — quando o relatório traz
   `grade_ritmica`, mede-se também o **BPM mediano** dela contra o anotado
   (tolerância **5%**, a faixa publicada da grade; a leitura legada acima é
   4%) e o **compasso da grade** contra o **numerador** da anotação. A unidade
   é outra de propósito: a grade conta as **batidas anotadas** (ex.: 6 em
   `6|8`, 6 em `6|4`), enquanto o compostor legado conta semínimas (3 e 6).
   Também se registra `margem_compasso` e se ela passa de 0,06 (o corte
   `GradeRitmica::confiavel`). Sem `grade_ritmica` no relatório, esta leitura
   não é impressa — a régua não inventa uma segunda medida.

A duração anotada é o `Duration` do `metadata.csv` (o áudio original que o
conjunto anotou). O áudio local pode ser um download maior (cauda/vinheta);
o medidor (`scripts/medir-harmonix.sh`) **corta o áudio à duração anotada antes
de chamar o motor**, e a régua também **descarta eventos além dessa duração**
(seções e batidas), para que um relatório antigo ou não cortado não conte a
sobra como falso positivo. O recorte é registrado no resultado (`recorte`).

Entradas: o relatório JSON do motor (`mir <audio> --json`) e o conjunto no
layout original (`segments/`, `beats_and_downbeats/`, `metadata.csv`).

**O áudio não vem no conjunto.** Sem o par áudio + anotação não há número: o
comando sai **2** em vez de inventar. O leitor é provado por `--autoteste` e
pelas fixtures em `tools/fixtures/harmonix/`.

  uso: tools/regua_estrutura.py --harmonix DIR --faixa NOME --relatorio R.json
       tools/regua_estrutura.py --harmonix DIR --lote DIR_DE_RELATORIOS
       tools/regua_estrutura.py --autoteste

Sai 0 quando as medidas foram calculadas, 2 quando falta arquivo.
Só depende da biblioteca padrão: roda no `ci-local`.
"""

from __future__ import annotations

import argparse
import csv
import json
import sys
import tempfile
from pathlib import Path

TOLERANCIA_S = 3.0
TOLERANCIA_BATIDA_S = 0.07
TOLERANCIA_BPM = 0.04  # 4%: a mesma faixa dos testes de andamento
TOLERANCIA_BPM_GRADE = 0.05  # 5%: faixa publicada da GradeRitmica (ADR-0042)
MARGEM_MINIMA_GRADE = 0.06  # GradeRitmica::confiavel (compasso)
DOBRAS = (0.5, 1.0, 2.0)


def ler_segmentos(caminho: Path) -> list[tuple[float, str]]:
    """`[(t, rótulo)]`. O `end` final não é fronteira de estrutura — é o fim."""
    segmentos: list[tuple[float, str]] = []
    for linha in caminho.read_text().splitlines():
        partes = linha.split()
        if len(partes) < 2:
            continue
        rotulo = " ".join(partes[1:])
        if rotulo == "end":
            continue
        segmentos.append((float(partes[0]), rotulo))
    return segmentos


def ler_batidas(caminho: Path) -> list[tuple[float, int, int]]:
    """`[(t, posição_no_compasso, compasso)]`."""
    batidas: list[tuple[float, int, int]] = []
    for linha in caminho.read_text().splitlines():
        partes = linha.split()
        if len(partes) < 3:
            continue
        batidas.append((float(partes[0]), int(partes[1]), int(partes[2])))
    return batidas


def ler_meta(caminho: Path, faixa: str) -> dict[str, str] | None:
    with caminho.open(newline="") as arquivo:
        for linha in csv.DictReader(arquivo):
            if linha.get("File") == faixa:
                return dict(linha)
    return None


def duracao_anotada(meta: dict[str, str]) -> float | None:
    """`Duration` do conjunto em segundos; `None` quando ausente/inválida.

    É o comprimento do áudio original que as anotações descrevem. O download
    local (YouTube) pode trazer cauda/vinheta além disto.
    """
    bruto = (meta.get("Duration") or "").strip()
    if not bruto:
        return None
    try:
        valor = float(bruto)
    except ValueError:
        return None
    return valor if valor > 0 else None


def recortar_relatorio(
    relatorio: dict, limite_s: float | None
) -> tuple[dict, dict[str, object]]:
    """Copia o relatório descartando eventos **depois** da duração anotada.

    Não altera o dicionário recebido. Devolve `(relatorio_recortado, recorte)`:
    seções cujo início passa do limite e batidas além do limite saem; o `bpm` e
    o `compasso` são escalares e ficam como o motor os mediu. Sem `Duration`
    válida, nada é recortado (compatibilidade com metadados mínimos).
    """
    secoes_orig = relatorio.get("sections") or []
    tempo_orig = relatorio.get("tempo") or {}
    batidas_orig = tempo_orig.get("batidas_s") or []
    info: dict[str, object] = {
        "duracao_anotada_s": limite_s,
        "duracao_relatorio_s": (relatorio.get("audio") or {}).get("duracao_s"),
        "secoes_descartadas": 0,
        "batidas_descartadas": 0,
    }
    if limite_s is None or limite_s <= 0:
        return relatorio, info
    secoes = [
        s for s in secoes_orig if float(s.get("inicio_s", 0.0)) <= limite_s + 1e-6
    ]
    batidas = [t for t in batidas_orig if float(t) <= limite_s + 1e-6]
    info["secoes_descartadas"] = len(secoes_orig) - len(secoes)
    info["batidas_descartadas"] = len(batidas_orig) - len(batidas)
    recortado = dict(relatorio)
    recortado["sections"] = secoes
    tempo = dict(tempo_orig)
    tempo["batidas_s"] = batidas
    recortado["tempo"] = tempo
    return recortado, info


def fronteiras(tempos: list[float]) -> list[float]:
    """Fronteiras para avaliação: sem o 0,0 (início do arquivo)."""
    return sorted(t for t in tempos if t > 1e-6)


def f_medida(
    referencia: list[float], estimada: list[float], tolerancia: float = TOLERANCIA_S
) -> tuple[float, float, float, int]:
    """F-medida de fronteiras com tolerância.

    Uma fronteira estimada acerta se estiver a ≤ `tolerancia` de uma de
    referência; cada fronteira de referência só pode ser usada uma vez. Devolve
    `(precisao, revocacao, f, acertos)`.
    """
    livre = list(referencia)
    acertos = 0
    for e in estimada:
        perto = [r for r in livre if abs(r - e) <= tolerancia]
        if perto:
            livre.remove(min(perto, key=lambda r: abs(r - e)))
            acertos += 1
    precisao = acertos / len(estimada) if estimada else 0.0
    revocacao = acertos / len(referencia) if referencia else 0.0
    f = (
        2 * precisao * revocacao / (precisao + revocacao)
        if (precisao + revocacao) > 0
        else 0.0
    )
    return precisao, revocacao, f, acertos


def nivel_do_compasso(estimado: object, referencia: int | None) -> str:
    """`exato` | `mesmo nível` | `outro`.

    **Mesmo nível** é quando a barra medida é a anotada ou um múltiplo inteiro
    dela (2 × 4): o áudio não separa 2/4 de 4/4 com acento a cada dois tempos, e
    o motor declara a ambiguidade em `nivel_ambiguo`. Não conta como acerto do
    nome — conta como **nível** certo, e aparece separado.
    """
    if not isinstance(estimado, int) or not referencia:
        return "outro"
    if estimado == referencia:
        return "exato"
    if referencia % estimado == 0 or estimado % referencia == 0:
        return "mesmo nível"
    return "outro"


def comparar_bpm(
    estimado: float, referencia: float, tolerancia: float = TOLERANCIA_BPM
) -> tuple[bool, float, float]:
    """`(acertou, erro_relativo, dobra)`. A dobra que minimiza o erro é aplicada."""
    melhor = (float("inf"), 1.0)
    for dobra in DOBRAS:
        erro = abs(estimado / (referencia * dobra) - 1.0)
        if erro < melhor[0]:
            melhor = (erro, dobra)
    erro, dobra = melhor
    return erro <= tolerancia, erro, dobra


def compasso_em_seminimas(texto: str) -> int | None:
    """Comprimento do compasso **em semínimas**: `4|4` → 4, `3|4` → 3, `6|8` → 3.

    É a unidade da batida do motor. `6|8` tem 6 colcheias = 3 semínimas; comparar
    6 com 3 seria comparar colcheia com semínima.
    """
    if "|" not in texto:
        return None
    try:
        numerador, denominador = (int(p) for p in texto.split("|", 1))
    except ValueError:
        return None
    if denominador <= 0:
        return None
    return numerador * 4 // denominador


def batidas_por_compasso(texto: str) -> int | None:
    """**Batidas anotadas** por compasso = numerador (`6|8` → 6, `4|4` → 4).

    É a unidade da `GradeRitmica` contra as anotações de batida do Harmonix
    (as posições 1..N do arquivo `beats_and_downbeats`). Diferente da
    semínima usada no compasso legado — por isso as duas leituras têm campos
    e referências próprios.
    """
    if "|" not in texto:
        return None
    try:
        numerador, denominador = (int(p) for p in texto.split("|", 1))
    except ValueError:
        return None
    if numerador <= 0 or denominador <= 0:
        return None
    return numerador


def downbeats_do_compasso(relatorio: dict) -> list[float]:
    """Downbeats **derivados** do compasso: as batidas que caem no início do ciclo.

    Não é detector próprio: parte das batidas que o motor já detectou e marca as
    que estão a ≤ 70 ms de `inicio_s + k × compasso_s`. Assim não aparece um
    downbeat fantasma depois da última batida (medido no autoteste: derivar só
    pelo período criava um a mais no fim e derrubava a F para 0,80).
    """
    c = relatorio.get("compasso") or {}
    inicio = c.get("inicio_s")
    periodo = c.get("compasso_s")
    batidas = [float(t) for t in (relatorio.get("tempo") or {}).get("batidas_s") or []]
    if inicio is None or not periodo or periodo <= 0 or not batidas:
        return []
    inicio = float(inicio)
    periodo = float(periodo)
    saida = []
    for t in batidas:
        ciclo = round((t - inicio) / periodo)
        if abs(t - (inicio + ciclo * periodo)) <= TOLERANCIA_BATIDA_S:
            saida.append(t)
    return saida


def avaliar(
    relatorio: dict,
    segmentos: Path,
    meta: dict[str, str],
    batidas: Path | None = None,
) -> dict[str, object]:
    rel_avaliado, recorte = recortar_relatorio(relatorio, duracao_anotada(meta))
    secao = rel_avaliado.get("sections") or []
    inicios = [float(s.get("inicio_s", 0.0)) for s in secao]
    referencia = fronteiras([t for t, _ in ler_segmentos(segmentos)])
    estimada = fronteiras(inicios)
    precisao, revocacao, f, acertos = f_medida(referencia, estimada)

    bpm_ref = float(meta.get("BPM", "nan"))
    bpm_est = float((rel_avaliado.get("tempo") or {}).get("bpm", "nan"))
    bpm_ok, bpm_erro, bpm_dobra = comparar_bpm(bpm_est, bpm_ref)

    compasso_ref = compasso_em_seminimas(meta.get("Time Signature", ""))
    compasso_est = (rel_avaliado.get("compasso") or {}).get("batidas_por_compasso")

    resultado: dict[str, object] = {
        "recorte": recorte,
        "fronteiras": {
            "referencia": len(referencia),
            "estimadas": len(estimada),
            "acertos": acertos,
            "precisao": precisao,
            "revocacao": revocacao,
            "f": f,
            "tolerancia_s": TOLERANCIA_S,
        },
        "bpm": {
            "referencia": bpm_ref,
            "estimado": bpm_est,
            "erro_relativo": bpm_erro,
            "dobra": bpm_dobra,
            "acertou": bpm_ok,
        },
        "compasso": {
            "referencia": compasso_ref,
            "assinatura": meta.get("Time Signature", ""),
            "nivel": nivel_do_compasso(compasso_est, compasso_ref),
            "ambiguo": bool((rel_avaliado.get("compasso") or {}).get("nivel_ambiguo")),
            "estimado": compasso_est,
            "acertou": compasso_ref is not None and compasso_est == compasso_ref,
        },
    }

    if batidas is not None and batidas.is_file():
        anotadas = ler_batidas(batidas)
        ref_batidas = [t for t, _, _ in anotadas]
        ref_down = [t for t, pos, _ in anotadas if pos == 1]
        est_batidas = [
            float(t) for t in (rel_avaliado.get("tempo") or {}).get("batidas_s") or []
        ]
        est_down = downbeats_do_compasso(rel_avaliado)
        _, _, f_bat, acertos_bat = f_medida(ref_batidas, est_batidas, TOLERANCIA_BATIDA_S)
        _, _, f_down, acertos_down = f_medida(ref_down, est_down, TOLERANCIA_BATIDA_S)
        resultado["batidas"] = {
            "referencia": len(ref_batidas),
            "estimadas": len(est_batidas),
            "acertos": acertos_bat,
            "f": f_bat,
        }
        resultado["downbeats"] = {
            "referencia": len(ref_down),
            "estimados": len(est_down),
            "acertos": acertos_down,
            "f": f_down,
            "derivado_do_compasso": True,
        }
    grade = rel_avaliado.get("grade_ritmica")
    if isinstance(grade, dict) and grade.get("batidas_por_compasso"):
        grade_bpm = float(grade.get("bpm_mediano", "nan"))
        grade_ok, grade_erro, grade_dobra = comparar_bpm(
            grade_bpm, bpm_ref, TOLERANCIA_BPM_GRADE
        )
        grade_comp_ref = batidas_por_compasso(meta.get("Time Signature", ""))
        grade_comp_est = grade.get("batidas_por_compasso")
        margem = float(grade.get("margem_compasso", 0.0))
        resultado["grade"] = {
            "bpm": {
                "referencia": bpm_ref,
                "estimado": grade_bpm,
                "erro_relativo": grade_erro,
                "dobra": grade_dobra,
                "acertou": grade_ok,
                "tolerancia": TOLERANCIA_BPM_GRADE,
            },
            "compasso": {
                "referencia": grade_comp_ref,
                "unidade": "batidas anotadas (numerador)",
                "estimado": grade_comp_est,
                "acertou": grade_comp_ref is not None and grade_comp_est == grade_comp_ref,
            },
            "margem": margem,
            "confiavel": margem >= MARGEM_MINIMA_GRADE,
        }
    return resultado


def imprimir(resultado: dict[str, object]) -> None:
    f = resultado["fronteiras"]  # type: ignore[assignment]
    b = resultado["bpm"]  # type: ignore[assignment]
    c = resultado["compasso"]  # type: ignore[assignment]
    print(
        f"fronteiras: F {f['f']:.2f} "
        f"(precisão {f['precisao']:.2f} × revocação {f['revocacao']:.2f}, "
        f"{f['acertos']}/{f['referencia']} com ±{f['tolerancia_s']:.0f} s, "
        f"{f['estimadas']} estimadas)"
    )
    print(
        f"BPM: motor {b['estimado']:.1f} · anotação {b['referencia']:.0f} · "
        f"erro {b['erro_relativo'] * 100:.1f}% · dobra {b['dobra']:g}× · "
        f"{'acertou' if b['acertou'] else 'errou'}"
    )
    print(
        f"compasso: motor {c['estimado']} · anotação {c['referencia']} · "
        f"{'acertou' if c['acertou'] else 'errou'}"
        + ("" if c["nivel"] == "exato" else f" ({c['nivel']})")
        + (" · motor declara ambiguidade de nível" if c["ambiguo"] else "")
    )
    grade = resultado.get("grade")
    if isinstance(grade, dict):
        gb = grade["bpm"]  # type: ignore[index]
        gc = grade["compasso"]  # type: ignore[index]
        print(
            f"grade: BPM {gb['estimado']:.1f}/{gb['referencia']:.0f} · "
            f"erro {gb['erro_relativo'] * 100:.1f}% · dobra {gb['dobra']:g}× · "
            f"{'acertou' if gb['acertou'] else 'errou'} · "
            f"compasso {gc['estimado']}/{gc['referencia']} "
            f"{'acertou' if gc['acertou'] else 'errou'} (batidas anotadas) · "
            f"margem {grade['margem']:.3f} "
            f"({'confiável' if grade['confiavel'] else 'fraca'})"
        )
    recorte = resultado.get("recorte") or {}
    if recorte.get("secoes_descartadas") or recorte.get("batidas_descartadas"):
        print(
            f"recorte: {recorte.get('secoes_descartadas')} seção(ões) e "
            f"{recorte.get('batidas_descartadas')} batida(s) além da duração anotada "
            f"({recorte.get('duracao_anotada_s'):.1f} s; relatório "
            f"{(recorte.get('duracao_relatorio_s') or 0):.1f} s)"
        )
    if "batidas" in resultado:
        bat = resultado["batidas"]
        down = resultado["downbeats"]
        print(
            f"batidas: F {bat['f']:.2f} ({bat['acertos']}/{bat['referencia']} com "
            f"±{TOLERANCIA_BATIDA_S * 1000:.0f} ms, {bat['estimadas']} estimadas)"
        )
        print(
            f"downbeats: F {down['f']:.2f} ({down['acertos']}/{down['referencia']}; "
            "derivados do compasso)"
        )


def avaliar_conjunto(harmonix: Path, faixa: str, relatorio: Path) -> int:
    segmentos = harmonix / "segments" / f"{faixa}.txt"
    meta_csv = harmonix / "metadata.csv"
    for caminho in (segmentos, meta_csv, relatorio):
        if not caminho.is_file():
            print(f"ERRO: falta {caminho} — sem isso não há número", file=sys.stderr)
            return 2
    meta = ler_meta(meta_csv, faixa)
    if meta is None:
        print(f"ERRO: a faixa {faixa} não está em {meta_csv}", file=sys.stderr)
        return 2
    try:
        dados = json.loads(relatorio.read_text())
    except json.JSONDecodeError as erro:
        print(f"ERRO: relatório inválido: {erro}", file=sys.stderr)
        return 2
    imprimir(avaliar(dados, segmentos, meta, harmonix / "beats_and_downbeats" / f"{faixa}.txt"))
    return 0


def resumo_lote(harmonix: Path, relatorios: Path) -> int:
    """Avalia todos os `<id>.json` do diretório contra o conjunto e resume."""
    avaliados: list[tuple[str, dict[str, object]]] = []
    for json_arquivo in sorted(relatorios.glob("*.json")):
        faixa = json_arquivo.stem
        segmentos = harmonix / "segments" / f"{faixa}.txt"
        meta = ler_meta(harmonix / "metadata.csv", faixa)
        if meta is None or not segmentos.is_file():
            print(f"  · {faixa}: sem anotação no conjunto — pulada")
            continue
        try:
            dados = json.loads(json_arquivo.read_text())
        except json.JSONDecodeError as erro:
            print(f"  · {faixa}: relatório inválido ({erro}) — pulada")
            continue
        resultado = avaliar(
            dados,
            segmentos,
            meta,
            harmonix / "beats_and_downbeats" / f"{faixa}.txt",
        )
        avaliados.append((faixa, resultado))
        f = resultado["fronteiras"]
        b = resultado["bpm"]
        c = resultado["compasso"]
        print(
            f"  {faixa:<26} F {f['f']:.2f}  BPM {b['estimado']:6.1f}/{b['referencia']:.0f}"
            f" ({'ok' if b['acertou'] else 'errou'}{'' if b['dobra'] == 1.0 else f', {b['dobra']:g}×'})"
            f"  compasso {c['estimado']}/{c['referencia']} {'ok' if c['acertou'] else 'errou'}"
        )

    if not avaliados:
        print(
            f"nada a medir: nenhum relatório de faixa anotada em {relatorios}",
            file=sys.stderr,
        )
        return 2

    def media(valor: object) -> float:
        numeros = [v for v in valor if isinstance(v, (int, float))]  # type: ignore[union-attr]
        return sum(numeros) / len(numeros) if numeros else 0.0

    f_fronteira = media([r["fronteiras"]["f"] for _, r in avaliados])
    bpm_ok = sum(1 for _, r in avaliados if r["bpm"]["acertou"])
    compasso_ok = sum(1 for _, r in avaliados if r["compasso"]["acertou"])
    compasso_nivel = sum(
        1 for _, r in avaliados if r["compasso"]["nivel"] in ("exato", "mesmo nível")
    )
    ambiguos = sum(1 for _, r in avaliados if r["compasso"]["ambiguo"])
    com_batida = [(n, r) for n, r in avaliados if "batidas" in r]
    f_batida = media([r["batidas"]["f"] for _, r in com_batida])
    f_down = media([r["downbeats"]["f"] for _, r in com_batida])
    dobras: dict[float, int] = {}
    for _, r in avaliados:
        dobras[r["bpm"]["dobra"]] = dobras.get(r["bpm"]["dobra"], 0) + 1
    print(
        f"\n{len(avaliados)} faixa(s) · F fronteiras {f_fronteira:.2f} · "
        f"BPM {bpm_ok}/{len(avaliados)} · compasso {compasso_ok}/{len(avaliados)}"
        f" (nível {compasso_nivel}/{len(avaliados)}, ambiguidade declarada em {ambiguos})"
        + (f" · F batidas {f_batida:.2f} · F downbeats {f_down:.2f}" if com_batida else "")
    )
    print(
        "dobras do BPM: "
        + ", ".join(f"{d:g}× em {n}" for d, n in sorted(dobras.items()))
    )
    com_grade = [(n, r["grade"]) for n, r in avaliados if isinstance(r.get("grade"), dict)]
    if com_grade:
        g_bpm_ok = sum(1 for _, g in com_grade if g["bpm"]["acertou"])  # type: ignore[index]
        g_comp_ok = sum(1 for _, g in com_grade if g["compasso"]["acertou"])  # type: ignore[index]
        g_conf = sum(1 for _, g in com_grade if g["confiavel"])  # type: ignore[index]
        g_dobras: dict[float, int] = {}
        for _, g in com_grade:
            d = g["bpm"]["dobra"]  # type: ignore[index]
            g_dobras[d] = g_dobras.get(d, 0) + 1
        divergentes = [
            f"{n} {g['compasso']['estimado']}×{g['compasso']['referencia']}"  # type: ignore[index]
            for n, g in com_grade
            if not g["compasso"]["acertou"]  # type: ignore[index]
        ]
        print(
            f"grade ({len(com_grade)} faixa(s), ±{TOLERANCIA_BPM_GRADE * 100:.0f}% no BPM, "
            f"compasso em batidas anotadas): BPM {g_bpm_ok}/{len(com_grade)} · "
            f"compasso {g_comp_ok}/{len(com_grade)} · "
            f"confiável (margem ≥ {MARGEM_MINIMA_GRADE:.2f}) {g_conf}/{len(com_grade)}"
            + (f" · compassos divergentes: {', '.join(divergentes)}" if divergentes else "")
        )
        print(
            "dobras do BPM (grade): "
            + ", ".join(f"{d:g}× em {n}" for d, n in sorted(g_dobras.items()))
        )
    return 0


def autoteste() -> int:
    """As três medidas nos **dois sentidos**, com anotação e relatório de verdade."""
    falhas = 0
    checagens = 0

    def checar(nome: str, obtido: object, esperado: object) -> None:
        nonlocal falhas, checagens
        checagens += 1
        if obtido != esperado:
            falhas += 1
            print(f"✘ {nome}: esperado {esperado!r}, veio {obtido!r}")

    with tempfile.TemporaryDirectory() as tmp:
        raiz = Path(tmp)
        anotacao = raiz / "segments.txt"
        anotacao.write_text(
            "0.0 intro\n10.0 verse\n30.0 chorus\n50.0 verse\n70.0 chorus\n90.0 end\n"
        )
        ref = fronteiras([t for t, _ in ler_segmentos(anotacao)])
        checar("leitor descarta o início e o fim", ref, [10.0, 30.0, 50.0, 70.0])

        def relatorio(inicios: list[float], bpm: float, compasso: int) -> dict:
            return {
                "sections": [{"inicio_s": t} for t in inicios],
                "tempo": {"bpm": bpm},
                "compasso": {"batidas_por_compasso": compasso},
            }

        meta = {"BPM": "120", "Time Signature": "4|4"}

        # 1) idêntico acerta tudo
        r = avaliar(relatorio([0.0, 10.0, 30.0, 50.0, 70.0], 120.0, 4), anotacao, meta)
        checar("idêntico: F", r["fronteiras"]["f"], 1.0)
        checar("idêntico: BPM", r["bpm"]["acertou"], True)
        checar("idêntico: compasso", r["compasso"]["acertou"], True)

        # 2) deslocamento dentro da tolerância ainda acerta
        r = avaliar(relatorio([0.0, 12.0, 32.0, 52.0, 68.0], 120.0, 4), anotacao, meta)
        checar("±2 s: F", r["fronteiras"]["f"], 1.0)

        # 3) deslocamento fora da tolerância não acerta
        r = avaliar(relatorio([0.0, 14.0, 34.0, 54.0, 74.0], 120.0, 4), anotacao, meta)
        checar("±4 s: F", r["fronteiras"]["f"], 0.0)

        # 4) oitava não é erro de andamento — mas fica declarada
        r = avaliar(relatorio([0.0, 10.0], 240.0, 4), anotacao, meta)
        checar("dobro do BPM acerta", r["bpm"]["acertou"], True)
        checar("dobro do BPM declara a dobra", r["bpm"]["dobra"], 2.0)
        r = avaliar(relatorio([0.0, 10.0], 60.0, 4), anotacao, meta)
        checar("metade do BPM acerta", r["bpm"]["acertou"], True)
        checar("metade do BPM declara a dobra", r["bpm"]["dobra"], 0.5)

        # 5) erro real de andamento não acerta
        r = avaliar(relatorio([0.0, 10.0], 100.0, 4), anotacao, meta)
        checar("BPM 6,7% fora erra", r["bpm"]["acertou"], False)

        # 6) compasso: a unidade é a semínima — 6|8 vale 3, não 6
        checar("6|8 em semínimas", compasso_em_seminimas("6|8"), 3)
        checar("3|4 em semínimas", compasso_em_seminimas("3|4"), 3)
        checar("6|4 em semínimas", compasso_em_seminimas("6|4"), 6)
        r = avaliar(relatorio([0.0, 10.0], 120.0, 3), anotacao, {"BPM": "240", "Time Signature": "6|8"})
        checar("3 batidas acertam 6|8", r["compasso"]["acertou"], True)

        # 7) compasso errado não acerta
        r = avaliar(relatorio([0.0, 10.0], 120.0, 3), anotacao, meta)
        checar("compasso 3 × 4 erra", r["compasso"]["acertou"], False)
        checar("3 é meio nível de 6", nivel_do_compasso(3, 6), "mesmo nível")
        checar("2 é meio nível de 4", nivel_do_compasso(2, 4), "mesmo nível")
        checar("5 não é nível de 4", nivel_do_compasso(5, 4), "outro")
        checar("4 é exato de 4", nivel_do_compasso(4, 4), "exato")
        checar("6|8 em batidas anotadas (numerador)", batidas_por_compasso("6|8"), 6)
        checar("6|4 em batidas anotadas (numerador)", batidas_por_compasso("6|4"), 6)

        # 6b) GradeRitmica: medida própria (BPM ±5%, compasso em batidas anotadas)
        r_sem = avaliar(relatorio([0.0, 10.0], 120.0, 4), anotacao, meta)
        checar("sem grade não inventa leitura", "grade" in r_sem, False)
        com_grade = relatorio([0.0, 10.0], 120.0, 4)
        com_grade["grade_ritmica"] = {
            "bpm_mediano": 120.0,
            "batidas_por_compasso": 4,
            "margem_compasso": 0.10,
        }
        r = avaliar(com_grade, anotacao, meta)
        checar("grade: BPM acerta", r["grade"]["bpm"]["acertou"], True)
        checar("grade: compasso acerta", r["grade"]["compasso"]["acertou"], True)
        checar("grade: confiável pela margem", r["grade"]["confiavel"], True)
        com_grade["grade_ritmica"] = {
            "bpm_mediano": 150.0,
            "batidas_por_compasso": 3,
            "margem_compasso": 0.03,
        }
        r = avaliar(com_grade, anotacao, meta)
        checar("grade: BPM fora de 5% erra", r["grade"]["bpm"]["acertou"], False)
        checar("grade: compasso 3 × 4 erra", r["grade"]["compasso"]["acertou"], False)
        checar("grade: margem fraca não é confiável", r["grade"]["confiavel"], False)

        # 7) batidas e downbeats, nos dois sentidos
        beats = raiz / "beats.txt"
        beats.write_text(
            "\n".join(
                f"{t:.3f}\t{pos}\t{1 + i // 4}" for i, (t, pos) in enumerate(
                    [(0.5 + 0.5 * k, 1 + k % 4) for k in range(8)]
                )
            )
        )
        exato = [0.5 + 0.5 * k for k in range(8)]
        r = avaliar(
            {
                "sections": [{"inicio_s": 0.0}],
                "tempo": {"bpm": 120.0, "batidas_s": exato},
                "compasso": {"batidas_por_compasso": 4, "inicio_s": 0.5, "compasso_s": 2.0},
                "audio": {"duracao_s": 4.5},
            },
            anotacao,
            meta,
            beats,
        )
        checar("batidas: F idêntica", r["batidas"]["f"], 1.0)
        checar("downbeats: F idêntica", r["downbeats"]["f"], 1.0)
        r = avaliar(
            {
                "sections": [{"inicio_s": 0.0}],
                "tempo": {"bpm": 120.0, "batidas_s": [t + 0.2 for t in exato]},
                "compasso": {"batidas_por_compasso": 4, "inicio_s": 0.7, "compasso_s": 2.0},
                "audio": {"duracao_s": 4.7},
            },
            anotacao,
            meta,
            beats,
        )
        checar("batidas 200 ms fora: F 0", r["batidas"]["f"], 0.0)
        checar("downbeats 200 ms fora: F 0", r["downbeats"]["f"], 0.0)

        # 8) duração anotada: seções e batidas além do `Duration` não contam
        curta = raiz / "curta.txt"
        curta.write_text("0.0 intro\n1.0 verse\n1.2 end\n")
        beats_curta = raiz / "beats_curta.txt"
        beats_curta.write_text("0.5\t1\t1\n1.0\t2\t1\n")
        meta_dur = {"BPM": "120", "Time Signature": "4|4", "Duration": "1.2"}
        r = avaliar(
            {
                "audio": {"duracao_s": 5.0},
                "sections": [{"inicio_s": 1.0}, {"inicio_s": 4.0}, {"inicio_s": 4.5}],
                "tempo": {"bpm": 120.0, "batidas_s": [0.5, 1.0, 2.0, 3.0]},
                "compasso": {
                    "batidas_por_compasso": 4,
                    "inicio_s": 0.5,
                    "compasso_s": 2.0,
                },
            },
            curta,
            meta_dur,
            beats_curta,
        )
        checar("recorte: F fronteiras após descartar além de Duration", r["fronteiras"]["f"], 1.0)
        checar("recorte: F batidas após descartar além de Duration", r["batidas"]["f"], 1.0)
        checar("recorte: seções descartadas", r["recorte"]["secoes_descartadas"], 2)
        checar("recorte: batidas descartadas", r["recorte"]["batidas_descartadas"], 2)
        # sem Duration válida não recorta (compatibilidade)
        r = avaliar(
            {
                "sections": [{"inicio_s": 1.0}, {"inicio_s": 4.0}],
                "tempo": {"bpm": 120.0, "batidas_s": [0.5, 1.0]},
                "compasso": {"batidas_por_compasso": 4},
            },
            curta,
            {"BPM": "120", "Time Signature": "4|4"},
            beats_curta,
        )
        checar("sem Duration: não recorta", r["recorte"]["secoes_descartadas"], 0)

        # 9) as fixtures reais do Harmonix são lidas
        fixture = Path(__file__).resolve().parent / "fixtures" / "harmonix"
        segs = ler_segmentos(fixture / "segments" / "0004_abc.txt")
        checar("fixture: segmentos (sem o end)", len(segs), 9)
        checar("fixture: primeira fronteira", segs[1][0], 2.666656)
        batidas = ler_batidas(fixture / "beats_and_downbeats" / "0004_abc.txt")
        checar("fixture: batidas", len(batidas), 12)
        checar("fixture: downbeats", sum(1 for _, pos, _ in batidas if pos == 1), 3)
        linha = ler_meta(fixture / "metadata.csv", "0004_abc")
        checar("fixture: BPM", linha["BPM"] if linha else None, "94")
        checar("fixture: compasso", compasso_em_seminimas(linha["Time Signature"]) if linha else None, 4)
        # identidade contra a própria anotação: 1,0
        r = avaliar(relatorio([t for t, _ in segs], 94.0, 4),
                    fixture / "segments" / "0004_abc.txt", linha or {})
        checar("fixture: F contra si mesma", r["fronteiras"]["f"], 1.0)

    if falhas == 0:
        print(f"autoteste: {checagens} checagens, todas como esperado")
    return 1 if falhas else 0


def main() -> int:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("--harmonix", help="diretório do conjunto (segments/, beats_and_downbeats/, metadata.csv)")
    ap.add_argument("--faixa", help="nome da faixa no conjunto (ex.: 0004_abc)")
    ap.add_argument("--relatorio", help="JSON do motor: mir <audio> --json")
    ap.add_argument("--lote", help="diretório de relatórios `<faixa>.json` a avaliar em conjunto")
    ap.add_argument("--autoteste", action="store_true", help="mede a régua nos dois sentidos")
    args = ap.parse_args()

    if args.autoteste:
        return autoteste()
    if args.lote:
        if not args.harmonix:
            ap.error("--lote exige --harmonix")
        return resumo_lote(Path(args.harmonix), Path(args.lote))
    if not (args.harmonix and args.faixa and args.relatorio):
        ap.error("informe --harmonix, --faixa e --relatorio (ou use --autoteste)")
    return avaliar_conjunto(Path(args.harmonix), args.faixa, Path(args.relatorio))


if __name__ == "__main__":
    sys.exit(main())
