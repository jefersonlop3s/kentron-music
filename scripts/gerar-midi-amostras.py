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


def midi_acordes(acordes: list[list[int]], caminho: Path) -> None:
    """Como `midi`, mas cada evento é um ACORDE (notas simultâneas).

    Acorde é o material que o separador precisa: polifonia de verdade. O ataque
    simultâneo também dá um onset limpo por evento.
    """
    eventos: list[tuple[int, bytes]] = [(0, b"\xff\x51\x03" + (500000).to_bytes(3, "big"))]
    eventos.append((0, bytes([0xC0, 0x00])))
    pendente = 0  # o silêncio entra no delta do PRÓXIMO evento (evento vazio não existe)
    for acorde in acordes:
        for i, n in enumerate(acorde):
            eventos.append((pendente if i == 0 else 0, bytes([0x90, n, VELOCIDADE])))
            pendente = 0
        for i, n in enumerate(acorde):
            eventos.append((NOTA_TICKS if i == 0 else 0, bytes([0x80, n, 0x40])))
        pendente = GAP_TICKS
    cabecalho = b"MThd" + struct.pack(">IHHH", 6, 1, 2, PPQ)
    caminho.parent.mkdir(parents=True, exist_ok=True)
    caminho.write_bytes(cabecalho + trilha(eventos[:1]) + trilha(eventos[1:]))


def conferir(caminho: Path, esperado: int, simultaneos: bool) -> None:
    """Relê o MIDI escrito e confere contagem e intervalo de ataque.

    O gerador já produziu um arquivo corrompido uma vez (evento vazio com delta
    vira *running status*); esta conferência impede que isso passe em silêncio.
    """
    b = caminho.read_bytes()
    if b[:4] != b"MThd":
        raise SystemExit(f"{caminho}: não é MIDI")
    ntrk = struct.unpack(">H", b[10:12])[0]
    div = struct.unpack(">H", b[12:14])[0]
    i = 14
    for _ in range(ntrk):
        ln = struct.unpack(">I", b[i + 4:i + 8])[0]
        fim = i + 8 + ln
        i += 8
        tick = 0
        ataques: dict[int, list[int]] = {}
        while i < fim:
            d = 0
            while True:
                c = b[i]
                i += 1
                d = (d << 7) | (c & 0x7F)
                if not c & 0x80:
                    break
            tick += d
            st = b[i]
            if st == 0xFF:
                tipo = b[i + 1]
                i += 2
                n = 0
                while True:
                    c = b[i]
                    i += 1
                    n = (n << 7) | (c & 0x7F)
                    if not c & 0x80:
                        break
                i += n
                if tipo == 0x2F:
                    break
                continue
            alto = st & 0xF0
            if alto in (0x90, 0x80):
                nota, vel = b[i + 1], b[i + 2]
                i += 3
                if alto == 0x90 and vel > 0:
                    ataques.setdefault(tick, []).append(nota)
            elif alto in (0xC0, 0xD0):
                i += 2
            else:
                i += 3
        if ataques:
            ticks = sorted(ataques)
            if len(ticks) != esperado:
                raise SystemExit(f"{caminho.name}: {len(ticks)} ataques, esperado {esperado}")
            if simultaneos and any(len(ataques[t]) != 3 for t in ticks):
                raise SystemExit(f"{caminho.name}: acorde sem 3 notas simultâneas")
            if len(ticks) > 1:
                intervalo = (ticks[1] - ticks[0]) * 0.5 / div
                if abs(intervalo - 2.75) > 0.01:
                    raise SystemExit(f"{caminho.name}: intervalo {intervalo:.2f}s, esperado 2,75s")
            print(f"  ✓ {caminho.name}: {len(ticks)} ataques, intervalo 2,75 s")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--saida", type=Path, default=Path.home() / "Music/kentron-amostras/roteiro-midi")
    p.add_argument("--verificar", action="store_true", help="relê o que escreveu e confere")
    args = p.parse_args()

    maior = [36, 38, 40, 41, 43, 45, 47, 48, 50, 52, 53, 55, 57, 59, 60,
             62, 64, 65, 67, 69, 71, 72]          # C2 → C5, dó maior
    cromatica = list(range(C2, C5 + 1))            # semitom a semitom
    oitavas = [C2, 48, 60, C5]

    for nome, notas in (("notas_C2_C3_C4_C5", oitavas), ("maior_C2-C5", maior), ("cromatica_C2-C5", cromatica)):
        destino = args.saida / f"{nome}.mid"
        midi(notas, destino)
        print(f"{destino} · {len(notas)} notas · {len(notas) * 2.75:.1f} s")

    # Tríades diatônicas de dó maior, posição fundamental e voicing fechado,
    # em três registros — o material de ACORDE que o separador precisa.
    diatonica = [[0, 4, 7], [2, 5, 9], [4, 7, 11], [5, 9, 12], [7, 11, 14], [9, 12, 16], [11, 14, 17]]
    acordes = [[base + n for n in grau] for base in (48, 60, 36) for grau in diatonica]
    destino = args.saida / "acordes_C_maior.mid"
    midi_acordes(acordes, destino)
    print(f"{destino} · {len(acordes)} acordes (C3, C4, C2) · {len(acordes) * 2.75:.1f} s")

    if args.verificar:
        print("conferindo o que foi escrito:")
        for nome, n in (("notas_C2_C3_C4_C5", 4), ("maior_C2-C5", 22), ("cromatica_C2-C5", 37)):
            conferir(args.saida / f"{nome}.mid", n, simultaneos=False)
        conferir(args.saida / "acordes_C_maior.mid", 21, simultaneos=True)


if __name__ == "__main__":
    main()
