#!/usr/bin/env python3
"""Mede a TRANSFERÊNCIA do separador entre gravações — o teste que decide o lote.

O PoC de 2026-12-09 mostrou que o modelo aprende a **gravação**: +11,80 dB nas
gravações de treino e −1,67 dB numa gravação nova do mesmo instrumento. Este
script é aquele teste, reproduzível, para rodar a cada lote novo de amostras.

Treina um U-Net de máscara em misturas sintéticas de duas classes e avalia em
**arquivos inteiros de fora** (nunca vistos). O critério de aceite do lote é o
código de saída:

    0  validação > 0 dB   (separar uma gravação nova é melhor que não fazer nada)
    1  validação ≤ 0 dB   (o lote ainda não serve)
    2  não mediu          (menos de 2 arquivos por classe, ou áudio ilegível)

Uso:
  scripts/medir-transferencia.py --dados ~/Music/kentron-amostras/lote-2027-01 \\
      --A orgao --B piano
  scripts/medir-transferencia.py --A-file a.wav --B-file b.wav ... \\
      [--val-a x.wav] [--val-b y.wav] [--passos 1500] [--cpu]
  scripts/medir-transferencia.py --autoteste

Pré-requisitos (mesmo venv do exportador): Python 3.12 com torch, librosa,
numpy e soundfile, por exemplo em
`/private/var/folders/.../opencode/bench-venv/bin/python`.

As decisões de método que fizeram o número honesto (2026-12-09):
  - split por **arquivo**, não por recorte: variantes da mesma performance ficam
    do mesmo lado;
  - nível por **RMS**, não por pico: com pico, o violão entrava 13 dB abaixo;
  - entrada `log1p(mag/média)` e alvo na **magnitude** — invariantes a ganho;
  - máscaras **independentes** (sigmoid), não softmax: as classes não competem.
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

SR = 16000
DUR = 4.0
N = int(SR * DUR)
N_FFT = 1024
HOP = 256


def si_sdr(ref, est) -> float:
    """SI-SDR em dB (invariante a ganho global)."""
    import numpy as np

    a = ref - ref.mean()
    b = est - est.mean()
    n = min(len(a), len(b))
    a, b = a[:n], b[:n]
    alfa = float((b * a).sum() / max((a ** 2).sum(), 1e-12))
    erro = alfa * a - b
    return float(10 * math.log10(max(((alfa * a) ** 2).sum(), 1e-12) / max((erro ** 2).sum(), 1e-12)))


def autoteste() -> int:
    """Prova a métrica: invariância a ganho e oráculo melhor que o mix."""
    import numpy as np

    rng = np.random.default_rng(20261209)
    t = np.arange(SR, dtype=np.float64) / SR
    alvo = 0.4 * np.sin(2 * math.pi * 220 * t) + 0.1 * np.sin(2 * math.pi * 440 * t)
    outro = 0.3 * np.sin(2 * math.pi * 330 * t)
    mix = alvo + outro

    falhas = []
    # 1) invariância a ganho: 2× o sinal tem o mesmo SI-SDR
    a, b = si_sdr(alvo, mix), si_sdr(alvo, 2 * mix)
    if abs(a - b) > 1e-6:
        falhas.append(f"SI-SDR não é invariante a ganho ({a:.3f} × {b:.3f})")
    # 2) oráculo (filtro casado) melhor que o mix
    if si_sdr(alvo, alvo * 1.0) < 60:
        falhas.append("SI-SDR do próprio sinal deveria ser alto")
    # 3) o oráculo de máscara de Wiener bate o mix numa mistura real
    import librosa

    M = librosa.stft(mix, n_fft=N_FFT, hop_length=HOP)
    S = np.abs(librosa.stft(alvo, n_fft=N_FFT, hop_length=HOP))
    O = np.abs(librosa.stft(outro, n_fft=N_FFT, hop_length=HOP))
    oraculo = librosa.istft(M * (S ** 2 / (S ** 2 + O ** 2 + 1e-10)), hop_length=HOP, length=N)
    if si_sdr(alvo, oraculo) <= si_sdr(alvo, mix):
        falhas.append("o oráculo não bateu o mix")
    # 4) máscara nula devolve silêncio, não erro
    if abs(float(np.abs(librosa.istft(M * 0.0, hop_length=HOP, length=N)).max())) > 1e-9:
        falhas.append("máscara nula não devolveu silêncio")

    if falhas:
        for f in falhas:
            print(f"❌ {f}")
        return 1
    print("✅ autoteste da métrica: ganho, oráculo e máscara nula")
    return 0


def carregar(caminho: Path):
    import librosa
    import numpy as np
    import soundfile as sf

    x, sr = sf.read(str(caminho), always_2d=True, dtype="float32")
    m = x.mean(1)
    if sr != SR:
        m = librosa.resample(m, orig_sr=sr, target_sr=SR)
    pico = float(np.abs(m).max())
    return m / pico if pico > 0 else m


def stft(x):
    import librosa

    return librosa.stft(x, n_fft=N_FFT, hop_length=HOP)


class UNet:
    """Cria o modelo; o import de torch fica fora do autoteste."""

    @staticmethod
    def criar(canais: int = 2):
        import torch
        import torch.nn as nn

        class Rede(nn.Module):
            def __init__(self):
                super().__init__()

                def bloco(i, o):
                    return nn.Sequential(
                        nn.Conv2d(i, o, 3, padding=1), nn.BatchNorm2d(o), nn.ReLU(),
                        nn.Conv2d(o, o, 3, padding=1), nn.BatchNorm2d(o), nn.ReLU(),
                    )

                self.e1 = bloco(1, 16)
                self.e2 = bloco(16, 32)
                self.e3 = bloco(32, 64)
                self.pool = nn.MaxPool2d(2)
                self.u3 = nn.ConvTranspose2d(64, 32, 2, stride=2)
                self.d3 = bloco(64, 32)
                self.u2 = nn.ConvTranspose2d(32, 16, 2, stride=2)
                self.d2 = bloco(32, 16)
                self.saida = nn.Conv2d(16, canais, 1)

            @staticmethod
            def _ajustar(x, alvo):
                if x.shape[2:] != alvo.shape[2:]:
                    x = nn.functional.interpolate(x, size=alvo.shape[2:], mode="nearest")
                return x

            def forward(self, x):
                e1 = self.e1(x)
                e2 = self.e2(self.pool(e1))
                e3 = self.e3(self.pool(e2))
                d3 = self.d3(torch.cat([self._ajustar(self.u3(e3), e2), e2], 1))
                d2 = self.d2(torch.cat([self._ajustar(self.u2(d3), e1), e1], 1))
                return torch.sigmoid(self.saida(d2))

        return Rede()


def entrada(mag, torch):
    import numpy as np

    a = np.log1p(mag / (mag.mean(axis=(-2, -1), keepdims=True) + 1e-9))
    return torch.tensor(a, dtype=torch.float32).unsqueeze(0)


def recorte(x, rng, tentativas=10):
    """Recorte de DUR s evitando silêncio; normaliza por RMS (não por pico)."""
    import numpy as np

    # Guarda: passar a LISTA de gravações aqui fazia o `np.pad` tentar alocar
    # 64k × 666k amostras e o processo morrer com SIGKILL sem mensagem.
    if not isinstance(x, np.ndarray) or x.ndim != 1:
        raise TypeError(f"recorte espera uma gravação 1-D, recebeu {type(x).__name__}")

    piso = 0.08 * float(np.median(np.abs(x[:: max(1, len(x) // 4000)])))
    y = None
    for _ in range(tentativas):
        i = rng.randrange(0, max(1, len(x) - N))
        y = x[i:i + N]
        if len(y) < N:
            y = np.pad(y, (0, N - len(y)))
        if math.sqrt(float((y ** 2).mean())) >= piso:
            break
    return y / (math.sqrt(float((y ** 2).mean())) + 1e-9) * 0.1


def mistura(rec, presentes, rng):
    import numpy as np

    fontes = [np.zeros(N, dtype=np.float32) for _ in range(2)]
    for k in presentes:
        ganho = 10 ** (rng.uniform(-8, 0) / 20)
        fontes[k] = rec[k] * ganho
    return fontes[0] + fontes[1], np.stack(fontes)


def avaliar(modelo, va, vb, disp, torch, rng, n=120):
    import librosa
    import numpy as np

    md, mx, orc = [], [], []
    with torch.no_grad():
        for _ in range(n):
            rec = [recorte(rng.choice(va), rng), recorte(rng.choice(vb), rng)]
            mix, fontes = mistura(rec, [0, 1], rng)
            M = stft(mix)
            s = modelo(entrada(np.abs(M), torch)[None].to(disp))[0].cpu().numpy()
            for k in (0, 1):
                S = np.abs(stft(fontes[k]))
                O = np.abs(stft(fontes[1 - k])) ** 2
                orc.append(si_sdr(fontes[k], librosa.istft(M * (S ** 2 / (S ** 2 + O + 1e-10)), hop_length=HOP, length=N)))
                md.append(si_sdr(fontes[k], librosa.istft(M * s[k], hop_length=HOP, length=N)))
                mx.append(si_sdr(fontes[k], mix))
    return float(np.mean(md)), float(np.mean(mx)), float(np.mean(orc))


def arquivos_de(pasta: Path):
    return sorted(p for p in pasta.rglob("*.wav") if p.suffix.lower() == ".wav")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--dados", type=Path)
    p.add_argument("--A", help="subpasta da classe A (ex.: orgao)")
    p.add_argument("--B", help="subpasta da classe B (ex.: piano)")
    p.add_argument("--A-file", action="append", default=[])
    p.add_argument("--B-file", action="append", default=[])
    p.add_argument("--val-a", action="append", default=[])
    p.add_argument("--val-b", action="append", default=[])
    p.add_argument("--passos", type=int, default=1500)
    p.add_argument("--semente", type=int, default=20261209)
    p.add_argument("--cpu", action="store_true")
    p.add_argument("--autoteste", action="store_true")
    args = p.parse_args()

    if args.autoteste:
        return autoteste()

    import numpy as np
    import torch

    if args.dados and args.A and args.B:
        a = arquivos_de(args.dados / args.A)
        b = arquivos_de(args.dados / args.B)
    else:
        a = [Path(x).expanduser() for x in args.A_file]
        b = [Path(x).expanduser() for x in args.B_file]
    if len(a) < 2 or len(b) < 2:
        print("erro: preciso de ≥ 2 arquivos por classe (o split é por arquivo)", file=sys.stderr)
        return 2

    rng = random.Random(args.semente)
    torch.manual_seed(args.semente)
    np.random.seed(args.semente)

    val_a = [Path(x).expanduser() for x in args.val_a] or [a[-1]]
    val_b = [Path(x).expanduser() for x in args.val_b] or [b[-1]]
    tre_a = [x for x in a if x not in val_a]
    tre_b = [x for x in b if x not in val_b]
    if not tre_a or not tre_b:
        print("erro: o conjunto de validação consumiu o de treino", file=sys.stderr)
        return 2

    print(f"classe A: treino {[x.name for x in tre_a]} · validação {[x.name for x in val_a]}")
    print(f"classe B: treino {[x.name for x in tre_b]} · validação {[x.name for x in val_b]}")

    print("lendo o áudio…", flush=True)
    try:
        ta = [carregar(x) for x in tre_a]
        tb = [carregar(x) for x in tre_b]
        va = [carregar(x) for x in val_a]
        vb = [carregar(x) for x in val_b]
    except Exception as erro:  # áudio ilegível não vira número
        print(f"erro ao ler o áudio: {erro}", file=sys.stderr)
        return 2

    disp = "cpu" if args.cpu or not torch.backends.mps.is_available() else "mps"
    modelo = UNet.criar(2).to(disp)
    print(f"modelo criado em {disp}", flush=True)
    opt = torch.optim.Adam(modelo.parameters(), lr=1e-3)
    agenda = torch.optim.lr_scheduler.CosineAnnealingLR(opt, T_max=args.passos, eta_min=1e-4)
    for passo in range(args.passos + 1):
        if passo % 250 == 0:
            modelo.eval()
            md, mx, orc = avaliar(modelo, va, vb, disp, torch, rng, n=40)
            print(f"passo {passo:5d} · val {md:+6.2f} · mix {mx:+6.2f} · oráculo {orc:+6.2f}", flush=True)
            modelo.train()
        xs, al, mg = [], [], []
        for _ in range(8):
            rec = [recorte(rng.choice(ta), rng), recorte(rng.choice(tb), rng)]
            mix, fontes = mistura(rec, [0, 1], rng)
            mag = np.abs(stft(mix))
            alvos = np.stack([np.abs(stft(fontes[0])), np.abs(stft(fontes[1]))])
            xs.append(entrada(mag, torch)[None])
            al.append(torch.tensor(alvos)[None])
            mg.append(torch.tensor(mag)[None, None])
        x, A, Mg = torch.cat(xs).to(disp), torch.cat(al).to(disp), torch.cat(mg).to(disp)
        s = modelo(x)
        perda = (s * Mg - A).abs().sum() / (Mg.sum() + 1e-8)
        opt.zero_grad()
        perda.backward()
        opt.step()
        agenda.step()

    modelo.eval()
    md_v, mx_v, orc_v = avaliar(modelo, va, vb, disp, torch, rng, n=200)
    md_t, mx_t, orc_t = avaliar(modelo, ta, tb, disp, torch, rng, n=200)
    print("\n| conjunto | modelo | mix | oráculo |")
    print("|---|---|---|---|")
    print(f"| treino (recortes novos) | {md_t:+.2f} dB | {mx_t:+.2f} | {orc_t:+.2f} |")
    print(f"| **validação (gravação de fora)** | **{md_v:+.2f} dB** | {mx_v:+.2f} | {orc_v:+.2f} |")
    if md_v > 0:
        print("\n✅ o lote transfere: separar uma gravação nova bate o mix")
        return 0
    print(f"\n❌ o lote ainda não transfere ({md_v:+.2f} dB ≤ 0): mais gravações distintas")
    return 1


if __name__ == "__main__":
    sys.exit(main())
