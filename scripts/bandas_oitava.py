#!/usr/bin/env python3
"""
bandas_oitava.py — perfil de energia por banda de oitava (LTAS) por fonte.

Mede o espectro médio de longo prazo (Long-Term Average Spectrum) de cada
arquivo e soma a potência em bandas de oitava completas, com centros
nominais ISO 266 (31,5 Hz a 16 kHz) e bordas de base 10 (IEC 61260-1).

Saída por arquivo:
  - nível de cada banda em dB relativo à banda mais forte (0 dB = pico);
  - opcionalmente em dBFS absoluto (--absoluto).

Regras que evitam os erros da tabela original:
  1. Todas as bandas, sem pular nenhuma.
  2. Uma única referência para todas as fontes (banda mais forte = 0 dB).
  3. Trechos de silêncio fora da média (gate relativo), para a pausa não
     "diluir" o espectro.
  4. Potência somada (não média de dB) dentro de cada banda.

Uso:
  python3 bandas_oitava.py stems/*.wav
  python3 bandas_oitava.py --csv perfil.csv stems/*.wav
  python3 bandas_oitava.py --autoteste     # sinais de teste com resultado conhecido

Dependências: numpy, scipy, soundfile (ou librosa, para MP3 em versões antigas
do libsndfile).
"""

from __future__ import annotations

import argparse
import csv
import math
import sys
from pathlib import Path

import numpy as np

# Centros nominais ISO 266 e exatos IEC 61260-1 (base 10, G = 10^0,3)
NOMINAIS = ["31,5", "63", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
ROTULOS = ["31,5 Hz", "63 Hz", "125 Hz", "250 Hz", "500 Hz", "1 kHz", "2 kHz", "4 kHz", "8 kHz", "16 kHz"]
CSV_HZ = ["31.5", "63", "125", "250", "500", "1000", "2000", "4000", "8000", "16000"]
G = 10 ** 0.3
INDICES = range(-15, 15, 3)  # x/b com b = 1 → fm = 1000 · G^(x/3)
CENTROS = [1000.0 * G ** (x / 3) for x in INDICES]
BORDAS = [(fm * G ** (-1 / 2), fm * G ** (1 / 2)) for fm in CENTROS]

N_FFT = 16384          # ~2,9 Hz por bin a 48 kHz: resolve a banda de 31,5 Hz
SALTO = N_FFT // 4
GATE_DB = 40.0         # descarta quadros 40 dB abaixo do quadro mais forte
PISO_DB = -120.0


def carregar(caminho: Path) -> tuple[np.ndarray, int]:
    """Lê o arquivo como mono float64."""
    try:
        import soundfile as sf

        x, sr = sf.read(str(caminho), always_2d=True, dtype="float64")
        return x.mean(axis=1), int(sr)
    except Exception:
        import librosa  # fallback para formatos que o libsndfile não abre

        x, sr = librosa.load(str(caminho), sr=None, mono=True)
        return x.astype(np.float64), int(sr)


def espectro_medio(x: np.ndarray, sr: int) -> tuple[np.ndarray, np.ndarray]:
    """Potência média por bin (só quadros ativos) e as frequências dos bins."""
    if len(x) < N_FFT:
        x = np.pad(x, (0, N_FFT - len(x)))
    janela = np.hanning(N_FFT)
    norma = np.sum(janela ** 2)
    n_quadros = 1 + (len(x) - N_FFT) // SALTO
    idx = np.arange(N_FFT)[None, :] + SALTO * np.arange(n_quadros)[:, None]
    quadros = x[idx] * janela
    pot = np.abs(np.fft.rfft(quadros, axis=1)) ** 2 / norma
    pot[:, 1:-1] *= 2.0  # espectro unilateral

    energia = pot.sum(axis=1)
    limiar = energia.max() * 10 ** (-GATE_DB / 10)
    ativos = energia >= limiar
    freqs = np.fft.rfftfreq(N_FFT, 1.0 / sr)
    return pot[ativos].mean(axis=0), freqs


def niveis_por_banda(pot: np.ndarray, freqs: np.ndarray, sr: int) -> list[float | None]:
    """Potência somada em cada banda, em dB (None se a banda passa de Nyquist)."""
    niveis: list[float | None] = []
    for lo, hi in BORDAS:
        if lo >= sr / 2:
            niveis.append(None)
            continue
        sel = (freqs >= lo) & (freqs < hi)
        p = pot[sel].sum() / N_FFT
        niveis.append(10 * math.log10(p) if p > 0 else PISO_DB)
    return niveis


def perfil(x: np.ndarray, sr: int, absoluto: bool = False) -> list[float | None]:
    pot, freqs = espectro_medio(x, sr)
    niveis = niveis_por_banda(pot, freqs, sr)
    if absoluto:
        return niveis
    pico = max(v for v in niveis if v is not None)
    return [None if v is None else max(v - pico, PISO_DB) for v in niveis]


def formatar(v: float | None) -> str:
    if v is None:
        return "—"
    if v <= -60:
        return "< −60"
    return f"{v:+.1f}".replace(".", ",").replace("-", "−")


def imprimir_tabela(linhas: list[tuple[str, list[float | None]]]) -> None:
    cab = "| fonte | " + " | ".join(ROTULOS) + " |"
    print(cab)
    print("| --- " * (len(NOMINAIS) + 1) + "|")
    for nome, vals in linhas:
        print(f"| {nome} | " + " | ".join(formatar(v) for v in vals) + " |")


# ---------------------------------------------------------------- autoteste

def _dec(v: float, sinal: bool = False) -> str:
    return (f"{v:+.2f}" if sinal else f"{v:.2f}").replace(".", ",")


def _rosa(n: int, sr: int, rng: np.random.Generator) -> np.ndarray:
    """Ruído rosa: mesma energia por oitava."""
    espec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / sr)
    f[0] = f[1]
    espec /= np.sqrt(f)
    y = np.fft.irfft(espec, n)
    return y / np.max(np.abs(y)) * 0.5


