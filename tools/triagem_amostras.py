#!/usr/bin/env python3
"""Triagem do material de treino: este arquivo serve de FONTE ISOLADA?

A lição de 2026-12-09 (skill `conjunto-de-teste-de-fora`): o PoC treinou com
`ig_ChAQawXgOVN` como "órgão" e o arquivo era **música inteira** (75,9% de
bateria+baixo+voz nos stems). Alvo contaminado não se descobre olhando a pasta —
descobre-se medindo. Este comando é a medida.

Regra: a fração `(drums + bass + vocals) / total` dos stems do separador diz se
o arquivo é fonte ou mix. Calibração medida em 2026-12-09 (22 arquivos):

    mixes rotulados pelo dono   53,8% – 82,8%   (mediana 66,9%)
    fontes isoladas             0,5% – 19,2%
    falso positivo conhecido    nota aguda pinçada (`violao_C6`) = 92,4%

Por isso o limite de aceite é **< 15%**, a faixa 15–40% é **suspeita** (ouvir) e
`> 40%` é **mix**. E por isso **nota única não é evidência de família**: a regra
de identidade exige ≥ 3 notas isoladas, e o detector de mix erra em nota pinçada.

  uso: tools/triagem_amostras.py <arquivo.wav> [...] [--stems-dir DIR]
       tools/triagem_amostras.py --lote <dir> [--stems-dir DIR]
       tools/triagem_amostras.py --autoteste

  `--separar` roda o separador ONNX antes de medir (custa ~1/3 do tempo real).
  Sem `--separar` e sem os stems em disco, sai **2** (não mediu) — não inventa.

Sai 0 quando todos os arquivos são aceitos, 1 quando há mix/suspeita, 2 quando
não há como medir. Só depende da biblioteca padrão: roda no `ci-local`.
"""

from __future__ import annotations

import argparse
import array
import math
import subprocess
import sys
import wave
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
MIR = RAIZ / "target" / "release" / "mir"
DUMP = RAIZ / "target" / "release" / "examples" / "identidade_dump"
STEMS_PADRAO = Path("/tmp/kentron-stems")

# Fronteiras da calibração de 2026-12-09 (ver docstring).
ACEITA = 15.0
MIX = 40.0
# Dois stems melódicos acima disto, juntos, são dois instrumentos. Medido em
# 2026-12-09: o mix violão+órgão dá piano 44% e guitarra 46%; nas fontes limpas o
# segundo stem nunca passa de 17%.
DOIS_INSTRUMENTOS = 25.0
# Abaixo disto o arquivo é uma nota, não uma performance — serve de alvo, não de
# evidência de família (a regra exige ≥ 3 notas isoladas).
DURACAO_MINIMA_S = 10.0
# Passo de amostragem do RMS: a medida é a FRAÇÃO entre stems, não loudness
# absoluto, então amostrar é suficiente e evita somar 17 milhões de amostras.
PASSO = 8

INSTRUMENTOS = (
    "piano", "orgao", "violao_nylon", "violao_aco",
    "guitarra_limpa", "guitarra_efeito", "mix",
)


def rms_wav(caminho: Path) -> float:
    """RMS de um WAV PCM 16 bits, por amostragem de QUADROS.

    O passo é aplicado a quadros, não a amostras: com estéreo intercalado, um
    passo par sobre as amostras lê só um canal — medido em 2026-12-09, o stem de
    bateria (panoramizado) saía 2,4× abaixo e a fração de banda caía de 21,9%
    para 12,1%, virando "aceita" um arquivo suspeito.
    """
    with wave.open(str(caminho), "rb") as w:
        if w.getsampwidth() != 2:
            raise ValueError(f"{caminho.name}: só PCM 16 bits (é {w.getsampwidth() * 8} bits)")
        canais = w.getnchannels()
        dados = w.readframes(w.getnframes())
    amostras = array.array("h")
    amostras.frombytes(dados)
    if sys.byteorder == "big":
        amostras.byteswap()
    quadros = len(amostras) // canais
    if quadros == 0:
        return 0.0
    soma = 0
    contados = 0
    for q in range(0, quadros, PASSO):
        base = q * canais
        for c in range(canais):
            v = amostras[base + c]
            soma += v * v
            contados += 1
    return math.sqrt(soma / contados) / 32768.0


