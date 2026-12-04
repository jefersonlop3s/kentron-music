#!/usr/bin/env python3
"""reconstrucao_stems.py — a soma dos seis stems tem de reconstruir o original.

O dono (2026-12-04): *"Crie um script que junte tudo novamente e compara com o
audio original.. será indistinguível um do outro. Ou seja, não serve"*. A
separação só é consistente se `vocals + drums + bass + guitar + piano + other`
reproduzir o mix de onde saiu.

Mede: taxa e duração de cada arquivo; a correlação, o erro RMS e a diferença
espectral entre a soma e o original; e o desvio de tempo (o "0,5×").
"""
import os
import sys

import librosa
import numpy as np

STEMS = ["vocals", "drums", "bass", "guitar", "piano", "other"]


def carregar(caminho, sr):
    y, _ = librosa.load(caminho, sr=sr, mono=False)
    if y.ndim == 1:
        y = np.stack([y, y])
    return y


def info(caminho, sr):
    y, _ = librosa.load(caminho, sr=None, mono=True)
    return len(y) / sr


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 2
    original, pasta = argv[1], argv[2]
    sr = 44_100  # a taxa dos stems (TAXA_MODELO)
    print(f"original: {os.path.basename(original)}  ({info(original, sr):.1f} s)")
    orig = carregar(original, sr)
    soma = None
    for s in STEMS:
        p = os.path.join(pasta, s + ".wav")
        if not os.path.isfile(p):
            print(f"erro: falta {p}", file=sys.stderr)
            return 1
        y = carregar(p, sr)
        print(f"  {s:7s}: {y.shape[-1] / sr:8.1f} s  pico {np.max(np.abs(y)):.3f}")
        soma = y.copy() if soma is None else soma + y
    n = min(orig.shape[-1], soma.shape[-1])
    a = orig[:, :n]
    b = soma[:, :n]
    # correlação e erro no trecho comum
    corr = float(np.corrcoef(a.ravel(), b.ravel())[0, 1])
    rms_a = float(np.sqrt(np.mean(a**2)))
    rms_b = float(np.sqrt(np.mean(b**2)))
    erro = float(np.sqrt(np.mean((a - b) ** 2)))
    print(f"\ncomprimento comum: {n / sr:.1f} s")
    print(f"correlação soma × original: {corr:.4f}")
    print(f"RMS original: {rms_a:.4f} | soma: {rms_b:.4f} | erro: {erro:.4f} "
          f"({erro / (rms_a + 1e-12) * 100:.1f}% do original)")
    # desvio de tempo: o melhor lag da correlação cruzada (o '0,5×')
    env_a = np.abs(a).mean(0)
    env_b = np.abs(b).mean(0)
    passo = 1000
    env_a = env_a[::passo]
    env_b = env_b[::passo]
    corr_lag = np.correlate(env_a - env_a.mean(), env_b - env_b.mean(), mode="full")
    lag = int(np.argmax(corr_lag) - (len(env_b) - 1))
    print(f"desvio de tempo (lag): {lag * passo / sr:+.3f} s")
    # diferença espectral média
    sa = np.abs(librosa.stft(a.mean(0), n_fft=2048, hop_length=512)).mean(1)
    sb = np.abs(librosa.stft(b.mean(0), n_fft=2048, hop_length=512)).mean(1)
    d = np.abs(sa - sb) / (sa + 1e-9)
    f = librosa.fft_frequencies(sr=sr, n_fft=2048)
    for nome, lo, hi in (("40-250", 40, 250), ("250-1k", 250, 1000),
                         ("1k-4k", 1000, 4000), ("4k-16k", 4000, 16000)):
        m = (f >= lo) & (f < hi)
        print(f"  erro espectral {nome:8s}: {100 * d[m].mean():5.1f}%")
    ok = corr >= 0.99 and erro / (rms_a + 1e-12) <= 0.10 and abs(lag * passo / sr) < 0.05
    print(f"\nveredito: {'CONSISTENTE (soma ≈ original)' if ok else 'INCONSISTENTE — não reconstitui o original'}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
