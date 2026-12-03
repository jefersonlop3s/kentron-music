#!/usr/bin/env python3
"""tonalidade.py: motor de tonalidade por hipoteses (tonica x escala), para N estilos.

(script do dono, 2026-12-02; rodado no corpus real pelo harness `avaliar_tonalidade.py`)
"""
from __future__ import annotations
import argparse, re
from dataclasses import dataclass, field, replace
import numpy as np

NOTAS_S = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']
NOTAS_B = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B']
ENARM = {'Db': 1, 'Eb': 3, 'Gb': 6, 'Ab': 8, 'Bb': 10, 'Cb': 11, 'Fb': 4}


# ------------------------------------------------------------------ escalas
def _simetrica(graus):
    s = set(graus)
    return any({(g + k) % 12 for g in s} == s for k in range(1, 12))


@dataclass(frozen=True)
class Escala:
    nome: str
    graus: tuple
    toleradas: tuple = ()

    @property
    def simetrica(self): return _simetrica(self.graus)


ESCALAS = {e.nome: e for e in [
    Escala('maior', (0, 2, 4, 5, 7, 9, 11)),
    Escala('menor natural', (0, 2, 3, 5, 7, 8, 10)),
    Escala('menor harmonica', (0, 2, 3, 5, 7, 8, 11)),
    Escala('menor melodica', (0, 2, 3, 5, 7, 9, 11)),
    Escala('dorico', (0, 2, 3, 5, 7, 9, 10)),
    Escala('frigio', (0, 1, 3, 5, 7, 8, 10)),
    Escala('lidio', (0, 2, 4, 6, 7, 9, 11)),
    Escala('mixolidio', (0, 2, 4, 5, 7, 9, 10)),
    Escala('locrio', (0, 1, 3, 5, 6, 8, 10)),
    Escala('lidio dominante', (0, 2, 4, 6, 7, 9, 10)),
    Escala('frigio dominante', (0, 1, 4, 5, 7, 8, 10)),
    Escala('harmonica dupla', (0, 1, 4, 5, 7, 8, 11)),
    Escala('pentatonica maior', (0, 2, 4, 7, 9)),
    Escala('pentatonica menor', (0, 3, 5, 7, 10)),
    Escala('blues menor', (0, 3, 5, 6, 7, 10), toleradas=(2, 4, 9)),
    Escala('blues maior', (0, 2, 3, 4, 7, 9), toleradas=(5, 10)),
    Escala('tons inteiros', (0, 2, 4, 6, 8, 10)),
    Escala('octatonica', (0, 2, 3, 5, 6, 8, 9, 11)),
]}


def registrar_escala(nome, graus, toleradas=()):
    ESCALAS[nome] = Escala(nome, tuple(sorted(graus)), tuple(toleradas))


KK_MAJ = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
KK_MIN = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
FORMA = (6.3, 4.9, 4.8, 3.5, 2.4)
FORMA_BAIXO = (1.0, .55, .25, .2, .03)


def perfil_de(esc, forma=FORMA, usar_kk=True):
    if usar_kk and esc.nome == 'maior': return KK_MAJ
    if usar_kk and esc.nome in ('menor natural', 'menor harmonica', 'menor melodica'): return KK_MIN
    v = np.full(12, forma[4], float)
    for g in esc.graus: v[g] = forma[3]
    for g in esc.toleradas: v[g] = (forma[3] + forma[4]) / 2
    if 7 in esc.graus: v[7] = forma[1]
    for g in (3, 4):
        if g in esc.graus: v[g] = forma[2]
    v[0] = forma[0]
    return v


# ------------------------------------------------------------------ acordes e evidencia
QUAL = {'5': [0, 7], 'maj': [0, 4, 7], 'min': [0, 3, 7], 'sus2': [0, 2, 7], 'sus4': [0, 5, 7],
        '6': [0, 4, 7, 9], 'min6': [0, 3, 7, 9], '7': [0, 4, 7, 10], 'maj7': [0, 4, 7, 11],
        'min7': [0, 3, 7, 10], 'add9': [0, 2, 4, 7], '9': [0, 2, 4, 7, 10], 'min9': [0, 2, 3, 7, 10],
        '7b9': [0, 1, 4, 7, 10], 'dim': [0, 3, 6], 'dim7': [0, 3, 6, 9], 'min7b5': [0, 3, 6, 10],
        'aug': [0, 4, 8]}