def autoteste() -> int:
    sr = 48000
    n = sr * 20
    rng = np.random.default_rng(7)
    t = np.arange(n) / sr
    falhas = 0

    def checar(nome: str, ok: bool, detalhe: str) -> None:
        nonlocal falhas
        print(f"[{'OK ' if ok else 'FALHOU'}] {nome}: {detalhe}")
        falhas += 0 if ok else 1

    # 1) Senoide em 4186 Hz (frequência de C8): tudo na banda de 4 kHz
    p = perfil(0.5 * np.sin(2 * math.pi * 4186.0 * t), sr)
    i4k = NOMINAIS.index("4k")
    outras = max(v for i, v in enumerate(p) if i != i4k and v is not None)
    checar("senoide 4186 Hz", p[i4k] == 0.0 and outras < -60,
           f"4k = {formatar(p[i4k])} dB, maior outra banda = {formatar(outras)} dB")

    # 2) Ruído rosa: bandas de 63 Hz a 8 kHz planas (±1 dB)
    p = perfil(_rosa(n, sr, rng), sr)
    meio = [v for v, nm in zip(p, NOMINAIS) if nm not in ("31,5", "16k")]
    checar("ruído rosa", max(meio) - min(meio) <= 1.0,
           f"variação 63 Hz–8 kHz = {_dec(max(meio) - min(meio))} dB (esperado ≤ 1)")

    # 3) Ruído branco: +3 dB por oitava
    p = perfil(rng.standard_normal(n) * 0.1, sr)
    passos = [b - a for a, b in zip(p[1:8], p[2:9])]
    media = sum(passos) / len(passos)
    checar("ruído branco", abs(media - 3.01) <= 0.3,
           f"inclinação média = {_dec(media, True)} dB/oitava (esperado +3,01)")

    # 4) Silêncio no meio não pode mudar o perfil (gate)
    sinal = _rosa(n, sr, rng)
    com_pausa = np.concatenate([sinal, np.zeros(n), sinal])
    a, b = perfil(sinal, sr), perfil(com_pausa, sr)
    dif = max(abs(x - y) for x, y in zip(a, b) if x is not None)
    checar("gate de silêncio", dif <= 0.5, f"diferença máxima = {_dec(dif)} dB (esperado ≤ 0,5)")

    print("\nTodos os testes passaram." if falhas == 0 else f"\n{falhas} teste(s) falharam.")
    return 1 if falhas else 0


# ---------------------------------------------------------------- CLI

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("arquivos", nargs="*", type=Path)
    ap.add_argument("--csv", type=Path, help="grava também em CSV")
    ap.add_argument("--absoluto", action="store_true", help="níveis em dBFS em vez de relativos ao pico")
    ap.add_argument("--autoteste", action="store_true", help="roda os sinais de teste e sai")
    args = ap.parse_args()

    if args.autoteste:
        return autoteste()
    if not args.arquivos:
        ap.error("informe ao menos um arquivo (ou --autoteste)")

    linhas = []
    for arq in args.arquivos:
        x, sr = carregar(arq)
        linhas.append((arq.stem, perfil(x, sr, args.absoluto)))

    imprimir_tabela(linhas)

    if args.csv:
        with args.csv.open("w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            w.writerow(["fonte"] + [f"{n}_Hz" for n in CSV_HZ])
            for nome, vals in linhas:
                w.writerow([nome] + ["" if v is None else f"{v:.2f}" for v in vals])
    return 0


if __name__ == "__main__":
    sys.exit(main())
