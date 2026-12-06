#!/usr/bin/env python3
"""timbre_de_nota.py — mede o timbre de UMA nota sustentada (piano, violão, guitarra).

O `timbre_do_baixo.py` mede uma linha inteira (muitas notas). Aqui o alvo é uma
nota só, renderizada limpa: serve de referência para saber quais features separam
as classes (o que o htdemucs_6s entrega quase vazio para guitarra e piano).

Mede, na parte sustentada:
- F0 e a nota (pyin);
- envelope harmônico h2..h10 em dB relativo à fundamental;
- HNR: energia dentro das parciais / energia total (50 Hz–8 kHz);
- inarmonicidade B (f_k = k·f0·sqrt(1 + B·k²)), ajustada por mínimos quadrados;
- centroide espectral e flatness (brilho e ruído);
- ataque (10–90% do pico) e decaimento (regressão log-linear do RMS, dB/s e T60).

Uso:
    timbre_de_nota.py arq1.wav [arq2.wav ...] [--json]
"""
import json
import math
import os
import sys

import librosa
import numpy as np

N_PARCIAL = 10
JANELA_HZ = 0.02  # ±2% em torno de k·f0 na busca da parcial


def nota(midi: float) -> str:
    nomes = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    m = int(round(midi))
    return f"{nomes[m % 12]}{m // 12 - 1}"


