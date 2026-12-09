#!/usr/bin/env python3
"""Ingestão de um lote de amostras: o gate de CHEGADA do E-002.

O [plano de coleta](../docs/insights/2026-12-09-plano-de-coleta.md) diz o que
gravar; este comando confere se o que chegou **pode** entrar. A triagem
(`triagem_amostras.py`) responde a pergunta musical ("isto é fonte isolada ou
mix?"); esta responde a pergunta de **arquivo**, que não precisa de modelo e por
isso pode reprovar na hora:

    pasta            uma das seis do plano (o rótulo É o caminho, §4)
    nome             começa com o nome da pasta + "_"
    formato          WAV PCM
    taxa             44 100 ou 48 000 Hz
    canais           1 ou 2
    duração          ≥ 10 s (§2: "30 s a 3 min é suficiente"; < 10 s é nota única)
    pico             ≤ −3 dBFS (§3: "sem clipar")
    amostras no teto 0 (nada em ±1,0 — clip digital)
    nível            RMS ≥ −50 dBFS (não é silêncio)

Os defeitos que isto mecaniza são os medidos no lote anterior: arquivo com
backtrack (a triagem pega), nota única passando por família, e o PoC em que o
violão entrava **13 dB abaixo** por normalização por pico — nível que ninguém
conferiu na chegada.

Escreve `manifest.tsv` no lote com uma linha por arquivo (veredito por regra) e
sai **1** se qualquer arquivo reprovar, **2** se não houver WAV para medir.
Só depende da biblioteca padrão: roda no `ci-local`.

  uso: tools/ingerir_lote.py <diretório-do-lote> [--manifesto CAMINHO]
       tools/ingerir_lote.py --autoteste
"""

from __future__ import annotations

import argparse
import array
import math
import sys
import tempfile
import wave
from pathlib import Path

# As seis pastas do plano de coleta (§4). O rótulo vem daqui, não de planilha.
PASTAS = (
    "piano",
    "orgao",
    "violao_nylon",
    "violao_aco",
    "guitarra_limpa",
    "guitarra_efeito",
)

TAXAS = (44_100, 48_000)
DURACAO_MIN_S = 10.0
PICO_MAX_DB = -3.0
RMS_MIN_DB = -50.0


def db(valor: float) -> float:
    return 20.0 * math.log10(valor) if valor > 0.0 else -math.inf


def medir(caminho: Path) -> dict[str, object]:
    """Lê o WAV e devolve as medidas do container (ou o erro de leitura)."""
    try:
        with wave.open(str(caminho), "rb") as w:
            canais = w.getnchannels()
            largura = w.getsampwidth()
            taxa = w.getframerate()
            quadros = w.getnframes()
            bruto = w.readframes(quadros)
    except (wave.Error, EOFError) as erro:
        return {"erro": f"não é WAV PCM legível: {erro}"}

    if largura == 1:  # 8 bits é sem sinal: converte para o centro
        amostras = array.array("h", [(b - 128) << 8 for b in bruto])
        escala = 32_768.0
    elif largura == 2:
        amostras = array.array("h", bruto)
        escala = 32_768.0
    elif largura == 3:
        amostras = array.array("i")
        for i in range(0, len(bruto), 3):
            bruto24 = int.from_bytes(bruto[i : i + 3], "little", signed=True)
            amostras.append(bruto24)
        escala = 8_388_608.0
    elif largura == 4:
        amostras = array.array("i", bruto)
        escala = 2_147_483_648.0
    else:
        return {"erro": f"largura de amostra não suportada: {largura} bytes"}

    if not amostras:
        return {"erro": "arquivo sem amostras"}

    pico = max(abs(a) for a in amostras) / escala
    soma = sum(float(a) * float(a) for a in amostras) / len(amostras)
    rms = math.sqrt(soma) / escala
    duracao = quadros / float(taxa) if taxa else 0.0

    return {
        "canais": canais,
        "taxa": taxa,
        "duracao_s": duracao,
        "pico_db": db(pico),
        "rms_db": db(rms),
        # Conta amostras vizinhas do teto: clip digital, não pico alto.
        "no_teto": sum(1 for a in amostras if abs(a) >= int(escala) - 1),
    }


def conferir(caminho: Path, pasta: str) -> tuple[bool, list[str], dict[str, object]]:
    """Aplica as regras do container. Devolve (passou, motivos, medidas)."""
    medidas = medir(caminho)
    if "erro" in medidas:
        return False, [str(medidas["erro"])], medidas

    motivos: list[str] = []
    if not caminho.stem.startswith(pasta + "_"):
        motivos.append(f"nome devia começar com '{pasta}_'")
    if medidas["taxa"] not in TAXAS:
        motivos.append(f"taxa {medidas['taxa']} Hz (aceito {' ou '.join(map(str, TAXAS))})")
    if medidas["canais"] not in (1, 2):
        motivos.append(f"{medidas['canais']} canais (aceito mono ou estéreo)")
    if medidas["duracao_s"] < DURACAO_MIN_S:
        motivos.append(f"{medidas['duracao_s']:.1f} s (< {DURACAO_MIN_S:.0f} s)")
    if medidas["no_teto"] > 0:
        motivos.append(f"{medidas['no_teto']} amostras no teto (clip digital)")
    if medidas["pico_db"] > PICO_MAX_DB:
        motivos.append(f"pico {medidas['pico_db']:.1f} dBFS (> {PICO_MAX_DB:.0f})")
    if medidas["rms_db"] < RMS_MIN_DB:
        motivos.append(f"RMS {medidas['rms_db']:.1f} dBFS (< {RMS_MIN_DB:.0f})")
    return not motivos, motivos, medidas


