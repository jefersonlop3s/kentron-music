#!/usr/bin/env python3
"""medir_verdade.py — roda os métodos contra a verdade confirmada pelo dono.

Verdade (2026-12-03): oito obras com tom confirmado por referência de cifra.
O resto do acervo não tem verdade — os números aqui são de **acerto**, não de
concordância.

    python tools/bench/medir_verdade.py
"""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tonalidade_metodos as M

NOTAS = M.NOTAS

# slug do JSON -> (tônica, modo, fonte/observação)
VERDADE = {
    'fernandinho-faz-chover-cd-uma-nova-historia': (2, 'maior', 'dono: D (intro Bm-G-D-A, G9)'),
    '10-joe-bonamassa-when-she-dances-lyrics-mp3': (0, 'maior', 'cifra: C; Am aceitável (dualidade de blues)'),
    'rendido-estou-cd-extraordinario-amor-de-deus-aline-barros': (2, 'maior', 'cifra: D (D Bm A G)'),
    '17-beth-joe-i-love-you-more-than-you-ll-ever-know-live-in-amsterdam-mp3': (0, 'menor', 'cifra: Cm (Cm7 Gm7 Ab7 G7)'),
    '30-beth-joe-close-to-my-fire-live-from-amsterdam-mp3': (7, 'menor', 'cifra: Gm (Gm Dm Cm)'),
    'agnus-dei-david-quinlan-dvd-no-infinito-deste-amor': (0, 'maior', 'cifra: C (I IV V ii vi)'),
    '29-joe-bonamassa-mountain-climbing-official-music-video-mp3': (7, 'menor', 'cifra: Gm (Dm F Gm, drop D)'),
    '24-joe-bonamassa-redemption-official-music-video-mp3': (2, 'menor', 'cifra: Dm (Dm D G F); D aceitável (mesma tônica)'),
    '08-joe-bonamassa-official-still-water-live-at-radiocity-music-hall-mp3': (7, 'maior', 'cifra: G (G C Em Am B)'),
}


def mirex(ref, est):
    (tr, mr), (te, me) = ref, est
    if (tr, mr) == (te, me):
        return 1.0
    if mr == me and (te - tr) % 12 in (5, 7):
        return 0.5
    if mr == 'maior' and me == 'menor' and te == (tr + 9) % 12:
        return 0.3
    if mr == 'menor' and me == 'maior' and te == (tr + 3) % 12:
        return 0.3
    if tr == te and mr != me:
        return 0.2
    return 0.0


def main():
    pasta = {os.path.basename(p)[:-5]: p
             for p in glob.glob('/tmp/kentron-jb/*.json') +
             glob.glob(os.path.expanduser('~/Documents/kentron-gabaritos/_json/*.json'))}
    # o slug do Still Water no JSON tem "radio-city" e a verdade digitada "radiocity"; casa por prefixo
    def achar(chave):
        if chave in pasta:
            return pasta[chave]
        for k, v in pasta.items():
            if k.startswith(chave[:40]) or chave.startswith(k[:40]):
                return v
        return None

    print(f"{'obra':40s} {'verdade':10s} {'motor':10s} {'ciclo':10s} {'cadência':10s} {'diatôn':10s} {'voto':10s}")
    pontos = {m: [] for m in ('motor', 'ciclo', 'cadencia', 'diatonico', 'voto')}
    for chave, (t, modo, _fonte) in VERDADE.items():
        p = achar(chave)
        if p is None:
            print(f"{chave[:40]:40s} SEM JSON")
            continue
        d, acs = M.ler(p)
        ci = M.ciclo(acs)
        ca = M.cadencia(acs, M.secoes_de(d))
        di = M.diatonico(acs)
        mt, mm = M.motor_do_json(d)
        cands = {'ciclo': ci, 'cadencia': ca, 'diatonico': di}
        if mt is not None:
            cands['motor'] = [(1.0, mt, mm)]
        fu = M.fundir(cands)
        est = {
            'motor': (mt, mm) if mt is not None else None,
            'ciclo': (ci[0][1], ci[0][2]),
            'cadencia': (ca[0][1], ca[0][2]),
            'diatonico': (di[0][1], di[0][2]),
            'voto': (fu[0][1], fu[0][2]),
        }
        for nome, e in est.items():
            pontos[nome].append(mirex((t, modo), e) if e else 0.0)
        print(f"{chave[:40]:40s} {M.nome(t, modo):10s} "
              + ' '.join(f"{M.nome(*est[n]):10s}" for n in ('motor', 'ciclo', 'cadencia', 'diatonico', 'voto')))
    print()
    for nome, pts in pontos.items():
        print(f"{nome:10s} MIREX {sum(pts)/len(pts):.3f}  ({sum(pts):.1f}/{len(pts)})")


if __name__ == '__main__':
    main()
