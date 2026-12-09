#!/usr/bin/env python3
"""Gera os MIDI do roteiro de captura: notas, escala maior e cromática.

O dono renderiza no SampleTank (ou em qualquer instrumento) carregando estes
arquivos e gravando o áudio. O MIDI já traz o que a análise exige:

  - **silêncio de 0,75 s entre notas** (a regra de identidade segmenta notas
    isoladas com gap ≥ 0,35 s; sem o silêncio o arquivo não é analisável);
  - nota sustentada por **2 s** (mede retenção, que é o que separa 1a de 1b);
  - **velocity fixa 100** (camadas de velocity mudam o timbre);
  - 120 BPM, então 1 tempo = 0,5 s e as contas ficam legíveis no DAW.

  uso: scripts/gerar-midi-amostras.py [--saida ~/Music/kentron-amostras/roteiro-midi]

Só biblioteca padrão. Os arquivos são reutilizáveis para todos os patches: troque
o instrumento no SampleTank e renderize de novo.
"""

from __future__ import annotations

import argparse
import struct
from pathlib import Path

PPQ = 480
BPM = 120
NOTA_TICKS = int(2.0 / 0.5 * PPQ)      # 2 s
GAP_TICKS = int(0.75 / 0.5 * PPQ)      # 0,75 s
VELOCIDADE = 100

# C2 = 36 no padrão MIDI (C4 = 60, o dó central).
C2, C5 = 36, 72


def varint(n: int) -> bytes:
    if n < 0:
        raise ValueError("delta negativo")
    dados = [n & 0x7F]
    n >>= 7
    while n:
        dados.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(dados))


def trilha(eventos: list[tuple[int, bytes]]) -> bytes:
    """Monta uma trilha MTrk a partir de (delta, evento)."""
    corpo = b"".join(varint(d) + e for d, e in eventos)
    corpo += varint(0) + b"\xff\x2f\x00"  # end of track
    return b"MTrk" + struct.pack(">I", len(corpo)) + corpo


def midi(notas: list[int], caminho: Path) -> None:
    t = 0
    eventos: list[tuple[int, bytes]] = [(0, b"\xff\x51\x03" + (500000).to_bytes(3, "big"))]
    eventos.append((0, bytes([0xC0, 0x00])))  # programa 0: o patch real vem do SampleTank
    for n in notas:
        eventos.append((t, bytes([0x90, n, VELOCIDADE])))
        eventos.append((NOTA_TICKS, bytes([0x80, n, 0x40])))
        t = GAP_TICKS
    cabecalho = b"MThd" + struct.pack(">IHHH", 6, 1, 2, PPQ)
    caminho.parent.mkdir(parents=True, exist_ok=True)
    caminho.write_bytes(cabecalho + trilha(eventos[:1]) + trilha(eventos[1:]))


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--saida", type=Path, default=Path.home() / "Music/kentron-amostras/roteiro-midi")
    args = p.parse_args()

    maior = [36, 38, 40, 41, 43, 45, 47, 48, 50, 52, 53, 55, 57, 59, 60,
             62, 64, 65, 67, 69, 71, 72]          # C2 → C5, dó maior
    cromatica = list(range(C2, C5 + 1))            # semitom a semitom
    oitavas = [C2, 48, 60, C5]

    for nome, notas in (("notas_C2_C3_C4_C5", oitavas), ("maior_C2-C5", maior), ("cromatica_C2-C5", cromatica)):
        destino = args.saida / f"{nome}.mid"
        midi(notas, destino)
        print(f"{destino} · {len(notas)} notas · {len(notas) * 2.75:.1f} s")


if __name__ == "__main__":
    main()