def medir(caminho: str) -> dict:
    y, sr = librosa.load(caminho, sr=None, mono=True)
    if y.size == 0:
        return {"arquivo": os.path.basename(caminho), "erro": "vazio"}
    y = y / (np.max(np.abs(y)) + 1e-12)
    n_fft = 8192 if sr >= 44100 else 4096
    hop = n_fft // 4
    S = np.abs(librosa.stft(y, n_fft=n_fft, hop_length=hop))
    freqs = librosa.fft_frequencies(sr=sr, n_fft=n_fft)
    rms = librosa.feature.rms(S=S, frame_length=n_fft)[0]
    pico_frame = int(np.argmax(rms))
    pico = float(rms[pico_frame])
    # sustentação: quadros acima de 20% do pico, a partir do ataque
    acima = np.where(rms >= 0.2 * pico)[0]
    acima = acima[acima >= pico_frame]
    if len(acima) < 3:
        return {"arquivo": os.path.basename(caminho), "erro": "curta"}
    # pula 120 ms de ataque dentro da sustentação
    inicio = int(acima[0] + 0.12 * sr / hop)
    fim = int(acima[-1]) + 1
    if fim - inicio < 3:
        return {"arquivo": os.path.basename(caminho), "erro": "curta"}
    # timbre: mede nos primeiros 0,5 s da sustentação (o envelope muda ao longo do decay)
    fim_timbre = min(fim, inicio + int(0.5 * sr / hop))
    trecho = S[:, inicio:fim_timbre]

    # A fundamental vem do **primeiro pico forte** do espectro médio, não do
    # pyin: nos takes reais o pyin travava uma oitava abaixo nos quadros fracos
    # (C4 de violão real → 131 Hz, com o 130 Hz a -44,7 dB e o 262 a 0 dB).
    media = S.mean(axis=1)
    banda = (freqs >= 40) & (freqs <= 2000)
    pico_max = float(media[banda].max()) if banda.any() else 0.0
    fundamental = float("nan")
    for k in range(1, len(media) - 1):
        if (
            banda[k]
            and media[k] > media[k - 1]
            and media[k] >= media[k + 1]
            and media[k] >= 0.15 * pico_max
        ):
            fundamental = float(freqs[k])
            break
    f0, vflag, _ = librosa.pyin(
        y, fmin=60, fmax=1200, sr=sr, frame_length=4096, hop_length=hop
    )
    voz = [i for i in range(len(f0)) if vflag[i] and not np.isnan(f0[i])]
    voz = [i for i in voz if inicio <= i < fim] or voz
    if not voz:
        return {"arquivo": os.path.basename(caminho), "erro": "sem altura"}
    f0m = fundamental if np.isfinite(fundamental) else float(np.median([f0[i] for i in voz]))
    midi = 69 + 12 * math.log2(f0m / 440.0)

    # pico de cada parcial em cada quadro, relativo a h1
    cols = [min(i - inicio, trecho.shape[1] - 1) for i in voz if inicio <= i < fim_timbre] or [
        trecho.shape[1] - 1
    ]
    rel = [[] for _ in range(N_PARCIAL)]
    dentro = 0.0
    total = 0.0
    for i in cols:
        col = trecho[:, i]
        amps = []
        for k in range(1, N_PARCIAL + 1):
            alvo = k * f0m
            lo = max(0, int((alvo * (1 - JANELA_HZ)) / (sr / n_fft)))
            hi = min(len(col) - 1, int((alvo * (1 + JANELA_HZ)) / (sr / n_fft)) + 1)
            amps.append(float(col[lo:hi + 1].max()) if hi >= lo else 0.0)
        h1 = amps[0] if amps[0] > 1e-9 else 1e-9
        for j in range(N_PARCIAL):
            rel[j].append(20 * math.log10((amps[j] + 1e-9) / h1))
        # HNR na faixa 50 Hz–8 kHz
        banda = (freqs >= 50) & (freqs <= 8000)
        e_total = float((col[banda] ** 2).sum()) + 1e-12
        e_parc = 0.0
        for k in range(1, N_PARCIAL + 1):
            alvo = k * f0m
            if alvo > 8000:
                break
            lo = max(0, int((alvo * (1 - JANELA_HZ)) / (sr / n_fft)))
            hi = min(len(col) - 1, int((alvo * (1 + JANELA_HZ)) / (sr / n_fft)) + 1)
            if hi >= lo:
                e_parc += float((col[lo:hi + 1] ** 2).sum())
        dentro += e_parc
        total += e_total
    hnr = dentro / (total + 1e-12)

    # inarmonicidade: desvio de cada parcial medida, ajuste de B
    desvios = []
    for k in range(2, N_PARCIAL + 1):
        alvo = k * f0m
        lo = max(0, int((alvo * (1 - 4 * JANELA_HZ)) / (sr / n_fft)))
        hi = min(len(freqs) - 1, int((alvo * (1 + 4 * JANELA_HZ)) / (sr / n_fft)) + 1)
        if hi <= lo:
            continue
        col = trecho[:, cols[len(cols) // 2]]
        b = lo + int(np.argmax(col[lo:hi + 1]))
        fmed = float(freqs[b])
        desvios.append((k, fmed / alvo - 1.0))
    B = float("nan")
    if desvios:
        ks = np.array([d[0] for d in desvios], dtype=float)
        ds = np.array([d[1] for d in desvios], dtype=float)
        # f_k/(k f0) = sqrt(1 + B k²) ≈ 1 + B k²/2
        A = np.vstack([ks**2 / 2.0]).T
        sol, *_ = np.linalg.lstsq(A, ds, rcond=None)
        B = float(sol[0])

    centro = librosa.feature.spectral_centroid(S=trecho, sr=sr)[0]
    flat = librosa.feature.spectral_flatness(S=trecho)[0]

    # ataque 10–90% numa janela fina (1,3 ms), não na resolução do quadro grande
    env = librosa.feature.rms(y=y, frame_length=256, hop_length=32)[0]
    tf = librosa.frames_to_time(np.arange(len(env)), sr=sr, hop_length=32)
    pt = librosa.frames_to_time(pico_frame, sr=sr, hop_length=hop)
    sel = (tf >= max(0.0, pt - 1.2)) & (tf <= pt + 0.05)
    seg_a, ts_a = env[sel], tf[sel]
    ataque_ms = float("nan")
    if len(seg_a) > 10:
        p = float(seg_a.max())
        i90 = int(np.argmax(seg_a >= 0.9 * p))
        i10 = np.where(seg_a[: i90 + 1] <= 0.1 * p)[0]
        if len(i10):
            ataque_ms = (float(ts_a[i90]) - float(ts_a[int(i10[-1])])) * 1000
        # sem o ponto de 10% dentro de 1,2 s, o ataque nao e medivel — nan, nao zero

    dec = rms[inicio:fim]
    dec_db = 20 * np.log10(dec + 1e-12)
    tt = np.arange(len(dec_db)) * hop / sr
    if len(dec_db) >= 4:
        coef = np.polyfit(tt, dec_db, 1)[0]
        db_s = float(coef)
        faixa = float(dec_db[0] - dec_db[-1])
        # T60 só quando a janela cobre ≥20 dB de queda; senão é extrapolação
        t60 = float(-60.0 / coef) if coef < 0 and faixa >= 20.0 else float("nan")
    else:
        db_s, t60 = float("nan"), float("nan")

    return {
        "arquivo": os.path.basename(caminho),
        "nota": nota(midi),
        "f0": f0m,
        "h": [float(np.median(r)) for r in rel],
        "hnr": float(hnr),
        "B": B,
        "centroide": float(np.median(centro)),
        "flatness": float(np.median(flat)),
        "ataque_ms": float(ataque_ms),
        "decay_db_s": db_s,
        "t60": t60,
        "dur_s": float(len(y) / sr),
        "pico": float(np.max(np.abs(y))),
    }


def main(argv: list[str]) -> int:
    arqs = [a for a in argv[1:] if not a.startswith("-")]
    como_json = "--json" in argv
    if not arqs:
        print(__doc__)
        return 2
    saida = []
    for a in arqs:
        m = medir(a)
        saida.append(m)
    if como_json:
        print(json.dumps(saida, indent=2, ensure_ascii=False))
        return 0
    print(
        f"{'arquivo':22s} {'nota':>4s} {'F0':>6s} {'HNR':>5s} {'B':>8s} "
        f"{'cent':>6s} {'flat':>5s} {'atk':>6s} {'dB/s':>7s} {'T60':>6s}"
    )
    for m in saida:
        if "erro" in m:
            print(f"{m['arquivo'][:22]:22s} — {m['erro']}")
            continue
        print(
            f"{m['arquivo'][:22]:22s} {m['nota']:>4s} {m['f0']:6.1f} {m['hnr']:5.2f} "
            f"{m['B']:8.5f} {m['centroide']:6.0f} {m['flatness']:5.3f} "
            f"{m['ataque_ms']:6.1f} {m['decay_db_s']:7.1f} {m['t60']:6.1f}"
        )
        print(
            "  h1..h10 (dB): "
            + " ".join(f"{v:6.1f}" for v in m["h"])
        )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
