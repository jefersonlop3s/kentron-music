#!/usr/bin/env python3
"""Gera o gabarito próprio de notas polifônicas a partir das amostras reais de piano.

Uso:
    python3 tools/bench/polifonia.py --cromatico <sampletank_cromatico_A-1_C7_dry.wav> --saida <dir>

O arquivo de entrada é o WAV cromático A-1..C7 do SampleTank gravado pelo dono
(`~/Music/kentron-amostras/piano_capturas/`) — **não** é versionado. O script
corta notas isoladas reais dele, remonta quatro trechos com **partitura
conhecida** (5/4, 4/4, notas isoladas, 5/4 com ruído leve) e grava `a..d.wav`
com os respectivos `a..d.json` (`[{start, end, midi}]`). A avaliação é feita
pelo exemplo Rust `medir_polifonia` (mesma altura, ataque a ≤ 50 ms).

Dependências: numpy e soundfile (ver tools/bench/README.md).
"""
import argparse
import json
import os
import random
import sys

import numpy as np
import soundfile as sf

# Segmentos (início, fim em segundos) das notas detectadas no WAV cromático
# (MIDI 21..80; medida por RMS quebrada em 2026-12-16).
SEGS = {
    36: (68.98, 72.01), 40: (82.77, 85.48), 43: (92.89, 95.78),
    48: (110.10, 113.03), 50: (117.08, 119.39), 52: (124.15, 126.51),
    53: (127.62, 129.68), 55: (134.57, 137.17), 57: (141.38, 143.97),
    59: (148.44, 151.16), 60: (151.96, 154.70), 62: (158.91, 161.90),
    64: (166.34, 169.34), 65: (170.03, 173.00), 67: (177.36, 180.25),
    69: (184.45, 186.13), 71: (191.67, 194.10), 72: (195.22, 197.26),
    76: (212.84, 215.78), 79: (220.30, 221.62),
}


class Fonte:
    def __init__(self, caminho):
        dados, self.sr = sf.read(caminho, always_2d=True)
        self.mono = dados.mean(axis=1)

    def amostra(self, midi, dur, ganho=0.04):
        a, b = SEGS[midi]
        inicio = int(a * self.sr)
        n = int(min(dur + 0.1, b - a) * self.sr)
        s = self.mono[inicio:inicio + n].copy()
        f = int(0.03 * self.sr)
        if len(s) > f:
            s[-f:] *= np.linspace(1.0, 0.0, f)
        rms = np.sqrt(np.mean(s ** 2)) + 1e-9
        return s / rms * ganho


def render(fonte, score, duracao, ruido=0.0, semente=0):
    saida = np.zeros(int(duracao * fonte.sr))
    for t, d, m, g in score:
        s = fonte.amostra(m, d)
        i0 = int(t * fonte.sr)
        i1 = min(len(saida), i0 + len(s))
        if i1 > i0:
            saida[i0:i1] += s[: i1 - i0] * g
    if ruido > 0:
        rng = np.random.default_rng(semente)
        saida += rng.normal(0.0, ruido, len(saida))
    saida = saida / (np.abs(saida).max() + 1e-9) * 0.85
    return saida


def salvar(dir_saida, nome, fonte, saida, score):
    sf.write(
        os.path.join(dir_saida, f"{nome}.wav"),
        np.stack([saida, saida], axis=1),
        fonte.sr,
        subtype="PCM_16",
    )
    verdade = [{"start": t, "end": round(t + d, 4), "midi": m} for t, d, m, _ in score]
    with open(os.path.join(dir_saida, f"{nome}.json"), "w", encoding="utf-8") as f:
        json.dump(verdade, f, indent=1)


def benchmark_a(fonte):
    bpm, beat, bar = 120, 0.5, 2.5
    score = []
    def add(t, d, m, g=1.0):
        score.append((round(t, 4), round(d, 4), m, g))
    for m in (48, 52, 55): add(0.0, 1.45, m, 0.55)
    for t, d, m in [(0.5, 0.38, 67), (1.0, 0.38, 69), (1.5, 0.38, 67), (2.0, 0.38, 64)]: add(t, d, m)
    for m in (50, 53, 57): add(bar, 1.45, m, 0.55)
    for t, d, m in [(3.0, 0.38, 65), (3.5, 0.38, 64), (4.0, 0.38, 62), (4.5, 0.38, 60)]: add(t, d, m)
    for m in (48, 52, 55, 60): add(2 * bar, 1.2, m, 0.5)
    for t, d, m in [(5.0, 0.45, 76), (6.0, 0.38, 67), (6.5, 0.38, 72)]: add(t, d, m)
    for m in (55, 59, 62): add(3 * bar, 1.45, m, 0.55)
    for t, d, m in [(8.0, 0.38, 67), (8.5, 0.38, 71), (9.0, 0.38, 69), (9.5, 0.38, 67)]: add(t, d, m)
    return score, 10.5, 0.0, 0


