#!/usr/bin/env python3
"""textura_eventos.py — mede o ataque nos **eventos** da peça, não nos acordes.

O gancho de trecho de acorde mediu BPM (correlação 0,74), não textura. Aqui o
evento é uma **subida de energia** na envoltória suavizada: vale tanto o golpe
quanto o swell, porque o que se mede é a subida até o pico local.

Uso:
    textura_eventos.py audio1 [audio2 ...]
"""
import json
import sys

import librosa
import numpy as np

JANELA = 512
SALTO = 128
SUAVIDADE_S = 0.010
SUBIDA_DB = 6.0
REFRATARIO_S = 0.20
PICO_ATE_S = 1.2


def medir(arquivo: str) -> dict:
    y, sr = librosa.load(arquivo, sr=44100, mono=True)
    y = y - y.mean()
    rms = librosa.feature.rms(y=y, frame_length=JANELA, hop_length=SALTO)[0]
    fps = sr / SALTO
    # suaviza ~50 ms (o RMS oscila com a fase do tom)
    k = max(3, int(SUAVIDADE_S * fps) | 1)
    suave = np.convolve(rms, np.ones(k) / k, mode="same")
    db = 20 * np.log10(np.maximum(suave, 1e-9))
    pico_global = float(db.max())
    if pico_global < -60:
        return {"eventos": 0, "mediana_ms": float("nan")}

    refratario = int(REFRATARIO_S * fps)
    janela_pico = int(PICO_ATE_S * fps)
    subida = int(0.35 * fps)
    ataques = []
    i = 1
    n = len(db)
    while i < n - 1:
        if db[i] >= db[i - 1] and db[i] > db[i + 1] and db[i] > pico_global - 35:
            vale = float(db[max(0, i - subida) : i + 1].min())
            if db[i] - vale >= SUBIDA_DB:
                # pico local confirmado; a subida começa no **vale local** numa
                # janela limitada (1,5 s) — sem limite ela caminha por um platô e
                # o "ataque" vira a música inteira (medido: medianas de 29 s)
                base = int(1.5 * fps)
                inicio_janela = max(0, i - base)
                janela = db[inicio_janela : i + 1]
                vale = float(janela.min())
                # o início é o **fim do vale** (último ponto no fundo), não o
                # começo da janela: senão o silêncio antes da nota entra no tempo
                # (medido: piano de 6,7 ms "media" 209 ms)
                abaixo = np.flatnonzero(janela <= vale + 3.0)
                ini = inicio_janela + int(abaixo[-1]) if len(abaixo) else inicio_janela
                fim = min(n - 1, i + janela_pico)
                alvo90 = db[i] - 0.92  # 90% em amplitude ≈ -0,92 dB
                j = ini
                while j < fim and db[j] < alvo90:
                    j += 1
                if j < fim:
                    ataques.append((j - ini) * SALTO / sr * 1000.0)
                i = max(i + 1, i + refratario)
                continue
        i += 1

    a = np.array(ataques)
    return {
        "eventos": int(len(a)),
        "mediana_ms": float(np.median(a)) if len(a) else float("nan"),
        "p25": float(np.percentile(a, 25)) if len(a) else float("nan"),
        "p75": float(np.percentile(a, 75)) if len(a) else float("nan"),
        "golpeados": int((a <= 40).sum()),
        "sustentados": int((a >= 130).sum()),
        "duracao_s": float(len(y) / sr),
    }


if __name__ == "__main__":
    print(json.dumps([medir(a) for a in sys.argv[1:]], ensure_ascii=False, indent=2))
