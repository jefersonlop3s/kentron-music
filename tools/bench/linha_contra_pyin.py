#!/usr/bin/env python3
"""linha_contra_pyin.py — mede a linha do baixo do motor contra o `pyin`.

Reproduz a métrica registrada em 2026-12-04: cobertura (notas e segundos), e
**classe certa** contra o `pyin` do próprio áudio (a verdade disponível quando não
há transcrição humana). A classe é comparada em `midi % 12`, porque o contrato do
baixo é **classe + afinação** (ADR-0014) e a oitava é livre.

Uso:
    linha_contra_pyin.py relatorio.json audio.wav|mp3 [--fmin 30] [--fmax 400]
"""
import json
import sys

import librosa
import numpy as np


def midi(f0: np.ndarray) -> np.ndarray:
    return np.where(np.isnan(f0), np.nan, 69.0 + 12.0 * np.log2(np.maximum(f0, 1e-9) / 440.0))


def medir(relatorio: str, audio: str, fmin: float = 30.0, fmax: float = 400.0) -> dict:
    with open(relatorio, encoding="utf-8") as f:
        rel = json.load(f)
    linha = rel.get("linha_baixo") or []
    dur = float(rel["audio"]["duracao_s"])
    y, sr = librosa.load(audio, sr=None, mono=True)
    hop = 512
    f0, voz, _ = librosa.pyin(y, fmin=fmin, fmax=fmax, sr=sr, frame_length=4096, hop_length=hop)
    ref = midi(f0)
    ref_classe = np.where(np.isnan(ref), np.nan, np.mod(np.round(ref), 12))
    tempos = np.arange(len(f0)) * hop / sr

    acertos = 0
    validos = 0
    quadros_ok = 0
    quadros_total = 0
    peso_ok = 0.0
    peso_total = 0.0
    detalhes = []
    for n in linha:
        ini, fim = float(n["inicio_s"]), float(n["fim_s"])
        dur_n = max(fim - ini, 0.0)
        sel = (tempos >= ini) & (tempos < fim) & ~np.isnan(ref_classe)
        if not sel.any():
            detalhes.append({"nota": n["nota"], "inicio_s": ini, "ref": None, "ok": None})
            continue
        classes, contagens = np.unique(ref_classe[sel], return_counts=True)
        alvo = classes[int(np.argmax(contagens))]
        ok = int(round(n["midi"])) % 12 == int(alvo)
        quadros_total += int(sel.sum())
        quadros_ok += int((ref_classe[sel] == int(round(n["midi"])) % 12).sum())
        acertos += int(ok)
        validos += 1
        peso_ok += dur_n * float(ok)
        peso_total += dur_n
        detalhes.append(
            {"nota": n["nota"], "inicio_s": round(ini, 2), "ref": int(alvo), "ok": bool(ok)}
        )
    cobertura = float(sum(max(n["fim_s"] - n["inicio_s"], 0.0) for n in linha))
    return {
        "notas": len(linha),
        "cobertura_s": cobertura,
        "duracao_s": dur,
        "cobertura_pct": 100.0 * cobertura / dur if dur else 0.0,
        "dur_mediana_s": float(np.median([n["fim_s"] - n["inicio_s"] for n in linha]))
        if linha
        else 0.0,
        "classe_certa": acertos / validos if validos else 0.0,
        "classe_ponderada": peso_ok / peso_total if peso_total else 0.0,
        "classe_quadro": quadros_ok / quadros_total if quadros_total else 0.0,
        "notas_com_ref": validos,
        "detalhes": detalhes,
    }


if __name__ == "__main__":
    r = medir(sys.argv[1], sys.argv[2])
    print(
        json.dumps({k: v for k, v in r.items() if k != "detalhes"}, indent=2, ensure_ascii=False)
    )