def varrer(lote: Path, manifesto: Path) -> int:
    if not lote.is_dir():
        print(f"ERRO: {lote} não é diretório", file=sys.stderr)
        return 1

    linhas = ["arquivo\tpasta\tveredito\ttaxa\tcanais\tduracao_s\tpico_db\trms_db\tmotivo"]
    reprovados = 0
    aceitos = 0
    for pasta in PASTAS:
        dir_pasta = lote / pasta
        if not dir_pasta.is_dir():
            continue
        for caminho in sorted(dir_pasta.glob("*.wav")):
            passou, motivos, medidas = conferir(caminho, pasta)
            if passou:
                aceitos += 1
            else:
                reprovados += 1
            linhas.append(
                "\t".join(
                    [
                        str(caminho.relative_to(lote)),
                        pasta,
                        "aceita" if passou else "reprovada",
                        str(medidas.get("taxa", "—")),
                        str(medidas.get("canais", "—")),
                        f"{medidas.get('duracao_s', 0):.1f}",
                        f"{medidas.get('pico_db', 0):.1f}",
                        f"{medidas.get('rms_db', 0):.1f}",
                        "; ".join(motivos) if motivos else "—",
                    ]
                )
            )

    if aceitos + reprovados == 0:
        print(f"nada a medir: nenhum .wav nas pastas {PASTAS} de {lote}", file=sys.stderr)
        return 2

    manifesto.write_text("\n".join(linhas) + "\n")
    print(f"{aceitos} aceita(s), {reprovados} reprovada(s) — manifesto em {manifesto}")
    for linha in linhas[1:]:
        if "\treprovada\t" in linha:
            print(f"  ✘ {linha.split(chr(9))[0]}: {linha.rsplit(chr(9), 1)[-1]}", file=sys.stderr)
    return 1 if reprovados else 0


def _escrever_tono(
    caminho: Path,
    *,
    taxa: int = 44_100,
    canais: int = 1,
    duracao: float = 12.0,
    amp: float = 0.5,
    teto: bool = False,
) -> None:
    """WAV de teste: senoide de 220 Hz no nível pedido."""
    quadros = int(taxa * duracao)
    amostras = array.array("h")
    for i in range(quadros):
        valor = amp if teto else amp * math.sin(2.0 * math.pi * 220.0 * i / taxa)
        inteiro = int(round(valor * 32_767.0))
        for _ in range(canais):
            amostras.append(max(-32_768, min(32_767, inteiro)))
    with wave.open(str(caminho), "wb") as w:
        w.setnchannels(canais)
        w.setsampwidth(2)
        w.setframerate(taxa)
        w.writeframes(amostras.tobytes())


def autoteste() -> int:
    """As regras **pelos bytes**, nos dois sentidos: gera os WAV e chama `conferir`."""
    casos = [
        ("piano_di_medio_01.wav", {}, True),
        ("piano_di_medio_01.wav", {"taxa": 96_000}, False),
        ("piano_di_medio_01.wav", {"canais": 3}, False),
        ("piano_di_medio_01.wav", {"duracao": 5.0}, False),
        ("piano_di_medio_01.wav", {"amp": 0.85}, False),  # pico ~ -1,4 dBFS
        ("piano_di_medio_01.wav", {"teto": True, "amp": 1.5}, False),  # clip digital
        ("piano_di_medio_01.wav", {"amp": 0.0005}, False),  # RMS < -50
        ("grave_01.wav", {}, False),  # nome fora da pasta
        ("piano_mic_agudo_02.wav", {"canais": 2, "taxa": 48_000}, True),
    ]
    falhas = 0
    with tempfile.TemporaryDirectory() as tmp:
        for indice, (nome, opcoes, esperado) in enumerate(casos):
            caminho = Path(tmp) / f"caso{indice}" / nome
            caminho.parent.mkdir()
            _escrever_tono(caminho, **opcoes)
            passou, motivos, _ = conferir(caminho, "piano")
            if passou != esperado:
                falhas += 1
                print(f"✘ autoteste '{nome}' {opcoes}: esperado {esperado}, veio {passou} {motivos}")
    if falhas == 0:
        print(f"autoteste: {len(casos)} casos pelos bytes, todos como esperado")
    return 1 if falhas else 0


def main() -> int:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("lote", nargs="?", help="diretório do lote (com as seis pastas)")
    ap.add_argument("--manifesto", help="caminho do TSV (padrão: <lote>/manifest.tsv)")
    ap.add_argument("--autoteste", action="store_true", help="roda as regras nos dois sentidos")
    args = ap.parse_args()

    if args.autoteste:
        return autoteste()
    if not args.lote:
        ap.error("informe o diretório do lote ou use --autoteste")
    lote = Path(args.lote)
    manifesto = Path(args.manifesto) if args.manifesto else lote / "manifest.tsv"
    return varrer(lote, manifesto)


if __name__ == "__main__":
    sys.exit(main())
