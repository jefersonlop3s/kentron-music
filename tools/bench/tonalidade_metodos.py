#!/usr/bin/env python3
"""tonalidade_metodos.py — três métodos puros e a fusão, só com os acordes.

1) `ciclo`     presença de I, IV e V na música inteira (o método do dono,
               corrigido: é presença, não ordem). O centro do ciclo é a tônica.
2) `cadencia`  padrões de graus (o estudo do dono) casados contra os acordes,
               ponderados por nível de uso; comparação por seção.
3) `diatonico` fração de tempo de acorde dentro da escala (o "menos fora").

`combinado` funde os três com o Krumhansl do relatório do motor.

    python tools/bench/tonalidade_metodos.py --json-dir /tmp/kentron-jb --bib
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import re
import unicodedata

# ------------------------------------------------------------------ acordes
NOTAS = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']
BEMOL = {'Db': 1, 'Eb': 3, 'Gb': 6, 'Ab': 8, 'Bb': 10, 'Cb': 11, 'Fb': 4}


def pc(nome):
    m = re.match(r'^([A-G][#b]?)', nome or '')
    if not m:
        return None
    n = m.group(1)
    return BEMOL[n] if n in BEMOL else NOTAS.index(n)


def qualidade(nome):
    m = re.match(r'^([A-G][#b]?)', nome or '')
    if not m:
        return None
    q = (nome or '')[len(m.group(1)):]
    if 'dim' in q or '°' in q:
        return 'dim'
    if 'sus' in q:
        return 'sus'
    if 'maj' in q:
        return 'maj'
    if re.match(r'^m(?!aj)', q):
        return 'min'
    if q.strip() == '5':
        return 'pow'
    return 'maj'


def ler(json_path):
    d = json.load(open(json_path))
    acs = []
    for a in d.get('chords') or []:
        r, q = pc(a.get('acorde')), qualidade(a.get('acorde'))
        if r is None:
            continue
        ini, fim = float(a['inicio_s']), float(a['fim_s'])
        acs.append((r, q, ini, fim, max(0.0, fim - ini)))
    return d, acs


# ------------------------------------------------------------------ 1. ciclo
ESC_MAIOR = {0: 'maj', 2: 'min', 4: 'min', 5: 'maj', 7: 'maj', 9: 'min', 11: 'dim'}
ESC_MENOR = {0: 'min', 2: 'dim', 3: 'maj', 5: 'min', 7: 'min', 8: 'maj', 10: 'maj'}
# a tríade do método: I, IV, V (maior) — i, iv, V (menor, com o V da harmônica)
TRINDADE = {'maior': {0: 'maj', 5: 'maj', 7: 'maj'},
            'menor': {0: 'min', 5: 'min', 7: 'maj'}}


def ciclo(acs):
    tot = sum(a[4] for a in acs) or 1.0
    notas = []
    for t in range(12):
        for modo in ('maior', 'menor'):
            s = 0.0
            for r, q, _, _, dur in acs:
                g = (r - t) % 12
                alvo = TRINDADE[modo].get(g)
                if alvo is None:
                    continue
                if q == alvo:
                    s += dur
                elif q in ('pow', 'sus'):
                    s += 0.5 * dur          # sem terça: metade
            notas.append((s / tot, t, modo))
    notas.sort(reverse=True)
    return notas


def armadura(t, modo):
    esc = ESC_MAIOR if modo == 'maior' else ESC_MENOR
    return frozenset((t + g) % 12 for g in esc)


# ------------------------------------------------------------------ 2. cadência
M, m = 'maj', 'min'
PADROES = [
    ('I-IV-V',        [(0, M), (5, M), (7, M)], 1.0),
    ('I-V-vi-IV',     [(0, M), (7, M), (9, m), (5, M)], 1.0),
    ('vi-IV-I-V',     [(9, m), (5, M), (0, M), (7, M)], 1.0),
    ('I-vi-IV-V',     [(0, M), (9, m), (5, M), (7, M)], 0.9),
    ('IV-I-V-vi',     [(5, M), (0, M), (7, M), (9, m)], 0.6),
    ('V-vi-IV-I',     [(7, M), (9, m), (5, M), (0, M)], 0.6),
    ('I-IV-vi-V',     [(0, M), (5, M), (9, m), (7, M)], 0.7),
    ('I-vi-ii-V',     [(0, M), (9, m), (2, m), (7, M)], 0.7),
    ('ii-V-I',        [(2, m), (7, M), (0, M)], 0.9),
    ('IV-V-vi-I',     [(5, M), (7, M), (9, m), (0, M)], 0.4),
    ('I-bVII-IV',     [(0, M), (10, M), (5, M)], 0.4),
    ('I-V-bVII-IV',   [(0, M), (7, M), (10, M), (5, M)], 0.4),
    ('bVII-IV-I',     [(10, M), (5, M), (0, M)], 0.4),
    ('iv7-bVII7-I',   [(5, m), (10, M), (0, M)], 0.3),
    ('blues 12',      [(0, M), (5, M), (0, M), (7, M), (0, M)], 0.5),
    ('i-bVII-bVI-V',  [(0, m), (10, M), (8, M), (7, M)], 0.4),
    ('i-bVI-bIII-bVII', [(0, m), (8, M), (3, M), (10, M)], 0.3),
    ('i-bVI-bVII',    [(0, m), (8, M), (10, M)], 0.4),
    ('i-bII',         [(0, m), (1, M)], 0.3),
    ('i-iv-bVI-V',    [(0, m), (5, m), (8, M), (7, M)], 0.3),
    ('Im7-V7-Im7',    [(0, m), (7, M), (0, m)], 0.3),
    ('I-iii-bVII-ii', [(0, M), (4, m), (10, M), (2, m)], 0.15),
    ('I-IV-bVII-IV',  [(0, M), (5, M), (10, M), (5, M)], 0.15),
]
BIGRAMAS = {}
for _n, _seq, _w in PADROES:
    for a, b in zip(_seq, _seq[1:]):
        BIGRAMAS[(a, b)] = max(BIGRAMAS.get((a, b), 0.0), _w)


def cadencia(acs, secoes=None):
    """Cadência é gesto de fechamento: o peso está na CHEGADA (fim de seção/frase).

    V2 (2026-12-02): a primeira versão casava só bigramas e puxava para a
    relativa menor (Agnus -> Am), porque o mesmo conjunto tem bigramas válidos
    nos dois modos. O que decide é onde a frase **descansa** — o último acorde
    da seção (e o primeiro, com peso menor).
    """
    if secoes is None:
        secoes = [(acs[0][2], acs[-1][3], '')]
    tot = sum(b - a for a, b, _ in secoes) or 1.0
    notas = []
    for t in range(12):
        for modo in ('maior', 'menor'):
            alvo = 'maj' if modo == 'maior' else 'min'
            s = 0.0
            for ini, fim, _papel in secoes:
                dentro = [a for a in acs if ini <= (a[2] + a[3]) / 2 < fim]
                if len(dentro) < 2:
                    continue
                peso = max(0.5, fim - ini)
                a, b = dentro[-2], dentro[-1]
                gb = (b[0] - t) % 12
                if gb == 0 and b[1] in (alvo, 'pow'):
                    s += peso * (1.0 if b[1] == alvo else 0.5)
                ga = (a[0] - t) % 12
                qa = 'maj' if a[1] in ('maj', 'pow') else 'min'
                qb = 'maj' if b[1] in ('maj', 'pow') else 'min'
                s += peso * BIGRAMAS.get(((ga, qa), (gb, qb)), 0.0)
                # o primeiro acorde da seção, com menos peso (a frase também abre no I)
                p0 = dentro[0]
                if (p0[0] - t) % 12 == 0 and p0[1] in (alvo, 'pow'):
                    s += 0.25 * peso
            notas.append((s / tot, t, modo))
    notas.sort(reverse=True)
    return notas


def secoes_de(d):
    return [(float(s['inicio_s']), float(s['fim_s']), s.get('papel') or s.get('rotulo') or '')
            for s in (d.get('sections') or [])]


def melhor_secao(acs, d, t, modo):
    """Qual seção casa melhor o catálogo para o tom dado (o 'refrão')."""
    melhor = (0.0, '')
    for ini, fim, papel in secoes_de(d):
        dentro = [a for a in acs if ini <= (a[2] + a[3]) / 2 < fim]
        if len(dentro) < 2:
            continue
        tot = sum(a[4] for a in dentro) or 1.0
        s = 0.0
        for (r1, q1, _, _, d1), (r2, q2, _, _, _) in zip(dentro, dentro[1:]):
            g1 = ((r1 - t) % 12, 'maj' if q1 in ('maj', 'pow') else 'min')
            g2 = ((r2 - t) % 12, 'maj' if q2 in ('maj', 'pow') else 'min')
            s += d1 * BIGRAMAS.get((g1, g2), 0.0)
        if s / tot > melhor[0]:
            melhor = (s / tot, papel)
    return melhor


# ------------------------------------------------------------------ 3. diatônico
def diatonico(acs):
    tot = sum(a[4] for a in acs) or 1.0
    notas = []
    for t in range(12):
        for modo, esc in (('maior', ESC_MAIOR), ('menor', ESC_MENOR)):
            dentro = 0.0
            for r, q, _, _, dur in acs:
                g = (r - t) % 12
                esperado = esc.get(g)
                if esperado is None:
                    # mistura modal: 6 natural no menor (dórico), b7 no maior
                    # (mixolídio) — metade do peso, nunca exclusão (medido no
                    # Redemption: B e Bb convivem, e forçar um modo perde evidência)
                    if (modo == 'menor' and g == 9) or (modo == 'maior' and g == 10):
                        dentro += 0.5 * dur
                    elif modo == 'menor' and g == 7 and q == 'maj':
                        dentro += dur
                    continue
                if q == esperado:
                    dentro += dur
                elif q in ('pow', 'sus'):
                    dentro += dur
                elif modo == 'menor' and g == 7 and q == 'maj':
                    dentro += dur
            tonica = sum(dur for r, q, _, _, dur in acs
                         if r == t and (q == ('maj' if modo == 'maior' else 'min') or q == 'pow'))
            notas.append((dentro / tot, tonica / tot, 1 if modo == 'maior' else 0, t, modo))
    # empate de cobertura (relativas têm a mesma escala): decide a tônica presente;
    # persistindo, vence o maior — a mesma regra da ADR-0030.
    notas.sort(key=lambda x: (x[0], x[1], x[2]), reverse=True)
    return [(a, d, e) for a, b, c, d, e in notas]


# ------------------------------------------------------------------ fusão
PESO = {'motor': 0.30, 'ciclo': 0.30, 'cadencia': 0.25, 'diatonico': 0.15}


def fundir(cands):
    """O par **ciclo × cadência**, e a margem desempata (modo simplificado).

    Medido na verdade confirmada: os dois erram em casos diferentes (o ciclo no
    Redemption, a cadência no Mountain e no Rendido). Quando discordam, ganha o
    que está **mais seguro do próprio primeiro lugar** — a margem relativa
    `(1º − 2º) / 1º`. Dá 8/9; o ponto cego é o `V` como tônica (Mountain), onde a
    cadência está confiantemente errada — e é onde o app tem de dizer ambíguo.

    O motor e o diatônico entram só como **terceira opinião**: quando o par
    empata, votam com o peso de sempre. (Somar os quatro deu 0,722–0,812: o
    motor, que é o pior, arrastava.)
    """
    def top(metodo):
        lista = cands.get(metodo)
        if not lista:
            return None
        s, t, modo = lista[0]
        segunda = lista[1][0] if len(lista) > 1 else 0.0
        margem = (s - segunda) / s if s > 0 else 0.0
        return margem, (t, modo)

    ciclo, cadencia = top('ciclo'), top('cadencia')
    if ciclo and cadencia:
        if ciclo[1] == cadencia[1]:
            fundido = ciclo[1]
        else:
            fundido = ciclo[1] if ciclo[0] >= cadencia[0] else cadencia[1]
    else:
        fundido = (ciclo or cadencia or top('motor') or top('diatonico'))[1]
    total = {}
    for metodo, lista in cands.items():          # terceira opinião, só para relatório
        s, t, modo = lista[0]
        total[(t, modo)] = total.get((t, modo), 0.0) + PESO[metodo]
    total[fundido] = total.get(fundido, 0.0) + 1.0
    return sorted(((v, t, m) for (t, m), v in total.items()), reverse=True)


def nome(t, modo):
    a = armadura(t, modo)
    bemol = min(a) <= 3 and len([x for x in a if x in (1, 3, 6, 8, 10)]) > len([x for x in a if x in (2, 4, 7, 9, 11)])
    base = NOTAS[t] if not bemol else NOTAS[t].replace('#', 'b')
    # a mesma normalização prática da cifra: a bancada não imprime Cb/Fb
    base = {'Cb': 'B', 'Fb': 'E', 'E#': 'F', 'B#': 'C'}.get(base, base)
    return base + ('' if modo == 'maior' else 'm')


def motor_do_json(d):
    nome_tom = (d.get('tonalidade') or {}).get('nome') or ''
    m = re.match(r'^([A-G][#b]?)', nome_tom)
    if not m:
        return None, None
    t = BEMOL.get(m.group(1), NOTAS.index(m.group(1)) if m.group(1) in NOTAS else None)
    modo = 'menor' if re.match(r'^(?!.*maj)[^/]*m$', nome_tom) else 'maior'
    return t, modo


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--json-dir', action='append', default=[])
    ap.add_argument('--bib', action='store_true', help='inclui ~/Documents/kentron-gabaritos/_json')
    ap.add_argument('--tabela', action='store_true', help='imprime a tabela por faixa')
    a = ap.parse_args()
    arqs = []
    for d in a.json_dir:
        arqs += sorted(glob.glob(os.path.join(os.path.expanduser(d), '*.json')))
    if a.bib:
        arqs += sorted(glob.glob(os.path.expanduser('~/Documents/kentron-gabaritos/_json/*.json')))

    if a.tabela:
        print(f"{'faixa':40s} {'motor':10s} {'ciclo':10s} {'cadencia':10s} {'diaton':10s} {'fundido':10s} concorda")
    for p in arqs:
        d, acs = ler(p)
        if len(acs) < 3:
            continue
        ci = ciclo(acs)
        ca = cadencia(acs, secoes_de(d))
        di = diatonico(acs)
        mt, mm = motor_do_json(d)
        cands = {'ciclo': ci, 'cadencia': ca, 'diatonico': di}
        if mt is not None:
            cands['motor'] = [(1.0, mt, mm)]
        fu = fundir(cands)
        if a.tabela:
            base = os.path.basename(p)[:-5][:40]
            votos = [ci[0], ca[0], di[0]]
            concordam = sum(1 for s, t, m in votos if (t, m) == (fu[0][1], fu[0][2]))
            print(f"{base:40s} {nome(mt, mm) if mt is not None else '-':10s} "
                  f"{nome(ci[0][1], ci[0][2]):10s} {nome(ca[0][1], ca[0][2]):10s} "
                  f"{nome(di[0][1], di[0][2]):10s} {nome(fu[0][1], fu[0][2]):10s} {concordam}/3")
        else:
            print(json.dumps({
                'faixa': p, 'motor': [nome(mt, mm)] if mt is not None else None,
                'ciclo': [nome(ci[0][1], ci[0][2]), round(ci[0][0], 3),
                          round(ci[0][0] - ci[1][0], 3),
                          nome(ci[1][1], ci[1][2])],
                'cadencia': [nome(ca[0][1], ca[0][2]), round(ca[0][0], 3),
                             round(ca[0][0] - ca[1][0], 3), melhor_secao(acs, d, ca[0][1], ca[0][2])],
                'diatonico': [nome(di[0][1], di[0][2]), round(di[0][0], 3)],
                'fundido': [nome(fu[0][1], fu[0][2]), round(fu[0][0], 3)],
            }, ensure_ascii=False))


if __name__ == '__main__':
    main()
