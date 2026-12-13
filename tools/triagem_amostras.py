#!/usr/bin/env python3
"""Triagem do material de treino: este arquivo serve de FONTE ISOLADA?

A lição de 2026-12-09 (skill `conjunto-de-teste-de-fora`): o PoC treinou com
`ig_ChAQawXgOVN` como "órgão" e o arquivo era **música inteira** (75,9% de
bateria+baixo+voz nos stems). Alvo contaminado não se descobre olhando a pasta —
descobre-se medindo. Este comando é a medida.

Regra: o que separa mix de fonte é o stem de **voz**, não a soma de banda.
Recalibrado em 2026-12-09 depois de a primeira versão reprovar tomadas solo de
guitarra (falso positivo):

    mixes (5 rotulados + 1 duo)   voz 17,2% – 51,3%   mediana 35,9%
    fontes (25 arquivos)          voz 0,0% – 3,2%
    duo sem voz                   piano 47% + guitarra 49%

A soma `drums+bass+vocals` **não serve**: o separador joga as cordas graves da
guitarra no stem "bass" (34–52%) e o ataque em "drums", então uma guitarra solo
parecia mix. A regra atual:

    voz ≥ 8%                      → mix (canção com seção rítmica)
    voz 4% – 8%                   → suspeita (ouvir; nenhum arquivo caiu aí)
    bateria ≥ 5%                  → mix instrumental (banda sem voz)
    piano e guitarra ambos ≥ 25%  → mix (duo instrumental, sem voz)
    duração < 10 s                → nota única (alvo válido, não evidência)

O mix **instrumental** sem voz tem regra própria (2026-12-12): a fração do stem
de **bateria**. Nos quatro mixes rotulados (Little Wing, Messing around, Voodoo
Child, All Along the Watchtower) ela mede **22,1% – 36,0%**; em 44 fontes solo
(violões, guitarras, pianos, órgãos) o máximo é **1,0%** — três ordens de
grandeza. O grave da guitarra pode cair no stem "bass" (até 96%), mas o stem
`drums` fica ≤1% quando não há bateria de verdade. Limite restante: nota aguda
pinçada engana o separador (`violao_C6` = 92% de "bateria"), por isso a triagem
vale para material sustentado, não para nota única.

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

# Fronteiras da calibração de 2026-12-09 (ver docstring): voz, não banda.
VOZ_MIX = 8.0
VOZ_SUSPEITA = 4.0
# Dois stems melódicos acima disto, juntos, são dois instrumentos. Medido em
# 2026-12-09: o mix violão+órgão dá piano 44% e guitarra 46%; nas fontes limpas o
# segundo stem nunca passa de 17%.
DOIS_INSTRUMENTOS = 25.0
# Bateria do mix instrumental sem voz. Medido em 2026-12-12: os quatro mixes
# rotulados dão 22,1%–36,0% no stem `drums`; as 44 fontes solo (violões,
# guitarras, pianos, órgãos) dão no máximo 1,0%. O limiar em 5% fica 5× acima do
# pior solo e 4,4× abaixo do mix mais discreto.
BATERIA_MIX = 5.0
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
    voz = fracoes_stems.get("vocals", 0.0)
    if voz >= VOZ_MIX / 100:
        return "mix", f"voz {voz*100:.1f}% — canção com seção rítmica; serve de validação, não de fonte"
    if voz >= VOZ_SUSPEITA / 100:
        return "suspeita", f"voz {voz*100:.1f}% entre 4% e 8% — ouvir antes de aceitar"
    # Mix instrumental sem voz: bateria de verdade domina o stem `drums`; nas
    # fontes solo o ataque da guitarra/violão fica abaixo de 1%.
    bateria = fracoes_stems.get("drums", 0.0)
    if bateria >= BATERIA_MIX / 100:
        return "mix", (f"bateria {bateria*100:.1f}% — mix instrumental (banda) "
                       "sem voz; serve de validação, não de fonte")
    # Duo instrumental sem voz: dois stems melódicos dominantes juntos.
    piano, guitarra = fracoes_stems.get("piano", 0.0), fracoes_stems.get("guitar", 0.0)
    if piano >= DOIS_INSTRUMENTOS / 100 and guitarra >= DOIS_INSTRUMENTOS / 100:
        return "mix", (f"piano {piano*100:.0f}% e guitarra {guitarra*100:.0f}% dominam juntos "
                       "— mix de dois instrumentos, sem voz")
    if duracao < DURACAO_MINIMA_S:
        return "nota única", f"só {duracao:.1f}s — alvo válido, não evidência de família"
    return "aceita", f"voz {voz*100:.1f}% e {duracao:.1f}s"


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
    def fr(voz, piano=0.0, guitarra=0.0, bateria=0.0, baixo=0.0):
        return {"vocals": voz, "piano": piano, "guitar": guitarra,
                "drums": bateria, "bass": baixo}

    casos = [
        (fr(0.005), 60.0, "aceita"),
        (fr(0.032), 60.0, "aceita"),                      # fonte medida com mais voz
        (fr(0.04), 60.0, "suspeita"),
        (fr(0.08), 60.0, "mix"),
        (fr(0.47, bateria=0.18, baixo=0.09), 60.0, "mix"), # canção
        (fr(0.001, bateria=0.0, baixo=0.52, guitarra=0.46), 60.0, "aceita"), # guitarra com graves no "baixo"
        (fr(0.000, piano=0.495, guitarra=0.474), 60.0, "mix"),   # duo sem voz
        (fr(0.000, piano=0.87, guitarra=0.08), 60.0, "aceita"),  # piano sozinho
        (fr(0.000, piano=0.17, guitarra=0.82), 60.0, "aceita"),  # guitarra sozinha
        (fr(0.000, bateria=0.35, baixo=0.31, guitarra=0.34), 60.0, "mix"),  # Little Wing
        (fr(0.017, bateria=0.22, baixo=0.36, guitarra=0.40), 60.0, "mix"),  # Messing around
        (fr(0.001, bateria=0.0095, baixo=0.50, guitarra=0.48), 60.0, "aceita"),  # pior solo
        (fr(0.005), 4.9, "nota única"),                   # orgao_C4
        (None, 60.0, "não mediu"),
    ]
    falhas = 0
    for fracoes_caso, dur, esperado in casos:
        obtido, _ = veredito(fracoes_caso, dur)
        if obtido != esperado:
            print(f"❌ frações={fracoes_caso} dur={dur}: esperado {esperado}, obtido {obtido}")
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
            banda_txt = "?" if fracoes_stems is None else f"{fracoes_stems.get('vocals', 0.0) * 100:.1f}"
            linhas.append(f"{caminho.name}\t{instrumento}\t{dur:.1f}\t{banda_txt}\t{familia}\t{rotulo}\t{medidas}")
        else:
            print(f"\n{caminho.name}  [{rotulo}]")
            print(f"  {razao}")
            print(f"  família medida: {familia} · {medidas}")
            print(f"  instrumento pelo caminho: {instrumento}")
        if rotulo != "aceita":
            pior = max(pior, 2 if rotulo == "não mediu" else 1)

    if args.tsv:
        print("arquivo\tinstrumento\tduracao_s\tvoz_pct\tfamilia\tveredito\tmedidas")
        print("\n".join(linhas))
        aceitos = sum(1 for l in linhas if l.split("\t")[5] == "aceita")
        print(f"\n{aceitos}/{len(linhas)} aceito(s) como fonte isolada", file=sys.stderr)
    return pior


if __name__ == "__main__":
    sys.exit(main())
