#!/usr/bin/env python3
"""Mede de que é feita a abstenção do baixo por trecho de acorde (E-009 H1).

O `Report` do `mir --json` já traz, para cada trecho de acorde, `confianca`,
`energia` (RMS da banda 40–250 Hz relativo à mediana) e `tonalidade` (fração da
energia sobre os harmônicos da nota). O motor só usa a barra/renomeia com
`confianca >= 0,40` (`baixo::CONFIANCA_MINIMA`). Este script classifica os
trechos **abstidos** (confiança < 0,40, ou sem segmento de baixo) em:

- `sem_grave`: energia < 0,18 — não há acompanhamento no grave (solo/silêncio);
- `tonalidade_baixa`: energia >= 0,18 e tonalidade < 0,30 — há energia, mas a
  fração harmônica é baixa. **No mix isso inclui baixo real misturado**, não só
  bumbo (medido 2026-12-21: tonalidade mediana ~0,22–0,28 em faixas de rock);
  o rótulo é diagnóstico, não prova de bumbo;
- `tonal_incerta`: energia >= 0,18 e tonalidade >= 0,30 — parece baixo, mas a
  confiança por classe ficou abaixo do limiar (candidato a ganho de cobertura).

Os limiares de energia/tonalidade aqui são **diagnósticos** (0,18 é o portão
harmônico já existente; 0,30 separa o tom limpo >0,40 do ruído <0,30 medido em
`baixo::tests::tonalidade_separa_nota_de_ruido`); não mudam o motor. A lição de
2026-12-21 é que a tonalidade sozinha não distingue bumbo de baixo no mix: o
próximo discriminador precisa de timbre/camada (stem), não de outro corte.

Uso:
    python3 tools/bench/medir_abstencao_baixo.py --bin target/release/mir \
        ~/Music/MP3/arquivo.mp3 ~/Music/kentron-inversoes/*.wav
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

LIMIAR_CONFIANCA = 0.40
LIMIAR_ENERGIA = 0.18
LIMIAR_TONALIDADE = 0.30


def analisar(binario: str, arquivo: Path) -> dict | None:
    r = subprocess.run([binario, str(arquivo), "--json"], capture_output=True, text=True)
    if r.returncode != 0:
        print(f"aviso: {arquivo}: {r.stderr.strip()[:200]}", file=sys.stderr)
        return None
    try:
        return json.loads(r.stdout)
    except json.JSONDecodeError:
        print(f"aviso: {arquivo}: JSON inválido", file=sys.stderr)
        return None


def medir_relatorio(rel: dict, contagem: dict) -> None:
    baixo = {round(float(b["inicio_s"]), 3): b for b in rel.get("baixo", [])}
    for trecho in rel.get("chords", []):
        if trecho.get("micro"):
            continue
        contagem["trechos"] += 1
        b = baixo.get(round(float(trecho["inicio_s"]), 3))
        if b is None:
            contagem["sem_leitura"] += 1
            contagem["abstidos"] += 1
            contagem["sem_leitura_energia"] += 1
            continue
        conf = float(b.get("confianca", 0.0))
        energia = float(b.get("energia", 0.0))
        tonalidade = float(b.get("tonalidade", 0.0))
        if conf >= LIMIAR_CONFIANCA:
            contagem["firmes"] += 1
            if b.get("cifra"):
                contagem["com_barra"] += 1
            continue
        contagem["abstidos"] += 1
        if energia < LIMIAR_ENERGIA:
            contagem["sem_grave"] += 1
        elif tonalidade < LIMIAR_TONALIDADE:
            contagem["tonalidade_baixa"] += 1
        else:
            contagem["tonal_incerta"] += 1


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", default="target/release/mir")
    ap.add_argument("arquivos", nargs="+", type=Path)
    args = ap.parse_args()
    chaves = [
        "trechos",
        "firmes",
        "com_barra",
        "abstidos",
        "sem_grave",
        "tonalidade_baixa",
        "tonal_incerta",
        "sem_leitura",
    ]
    contagem = {k: 0 for k in chaves}
    for caminho in args.arquivos:
        rel = analisar(args.bin, caminho)
        if rel is not None:
            medir_relatorio(rel, contagem)
            print(f"{caminho.name}: trechos={len(rel.get('chords', []))} firmes={sum(1 for b in rel.get('baixo', []) if b.get('confianca', 0) >= LIMIAR_CONFIANCA)}")
    total = max(contagem["trechos"], 1)
    print("\nresumo:")
    for k in chaves:
        print(f"  {k:18s} {contagem[k]:6d}  ({100.0 * contagem[k] / total:5.1f}%)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
