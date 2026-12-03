#!/usr/bin/env python3
"""corpus_tonalidade.py — roda o `tonalidade.py` (do dono) no corpus real.

Entrada: os JSON do `mir --json` (acordes, baixo, melodia) + o áudio da faixa.
O chroma vem do áudio (librosa CQT), por trecho de acorde; o baixo vem do nosso
detector. Assim os seis métodos votam com dado real, e não com o chroma
sintético do demo.

    python tools/bench/corpus_tonalidade.py --json-dir /tmp/kentron-jb \
        --audio-dir "~/Music/MP3/Joe Bonamassa" --estilo blues

O `--json-dir` casa com o áudio pelo slug do nome do arquivo; o diretório da
biblioteca casa pelo `meta.json` (campo `gravacao.caminho`).
"""
import argparse, glob, json, os, re, sys, unicodedata

import numpy as np
import librosa

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tonalidade import detectar, parse_acorde, Evidencia, NOTAS_S

ENARM = {'Db': 1, 'Eb': 3, 'Gb': 6, 'Ab': 8, 'Bb': 10}


def slug(t):
    b = unicodedata.normalize('NFKD', t)
    b = ''.join(c for c in b if not unicodedata.combining(c))
    return re.sub(r'[^A-Za-z0-9]+', '-', b).strip('-').lower()[:80]


def evidencia(json_path, audio_path, hop=512):
    d = json.load(open(json_path))
    ch = d.get('chords') or []
    y, sr = librosa.load(audio_path, sr=22050, mono=True)
    C = librosa.feature.chroma_cqt(y=y, sr=sr, hop_length=hop)
    ts = librosa.times_like(C[0], sr=sr, hop_length=hop)
    bmap = [(float(b['inicio_s']), float(b['fim_s']), int(b['midi']) % 12)
            for b in (d.get('baixo') or [])]
    acs, chromas, baixos, t0 = [], [], [], []
    for a in ch:
        try:
            ac = parse_acorde(a.get('acorde') or '', float(a['inicio_s']),
                              float(a['fim_s']), float(a.get('confianca') or 0.0))
        except ValueError:
            continue
        i0 = min(max(0, np.searchsorted(ts, ac.ini)), C.shape[1] - 1)
        i1 = max(i0 + 1, min(np.searchsorted(ts, ac.fim), C.shape[1]))
        chromas.append(C[:, i0:i1].mean(1))
        v = np.zeros(12)
        for s, e, pc in bmap:
            ov = max(0.0, min(e, ac.fim) - max(s, ac.ini))
            if ov > 0:
                v[pc] += ov
        baixos.append(v)
        acs.append(ac)
        t0.append(ac.ini)
    if not acs:
        return None
    return Evidencia(np.array(t0, float), np.array(chromas), np.array(baixos), acs, True)


def audio_da_biblioteca():
    mapa = {}
    for meta in glob.glob(os.path.expanduser('~/.kentron/library/*/meta.json')):
        d = json.load(open(meta))
        g = (d.get('gravacao') or {}).get('caminho')
        if g:
            mapa[slug(os.path.basename(g))] = g
    return mapa


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--json-dir', action='append', default=[],
                    help='diretório de JSON do mir (pode repetir)')
    ap.add_argument('--audio-dir', action='append', default=[],
                    help='diretório de áudio (pode repetir)')
    ap.add_argument('--biblioteca', action='store_true',
                    help='inclui as análises da biblioteca (~/Documents/kentron-gabaritos/_json)')
    ap.add_argument('--estilo', default='generic')
    ap.add_argument('--sempre-audio', action='store_true',
                    help='ignora o --json-dir e usa o áudio do meta.json da biblioteca')
    a = ap.parse_args()

    arquivos = []
    for d in a.json_dir:
        arquivos += sorted(glob.glob(os.path.join(os.path.expanduser(d), '*.json')))
    if a.biblioteca:
        arquivos += sorted(glob.glob(os.path.expanduser(
            '~/Documents/kentron-gabaritos/_json/*.json')))

    audios = {}
    for d in a.audio_dir:
        for f in glob.glob(os.path.join(os.path.expanduser(d), '*.mp3')):
            audios[slug(os.path.basename(f))] = f
    bib = audio_da_biblioteca()

    print(f"{'faixa':46s} {'tom':20s} {'conf':>5s} {'marg':>5s} {'arm':>4s} alertas")
    for p in arquivos:
        base = slug(os.path.basename(p)[:-5])
        aud = audios.get(base) or bib.get(base)
        if not aud:
            print(f"{base[:46]:46s} SEM AUDIO")
            continue
        ev = evidencia(p, aud)
        if ev is None:
            print(f"{base[:46]:46s} SEM ACORDES")
            continue
        r = detectar(ev, a.estilo)
        print(f"{base[:46]:46s} {r.tom:20s} {r.confianca:5.2f} {r.margem:5.2f} "
              f"{r.massa_armadura:4.2f} {'; '.join(x.split()[0] for x in r.alertas)}")


if __name__ == '__main__':
    main()
