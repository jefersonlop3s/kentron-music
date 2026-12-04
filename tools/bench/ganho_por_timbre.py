#!/usr/bin/env python3
"""ganho_por_timbre.py — o mix com o alvo enfatizado (máscara suave), não um stem.

O dono (2026-12-04): *"em vez de separar as stems, aumentar o volume daquela
frequência instrumental/timbre… eliminamos o mute de outros instrumentos, eles
soam, mas mais baixo… um normalize para baixo de tudo, menos o instrumento
selecionado."* A máscara é `mask_i = |S_i| / Σ|S_j|`; a saída é
`mix × (mask_alvo + α × (1 − mask_alvo))`. A fase é a do mix.

Uso:
    ganho_por_timbre.py <original> <pasta-dos-stems> <alvo: bass|drums|...> [alfa]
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
    if len(argv) not in (4, 5):
        print(__doc__)
        return 2
    original, pasta, alvo = argv[1], argv[2], argv[3]
    alpha = float(argv[4]) if len(argv) == 5 else 0.2
    if alvo not in STEMS:
        print(f"erro: alvo tem de ser um de {STEMS}", file=sys.stderr)
        return 1
    sr = 44_100
    mix, _ = librosa.load(original, sr=sr, mono=True)
    n = len(mix)
    M = stft(mix)
    fontes = {}
    for s in STEMS:
        p = os.path.join(pasta, s + ".wav")
        y, _ = librosa.load(p, sr=sr, mono=True)
        y = y[:n] if len(y) >= n else np.pad(y, (0, n - len(y)))
        fontes[s] = stft(y)
    soma_mag = sum(np.abs(f) for f in fontes.values()) + 1e-9
    mask = np.abs(fontes[alvo]) / soma_mag
    print(f"máscara do {alvo}: média {mask.mean():.3f} | p90 {np.quantile(mask, 0.9):.3f}")
    for a, rotulo in ((1.0, "α=1 (o mix)"), (alpha, f"α={alpha}")):
        S = M * (mask + a * (1.0 - mask))
        y = istft(S, n)
        corr = float(np.corrcoef(mix, y)[0, 1])
        rms = float(np.sqrt(np.mean(y**2)))
        # energia do alvo na saída, pela máscara (aproximação)
        alvo_energia = float((np.abs(fontes[alvo]) ** 2).sum() / (soma_mag**2).sum())
        print(f"{rotulo:12s}: correlação com o mix {corr:.5f} | RMS {rms:.4f} "
              f"| fração de energia do alvo ~{alvo_energia:.3f}")
        if a != 1.0:
            saida = os.path.join(pasta, f"{alvo}_enfase.wav")
            sf.write(saida, y, sr)
            print(f"  escrito: {saida}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
