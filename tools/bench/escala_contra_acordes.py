#!/usr/bin/env python3
"""escala_contra_acordes.py — qual escala explica os acordes de uma música.

Pergunta do dono (2026-12-03): com **acordes de potência** (quintas, sem terça),
o que define a tonalidade é a **escala** — as quintas são só a raiz e a quinta.
Aqui cada acorde vira o conjunto de notas que ele **realmente toca** (a terça só
entra se o acorde a tiver), e mede-se a cobertura de cada escala candidata.

    python tools/bench/escala_contra_acordes.py --json <mir.json> --tonica G
"""
import argparse
import json
import sys
import os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tonalidade_metodos as M

# intervalos por sufixo (o que o acorde toca de verdade)
INTERVALOS = {
    '': [0, 4, 7], 'maj': [0, 4, 7], 'm': [0, 3, 7], 'min': [0, 3, 7],
    '5': [0, 7], 'sus2': [0, 2, 7], 'sus4': [0, 5, 7],
    '7': [0, 4, 7, 10], 'maj7': [0, 4, 7, 11], 'm7': [0, 3, 7, 10],
    '6': [0, 4, 7, 9], 'm6': [0, 3, 7, 9], 'dim': [0, 3, 6], 'dim7': [0, 3, 6, 9],
    'm7b5': [0, 3, 6, 10], 'aug': [0, 4, 8], '9': [0, 4, 7, 10, 2],
    'm9': [0, 3, 7, 10, 2], 'add9': [0, 4, 7, 2], '7b9': [0, 4, 7, 10, 1],
}

NOMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']


def intervalos(nome):
    raiz = M.pc(nome)
    if raiz is None:
        return None
    m = M.re.match(r'^([A-G][#b]?)', nome)
    sufixo = nome[len(m.group(1)):]
    return raiz, INTERVALOS.get(sufixo, INTERVALOS[''])


def escala(tonica, graus):
    return {(tonica + g) % 12 for g in graus}


ESCALAS = {
    'menor natural': [0, 2, 3, 5, 7, 8, 10],
    'menor harmonica': [0, 2, 3, 5, 7, 8, 11],
    'menor melodica (asc)': [0, 2, 3, 5, 7, 9, 11],
    'dórico': [0, 2, 3, 5, 7, 9, 10],
    'frígio': [0, 1, 3, 5, 7, 8, 10],
    'mixolídio': [0, 2, 4, 5, 7, 9, 10],
    'maior': [0, 2, 4, 5, 7, 9, 11],
}


def medir(acordes, tonica):
    fontes = []
    for a in acordes:
        r = M.pc(a.get('acorde') or '')
        if r is None:
            continue
        dur = max(0.0, float(a['fim_s']) - float(a['inicio_s']))
        notas = [r]
        iv = intervalos(a.get('acorde') or '')
        if iv:
            notas = [(r + i) % 12 for i in iv[1]]
        fontes.append((a.get('acorde'), notas, dur))
    total = sum(d for _, _, d in fontes) or 1.0
    print(f'{len(fontes)} acordes, {total/60:.0f} min')
    print(f"{'escala':22s} {'cobertura':>9s}  acordes fora")
    for nome, graus in ESCALAS.items():
        esc = escala(tonica, graus)
        dentro = 0.0
        fora = []
        for acorde, notas, dur in fontes:
            faltam = [NOMES[n] for n in notas if n not in esc]
            if faltam:
                fora.append((acorde, faltam, dur))
            else:
                dentro += dur
        fora.sort(key=lambda x: -x[2])
        amostra = ', '.join(f'{a}({"/".join(f)})' for a, f, _ in fora[:4])
        print(f'{nome:22s} {dentro/total*100:8.1f}%  {amostra}')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--json', required=True)
    ap.add_argument('--tonica', default='G')
    a = ap.parse_args()
    t = M.pc(a.tonica)
    d = json.load(open(a.json, encoding='utf-8'))
    print(f"tônica {a.tonica} (classe {t})")
    medir(d.get('chords') or [], t)


if __name__ == '__main__':
    main()
