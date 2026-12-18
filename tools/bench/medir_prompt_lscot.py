#!/usr/bin/env python3
"""Spike LSCoT-ASR: template estrutural × instrução × placeholder no WER.

Compara, com o MESMO `whisper-cli`, o WER na letra local contra quatro braços:

1. `sem_prompt` — o produto atual (nenhum `--prompt`);
2. `instrucao` — instrução curta em português;
3. `estrutural` — prefixo `<CONTEXT>` com domínio/idioma/duração/troca;
4. `placeholder` — o mesmo template com os campos **vazios** (controle).

A motivação vem do LSCoT-ASR (arXiv 2612.10578): o ganho medido no paper é do
modelo **fine-tunado** gerar o prefixo estrutural, não de um prompt de texto
num modelo zero-shot. O script não embute material: recebe um manifesto local
com `[{"id", "lang", "wav", "ref"}]` (ou `ref_file` + `lines: [início, fim]`,
1-based) e caminhos de binário/modelo. Só a biblioteca padrão.

Uso:
    python3 tools/bench/medir_prompt_lscot.py --manifest /tmp/lscot.json \\
        --model ~/.sovereign/models/whisper/ggml-large-v3-turbo.bin \\
        --whisper whisper-cli
"""

from __future__ import annotations

import argparse
import difflib
import json
import re
import statistics
import subprocess
import sys
import unicodedata
from pathlib import Path

ARMAS = ("sem_prompt", "instrucao", "estrutural", "placeholder")


def tokens(texto: str) -> list[str]:
    """Minúsculas sem acento e só `[a-z0-9 ]`, igual ao WER do runbook."""
    t = unicodedata.normalize("NFD", texto.lower())
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    return re.sub(r"[^a-z0-9 ]+", " ", t).split()


def wer(ref: str, hyp: str) -> tuple[float, int, int]:
    r, h = tokens(ref), tokens(hyp)
    sm = difflib.SequenceMatcher(None, r, h)
    sub = ins = dele = 0
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        if op == "replace":
            sub += max(i2 - i1, j2 - j1)
        elif op == "delete":
            dele += i2 - i1
        elif op == "insert":
            ins += j2 - j1
    return (sub + ins + dele) / max(1, len(r)), len(r), len(h)


def prompt_da_armadura(arm: str, lang: str) -> list[str]:
    """Argumentos extras do `whisper-cli` para o braço (sem prompt = vazio)."""
    if arm == "sem_prompt":
        return []
    if arm == "instrucao":
        texto = (
            "Transcrição literal da letra cantada no idioma original, "
            "uma linha por verso:"
        )
    elif arm == "estrutural":
        idioma = "português" if lang == "pt" else "inglês"
        texto = (
            "<CONTEXT>\n"
            "domínio: canção cantada\n"
            f"idioma: {idioma}\n"
            "duração: 30 s\n"
            "troca de idioma: não\n"
            "</CONTEXT>"
        )
    elif arm == "placeholder":
        texto = "<CONTEXT>\ndomínio:\nidioma:\nduração:\ntroca de idioma:\n</CONTEXT>"
    else:
        raise ValueError(f"braço desconhecido: {arm}")
    return ["--prompt", texto, "--carry-initial-prompt"]


def texto_do_manifesto(item: dict) -> str:
    if "ref" in item:
        return str(item["ref"])
    linhas = [
        linha.strip()
        for linha in Path(item["ref_file"]).read_text(encoding="utf-8").splitlines()
        if linha.strip()
    ]
    inicio, fim = item.get("lines", [1, len(linhas)])
    partes = linhas[int(inicio) - 1 : int(fim)]
    if item.get("expand_x2"):
        primeira = partes[0].replace("(x2)", "").strip()
        partes = [primeira, primeira] + partes[1:]
    return " ".join(partes)


def rodar(whisper: str, modelo: str, wav: str, lang: str, arm: str, tp: float) -> str:
    # Caminhos absolutos: um caminho começado por `-` seria lido como flag pelo
    # getopt do whisper.cpp (mesma regra de `argumentosDoWhisper` no app).
    args = [
        whisper,
        "-m",
        str(Path(modelo).expanduser().resolve()),
        "-f",
        str(Path(wav).expanduser().resolve()),
        "-l",
        lang,
        "-np",
        "-nt",
        "-sns",
        "-tp",
        str(tp),
        *prompt_da_armadura(arm, lang),
    ]
    saida = subprocess.run(args, capture_output=True, text=True, check=False)
    if saida.returncode != 0:
        raise RuntimeError(
            f"whisper-cli falhou ({saida.returncode}) em {wav} [{arm}]: {saida.stderr[-200:]}"
        )
    return " ".join(saida.stdout.split())


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--manifest", required=True)
    ap.add_argument("--model", required=True)
    ap.add_argument("--whisper", default="whisper-cli")
    ap.add_argument("--tp", type=float, default=0.4)
    ap.add_argument("--json", help="salva os WER por faixa/braço neste arquivo")
    args = ap.parse_args()

    itens = json.loads(Path(args.manifest).read_text(encoding="utf-8"))
    if not itens:
        print("manifesto vazio", file=sys.stderr)
        return 2
    agregado: dict[str, list[float]] = {arm: [] for arm in ARMAS}
    linhas_saida: list[dict[str, object]] = []
    for item in itens:
        ref = texto_do_manifesto(item)
        wav = str(item["wav"])
        lang = str(item.get("lang", "pt"))
        linha: dict[str, object] = {
            "id": item.get("id", wav),
            "lang": lang,
            "ref_words": len(tokens(ref)),
            "arms": {},
        }
        for arm in ARMAS:
            hyp = rodar(args.whisper, args.model, wav, lang, arm, args.tp)
            valor, n_ref, n_hyp = wer(ref, hyp)
            linha["arms"][arm] = {  # type: ignore[index]
                "wer": round(valor, 3),
                "ref_words": n_ref,
                "hyp_words": n_hyp,
            }
            agregado[arm].append(valor)
        linhas_saida.append(linha)
        print(
            f"{linha['id']} {lang} "
            + " ".join(
                f"{arm}={linha['arms'][arm]['wer']:.3f}"  # type: ignore[index]
                for arm in ARMAS
            ),
            flush=True,
        )
    print("\nresumo (9 faixas ou as do manifesto):")
    for arm in ARMAS:
        xs = agregado[arm]
        print(
            f"{arm:12s} media={statistics.mean(xs):.3f} "
            f"mediana={statistics.median(xs):.3f} "
            f"usaveis(<0.5)={sum(1 for x in xs if x < 0.5)}/{len(xs)}"
        )
    if args.json:
        Path(args.json).write_text(
            json.dumps(linhas_saida, ensure_ascii=False, indent=1), encoding="utf-8"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