def duracao_s(caminho: Path) -> float:
    with wave.open(str(caminho), "rb") as w:
        return w.getnframes() / float(w.getframerate())


def fracoes(pasta_stems: Path) -> dict[str, float] | None:
    """Fração de cada stem no total; None quando não há stems."""
    if not pasta_stems.is_dir():
        return None
    valores = {}
    for stem in ("drums", "bass", "vocals", "other", "guitar", "piano"):
        wav = pasta_stems / f"{stem}.wav"
        if wav.exists():
            valores[stem] = rms_wav(wav)
    if not valores:
        return None
    total = sum(valores.values())
    if total <= 0:
        return None
    return {k: v / total for k, v in valores.items()}


def identidade(caminho: Path) -> tuple[str, str]:
    """Família e medidas do `identidade_dump`; ('?','?') quando não há dump."""
    if not DUMP.exists():
        return "?", "?"
    try:
        saida = subprocess.run([str(DUMP), str(caminho)], capture_output=True,
                               text=True, check=True, timeout=600).stdout
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        return "?", "?"
    for linha in saida.splitlines():
        if linha.strip().startswith("família"):
            partes = [p.strip() for p in linha.replace("·", "|").split("|")]
            familia = partes[0].split()[-1]
            return familia, " · ".join(partes[1:])
    return "?", "?"


def veredito(fracoes_stems: dict[str, float] | None, duracao: float) -> tuple[str, str]:
    """Decide o que fazer com o arquivo. Devolve (rótulo, razão)."""
    if fracoes_stems is None:
        return "não mediu", "sem stems em disco e sem --separar"
    banda = sum(fracoes_stems.get(s, 0.0) for s in ("drums", "bass", "vocals"))
    pct = banda * 100
    if banda >= MIX / 100:
        return "mix", f"{pct:.1f}% de bateria+baixo+voz — não serve de fonte (serve de validação)"
    if banda >= ACEITA / 100:
        return "suspeita", f"{pct:.1f}% de banda na faixa 15–40% — ouvir antes de aceitar"
    # Um mix SEM seção rítmica escapa da fração de banda — foi o caso de
    # `100percent_SampleTank4` (violão + órgão, 46%/44%), aceito como "isolado".
    # Dois stems melódicos dominantes juntos ⇒ dois instrumentos.
    piano, guitarra = fracoes_stems.get("piano", 0.0), fracoes_stems.get("guitar", 0.0)
    if piano >= DOIS_INSTRUMENTOS / 100 and guitarra >= DOIS_INSTRUMENTOS / 100:
        return "mix", (f"piano {piano*100:.0f}% e guitarra {guitarra*100:.0f}% dominam juntos "
                       "— mix de dois instrumentos, mesmo sem bateria/baixo/voz")
    if duracao < DURACAO_MINIMA_S:
        return "nota única", f"{pct:.1f}% de banda, mas só {duracao:.1f}s — alvo válido, não evidência de família"
    return "aceita", f"{pct:.1f}% de banda e {duracao:.1f}s"


def instrumento_do_caminho(caminho: Path) -> str:
    for parte in reversed(caminho.parts[:-1]):
        if parte in INSTRUMENTOS:
            return parte
    return "?"


def separar(caminho: Path) -> None:
    subprocess.run([str(MIR), str(caminho), "--stems", "onnx"],
                   capture_output=True, check=True)


