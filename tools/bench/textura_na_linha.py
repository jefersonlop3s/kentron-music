#!/usr/bin/env python3
"""textura_na_linha.py — o ataque do **mix** nos começos das notas do baixo.

O trecho de acorde media BPM; a subida de energia não reproduzia o ataque. Aqui o
evento é o começo de uma **nota do baixo** — que o motor já resolve com 37% de
acerto global e 50/50 na cromática —, e o que se mede é o ataque do **mix** nesse
instante. Se o arranjo ataca junto com o baixo, o número é textura; se o baixo é
legato e o resto não, ele diz isso também.

Uso:
    textura_na_linha.py analise.json audio
"""
import json
import sys

import librosa
import numpy as np

JANELA = 256
SALTO = 32


def _envelope(y: np.ndarray) -> np.ndarray:
    pad = np.pad(y, (JANELA // 2, JANELA // 2))
    n = (len(pad) - JANELA) // SALTO + 1
    idx = np.arange(JANELA)[None, :] + SALTO * np.arange(n)[:, None]
    return np.sqrt((pad[idx] ** 2).mean(axis=1))


def medir(analise: str, audio: str) -> dict:
    with open(analise, encoding="utf-8") as f:
        rel = json.load(f)
    notas = rel.get("linha_baixo") or []
    y, sr = librosa.load(audio, sr=44100, mono=True)
    y = y - y.mean()
    rms = _envelope(y)
    fps = sr / SALTO
    pico_global = float(rms.max())
    ataques = []
    for i, nota in enumerate(notas):
        i0 = int(nota["inicio_s"] * fps)
        if i0 >= len(rms):
            continue
        fim = notas[i + 1]["inicio_s"] if i + 1 < len(notas) else nota["inicio_s"] + 1.2
        i_fim = min(int(min(fim, nota["inicio_s"] + 1.2) * fps), len(rms) - 1)
        trecho = rms[i0 : i_fim + 1]
        if len(trecho) < 4:
            continue
        pico = float(trecho.max())
        if pico <= 0.02 * pico_global or pico <= 1e-9:
            continue
        alvo90 = 0.9 * pico
        acima = np.flatnonzero(trecho >= alvo90)
        if not len(acima):
            continue
        i90 = i0 + int(acima[0])
        janela = rms[max(0, i90 - int(1.2 * fps)) : i90 + 1]
        abaixo = np.flatnonzero(janela <= 0.1 * pico)
        if not len(abaixo):
            continue
        i10 = max(0, i90 - int(1.2 * fps)) + int(abaixo[-1])
        ataques.append((i90 - i10) / fps * 1000.0)
    a = np.array(ataques)
    return {
        "notas": len(notas),
        "com_ataque": int(len(a)),
        "mediana_ms": float(np.median(a)) if len(a) else float("nan"),
        "p25": float(np.percentile(a, 25)) if len(a) else float("nan"),
        "p75": float(np.percentile(a, 75)) if len(a) else float("nan"),
        "golpeados": int((a <= 40).sum()),
        "sustentados": int((a >= 130).sum()),
        "bpm": rel.get("tempo", {}).get("bpm"),
        "duracao_s": rel["audio"]["duracao_s"],
    }


if __name__ == "__main__":
    print(json.dumps(medir(sys.argv[1], sys.argv[2]), ensure_ascii=False))
