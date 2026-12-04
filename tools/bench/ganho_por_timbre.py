#!/usr/bin/env python3
"""ganho_por_timbre.py — o mix ESTÉREO com cada instrumento enfatizado (não stem).

O dono (2026-12-04): em vez de separar (mutar), **enfatizar por ganho** — o alvo
em 1, os outros atenuados (α), a fase/soma do mix preservadas. Para cada fonte
`i`, a máscara é `mask_i = |S_i| / Σ|S_j|`; a saída é
`mix × (mask_alvo + α × (1 − mask_alvo))`, canal a canal (estéreo).

Gera um arquivo por instrumento: `vocals_enfase.wav`, `drums_enfase.wav`,
`bass_enfase.wav`, `guitar_enfase.wav`, `piano_enfase.wav`, `other_enfase.wav`.

Uso:
    ganho_por_timbre.py <original> <pasta-dos-stems> [alfa]
"""
import os
import sys

import librosa
import numpy as np
import soundfile as sf

STEMS = ["vocals", "drums", "bass", "guitar", "piano", "other"]
N_FFT = 2048
HOP = 512


def stft(y):
    return librosa.stft(y, n_fft=N_FFT, hop_length=HOP)


def istft(S, n):
    return librosa.istft(S, hop_length=HOP, length=n)


def main(argv):
    if len(argv) not in (3, 4):
        print(__doc__)
        return 2
    original, pasta = argv[1], argv[2]
    alpha = float(argv[3]) if len(argv) == 4 else 0.2
    sr = 44_100
    mix, _ = librosa.load(original, sr=sr, mono=False)
    if mix.ndim == 1:
        mix = np.stack([mix, mix])
    canais, n = mix.shape
    espectros_mix = [stft(mix[c]) for c in range(canais)]
    fontes = {}
    for s in STEMS:
        p = os.path.join(pasta, s + ".wav")
        if not os.path.isfile(p):
            print(f"erro: falta {p}", file=sys.stderr)
            return 1
        y, _ = librosa.load(p, sr=sr, mono=False)
        if y.ndim == 1:
            y = np.stack([y, y])
        y = y[:canais]
        if y.shape[-1] < n:
            y = np.pad(y, ((0, 0), (0, n - y.shape[-1])))
        fontes[s] = [stft(y[c][:n]) for c in range(canais)]
    soma_mag = [
        sum(np.abs(fontes[s][c]) for s in STEMS) + 1e-9 for c in range(canais)
    ]
    print(f"mix estéreo: {canais} canais, {n / sr:.1f} s | α = {alpha}")
    for alvo in STEMS:
        saida = np.zeros((canais, n))
        energia_alvo = 0.0
        energia_total = 0.0
        for c in range(canais):
            mask = np.abs(fontes[alvo][c]) / soma_mag[c]
            S = espectros_mix[c] * (mask + alpha * (1.0 - mask))
            saida[c] = istft(S, n)
            energia_alvo += float((np.abs(fontes[alvo][c]) ** 2).sum())
            energia_total += float((soma_mag[c] ** 2).sum())
        y = np.clip(saida.T, -1.0, 1.0)
        if alvo == "vocals":
            # A voz é **mono** (centro): soma os canais. O resto fica estéreo.
            y = y.mean(axis=1)
        destino = os.path.join(pasta, f"{alvo}_enfase.wav")
        sf.write(destino, y, sr)
        corr = float(np.corrcoef(mix.T.ravel(), saida.T.ravel())[0, 1])
        fracao = energia_alvo / (energia_total + 1e-12)
        print(
            f"  {alvo:7s} → {os.path.basename(destino)}  "
            f"corr {corr:.3f} | fração do alvo ~{fracao:.3f}"
        )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
