#!/usr/bin/env python3
"""tres_menores.py — as três menores por função, contra os acordes de uma obra.

Insight (2026-12-03): numa música menor, cada variante entra por um **grau** —
natural (`bVII`/`bVI`), melódica (`IV` maior / 6ª aumentada), harmônica (`V` com
a sensível). Este script classifica cada acorde detectado pela variante que o
explica e reporta o tempo por variante e os acordes exclusivos.

    python tools/bench/tres_menores.py --json <mir.json> --tonica G
"""
import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tonalidade_metodos as M

# campo harmônico de cada variante (grau -> qualidade da tríade)
VARIANTES = {
    'natural':   {0: 'min', 2: 'dim', 3: 'maj', 5: 'min', 7: 'min', 8: 'maj', 10: 'maj'},
    'harmonica': {0: 'min', 2: 'dim', 3: 'maj', 5: 'min', 7: 'maj', 8: 'maj', 11: 'dim'},
    'melodica':  {0: 'min', 2: 'min', 3: 'aug', 5: 'maj', 7: 'maj', 8: 'dim', 9: 'dim', 11: 'dim'},
}
NOMES = ['I', 'bII', 'II', 'bIII', 'III', 'IV', 'bV', 'V', 'bVI', 'VI', 'bVII', 'VII']


def base(q):
    return {'maj': 'maj', 'min': 'min', 'dim': 'dim', 'sus': 'sus', 'pow': 'pow'}.get(q, 'maj')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--json', required=True)
    ap.add_argument('--tonica', required=True)
    a = ap.parse_args()
    t = M.pc(a.tonica)
    d = json.load(open(a.json, encoding='utf-8'))
    total = 0.0
    ambiguo = 0.0
    fora = 0.0
    cobertura = {k: 0.0 for k in VARIANTES}
    exclusivos = {k: {} for k in VARIANTES}
    for c in d.get('chords') or []:
        r, q = M.pc(c.get('acorde')), base(M.qualidade(c.get('acorde')))
        if r is None:
            continue
        dur = max(0.0, float(c['fim_s']) - float(c['inicio_s']))
        total += dur
        # potência/sus **não têm terça**: não confirmam variante nenhuma
        if q in ('pow', 'sus'):
            ambiguo += dur
            continue
        g = (r - t) % 12
        casam = [v for v, campo in VARIANTES.items() if campo.get(g) == q]
        if not casam:
            fora += dur
        for v in casam:
            cobertura[v] += dur
            if len(casam) == 1:
                exclusivos[v].setdefault((g, c.get('acorde')), 0.0)
                exclusivos[v][(g, c.get('acorde'))] += dur
    com_terca = total - ambiguo
    print(f"tônica {a.tonica} menor — {total/60:.0f} min de acorde")
    print(f"  com terça: {com_terca/60:.1f} min | potência/sus (ambíguo): {ambiguo/total*100:.0f}%")
    print(f"  fora de toda variante: {fora/total*100:.1f}%")
    print(f"{'variante':10s} {'cobertura*':>10s}  acordes exclusivos")
    for nome in VARIANTES:
        so = sorted(exclusivos[nome].items(), key=lambda x: -x[1])
        amostra = ', '.join(f'{NOMES[g]} {ac}' for (g, ac), _ in so[:5])
        cob = cobertura[nome] / com_terca * 100 if com_terca else 0.0
        print(f"{nome:10s} {cob:9.1f}%  {amostra}")
    print('  * sobre o tempo com terça (a potência não vota)')


if __name__ == '__main__':
    main()