def benchmark_b(fonte):
    beat, bar = 60 / 90, 4 * 60 / 90
    score = []
    def add(t, d, m, g=1.0):
        score.append((round(t, 4), round(d, 4), m, g))
    for m in (53, 57, 60): add(0.0, 1.9, m, 0.5)
    for t, m in [(0.667, 72), (1.0, 69), (1.333, 65)]: add(t, 0.28, m, 0.95)
    for m in (55, 59, 62): add(bar, 1.9, m, 0.5)
    for t, m in [(bar + 0.667, 71), (bar + 1.0, 67), (bar + 1.333, 62)]: add(t, 0.28, m, 0.95)
    for m in (57, 60, 64): add(2 * bar, 1.9, m, 0.5)
    for t, d, m in [(2 * bar + 0.5, 0.5, 76), (2 * bar + 0.5, 0.5, 64), (2 * bar + 1.333, 0.5, 69)]: add(t, d, m, 0.9)
    for m in (48, 55, 60, 64): add(3 * bar, 1.9, m, 0.48)
    for i in range(3): add(3 * bar + 0.5 + i * 0.6667, 0.22, 67, 0.95)
    for m in (50, 57, 65): add(4 * bar, 1.6, m, 0.52)
    add(4 * bar, 1.6, 69, 0.85); add(4 * bar, 1.6, 72, 0.7)
    for m in (55, 59, 62): add(5 * bar, 1.4, m, 0.5)
    for t, d, m in [(5 * bar + 0.5, 0.3, 67), (5 * bar + 0.9, 0.3, 71), (5 * bar + 1.3, 0.3, 69)]: add(t, d, m, 0.95)
    for m, g in [(48, 0.7), (52, 0.6), (55, 0.6), (60, 0.55)]:
        add(5 * bar + 1.8, 0.8, m, g)
    return score, 6 * bar + 0.5, 0.0, 0


def benchmark_c(fonte):
    midis = sorted(SEGS)
    random.Random(7).shuffle(midis)
    dur, gap = 0.9, 0.5
    score = []
    for i, m in enumerate(midis):
        t0 = i * (dur + gap) + 0.1
        ganho = 0.7 + 0.3 * ((i % 5) / 4)
        score.append((round(t0, 4), dur, m, ganho))
    total = len(midis) * (dur + gap)
    # O benchmark C encadeia notas isoladas sem mixar: render direto reutiliza
    # `render`, mas cada nota é separada no tempo.
    saida = np.zeros(int(total * fonte.sr))
    for t, d, m, g in score:
        s = fonte.amostra(m, d)
        i0 = int(t * fonte.sr)
        i1 = min(len(saida), i0 + len(s))
        saida[i0:i1] += s[: i1 - i0] * g
    saida = saida / (np.abs(saida).max() + 1e-9) * 0.85
    return score, total, saida


def benchmark_d(fonte):
    beat, bar = 0.6, 5 * 0.6
    score = []
    def add(t, d, m, g=1.0):
        score.append((round(t, 4), round(d, 4), m, g))
    for m in (36, 48, 52, 55): add(0, 1.8, m, 0.45)
    for t, m in [(0.6, 72), (1.2, 76), (1.8, 79), (2.4, 76)]: add(t, 0.35, m, 0.9)
    for m in (43, 55, 59, 62): add(bar, 1.8, m, 0.45)
    for i, m in enumerate([67, 71, 71]): add(bar + 0.6 + i * 0.6, 0.3, m, 0.85)
    for m in (57, 64, 69): add(2 * bar, 2.0, m, 0.45)
    for t, m in [(2 * bar + 0.3, 72), (2 * bar + 0.9, 76), (2 * bar + 1.5, 69)]: add(t, 0.45, m, 0.9)
    for m in (53, 60, 65, 69): add(3 * bar, 1.8, m, 0.42)
    for i, m in enumerate([65, 67, 69, 71, 72]): add(3 * bar + 0.4 + i * 0.35, 0.25, m, 0.9)
    for m in (52, 59, 64): add(4 * bar, 1.8, m, 0.48)
    for i in range(2):
        add(4 * bar + 0.5 + i * 1.0, 0.45, 71, 0.8)
        add(4 * bar + 0.5 + i * 1.0, 0.45, 64, 0.7)
    for m in (43, 55, 59, 62): add(5 * bar, 1.8, m, 0.45)
    for t, d, m in [(5 * bar + 0.5, 0.4, 67), (5 * bar + 1.1, 0.4, 71), (5 * bar + 1.7, 0.4, 69)]: add(t, d, m, 0.9)
    for m in (36, 48, 52, 55, 60): add(6 * bar, 2.0, m, 0.45)
    add(6 * bar + 0.5, 0.6, 72, 0.9); add(6 * bar + 1.3, 0.6, 79, 0.8)
    return score, 7 * bar + 0.5, 0.001, 11


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--cromatico", required=True)
    ap.add_argument("--saida", required=True)
    args = ap.parse_args()
    os.makedirs(args.saida, exist_ok=True)
    fonte = Fonte(args.cromatico)
    for nome, fn, tipo in [
        ("a", benchmark_a, "render"),
        ("b", benchmark_b, "render"),
        ("c", benchmark_c, "especial"),
        ("d", benchmark_d, "render"),
    ]:
        if tipo == "especial":
            score, total, saida = fn(fonte)
            salvar(args.saida, nome, fonte, saida, score)
        elif nome == "d":
            score, total, ruido, semente = fn(fonte)
            saida = render(fonte, score, total, ruido=ruido, semente=semente)
            salvar(args.saida, nome, fonte, saida, score)
        else:
            score, total, _, _ = fn(fonte)
            saida = render(fonte, score, total)
            salvar(args.saida, nome, fonte, saida, score)
        print(f"{nome}: {len(score)} notas · {total:.1f} s")


if __name__ == "__main__":
    sys.exit(main())
