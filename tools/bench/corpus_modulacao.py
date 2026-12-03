#!/usr/bin/env python3
"""corpus_modulacao.py — roda o `modulacao.py` (do dono) no corpus real.

Entrada: o JSON do `mir --json` (grade do compasso, acordes) + o áudio. O chroma
por batida vem do áudio, usando a grade medida pelo motor (`compasso.inicio_s`,
`periodo_s`, `batidas_por_compasso`).

    python tools/bench/corpus_modulacao.py --json-dir /tmp/kentron-jb --estilo blues

O módulo espera `ev.t` em **segundos** e `ev.chroma` por batida; a grade de
compasso vem do `bpc`.
"""
import argparse
import glob
import json
import os
import sys

import re
import unicodedata

import numpy as np
import librosa

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import modulacao as md
from tonalidade import Evidencia, parse_acorde


def slug(t):
    b = unicodedata.normalize('NFKD', t)
    b = ''.join(c for c in b if not unicodedata.combining(c))
    return re.sub(r'[^A-Za-z0-9]+', '-', b).strip('-').lower()[:80]


def casar(base, mapa):
    """Casa o nome do JSON (slug) com o áudio de maior prefixo comum."""
    melhor, tam = None, 0
    for nome, caminho in mapa.items():
        comum = 0
        for x, y in zip(base, slug(os.path.splitext(nome)[0])):
            if x != y:
                break
            comum += 1
        if comum > tam:
            melhor, tam = caminho, comum
    return melhor if tam >= 10 else None


def grade(d):
    g = d.get('compasso') or {}
    inicio = float(g.get('inicio_s') or 0.0)
    periodo = float(g.get('periodo_s') or 0.0)
    bpc = int(g.get('batidas_por_compasso') or 4)
    if periodo <= 0.01:
        periodo, bpc = 0.5, 4          # sem grade: 120 BPM
    return inicio, periodo, bpc


def evidencia(json_path, audio_path):
    d = json.load(open(json_path))
    duracao = float((d.get('audio') or {}).get('duracao_s') or 0.0)
    inicio, periodo, bpc = grade(d)
    y, sr = librosa.load(audio_path, sr=22050, mono=True)
    C = librosa.feature.chroma_cqt(y=y, sr=sr, hop_length=512)
    ts = librosa.times_like(C[0], sr=sr, hop_length=512)
    # batidas da grade (a partir de `inicio`, uma a cada `periodo`)
    batidas = []
    t = inicio
    while t + periodo <= duracao:
        i0 = np.searchsorted(ts, t)
        i1 = np.searchsorted(ts, t + periodo)
        if i1 <= i0:
            i1 = i0 + 1
        batidas.append(C[:, i0:i1].mean(1))
        t += periodo
    if len(batidas) < 2 * bpc:
        return None
    acordes = []
    for a in d.get('chords') or []:
        try:
            acordes.append(parse_acorde(a.get('acorde') or '', float(a['inicio_s']),
                                        float(a['fim_s']), float(a.get('confianca') or 0.0)))
        except ValueError:
            pass
    t_bat = np.arange(len(batidas), dtype=float) * periodo + inicio
    return Evidencia(t_bat, np.array(batidas), None, acordes, True), bpc


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--json-dir', action='append', default=[])
    ap.add_argument('--audio-dir', action='append', default=[])
    ap.add_argument('--bib', action='store_true')
    ap.add_argument('--estilo', default='coral')
    ap.add_argument('--limite', type=int, default=0, help='só as N primeiras faixas')
    ap.add_argument('--mapa', action='store_true', help='imprime o mapa completo')
    a = ap.parse_args()

    arqs = []
    for d in a.json_dir:
        arqs += sorted(glob.glob(os.path.join(os.path.expanduser(d), '*.json')))
    if a.bib:
        arqs += sorted(glob.glob(os.path.expanduser('~/Documents/kentron-gabaritos/_json/*.json')))
    audios = {}
    for d in a.audio_dir:
        for f in glob.glob(os.path.join(os.path.expanduser(d), '*.mp3')):
            audios[os.path.basename(f)] = f
    bib = {}
    for meta in glob.glob(os.path.expanduser('~/.kentron/library/*/meta.json')):
        d = json.load(open(meta))
        g = (d.get('gravacao') or {}).get('caminho')
        if g:
            bib[os.path.basename(g)] = g
    if a.limite:
        arqs = arqs[:a.limite]

    for p in arqs:
        base = os.path.basename(p)[:-5]
        aud = casar(base, {**audios, **bib})
        if aud is None:
            print(f"{base[:44]:46s} SEM AUDIO")
            continue
        try:
            out = evidencia(p, aud)
        except Exception as e:
            print(f"{base[:44]:46s} ERRO {type(e).__name__}: {e}")
            continue
        if out is None:
            print(f"{base[:44]:46s} GRADE CURTA")
            continue
        ev, bpc = out
        try:
            m = md.analisar(ev, a.estilo, bpc=bpc)
        except Exception as e:
            print(f"{base[:44]:46s} ERRO analise: {type(e).__name__}: {e}")
            continue
        if a.mapa:
            print(f"== {base}")
            print(m.texto())
        else:
            mapa = ' -> '.join(f"{s.tom} (c.{s.ini + 1}-{s.fim})" for s in m.secoes[:6])
            alertas = sum(len(s.alertas) for s in m.secoes)
            print(f"{base[:44]:46s} {len(m.secoes)} sec | {mapa[:80]} | alertas {alertas}")


if __name__ == '__main__':
    main()
