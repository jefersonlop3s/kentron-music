#!/usr/bin/env python3
"""modulacao.py: subidas de tom e modulacao em coral e cantata.

(script do dono, 2026-12-02; rodado no corpus pelo harness `corpus_modulacao.py`)
"""
from dataclasses import dataclass, field
import numpy as np
import tonalidade as tn

NOMES_INTERVALO = {
    1: 'subida de meio tom (+1)', 2: 'subida de tom inteiro (+2)', 3: 'subida de terca menor (+3)',
    4: 'subida de terca maior (+4)', 5: 'subdominante (+5)', 6: 'tritono (+6)', 7: 'dominante (+7)',
    8: 'descida de terca maior (-4)', 9: 'descida de terca menor (-3)',
    10: 'descida de tom inteiro (-2)', 11: 'descida de meio tom (-1)'}


# ------------------------------------------------------------------ chroma por compasso
def compassos(chroma, bpc=4):
    chroma = np.asarray(chroma, float)
    n = len(chroma) // bpc
    if n == 0:
        raise ValueError('menos de um compasso de evidencia')
    return chroma[:n * bpc].reshape(n, bpc, 12).sum(1)


def centrar(X):
    X = np.asarray(X, float)
    X = X - X.mean(1, keepdims=True)
    return X / np.maximum(np.linalg.norm(X, axis=1, keepdims=True), 1e-9)


# ------------------------------------------------------------------ deslocamento entre trechos
def pontuar_deslocamentos(A, B):
    L = min(len(A), len(B))
    A, B = A[:L], B[:L]
    return np.array([float(np.mean(np.sum(np.roll(A, i, axis=1) * B, axis=1))) for i in range(12)])


def procurar_repeticao(Xc, ini, L):
    if ini < L or L < 2:
        return None
    Q = Xc[ini:ini + L]
    L = len(Q)
    melhor = None
    for p in range(0, ini - L + 1):
        s = pontuar_deslocamentos(Xc[p:p + L], Q)
        i = int(np.argmax(s))
        outros = np.delete(s, i)
        r = dict(p=p, deslocamento=i, score=float(s[i]), margem=float(s[i] - outros.max()),
                 score0=float(s[0]), L=L)
        if melhor is None or r['score'] > melhor['score']:
            melhor = r
    return melhor


# ------------------------------------------------------------------ cortes
def novidade(Xc, w=2):
    N = len(Xc)
    nov = np.zeros(N + 1)
    for b in range(w, N - w + 1):
        a, c = Xc[b - w:b].mean(0), Xc[b:b + w].mean(0)
        nov[b] = 1 - float(a @ c / max(np.linalg.norm(a) * np.linalg.norm(c), 1e-9))
    return nov


def cortes_candidatos(Xc, limiar=0.6, w=2):
    nov = novidade(Xc, w)
    return [b for b in range(1, len(Xc))
            if nov[b] >= limiar and nov[b] >= nov[b - 1] and nov[b] >= nov[min(b + 1, len(Xc))]]


def _sub(ev, c0, c1, bpc):
    a, b = c0 * bpc, min(c1 * bpc, len(ev.t))
    dt = float(np.median(np.diff(ev.t))) if len(ev.t) > 1 else 1.0
    t0, t1 = ev.t[a], ev.t[b - 1] + dt
    acs = [x for x in ev.acordes if t0 <= (x.ini + x.fim) / 2 < t1]
    return tn.Evidencia(ev.t[a:b], ev.chroma[a:b], None if ev.baixo is None else ev.baixo[a:b], acs, False)


# ------------------------------------------------------------------ classificacao
def _terca(escala):
    g = tn.ESCALAS[escala].graus
    return 'maior' if 4 in g else 'menor' if 3 in g else None


def classificar(t0, e0, t1, e1):
    d = (t1 - t0) % 12
    q0, q1 = _terca(e0), _terca(e1)
    if d == 0:
        return d, 'mudanca de modo no mesmo tom (paralelo)' if e0 != e1 else 'mesmo tom'
    if q0 == 'maior' and q1 == 'menor' and d == 9:
        return d, 'relativo menor'
    if q0 == 'menor' and q1 == 'maior' and d == 3:
        return d, 'relativo maior'
    return d, NOMES_INTERVALO[d]


