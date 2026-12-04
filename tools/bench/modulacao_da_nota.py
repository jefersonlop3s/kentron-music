#!/usr/bin/env python3
"""modulacao_da_nota.py — mede vibrato (F0) e tremolo (amplitude) de UMA nota.

O `timbre_de_nota.py` mede o envelope harmônico numa janela de 0,5 s; modulação
precisa de **série temporal**. Este mede, na parte sustentada:

- **vibrato**: F0 por quadro (pico espectral interpolado, não pyin — o pyin tem
  grade de ~1/3 de semitom e não enxerga 20–40 cents), desvio em **cents**
  (desvio-padrão e pico-a-pico) e a **taxa** (Hz) do movimento;
- **tremolo**: profundidade `(max−min)/(max+min)` e taxa (Hz) do envelope;
- **estabilidade do brilho**: desvio do centroide ao longo da nota.

Uso:
    modulacao_da_nota.py arq1.wav [arq2.wav ...]
"""
import math
import os
import sys

import librosa
import numpy as np

JANELA = 2048
PASSO = 256
BANDA_RITMO = (0.5, 12.0)


def nota(midi: float) -> str:
    nomes = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    m = int(round(midi))
    return f"{nomes[m % 12]}{m // 12 - 1}"


def serie_f0(y: np.ndarray, sr: int, f_ref: float | None = None) -> np.ndarray:
    """F0 por quadro, com a fundamental decidida no espectro MÉDIO.

    O pico de um quadro pode ser um harmônico (o órgão tem fundamental fraca).
    Decide-se a fundamental uma vez, no espectro médio (subharmônico com ≥15% do
    pico), e depois se rastreia em torno dela com continuidade — decidir por
    quadro faz o rastreador pular entre f e f/2 e inventar vibrato.
    """
    n = 1 + max(0, (len(y) - JANELA) // PASSO)
    if n < 4:
        return np.array([])
    jan = np.hanning(JANELA)
    n_fft = JANELA * 4
    freqs_z = np.fft.rfftfreq(n_fft, 1.0 / sr)
    passo_hz = freqs_z[1] - freqs_z[0]
    quadros = np.stack(
        [np.abs(np.fft.rfft(y[i * PASSO : i * PASSO + JANELA] * jan, n=n_fft)) for i in range(n)]
    )
    medio = quadros.mean(axis=0)
    if f_ref is None:
        banda = (freqs_z >= 60.0) & (freqs_z <= 2000.0)
        idx = np.flatnonzero(banda)
        pico = idx[int(np.argmax(medio[banda]))]
        f_ref = freqs_z[pico]
        for div in (8, 6, 4, 3, 2):
            alvo = f_ref / div
            if alvo < 60.0:
                continue
            j = int(round(alvo / passo_hz))
            if 1 <= j < len(medio) - 1 and medio[max(0, j - 2) : j + 3].max() >= 0.15 * medio[pico]:
                f_ref = alvo
                break

    f0 = np.full(n, np.nan)
    for i in range(n):
        mag = quadros[i]
        sel = (freqs_z >= f_ref * 0.94) & (freqs_z <= f_ref * 1.06)
        if not sel.any():
            continue
        idx = np.flatnonzero(sel)
        k = idx[int(np.argmax(mag[sel]))]
        if 0 < k < len(mag) - 1:
            a, b, c = mag[k - 1], mag[k], mag[k + 1]
            den = a - 2 * b + c
            delta = 0.5 * (a - c) / den if abs(den) > 1e-20 else 0.0
            if b > 1e-9:
                f0[i] = freqs_z[k] + delta * passo_hz
    return f0


def taxa_e_profundidade(serie: np.ndarray, sr: int, passo: int) -> tuple[float, float]:
    """Taxa (Hz) e profundidade espectral na banda de ritmo, da série centrada."""
    if len(serie) < 8:
        return float("nan"), float("nan")
    x = serie - np.polyval(np.polyfit(np.arange(len(serie)), serie, 1), np.arange(len(serie)))
    x = x * np.hanning(len(x))
    espectro = np.abs(np.fft.rfft(x))
    fhz = np.fft.rfftfreq(len(x), passo / sr)
    sel = (fhz >= BANDA_RITMO[0]) & (fhz <= BANDA_RITMO[1])
    if not sel.any():
        return float("nan"), float("nan")
    idx = np.flatnonzero(sel)
    pico = idx[int(np.argmax(espectro[sel]))]
    taxa = float(fhz[pico])
    energia = float((espectro[sel] ** 2).sum())
    total = float((espectro[1:] ** 2).sum()) + 1e-12
    return taxa, energia / total


def medir(caminho: str) -> dict:
    y, sr = librosa.load(caminho, sr=None, mono=True)
    if y.size == 0:
        return {"arquivo": os.path.basename(caminho), "erro": "vazio"}
    y = y - y.mean()
    y = y / (np.max(np.abs(y)) + 1e-12)
    # trecho sustentado: RMS acima de 20% do pico
    rms = librosa.feature.rms(y=y, frame_length=JANELA, hop_length=PASSO)[0]
    pico = float(rms.max())
    acima = np.where(rms >= 0.2 * pico)[0]
    if len(acima) < 20:
        return {"arquivo": os.path.basename(caminho), "erro": "curta"}
    ini, fim = int(acima[0]), int(acima[-1]) + 1
    ini = min(ini + int(0.15 * sr / PASSO), fim - 20)
    trecho = y[ini * PASSO : fim * PASSO]
    # corta as bordas: o ataque e a cauda injetam variação que vira "tremolo" falso
    corte = int(0.15 * (fim - ini))
    ini_m, fim_m = ini + corte, max(ini + corte + 8, fim - corte)
    rms_t = rms[ini_m:fim_m]

    trecho_t = y[ini_m * PASSO : fim_m * PASSO]
    # a referencia da altura vem do pyin (robusto a fundamental fraca); o
    # rastreador espectral mede so o desvio em volta dela
    f0_py, _voz, _ = librosa.pyin(trecho_t, fmin=60, fmax=2500, sr=sr, frame_length=4096)
    validos = f0_py[~np.isnan(f0_py)]
    referencia = float(np.median(validos)) if len(validos) else None
    f0 = serie_f0(trecho_t, sr, referencia)
    val = f0[~np.isnan(f0)]
    if len(val) < 8:
        return {"arquivo": os.path.basename(caminho), "erro": "sem altura"}
    f0m = float(np.median(val))
    cents = 1200.0 * np.log2(np.where(np.isnan(f0), f0m, f0) / f0m)
    # interpola os eventuais NaN antes de medir
    if np.isnan(cents).any():
        idx = np.arange(len(cents))
        bons = ~np.isnan(cents)
        cents = np.interp(idx, idx[bons], cents[bons])
    taxa_v, frac_v = taxa_e_profundidade(cents, sr, PASSO)
    vibrato = float(np.std(cents))
    vibrato_pp = float(np.percentile(cents, 95) - np.percentile(cents, 5))

    env = np.maximum(rms_t, 1e-12)
    # remove a tendência (o decaimento) antes de medir o tremolo
    env_db = 20 * np.log10(env)
    det = env_db - np.polyval(np.polyfit(np.arange(len(env_db)), env_db, 1), np.arange(len(env_db)))
    taxa_t, frac_t = taxa_e_profundidade(det, sr, PASSO)
    amp = 10 ** (det / 20.0)
    prof = float((amp.max() - amp.min()) / (amp.max() + amp.min()))

    S = np.abs(librosa.stft(trecho_t, n_fft=2048, hop_length=PASSO))
    cent = librosa.feature.spectral_centroid(S=S, sr=sr)[0]

    return {
        "arquivo": os.path.basename(caminho),
        "nota": nota(69 + 12 * math.log2(f0m / 440.0)),
        "f0": f0m,
        "dur_s": float(len(trecho_t) / sr),
        "vibrato_cents": vibrato,
        "vibrato_pp": vibrato_pp,
        "taxa_vibrato": taxa_v,
        "forca_vibrato": frac_v,
        "tremolo": prof,
        "taxa_tremolo": taxa_t,
        "forca_tremolo": frac_t,
        "centroide": float(np.median(cent)),
        "centroide_dp": float(np.std(cent)),
    }


def main(argv: list[str]) -> int:
    arqs = [a for a in argv[1:] if not a.startswith("-")]
    if not arqs:
        print(__doc__)
        return 2
    print(
        f"{'arquivo':24s} {'nota':>4s} {'F0':>7s} {'dur':>4s} "
        f"{'vib¢':>5s} {'pp':>5s} {'f_vib':>5s} {'trm':>5s} {'f_trm':>5s} {'cent':>5s}"
    )
    for a in arqs:
        m = medir(a)
        if "erro" in m:
            print(f"{m['arquivo'][:24]:24s} — {m['erro']}")
            continue
        print(
            f"{m['arquivo'][:24]:24s} {m['nota']:>4s} {m['f0']:7.2f} {m['dur_s']:4.1f} "
            f"{m['vibrato_cents']:5.1f} {m['vibrato_pp']:5.1f} {m['taxa_vibrato']:5.1f} "
            f"{m['tremolo']:5.2f} {m['taxa_tremolo']:5.1f} {m['centroide']:5.0f}"
        )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