SUF = {'': 'maj', 'm': 'min', '7': '7', 'maj7': 'maj7', 'm7': 'min7', 'sus4': 'sus4', 'sus2': 'sus2',
       '5': '5', '6': '6', 'm6': 'min6', 'add9': 'add9', '9': '9', 'm9': 'min9', '7b9': '7b9',
       'dim': 'dim', 'dim7': 'dim7', 'm7b5': 'min7b5', 'aug': 'aug', 'min': 'min', 'M7': 'maj7'}


@dataclass
class Acorde:
    raiz: int
    qual: str
    ini: float = 0.0
    fim: float = 1.0
    conf: float = 1.0

    @property
    def dur(self): return max(self.fim - self.ini, 1e-6)

    @property
    def mascara(self):
        m = np.zeros(12, bool)
        for i in QUAL[self.qual]: m[(self.raiz + i) % 12] = True
        return m

    @property
    def dominante(self):
        iv = set(QUAL[self.qual]); return {4, 10} <= iv


def parse_acorde(nome, ini=0.0, fim=1.0, conf=1.0):
    mt = re.match(r'^([A-G])([#b]?)([^/]*)(?:/([A-G][#b]?))?$', nome.strip())
    if not mt: raise ValueError('acorde invalido: ' + nome)
    n = mt.group(1) + mt.group(2)
    raiz = ENARM[n] if n in ENARM else NOTAS_S.index(n)
    suf = mt.group(3)
    qual = SUF.get(suf) or ('min' if suf.startswith('m') and not suf.startswith('maj') else 'maj')
    return Acorde(raiz, qual, ini, fim, conf)


@dataclass
class Evidencia:
    t: np.ndarray
    chroma: np.ndarray
    baixo: np.ndarray | None = None
    acordes: list = field(default_factory=list)
    completo: bool = True


def evidencia_de_acordes(nomes, dur=4.0, confs=None):
    ac, rows, brows, ts = [], [], [], []
    for i, n in enumerate(nomes):
        a = parse_acorde(n, i * dur, (i + 1) * dur, 1.0 if confs is None else confs[i]); ac.append(a)
        v = np.zeros(12)
        for k, iv in enumerate(QUAL[a.qual]): v[(a.raiz + iv) % 12] = [1.0, .8, .7, .5, .4][min(k, 4)]
        b = np.zeros(12); b[a.raiz] = 1.0
        for j in range(int(dur)): rows.append(v); brows.append(b); ts.append(i * dur + j)
    return Evidencia(np.array(ts, float), np.array(rows), np.array(brows), ac, True)


# ------------------------------------------------------------------ estilos
@dataclass(frozen=True)
class Estilo:
    escalas: dict
    pesos: dict
    cadencias: dict
    funcoes: dict
    janela: int = 16
    custo_mod: float = 6.0
    bonus_subida: float = 0.0
    temperatura: float = 3.0


GANHO = dict(encaixe=12.0, perfil=12.0, baixo=8.0, gravidade=6.0, cadencia=6.0, bordas=2.0)
P_BASE = dict(encaixe=1.0, perfil=1.0, gravidade=0.8, cadencia=1.0, bordas=0.6, baixo=0.5)
CAD_BASE = {'V7-I': 1.0, 'V-I': 0.7, 'IV-I': 0.35, 'bII7-I': 0.2, 'bVII-I': 0.2, 'vii-I': 0.4}
FUNC_BASE = {0: 1.0, 7: 0.5, 5: 0.4}


def _mk(escalas, pesos=None, cad=None, func=None, **kw):
    return Estilo(dict(escalas), {**P_BASE, **(pesos or {})}, {**CAD_BASE, **(cad or {})},
                  {**FUNC_BASE, **(func or {})}, **kw)