def chegada_tonica(Xraw, ini, fim, tonica, escala, n=2):
    q = _terca(escala) or 'maior'
    pcs = [(tonica + k) % 12 for k in (0, 4 if q == 'maior' else 3, 7)]
    seg = Xraw[max(ini, fim - n):fim].sum(0)
    return float(seg[pcs].sum() / max(seg.sum(), 1e-9))


# ------------------------------------------------------------------ resultado
@dataclass
class Secao:
    ini: int
    fim: int
    tom: str
    tonica: int
    escala: str
    conf: float
    massa: float
    chegada: float
    delta: int | None = None
    tipo: str = 'tom de partida'
    repeticao: dict | None = None
    alertas: list = field(default_factory=list)


@dataclass
class Mapa:
    secoes: list
    bpc: int
    cortes: list

    def texto(self):
        L = []
        for s in self.secoes:
            lin = 'c.%d-%d  %-18s conf %.2f  chegada %.2f  %s' % (s.ini + 1, s.fim, s.tom, s.conf, s.chegada, s.tipo)
            if s.repeticao:
                r = s.repeticao
                lin += '  [repete c.%d-%d com deslocamento +%d, score %.2f, margem %.2f]' % (
                    r['p'] + 1, r['p'] + r['L'], r['deslocamento'], r['score'], r['margem'])
            L.append(lin)
            L += ['    alerta ' + a for a in s.alertas]
        return '\n'.join(L)

    def tom_de_partida(self):
        return self.secoes[0].tom


def analisar(ev, estilo='coral', bpc=4, fronteiras=None, min_compassos=4, limiar_nov=0.6,
             limiar_rep=0.75, margem_rep=0.08):
    Xraw = compassos(ev.chroma, bpc)
    Xc = centrar(Xraw)
    N = len(Xc)
    if fronteiras is None:
        cand = set(cortes_candidatos(Xc, limiar_nov))
        r = tn.detectar(ev, estilo, janela=bpc * 4)
        for s in r.segmentos[1:]:
            cand.add(int(round(s['ini'] / bpc)))
    else:
        cand = {int(b) for b in fronteiras if 0 < b < N}
    cortes, ult = [0], 0
    for b in sorted(cand):
        if b - ult >= min_compassos and N - b >= min_compassos:
            cortes.append(b); ult = b
    cortes.append(N)
    blocos = []
    for a, b in zip(cortes[:-1], cortes[1:]):
        r = tn.detectar(_sub(ev, a, b, bpc), estilo, janela=10 ** 6)
        blocos.append([a, b, r])
    fund = [blocos[0]]
    for a, b, r in blocos[1:]:
        p = fund[-1][2]
        if (r.tonica, r.escala) == (p.tonica, p.escala):
            fund[-1][1] = b
        else:
            fund.append([a, b, r])
    secoes = []
    for a, b, _ in fund:
        r = tn.detectar(_sub(ev, a, b, bpc), estilo, janela=10 ** 6)
        secoes.append(Secao(a, b, r.tom, r.tonica, r.escala, r.confianca, r.massa_armadura,
                            chegada_tonica(Xraw, a, b, r.tonica, r.escala)))
    for j in range(1, len(secoes)):
        s, p = secoes[j], secoes[j - 1]
        d, nome = classificar(p.tonica, p.escala, s.tonica, s.escala)
        s.delta = d
        rep = procurar_repeticao(Xc, s.ini, min(8, s.fim - s.ini))
        if rep and rep['score'] >= limiar_rep and rep['margem'] >= margem_rep and rep['deslocamento'] != 0:
            s.repeticao = rep
            if rep['deslocamento'] == d:
                s.tipo = 'subida por repeticao transposta: ' + nome
            else:
                s.tipo = 'repeticao transposta (+%d) em tom diferente do esperado: %s' % (rep['deslocamento'], nome)
                s.alertas.append('M03 deslocamento da repeticao (+%d) difere do intervalo entre tons (+%d): '
                                 'um dos dois tons esta errado' % (rep['deslocamento'], d))
        else:
            s.tipo = 'modulacao com material novo: ' + nome
        if s.fim - s.ini < 2 * min_compassos:
            s.alertas.append('M01 secao curta (%d compassos): pode ser excursao, confira com a partitura' % (s.fim - s.ini))
        if s.conf < 0.25:
            s.alertas.append('M02 pouca confianca no tom desta secao (%.2f)' % s.conf)
    return Mapa(secoes, bpc, cortes)


