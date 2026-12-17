#!/usr/bin/env python3
"""Estima o deslocamento de fase do áudio baixado contra as anotações Harmonix.

O áudio do YouTube pode vir com silêncio/quadro de entrada diferente do áudio
original que o Harmonix Set anotou; comparar batidas em tempo absoluto sem
corrigir isso pune o detector por um offset do download. Este script mede só a
**fase relativa à barra**: procura o deslocamento `tau` em `[0, barra)` que
maximiza a inovação de croma (mudança harmônica) nos downbeats anotados.

Não é alinhamento DTW oficial do conjunto (o áudio original não é distribuído)
e não resolve o nível de beat (uma oitava de diferença continua sendo erro do
detector): serve para descontar o offset do arquivo baixado antes de medir.

Requer `librosa` e `numpy` (ambiente de bancada, não roda no ci-local):

    /caminho/do/venv/bin/python tools/bench/alinhar_harmonix_croma.py \
        --audio ~/Music/harmonix --harmonix ~/harmonixset/dataset \
        --golden tools/fixtures/harmonix/grade_golden.json \
        --saida tools/fixtures/harmonix/grade_alinhamento_croma.json
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path


def main() -> int:
    try:
        import numpy as np
        import librosa
    except ImportError as erro:
        raise SystemExit(
            f"ERRO: alinhamento de croma precisa de numpy+librosa no Python de bancada ({erro})"
        ) from erro
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--audio", required=True, help="pasta com <faixa>.m4a/mp3/wav")
    parser.add_argument("--harmonix", required=True, help="dataset do Harmonix Set")
    parser.add_argument("--golden", required=True, help="grade_golden.json")
    parser.add_argument("--saida", required=True, help="JSON de saída")
    args = parser.parse_args()

    audio_dir = Path(args.audio).expanduser()
    harmonix = Path(args.harmonix).expanduser()
    golden = json.loads(Path(args.golden).read_text(encoding="utf-8"))["faixas"]

    def ler_batidas(caminho: Path) -> list[tuple[float, int]]:
        saida = []
        for linha in caminho.read_text(encoding="utf-8").splitlines():
            partes = linha.split()
            if len(partes) >= 3:
                saida.append((float(partes[0]), int(partes[1])))
        return saida

    faixas: dict[str, dict] = {}
    for faixa in sorted(golden):
        arquivo = None
        for extensao in ("m4a", "mp3", "wav", "flac", "opus", "webm", "ogg"):
            candidato = audio_dir / f"{faixa}.{extensao}"
            if candidato.is_file():
                arquivo = candidato
                break
        if arquivo is None:
            print(f"· {faixa}: sem áudio local — pulada")
            continue
        duracao = float(golden[faixa]["duracao_s"])
        try:
            y, sr = librosa.load(str(arquivo), sr=22050, mono=True, duration=duracao)
        except Exception as erro:  # noqa: BLE001 - relatório de bancada
            print(f"· {faixa}: falha ao carregar ({erro}) — pulada")
            continue
        chroma = librosa.feature.chroma_stft(
            y=y, sr=sr, n_fft=4096, hop_length=1024
        )
        novidade = np.maximum(0, np.diff(chroma, axis=1)).sum(axis=0)
        fps = sr / 1024
        meia_janela = int(round(0.02 * fps))

        def saliencia(tempos: np.ndarray) -> float:
            idx = np.round(tempos * fps).astype(int)
            idx = idx[(idx >= 0) & (idx < len(novidade))]
            if len(idx) == 0:
                return 0.0
            vals = [
                novidade[max(0, i - meia_janela) : min(len(novidade), i + meia_janela + 1)].max()
                for i in idx
            ]
            return float(np.mean(vals))

        anot = ler_batidas(
            harmonix / "beats_and_downbeats" / f"{faixa}.txt"
        )
        downbeats = np.array([t for t, pos in anot if pos == 1])
        if len(downbeats) < 2:
            print(f"· {faixa}: downbeats insuficientes — pulada")
            continue
        barra = float(np.median(np.diff(downbeats)))
        if not np.isfinite(barra) or barra <= 0:
            barra = 2.0
        taus = np.arange(0.0, barra, 0.01)
        escores = np.array([saliencia(downbeats + tau) for tau in taus])
        melhor = int(np.argmax(escores))
        tau = float(taus[melhor])
        contraste = (
            float(escores[melhor] / max(float(np.median(escores)), 1e-9))
            if len(escores)
            else 0.0
        )
        faixas[faixa] = {
            "barra_s": round(barra, 4),
            "deslocamento_s": round(tau, 3),
            "contraste": round(contraste, 2),
        }
        print(f"{faixa:<26} barra {barra:5.2f}s  tau {tau:5.2f}s  contraste {contraste:5.2f}")

    saida = {
        "fonte": "Harmonix Set (MIT) + download do YouTube; alinhamento de fase por inovação de croma",
        "metodo": (
            "tau em [0, barra) que maximiza a média da novidade positiva de croma "
            "(chroma_stft 22050/4096/1024) em torno dos downbeats anotados, busca de 10 ms; "
            "corrige só a fase relativa à barra, não o nível de beat"
        ),
        "aviso": (
            "Não é o DTW oficial do Harmonix (áudio original não distribuído). "
            "Mede contra o áudio baixado; use --sem-alinhamento para ver o cru."
        ),
        "faixas": faixas,
    }
    Path(args.saida).write_text(
        json.dumps(saida, ensure_ascii=False, indent=1) + "\n", encoding="utf-8"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
