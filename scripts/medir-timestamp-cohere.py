#!/usr/bin/env python3
"""Mede o erro do timestamp de palavra do Cohere Nano contra verdade sintética.

Mesmo instrumento do ``medir-timestamp-asr.py``, agora para o runtime Rust do
Cohere Nano (``mir_engine::cohere``): cada palavra é sintetizada isolada pelo
``say``, o silêncio de borda é recortado e a palavra é recolocada num mix com
gaps conhecidos. A verdade (início e fim de cada palavra) é conferida por rota
independente (energia antes/depois), e o Cohere transcreve pelo binário real
``transcrever_cohere`` (pesos ONNX int8 fora do repo).

Uso:
  python3 scripts/medir-timestamp-cohere.py \
      --bin target/release/examples/transcrever_cohere \
      --pesos ~/.cache/asr-exp/nano-ts-onnx

Precondições (fail-loud): ``say`` (vozes do macOS), ``ffmpeg`` e o binário com
os pesos; as 5 faixas reais de estúdio ficam para a paridade contra o PyTorch.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import os
import shutil
import statistics
import subprocess
import sys
import tempfile
import unicodedata

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_SPEC = importlib.util.spec_from_file_location(
    "medir_timestamp_asr", os.path.join(RAIZ, "scripts", "medir-timestamp-asr.py")
)
_ASR = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(_ASR)

FRASES = _ASR.FRASES_PADRAO
VOZES = {
    "pt": ["Eddy (Portuguese (Brazil))", "Flo (Portuguese (Brazil))"],
    "en": ["Eddy (English (US))", "Flo (English (US))"],
    "es": ["Eddy (Spanish (Spain))", "Flo (Spanish (Spain))"],
}
SR = _ASR.SR


def normalizar(texto: str) -> str:
    texto = unicodedata.normalize("NFKD", texto.lower())
    texto = "".join(c for c in texto if not unicodedata.combining(c))
    return "".join(c for c in texto if c.isalnum())


def constroi(voz: str, frase: list[str], pasta: str, gap_ms: int):
    """Como o instrumento do Whisper, mas guarda também a duração da palavra."""
    pcm = [0] * (SR * _ASR.LEAD_MS // 1000)
    pos = len(pcm)
    verdade = []
    for i, palavra in enumerate(frase):
        s2 = _ASR.recorta(_ASR.sintetiza(palavra, voz, f"{pasta}/w{i}"))
        verdade.append(
            {
                "palavra": palavra,
                "onset_ms": pos * 1000.0 / SR,
                "duracao_ms": len(s2) * 1000.0 / SR,
            }
        )
        pcm.extend(s2)
        pos += len(s2)
        gap = SR * gap_ms // 1000
        pcm.extend([0] * gap)
        pos += gap
    wav = f"{pasta}/sint_{len(os.listdir(pasta))}.wav"
    import struct
    import wave

    with wave.open(wav, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(struct.pack(f"<{len(pcm)}h", *pcm))
    return wav, verdade


def valida_verdade(wav: str, verdade: list[dict]) -> None:
    _ASR.valida_verdade(
        wav, [{"palavra": v["palavra"], "onset_ms": v["onset_ms"]} for v in verdade]
    )


def transcrever(binario: str, pesos: str, wav: str, idioma: str) -> list[dict]:
    r = subprocess.run(
        [binario, pesos, wav, idioma],
        capture_output=True,
        text=True,
        check=False,
    )
    if r.returncode != 0:
        raise RuntimeError(f"Cohere falhou em {wav}: {r.stderr.strip()[-500:]}")
    d = json.loads(r.stdout)
    return d.get("palavras", [])


def casar(verdade: list[dict], palavras: list[dict]):
    """Casa em ordem por LCS do texto normalizado; devolve pares (verdade, pred)."""
    a = [normalizar(v["palavra"]) for v in verdade]
    b = [normalizar(p["texto"]) for p in palavras]
    n, m = len(a), len(b)
    dp = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(n):
        for j in range(m):
            dp[i + 1][j + 1] = (
                dp[i][j] + 1 if a[i] == b[j] else max(dp[i][j + 1], dp[i + 1][j])
            )
    pares = []
    i, j = n, m
    while i > 0 and j > 0:
        if a[i - 1] == b[j - 1]:
            pares.append((verdade[i - 1], palavras[j - 1]))
            i -= 1
            j -= 1
        elif dp[i - 1][j] >= dp[i][j - 1]:
            i -= 1
        else:
            j -= 1
    pares.reverse()
    return pares


def estat(valores: list[float]) -> dict:
    abs_s = sorted(abs(v) for v in valores)
    return {
        "n": len(abs_s),
        "mediana": abs_s[len(abs_s) // 2] if abs_s else 0.0,
        "p90": abs_s[min(len(abs_s) - 1, int(0.9 * (len(abs_s) - 1)))] if abs_s else 0.0,
        "max": abs_s[-1] if abs_s else 0.0,
        "vies": statistics.mean(valores) if valores else 0.0,
        "ate100ms": (sum(1 for x in abs_s if x <= 100.0) / len(abs_s)) if abs_s else 0.0,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--bin", required=True, help="exemplo transcrever_cohere compilado")
    ap.add_argument("--pesos", required=True, help="pasta com os 7 arquivos ONNX do Nano")
    ap.add_argument("--idioma", default="auto", choices=["auto", "pt", "en", "es"])
    ap.add_argument("--linguas", default="pt,en,es", help="línguas sintetizadas e avaliadas")
    ap.add_argument("--prova-negativa", action="store_true", help="desloca a verdade em 500 ms")
    args = ap.parse_args()

    if not os.access(args.bin, os.X_OK):
        raise SystemExit(f"binário não executável: {args.bin}")
    for nome in ("say", "ffmpeg"):
        if shutil.which(nome) is None:
            raise SystemExit(f"precondição ausente: {nome}")
    if not os.path.isdir(args.pesos):
        raise SystemExit(f"pasta de pesos ausente: {args.pesos}")

    pasta = tempfile.mkdtemp(prefix="cohere-timestamp-")
    print(
        "lingua\tvoz\tn\tcasadas\tstart_med_ms\tstart_p90_ms\tstart_max_ms\t"
        "start_vies_ms\tstart_ate100\tend_med_ms\tend_p90_ms\tend_max_ms"
    )
    total_start: list[float] = []
    total_end: list[float] = []
    total_casadas = 0
    total_palavras = 0
    try:
        for lingua in [x.strip() for x in args.linguas.split(",") if x.strip()]:
            frase = FRASES[lingua]
            for voz in VOZES[lingua]:
                wav, verdade = constroi(voz, frase, pasta, _ASR.GAP_MS_PADRAO)
                valida_verdade(wav, verdade)
                if args.prova_negativa:
                    verdade = [
                        dict(v, onset_ms=v["onset_ms"] + 500.0) for v in verdade
                    ]
                palavras = transcrever(args.bin, args.pesos, wav, args.idioma)
                pares = casar(verdade, palavras)
                ini = [
                    (p["inicio_s"] * 1000.0) - v["onset_ms"] for v, p in pares
                ]
                fim = [
                    (p["fim_s"] * 1000.0)
                    - (v["onset_ms"] + v["duracao_ms"])
                    for v, p in pares
                ]
                si, se = estat(ini), estat(fim)
                total_start += ini
                total_end += fim
                total_casadas += len(pares)
                total_palavras += len(verdade)
                print(
                    f"{lingua}\t{voz}\t{len(verdade)}\t{len(pares)}\t"
                    f"{si['mediana']:.1f}\t{si['p90']:.1f}\t{si['max']:.1f}\t"
                    f"{si['vies']:+.1f}\t{si['ate100ms']:.2f}\t"
                    f"{se['mediana']:.1f}\t{se['p90']:.1f}\t{se['max']:.1f}"
                )
        si, se = estat(total_start), estat(total_end)
        print(
            f"TOTAL\t-\t{total_palavras}\t{total_casadas}\t"
            f"{si['mediana']:.1f}\t{si['p90']:.1f}\t{si['max']:.1f}\t"
            f"{si['vies']:+.1f}\t{si['ate100ms']:.2f}\t"
            f"{se['mediana']:.1f}\t{se['p90']:.1f}\t{se['max']:.1f}"
        )
        if args.prova_negativa:
            if si["mediana"] < 300.0:
                raise SystemExit(
                    f"prova negativa falhou: deslocar 500 ms devia piorar (mediana {si['mediana']:.1f})"
                )
    finally:
        shutil.rmtree(pasta, ignore_errors=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
