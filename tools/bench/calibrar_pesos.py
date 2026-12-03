#!/usr/bin/env python3
"""calibrar_pesos.py — sensibilidade dos pesos do ciclo (I/IV/V) na verdade.

Não é um ajuste: com 9 obras, o ótimo de uma grade é overfitting. O que se mede
é a **estabilidade** — se a resposta muda pouco quando o peso muda, o resultado
não depende do número escolhido.

    python tools/bench/calibrar_pesos.py
"""
import glob
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tonalidade_metodos as M
import medir_verdade as V

PASTA = {os.path.basename(p)[:-5]: p
         for p in glob.glob('/tmp/kentron-jb/*.json') +
         glob.glob(os.path.expanduser('~/Documents/kentron-gabaritos/_json/*.json'))}


def achar(chave):
    if chave in PASTA:
        return PASTA[chave]
    for k, v in PASTA.items():
        if k.startswith(chave[:40]) or chave.startswith(k[:40]):
            return v


def mediante(acs, tonic):
    menor = sum(a[4] for a in acs if (a[0] - tonic) % 12 == 3 and a[1] == 'maj')
    maior = sum(a[4] for a in acs if (a[0] - tonic) % 12 == 4 and a[1] == 'min')
    if abs(menor - maior) < 1e-9:
        return None
    return menor > maior


def ciclo(acs, wi, wv, wiv):
    total = sum(a[4] for a in acs) or 1.0
    cands = []
    for t in range(12):
        for menor in (False, True):
            esq = {0: 'min' if menor else 'maj', 5: 'min' if menor else 'maj', 7: 'maj'}
            peso = {0: wi, 5: wiv, 7: wv}
            s = 0.0
            for r, q, _, _, dur in acs:
                g = (r - t) % 12
                alvo = esq.get(g)
                if alvo is None:
                    continue
                if q == alvo:
                    s += peso[g] * dur
                elif q in ('pow', 'sus'):
                    s += 0.5 * peso[g] * dur
            cands.append((s / total, t, menor))
    cands.sort(reverse=True)
    _, t, modo = cands[0]
    m = mediante(acs, t)
    if m is not None:
        modo = m
    return (t, modo)


def pontuar(wi, wv, wiv):
    pts = []
    for chave, (t, modo, _f) in V.VERDADE.items():
        p = achar(chave)
        if p is None:
            continue
        _, acs = M.ler(p)
        est = ciclo(acs, wi, wv, wiv)
        pts.append(V.mirex((t, modo), (est[0], 'menor' if est[1] else 'maior')))
    return sum(pts) / len(pts), pts


if __name__ == '__main__':
    resultados = []
    for wi in (1.0, 2.0, 3.0, 4.0):
        for wv in (1.0, 1.5, 2.0, 2.5):
            for wiv in (1.0, 1.5, 2.0):
                m, _ = pontuar(wi, wv, wiv)
                resultados.append((m, wi, wv, wiv))
    resultados.sort(reverse=True)
    atual = pontuar(3.0, 2.0, 1.8)[0]
    print(f'pesos atuais (I=3, V=2, IV=1,8): MIREX {atual:.3f}')
    print('\nmelhores da grade:')
    for m, wi, wv, wiv in resultados[:8]:
        print(f'  I={wi} V={wv} IV={wiv} -> {m:.3f}')
    valores = sorted({round(m, 3) for m, *_ in resultados})
    print(f'\nvalores distintos: {valores}')
    print(f'mínimo {min(valores):.3f} · mediana {valores[len(valores)//2]:.3f} · máximo {max(valores):.3f}')