TONAL = _mk({'maior': 0, 'menor natural': 0, 'menor harmonica': -.7, 'menor melodica': -1.6,
             'mixolidio': -1.5, 'dorico': -1.8, 'lidio': -2.5, 'pentatonica maior': -3, 'pentatonica menor': -3},
            custo_mod=6.0, bonus_subida=.35)
CLASSICO = replace(TONAL, escalas={**TONAL.escalas, 'menor harmonica': -.2, 'menor melodica': -1.0,
                                   'mixolidio': -3, 'dorico': -3}, bonus_subida=0.0, custo_mod=4.0)
JAZZ = _mk({'maior': 0, 'dorico': -.2, 'mixolidio': -.3, 'menor melodica': -.3, 'menor harmonica': -.3,
            'lidio': -.8, 'menor natural': -.8, 'lidio dominante': -1.5, 'blues menor': -2,
            'locrio': -2.5, 'octatonica': -3, 'tons inteiros': -3.5},
           pesos=dict(perfil=.6, encaixe=.9, gravidade=.5, cadencia=1.5, bordas=.4),
           cad={'bII7-I': .6}, janela=8, custo_mod=3.0)
BRASIL = _mk({'maior': 0, 'menor natural': 0, 'menor harmonica': -.4, 'menor melodica': -.8, 'dorico': -1,
              'mixolidio': -.8, 'lidio': -1.5},
             pesos=dict(cadencia=1.2, gravidade=.8), cad={'V7-I': 1.2, 'bII7-I': .5}, janela=8, custo_mod=5.0)
NEOSOUL = _mk({'dorico': 0, 'menor natural': 0, 'maior': 0, 'mixolidio': -.4, 'pentatonica menor': -.5,
               'menor melodica': -1, 'blues menor': -1.2},
              pesos=dict(cadencia=.8, baixo=.9), janela=8, custo_mod=5.0)
BLUES = _mk({'blues menor': 0, 'blues maior': -.3, 'mixolidio': -.2, 'pentatonica menor': -.6,
             'dorico': -.8, 'maior': -1.2, 'menor natural': -1.5},
            pesos=dict(encaixe=.4, perfil=1.0, gravidade=1.2, cadencia=.3, baixo=.8),
            func={0: 1.0, 5: .8, 7: .7}, custo_mod=10.0)
ROCK = _mk({'menor natural': 0, 'mixolidio': -.2, 'maior': -.2, 'dorico': -.6, 'frigio': -1,
            'menor harmonica': -.8, 'pentatonica menor': -.8, 'locrio': -2, 'lidio': -2},
           pesos=dict(encaixe=.9, gravidade=1.0, cadencia=.6, baixo=1.0, bordas=.5),
           cad={'bVII-I': .5, 'V-I': .5, 'V7-I': .5, 'IV-I': .3}, func={0: 1.0, 7: .4, 5: .4, 10: .3},
           custo_mod=8.0)
METAL = replace(ROCK, escalas={**ROCK.escalas, 'frigio': -.3, 'menor harmonica': -.3, 'locrio': -1.2})
MODAL_TRAD = _mk({'mixolidio': 0, 'maior': 0, 'dorico': -.2, 'menor natural': -.4, 'frigio': -1.2,
                  'lidio': -1.2, 'pentatonica maior': -1, 'pentatonica menor': -1},
                 pesos=dict(perfil=1.2, gravidade=1.2, baixo=1.0, cadencia=.3, bordas=.5),
                 func={0: 1.0, 7: .5, 5: .4, 10: .3}, custo_mod=10.0)
BAIAO = replace(MODAL_TRAD, escalas={**MODAL_TRAD.escalas, 'lidio dominante': -.2})
GROOVE = _mk({'menor natural': 0, 'dorico': -.2, 'frigio': -.6, 'pentatonica menor': -.4, 'mixolidio': -.6,
              'maior': -.6, 'blues menor': -1},
             pesos=dict(gravidade=1.0, baixo=1.3, cadencia=.2, bordas=0.0),
             func={0: 1.0, 7: .2, 5: .2, 10: .3, 8: .2}, custo_mod=10.0)
GENERICO = _mk({n: (0 if n in ('maior', 'menor natural') else -1.5) for n in ESCALAS}, custo_mod=6.0,
               bonus_subida=.2)

