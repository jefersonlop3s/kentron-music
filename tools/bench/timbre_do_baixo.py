#!/usr/bin/env python3
"""timbre_do_baixo.py — as features de timbre que separam baixo de bumbo, guitarra e piano.

O dono (2026-12-03): *"extrair o baixo assim, limpo, precisa de o motor entender
de timbre"*. A banda não basta (o baixo e a guitarra/teclas se sobrepõem); o que
separa é o **envelope harmônico**, a **estabilidade da altura**, a **razão
harmônico/ruído** e o **ataque/decaimento**.

Mede, por arquivo:
- fração de quadros com altura (pyin), F0 mediana;
- h2..h6 relativos à fundamental (dB, mediana) — o envelope harmônico;
- HNR (energia nos harmônicos / total), ruído espectral (flatness), centroide;
- sustentação (RMS 300 ms depois do ataque / pico) e ataque (10–90%);
- duração mediana da nota (corridas com F0 estável).

Uso:
    /tmp/kentron-bench/venv/bin/python tools/bench/timbre_do_baixo.py arq1 arq2 ...
"""
import math
import os
import sys

import librosa
import numpy as np

FMIN = 30.0
FMAX = 500.0
N_FFT = 2048
HOP = 512


def midi(f0: float) -> int:
    return int(round(69 + 12 * math.log2(f0 / 440.0)))


def features(caminho: str) -> dict:
    y, sr = librosa.load(caminho, sr=22050, mono=True)
    if len(y) == 0:
        return {"arquivo": os.path.basename(caminho), "erro": "vazio"}
    f0, vflag, _ = librosa.pyin(y, fmin=FMIN, fmax=FMAX, sr=sr, frame_length=4096)
    t = librosa.times_like(f0, sr=sr)
    S = np.abs(librosa.stft(y, n_fft=N_FFT, hop_length=HOP))
    freqs = librosa.fft_frequencies(sr=sr, n_fft=N_FFT)
    bin_hz = sr / N_FFT
    voiced = [i for i in range(len(f0)) if vflag[i] and not np.isnan(f0[i])]
    frac = len(voiced) / max(len(f0), 1)
    if not voiced:
        return {
            "arquivo": os.path.basename(caminho),
            "voiced": frac,
            "erro": "sem altura",
        }
    f0s = np.array([f0[i] for i in voiced])
    centros = []
    hnr = []
    ratios = [[] for _ in range(5)]  # h2..h6
    for i in voiced:
        f = f0[i]
        if f <= 0:
            continue
        amps = []
        for k in range(1, 7):
            alvo = k * f
            b = int(round(alvo / bin_hz))
            if b < 1 or b >= S.shape[0] - 1:
                amps.append(0.0)
                continue
            amps.append(float(S[b - 1 : b + 2, min(i, S.shape[1] - 1)].max()))
        h1 = amps[0] if amps[0] > 1e-9 else 1e-9
        for j in range(5):
            ratios[j].append(20 * math.log10((amps[j + 1] + 1e-9) / h1))
        # HNR: energia nos harmônicos (±1 bin) / energia do quadro
        col = S[:, min(i, S.shape[1] - 1)]
        total = float((col**2).sum()) + 1e-12
        h = 0.0
        for k in range(1, 7):
            b = int(round(k * f / bin_hz))
            if 1 <= b < len(col) - 1:
                h += float((col[b - 1 : b + 2] ** 2).sum())
        hnr.append(h / total)
        centros.append(float((freqs * col).sum() / (col.sum() + 1e-12)))
    flat = float(
        np.median(librosa.feature.spectral_flatness(S=S, amin=1e-10)[0])
    )
    # ataque/decaimento nos onsets
    rms = librosa.feature.rms(y=y, hop_length=HOP)[0]
    onsets = librosa.onset.onset_detect(y=y, sr=sr, hop_length=HOP, units="frames")
    sustain = []
    ataques = []
    for i in onsets:
        janela = rms[i : i + int(0.2 * sr / HOP) + 2]
        if len(janela) == 0:
            continue
        pico = float(janela.max())
        if pico <= 1e-6:
            continue
        # ataque: primeiros quadros até 90% do pico
        acima = np.where(janela >= 0.9 * pico)[0]
        if len(acima):
            i90 = int(acima[0])
            abaixo = np.where(janela[: i90 + 1] <= 0.1 * pico)[0]
            i10 = int(abaixo[-1]) if len(abaixo) else 0
            ataques.append((i90 - i10) * HOP / sr * 1000)
        # sustentação 300 ms depois
        j = i + int(0.3 * sr / HOP)
        if j < len(rms):
            sustain.append(float(rms[j]) / pico)
    # duração de nota: intervalo mediano entre onsets (o espaçamento da linha).
    # A corrida de F0 do pyin vibra a cada quadro e não mede nota — o onset mede.
    intervalos = np.diff(onsets) * HOP / sr if len(onsets) > 1 else np.array([])
    return {
        "arquivo": os.path.basename(caminho),
        "voiced": frac,
        "f0": float(np.median(f0s)),
        "h2": float(np.median(ratios[0])) if ratios[0] else float("nan"),
        "h3": float(np.median(ratios[1])) if ratios[1] else float("nan"),
        "h4": float(np.median(ratios[2])) if ratios[2] else float("nan"),
        "h5": float(np.median(ratios[3])) if ratios[3] else float("nan"),
        "h6": float(np.median(ratios[4])) if ratios[4] else float("nan"),
        "hnr": float(np.median(hnr)) if hnr else float("nan"),
        "flatness": flat,
        "centroide": float(np.median(centros)) if centros else float("nan"),
        "sustentacao": float(np.median(sustain)) if sustain else float("nan"),
        "ataque_ms": float(np.median(ataques)) if ataques else float("nan"),
        "nota_s": float(np.median(intervalos)) if len(intervalos) else float("nan"),
    }


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    print(
        f"{'arquivo':28s} {'voz':>4s} {'F0':>6s} {'h2':>6s} {'h3':>6s} {'h4':>6s} "
        f"{'h5':>6s} {'h6':>6s} {'HNR':>5s} {'flat':>5s} {'cent':>6s} {'sus':>5s} {'atk':>5s} {'nota':>5s}"
    )
    for caminho in argv[1:]:
        f = features(caminho)
        if "erro" in f:
            print(f"{f['arquivo'][:28]:28s} {f.get('voiced', 0):.2f} — {f['erro']}")
            continue
        print(
            f"{f['arquivo'][:28]:28s} {f['voiced']:.2f} {f['f0']:6.1f} "
            f"{f['h2']:6.1f} {f['h3']:6.1f} {f['h4']:6.1f} {f['h5']:6.1f} {f['h6']:6.1f} "
            f"{f['hnr']:.2f} {f['flatness']:.3f} {f['centroide']:6.0f} "
            f"{f['sustentacao']:.2f} {f['ataque_ms']:5.0f} {f['nota_s']:5.2f}"
        )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