# ------------------------------------------------------------------ afinacao por secao
def afinacao_cents(chroma36):
    c = np.asarray(chroma36, float).sum(0).reshape(12, 3).sum(0)
    z = np.sum(c * np.exp(2j * np.pi * (np.arange(3) - 1) / 3)) / max(c.sum(), 1e-9)
    return float(np.angle(z) / (2 * np.pi) * 100), float(abs(z))


# ------------------------------------------------------------------ demo e testes sinteticos
def chroma_de_acordes(nomes, bpc=4, ruido=0.15, seed=0):
    rng = np.random.default_rng(seed)
    rows = []
    for n in nomes:
        a = tn.parse_acorde(n)
        v = np.zeros(12)
        for k, iv in enumerate(tn.QUAL[a.qual]):
            v[(a.raiz + iv) % 12] += [1.0, .8, .7, .5, .4][min(k, 4)]
        v[(a.raiz + 7) % 12] += .25
        for _ in range(bpc):
            rows.append(np.abs(v + rng.normal(0, ruido, 12)))
    return np.array(rows)


def _ev(nomes, bpc=4, ruido=0.15, seed=0):
    ch = chroma_de_acordes(nomes, bpc, ruido, seed)
    return tn.Evidencia(np.arange(len(ch), dtype=float), ch, None, [], True)


def _subir(nomes, k):
    N = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B']
    out = []
    for n in nomes:
        a = tn.parse_acorde(n)
        suf = n[1:]
        if suf[:1] in ('#', 'b'):
            suf = suf[1:]
        out.append(N[(a.raiz + k) % 12] + suf)
    return out


E = 'G C G D G C D G'.split()
R = 'C D G Em C D G G'.split()


def _casos():
    return [
        ('A  estrofe, refrao, estrofe, refrao, refrao +1 (Sol -> La bemol)', E + R + E + R + _subir(R, 1),
         [('G maior', 0), ('Ab maior', 32)], 1),
        ('B  ultima estrofe e refrao +2 (Sol -> La)', E + R + _subir(E, 2) + _subir(R, 2),
         [('G maior', 0), ('A maior', 16)], 2),
        ('C  controle: sem mudanca de tom', E + R + E + R, [('G maior', 0)], None),
        ('D  tonicizacao (A7 D7 de 2 compassos), sem modulacao', 'G C G D G C D G A7 D7 G G C D G G'.split(),
         [('G maior', 0)], None),
        ('E  modulacao com material novo (Do -> Sol, +7)', 'C F C G C F G C C F G C G Bm Em D C G D G'.split(),
         [('C maior', 0), ('G maior', 12)], 7),
        ('F  relativo menor (Do maior -> La menor)', 'C F C G C F G C Am Dm Am E Am Dm E Am'.split(),
         [('C maior', 0), ('A menor harmonica', 8)], 9),
        ('G  caso A com ruido forte (0.35)', E + R + E + R + _subir(R, 1), [('G maior', 0), ('Ab maior', 32)], 1),
    ]


def _demo():
    ok = 0
    casos = _casos()
    for nome, acordes, esperado, delta in casos:
        ruido = 0.35 if nome.startswith('G') else 0.15
        m = analisar(_ev(acordes, ruido=ruido, seed=3), 'coral')
        got = [(s.tom, s.ini) for s in m.secoes]
        exp = [(t, b) for t, b in esperado]
        bom = len(got) == len(exp) and all(g[0] == e[0] and abs(g[1] - e[1]) <= 1 for g, e in zip(got, exp))
        if delta is not None and bom:
            bom = m.secoes[-1].delta == delta
        ok += bom
        print('== %s -> %s' % (nome, 'OK' if bom else 'FALHOU'))
        print(m.texto())
    print('\n%d/%d casos corretos' % (ok, len(casos)))
    rng = np.random.default_rng(1)
    for real in (-25, -10, 0, 12, 30):
        T = np.zeros((200, 36))
        for p in (0, 4, 7):
            for k in range(36):
                cent = (k - (p * 3 + 1)) * 100 / 3 - real
                T[:, k] += np.exp(-0.5 * (cent / 25) ** 2)
        c, R_ = afinacao_cents(T + rng.normal(0, .02, T.shape).clip(0))
        print('afinacao real %+4d cents -> estimada %+6.1f (R=%.2f)' % (real, c, R_))


if __name__ == '__main__':
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == 'demo':
        _demo()
    else:
        print(__doc__)