ESTILOS = {
    'generic': GENERICO, 'gospel': TONAL, 'pop': TONAL, 'sertanejo': TONAL, 'country': TONAL, 'folk': TONAL,
    'coral': CLASSICO, 'quarteto': CLASSICO, 'valsa': CLASSICO, 'jazz': JAZZ, 'samba': BRASIL, 'mpb': BRASIL,
    'rnb': NEOSOUL, 'blues': BLUES, 'rock': ROCK, 'hardrock': ROCK, 'metal': METAL, 'baiao': BAIAO,
    'forro': MODAL_TRAD, 'celta': MODAL_TRAD, 'folclorica': MODAL_TRAD, 'hiphop': GROOVE, 'reggae': GROOVE,
}


def registrar_estilo(nome, base='generic', escalas=None, pesos=None, cadencias=None, funcoes=None, **kw):
    b = ESTILOS[base]
    ESTILOS[nome] = replace(b, escalas={**b.escalas, **(escalas or {})}, pesos={**b.pesos, **(pesos or {})},
                            cadencias={**b.cadencias, **(cadencias or {})},
                            funcoes={**b.funcoes, **(funcoes or {})}, **kw)
    return ESTILOS[nome]


# ------------------------------------------------------------------ motor
def z(x):
    s = x.std()
    return (x - x.mean()) / s if s > 1e-9 else np.zeros_like(x)


def softmax(x):
    e = np.exp(x - x.max()); return e / e.sum()


MAJ_SET = {0, 2, 4, 5, 7, 9, 11}


def tipo_cadencia(a, b):
    r = (a.raiz - b.raiz) % 12
    if r == 7: return 'V7-I' if a.dominante else 'V-I'
    if r == 1 and a.dominante: return 'bII7-I'
    if r == 5: return 'IV-I'
    if r == 10: return 'bVII-I'
    if r == 11 and a.qual in ('dim', 'dim7', 'min7b5'): return 'vii-I'
    return None


