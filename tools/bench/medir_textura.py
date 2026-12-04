#!/usr/bin/env python3
"""medir_textura.py — a régua relativa do experimento reprovado, fora do motor.

Serve para medir o conjunto inteiro sem recolocar o campo no relatório. Recebe o
JSON do motor (para os inícios de trecho) e o áudio, e devolve a mesma conta que
o `textura.rs` fazia: vale local (200 ms antes) → pico (até o próximo trecho),
10% e 90% da faixa.

Validação cruzada: tem de reproduzir os números do motor em release
(Stop! 34,7 ms / Eu Sou Livre 12,7 ms).
"""
import json
import sys

import librosa
import numpy as np

JANELA = 256
SALTO = 32


def envelope(y: np.ndarray) -> np.ndarray:
    y = y - y.mean()
    pad = np.pad(y, (JANELA // 2, JANELA // 2))
    n = (len(pad) - JANELA) // SALTO + 1
    idx = np.arange(JANELA)[None, :] + SALTO * np.arange(n)[:, None]
    return np.sqrt((pad[idx] ** 2).mean(axis=1))


def medir(analise: str, audio: str) -> dict:
    with open(analise, encoding="utf-8") as f:
        rel = json.load(f)
    inicios = [c["inicio_s"] for c in rel.get("chords", [])]
    y, sr = librosa.load(audio, sr=None, mono=True)
    rms = envelope(y)
    fps = sr / SALTO
    pico_global = float(rms.max())
    ataques = []
    for i, t in enumerate(inicios):
        proximo = inicios[i + 1] if i + 1 < len(inicios) else t + 1.2
        fim = min(proximo, t + 1.2)
        i0 = int(t * fps)
        if i0 >= len(rms):
            continue
        i_fim = min(int(fim * fps), len(rms) - 1)
        i_vale = max(0, int((t - 0.2) * fps))
        vale = float(rms[i_vale : i0 + 1].min())
        pico = float(rms[i0 : i_fim + 1].max())
        faixa = pico - vale
        if pico_global <= 0 or faixa < 0.02 * pico_global:
            continue
        alvo10, alvo90 = vale + 0.1 * faixa, vale + 0.9 * faixa
        trecho = rms[i0 : i_fim + 1]
        acima90 = np.flatnonzero(trecho >= alvo90)
        if len(acima90) == 0:
            continue
        i90 = i0 + int(acima90[0])
        janela = rms[i_vale : i90 + 1]
        abaixo10 = np.flatnonzero(janela <= alvo10)
        if len(abaixo10) == 0:
            continue
        i10 = i_vale + int(abaixo10[-1])
        ataques.append((i90 - i10) / fps * 1000.0)
    a = np.array(ataques)
    return {
        "trechos": len(inicios),
        "com_ataque": int(len(a)),
        "mediana_ms": float(np.median(a)) if len(a) else float("nan"),
        "p25": float(np.percentile(a, 25)) if len(a) else float("nan"),
        "p75": float(np.percentile(a, 75)) if len(a) else float("nan"),
        "golpeados": int((a <= 40).sum()),
        "sustentados": int((a >= 130).sum()),
        "duracao_s": rel["audio"]["duracao_s"],
        "bpm": rel.get("tempo", {}).get("bpm"),
    }


if __name__ == "__main__":
    print(json.dumps(medir(sys.argv[1], sys.argv[2]), ensure_ascii=False))