def autoteste() -> int:
    """Prova a tabela de decisão nos dois sentidos, sem áudio."""
    def fr(banda, piano=0.0, guitarra=0.0):
        return {"drums": banda / 3, "bass": banda / 3, "vocals": banda / 3,
                "piano": piano, "guitar": guitarra}

    casos = [
        (fr(0.005), 60.0, "aceita"),
        (fr(0.149), 60.0, "aceita"),
        (fr(0.15), 60.0, "suspeita"),
        (fr(0.39), 60.0, "suspeita"),
        (fr(0.40), 60.0, "mix"),
        (fr(0.03, piano=0.44, guitarra=0.46), 60.0, "mix"),   # violão + órgão
        (fr(0.03, piano=0.80, guitarra=0.04), 60.0, "aceita"), # piano sozinho
        (fr(0.00, piano=0.17, guitarra=0.82), 60.0, "aceita"), # guitarra sozinha
        (fr(0.924), 2.2, "mix"),          # violao_C6 medido: nota aguda vira "bateria"
        (fr(0.005), 4.9, "nota única"),   # orgao_C4
        (None, 60.0, "não mediu"),
    ]
    falhas = 0
    for fracoes_caso, dur, esperado in casos:
        obtido, _ = veredito(fracoes_caso, dur)
        if obtido != esperado:
            print(f"❌ banda={banda} dur={dur}: esperado {esperado}, obtido {obtido}")
            falhas += 1
    if falhas:
        return 1
    print(f"✅ autoteste: {len(casos)} casos de decisão, incluindo o falso positivo medido")
    return 0


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("arquivos", nargs="*", type=Path)
    p.add_argument("--lote", type=Path, help="diretório com .wav a triar (rótulo vem do caminho)")
    p.add_argument("--stems-dir", type=Path, default=STEMS_PADRAO)
    p.add_argument("--separar", action="store_true", help="roda o separador ONNX antes de medir")
    p.add_argument("--sem-identidade", action="store_true", help="não chama o identidade_dump")
    p.add_argument("--tsv", action="store_true", help="saída TSV (para colar no manifesto)")
    p.add_argument("--autoteste", action="store_true")
    args = p.parse_args()

    if args.autoteste:
        return autoteste()

    alvos = list(args.arquivos)
    if args.lote:
        alvos += sorted(a for a in args.lote.rglob("*.wav") if a not in alvos)
    if not alvos:
        p.print_help()
        return 2

    linhas = []
    pior = 0
    for caminho in alvos:
        if not caminho.exists():
            print(f"erro: {caminho} não existe", file=sys.stderr)
            return 2
        if args.separar:
            separar(caminho)
        pasta = args.stems_dir / caminho.stem
        try:
            fracoes_stems = fracoes(pasta)
            dur = duracao_s(caminho)
        except (wave.Error, ValueError, OSError) as erro:
            print(f"{caminho.name}\tnão mediu\t{erro}")
            pior = max(pior, 2)
            continue
        rotulo, razao = veredito(fracoes_stems, dur)
        familia, medidas = ("?", "?") if args.sem_identidade else identidade(caminho)
        instrumento = instrumento_do_caminho(caminho)
        if args.tsv:
            banda_txt = "?" if fracoes_stems is None else f"{sum(fracoes_stems.get(s, 0.0) for s in ('drums', 'bass', 'vocals')) * 100:.1f}"
            linhas.append(f"{caminho.name}\t{instrumento}\t{dur:.1f}\t{banda_txt}\t{familia}\t{rotulo}\t{medidas}")
        else:
            print(f"\n{caminho.name}  [{rotulo}]")
            print(f"  {razao}")
            print(f"  família medida: {familia} · {medidas}")
            print(f"  instrumento pelo caminho: {instrumento}")
        if rotulo != "aceita":
            pior = max(pior, 2 if rotulo == "não mediu" else 1)

    if args.tsv:
        print("arquivo\tinstrumento\tduracao_s\tbanda_pct\tfamilia\tveredito\tmedidas")
        print("\n".join(linhas))
        aceitos = sum(1 for l in linhas if l.split("\t")[5] == "aceita")
        print(f"\n{aceitos}/{len(linhas)} aceito(s) como fonte isolada", file=sys.stderr)
    return pior


if __name__ == "__main__":
    sys.exit(main())