class Motor:
    def __init__(self, estilo: Estilo):
        self.e = estilo
        self.H = [(t, n) for n in estilo.escalas for t in range(12)]
        n = self.n = len(self.H)
        self.T = np.array([t for t, _ in self.H])
        self.PCS = np.zeros((n, 12), bool); self.TOL = np.zeros((n, 12), bool)
        for i, (t, nome) in enumerate(self.H):
            e = ESCALAS[nome]
            for g in e.graus: self.PCS[i, (t + g) % 12] = True
            for g in e.toleradas: self.TOL[i, (t + g) % 12] = True
        self.PERM = self.PCS | self.TOL
        self.prior = np.array([estilo.escalas[nm] for _, nm in self.H], float)
        eps, delta = 0.03, 0.03
        self.LP = np.zeros((n, 12)); self.PERF = np.zeros((n, 12)); self.PERFB = np.zeros((n, 12))
        for i, (t, nome) in enumerate(self.H):
            ni, nt = int(self.PCS[i].sum()), int(self.TOL[i].sum()); no = 12 - ni - nt
            d = delta if nt else 0.0
            lp = np.where(self.PCS[i], np.log((1 - eps - d) / ni), np.log(eps / max(no, 1)))
            if nt: lp = np.where(self.TOL[i], np.log(d / nt), lp)
            self.LP[i] = lp
            self.PERF[i] = np.roll(perfil_de(ESCALAS[nome]), t)
            self.PERFB[i] = np.roll(perfil_de(ESCALAS[nome], FORMA_BAIXO, usar_kk=False), t)
        self.arm = [self._armadura(i) for i in range(n)]
        self.grupo = [tuple(np.flatnonzero(self.PCS[i])) for i in range(n)]
        D = (self.PCS[:, None, :] ^ self.PCS[None, :, :]).sum(2) / 2.0
        C = estilo.custo_mod * (0.3 + 0.12 * D)
        lift = (self.T[None, :] - self.T[:, None]) % 12
        mesma = np.array([[a[1] == b[1] for b in self.H] for a in self.H])
        sub = mesma & ((lift == 1) | (lift == 2))
        C = np.where(sub, C * (1 - estilo.bonus_subida), C)
        np.fill_diagonal(C, 0.0); self.C = C

    def _armadura(self, i):
        s = {int(x) for x in np.flatnonzero(self.PCS[i])}
        for m in range(12):
            if {(g + m) % 12 for g in MAJ_SET} == s:
                k = (m * 7) % 12; return k if k <= 6 else k - 12
        return None

    def nome(self, i):
        t, esc = self.H[i]; a = self.arm[i]
        return '%s %s' % ((NOTAS_B if (a is not None and a < 0) else NOTAS_S)[t], esc)

    @staticmethod
    def _corr(M, p):
        Mc = M - M.mean(1, keepdims=True); pc = p - p.mean()
        return (Mc @ pc) / (np.linalg.norm(Mc, axis=1) * np.linalg.norm(pc) + 1e-12)

    def cabe(self, a):
        return ~((a.mascara[None, :] & ~self.PERM).any(1))

    def m_gravidade(self, acs):
        s = np.zeros(self.n); tot = sum(a.dur * a.conf for a in acs)
        fn = np.zeros(12)
        for k, w in self.e.funcoes.items(): fn[k] = w
        for a in acs: s += a.dur * a.conf * fn[(a.raiz - self.T) % 12] * self.cabe(a)
        return s / max(tot, 1e-9)

    def m_cadencia(self, acs):
        s = np.zeros(self.n); pares = 0
        for a, b in zip(acs, acs[1:]):
            if a.raiz == b.raiz: continue
            pares += 1; tp = tipo_cadencia(a, b)
            w = self.e.cadencias.get(tp, 0.0) * min(a.conf, b.conf) if tp else 0.0
            if w: s += w * ((self.T == b.raiz) & self.cabe(b))
        return s / max(pares, 1)

    def m_bordas(self, acs, completo):
        f = 1.0 if completo else 0.3; s = np.zeros(self.n)
        for a, w in ((acs[-1], 1.0 * f), (acs[0], 0.4 * f)): s += w * a.conf * ((self.T == a.raiz) & self.cabe(a))
        return s

    def logit(self, chroma, baixo, acs, bordas=True, completo=True):
        comps = {}
        if chroma is not None and chroma.sum() > 0:
            p = chroma / chroma.sum()
            comps['encaixe'] = self.LP @ p; comps['perfil'] = self._corr(self.PERF, p)
        if baixo is not None and baixo.sum() > 0: comps['baixo'] = self._corr(self.PERFB, baixo / baixo.sum())
        if acs:
            comps['gravidade'] = self.m_gravidade(acs); comps['cadencia'] = self.m_cadencia(acs)
            if bordas: comps['bordas'] = self.m_bordas(acs, completo)
        contrib = {m: self.e.pesos.get(m, 0.0) * GANHO[m] * v for m, v in comps.items()}
        return sum(contrib.values()) + self.prior, contrib


_CACHE = {}


def motor(estilo):
    k = estilo if isinstance(estilo, str) else id(estilo)
    if k not in _CACHE: _CACHE[k] = Motor(ESTILOS[estilo] if isinstance(estilo, str) else estilo)
    return _CACHE[k]


# ------------------------------------------------------------------ resultado
@dataclass
class Resultado:
    tom: str
    tonica: int
    escala: str
    armadura: int | None
    confianca: float
    margem: float
    massa_armadura: float
    candidatos: list
    contribuicoes: dict
    segmentos: list
    alertas: list
    modo_mirex: str | None

    def texto(self):
        a = self.armadura
        arm = 'sem armadura diatonica' if a is None else ('%d sustenidos' % a if a > 0 else '%d bemois' % -a if a < 0 else 'armadura vazia')
        L = ['Tom: **%s** (%s) | confianca %.2f | margem %.2f | massa da armadura %.2f' %
             (self.tom, arm, self.confianca, self.margem, self.massa_armadura),
             'Candidatos: ' + ', '.join('%s %.2f' % c for c in self.candidatos),
             'Quem votou (vantagem sobre a hipotese mediana): ' + ', '.join('%s %+.1f' % (m, v) for m, v in sorted(self.contribuicoes.items(), key=lambda x: -abs(x[1])))]
        if len(self.segmentos) > 1:
            L.append('Por trecho: ' + ' -> '.join('%s [%g-%g]' % (s['tom'], s['ini'], s['fim']) for s in self.segmentos))
        L += ['Alerta ' + a for a in self.alertas]
        return '\n'.join(L)


def detectar(ev: Evidencia, estilo='generic', janela=None, topk=4) -> Resultado:
    mot = motor(estilo); e = mot.e; tau = e.temperatura
    cs = ev.chroma.sum(0) if ev.chroma is not None else None
    bs = ev.baixo.sum(0) if ev.baixo is not None else None
    L, contrib_all = mot.logit(cs, bs, ev.acordes, True, ev.completo)
    p = softmax(L / tau); ordem = np.argsort(-p)
    b = int(ordem[0]); p1 = p[b]; p2 = p[ordem[1]]
    massa = float(sum(p[i] for i in range(mot.n) if mot.grupo[i] == mot.grupo[b]))
    cand = [(mot.nome(int(i)), float(p[i])) for i in ordem[:topk]]
    contrib = {m: float(v[b] - np.median(v)) for m, v in contrib_all.items()}
    segs = []
    W = janela or e.janela; T = len(ev.t)
    if T >= 2 * W:
        jan = [(a, min(a + W, T)) for a in range(0, T, W)]
        if jan[-1][1] - jan[-1][0] < W // 2: jan = jan[:-2] + [(jan[-2][0], T)]
        dt = float(np.median(np.diff(ev.t))) if T > 1 else 1.0
        E = np.zeros((len(jan), mot.n))
        for w, (a, bb) in enumerate(jan):
            t0, t1 = ev.t[a], ev.t[bb - 1] + dt
            acs = [x for x in ev.acordes if t0 <= (x.ini + x.fim) / 2 < t1]
            Lw, _ = mot.logit(ev.chroma[a:bb].sum(0), None if ev.baixo is None else ev.baixo[a:bb].sum(0), acs, False)
            E[w] = Lw / tau
        d = E[0].copy(); bp = np.zeros(E.shape, int)
        for w in range(1, len(jan)):
            M = d[:, None] - mot.C; bp[w] = M.argmax(0); d = M.max(0) + E[w]
        path = [int(d.argmax())]
        for w in range(len(jan) - 1, 0, -1): path.append(int(bp[w][path[-1]]))
        path = path[::-1]; i = 0
        while i < len(path):
            j = i
            while j + 1 < len(path) and path[j + 1] == path[i]: j += 1
            pl = float(np.mean([softmax(E[w])[path[i]] for w in range(i, j + 1)]))
            segs.append(dict(ini=float(ev.t[jan[i][0]]), fim=float(ev.t[jan[j][1] - 1] + dt), tom=mot.nome(path[i]), p=pl, h=path[i]))
            i = j + 1
    al = []; esc = ESCALAS[mot.H[b][1]]
    irmaos = [(mot.nome(int(i)), p[i]) for i in ordem[1:6] if mot.grupo[i] == mot.grupo[b] and p[i] > .12]
    if massa >= .8 and p1 < .6:
        al.append('K01 tonica ambigua com a mesma armadura: ' + ', '.join('%s %.2f' % x for x in [(mot.nome(b), p1)] + irmaos))
    if massa < .8 and p1 - p2 < .15:
        o2 = int(ordem[1])
        if mot.T[o2] == mot.T[b]:
            al.append('K08 tonica concordante, escala ambigua: %s x %s' % (mot.nome(b), mot.nome(o2)))
        else:
            al.append('K07 armaduras diferentes empatadas: %s x %s' % (mot.nome(b), mot.nome(o2)))
    if esc.nome not in ('maior', 'menor natural') and any(
            mot.H[int(i)][1] in ('maior', 'menor natural') and p[i] > .12 for i in ordem[1:6] if mot.grupo[i] == mot.grupo[b]):
        al.append('K02 modo ou escala-pai: leitura modal e leitura maior/menor plausiveis')
    if esc.simetrica: al.append('K04 escala simetrica: a tonica e ambigua por construcao')
    if len(ev.t) < 8 or (ev.acordes and len({(x.raiz, x.qual) for x in ev.acordes}) < 3):
        al.append('K03 pouca evidencia: menos de 8 batidas ou de 3 acordes distintos')
    if cs is not None and cs.sum() > 0 and (cs / cs.sum())[mot.PERM[b]].sum() < .85:
        al.append('K06 muita nota fora da escala: musica cromatica ou escala fora do catalogo')
    if len({s['h'] for s in segs}) > 1: al.append('K05 modulacao detectada: o tom global e uma media, use os trechos')
    mirex = 'maior' if 4 in esc.graus else 'menor' if 3 in esc.graus else None
    return Resultado(mot.nome(b), int(mot.T[b]), esc.nome, mot.arm[b], float(p1), float(p1 - p2), massa, cand,
                     contrib, segs, al, mirex)


# ------------------------------------------------------------------ avaliacao
def pontuacao_mirex(ref, est):
    (tr, mr), (te, me) = ref, est
    if (tr, mr) == (te, me): return 1.0
    if mr == me and (te - tr) % 12 in (5, 7): return .5
    if mr == 'maior' and me == 'menor' and te == (tr + 9) % 12: return .3
    if mr == 'menor' and me == 'maior' and te == (tr + 3) % 12: return .3
    if tr == te and mr != me: return .2
    return 0.0


def avaliar(corpus, estilo='generic'):
    pts = []
    for ev, ref in corpus:
        r = detectar(ev, estilo)
        pts.append(pontuacao_mirex(ref, (r.tonica, r.modo_mirex)) if r.modo_mirex else 0.0)
    return float(np.mean(pts)), pts


# ------------------------------------------------------------------ demo
def _demo():
    casos = [
        ('D G A D (gospel)', 'gospel', evidencia_de_acordes('D G A D D G A D'.split(), 2)),
        ('Em C G D (relativa ambigua)', 'gospel', evidencia_de_acordes('Em C G D Em C G D'.split(), 2)),
        ('G F C G (rock, bVII)', 'rock', evidencia_de_acordes('G F C G G F C G'.split(), 2)),
        ('A7 D7 E7 (blues)', 'blues', evidencia_de_acordes('A7 A7 A7 A7 D7 D7 A7 A7 E7 D7 A7 E7'.split(), 2)),
        ('Am G F E (frigio/menor)', 'rock', evidencia_de_acordes('Am G F E Am G F E'.split(), 2)),
        ('Dm7 G7 Cmaj7 (jazz ii-V-I)', 'jazz', evidencia_de_acordes('Dm7 G7 Cmaj7 Cmaj7 Em7 A7 Dm7 G7 Cmaj7 Cmaj7'.split(), 2)),
        ('C F G C | D G A D (gospel, subida)', 'gospel', evidencia_de_acordes('C F G C C F G C D G A D D G A D'.split(), 4)),
        ('mesmos acordes, estilo generic', 'generic', evidencia_de_acordes('Am G F E Am G F E'.split(), 2)),
    ]
    for nome, est, ev in casos:
        print('== ' + nome + '  [estilo %s]' % est); print(detectar(ev, est).texto()); print()
    rng = np.random.default_rng(0); perfil = np.zeros(12)
    for g, w in zip([0, 2, 4, 5, 7, 9, 10], [6, 2.5, 4, 3, 5, 3, 3.5]): perfil[(2 + g) % 12] = w
    chroma = np.abs(np.tile(perfil, (64, 1)) + rng.normal(0, .5, (64, 12)))
    ev = Evidencia(np.arange(64, dtype=float), chroma)
    print('== so chroma (perfil de D mixolidio), estilo modal tradicional (forro)'); print(detectar(ev, 'forro').texto())


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest='cmd', required=True)
    sp.add_parser('demo')
    s = sp.add_parser('acordes'); s.add_argument('lista'); s.add_argument('--estilo', default='generic', choices=sorted(ESTILOS))
    s.add_argument('--dur', type=float, default=4.0)
    a = ap.parse_args()
    if a.cmd == 'demo': _demo()
    else: print(detectar(evidencia_de_acordes(a.lista.split(), a.dur), a.estilo).texto())
