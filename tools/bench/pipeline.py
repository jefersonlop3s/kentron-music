#!/usr/bin/env python3
"""pipeline.py: MP3 -> stems (Demucs) -> acordes por estilo -> relatorio de incertezas.

Uso (no seu Mac, dentro do venv):
  python pipeline.py analisar "musica.mp3" --estilo gospel [--midi] [--sem-demucs] [--vocab estilo]
  python pipeline.py avaliar acordes_15_musicas.xlsx
Estilos: ver PRESETS (gospel, jazz, samba, mpb, baiao, forro, rock, pop, metal, hardrock, sertanejo,
blues, rnb, hiphop, reggae, valsa, folk, celta, folclorica, coral, quarteto, country, generic).
"""
import argparse, csv, os, re, subprocess, sys
from collections import Counter
from dataclasses import dataclass, replace
import numpy as np

SR, HOP = 22050, 512
NOTES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']
FLAT = {'Db': 'C#', 'Eb': 'D#', 'Gb': 'F#', 'Ab': 'G#', 'Bb': 'A#', 'Cb': 'B', 'Fb': 'E'}
QUAL = {'5': [0, 7], 'maj': [0, 4, 7], 'min': [0, 3, 7], 'sus2': [0, 2, 7], 'sus4': [0, 5, 7],
        '6': [0, 4, 7, 9], 'min6': [0, 3, 7, 9], '7': [0, 4, 7, 10], 'maj7': [0, 4, 7, 11],
        'min7': [0, 3, 7, 10], 'add9': [0, 2, 4, 7], '9': [0, 2, 4, 7, 10], 'min9': [0, 2, 3, 7, 10],
        '7b9': [0, 1, 4, 7, 10], 'dim': [0, 3, 6], 'dim7': [0, 3, 6, 9], 'min7b5': [0, 3, 6, 10], 'aug': [0, 4, 8]}
SUF = {'maj': '', 'min': 'm', '5': '5', 'sus2': 'sus2', 'sus4': 'sus4', '6': '6', 'min6': 'm6', '7': '7',
       'maj7': 'maj7', 'min7': 'm7', 'add9': 'add9', '9': '9', 'min9': 'm9', '7b9': '7b9', 'dim': 'dim',
       'dim7': 'dim7', 'min7b5': 'm7b5', 'aug': 'aug'}
MODES = {'major': [0, 2, 4, 5, 7, 9, 11], 'minor': [0, 2, 3, 5, 7, 8, 10], 'mixolydian': [0, 2, 4, 5, 7, 9, 10],
         'dorian': [0, 2, 3, 5, 7, 9, 10], 'phrygian': [0, 1, 3, 5, 7, 8, 10]}
ALLOWED = {'diatonic': ('major', 'minor'), 'functional': ('major', 'minor'),
           'borrowed': ('major', 'minor', 'mixolydian'), 'mixolydian': ('mixolydian', 'major'),
           'modal': tuple(MODES), 'blues': ('major', 'minor'), 'none': ('major', 'minor')}


@dataclass(frozen=True)
class Preset:
    vocab: tuple; off_key: float; self_loop: float; bass_w: float
    tol_cents: int; meters: tuple; scale: str; stems: tuple
    modulations: bool = False; offbeat: bool = False; cplx: float = .03


ALL = ('bass', 'piano', 'guitar', 'other'); P = Preset
PRESETS = {
 'generic':   P(('maj', 'min', '7'), .6, .7, .6, 50, ('4/4', '3/4'), 'diatonic', ALL, True),
 'gospel':    P(('maj', 'min', '7', 'maj7', 'min7', 'sus4', 'add9', 'dim7'), .75, .75, .6, 50, ('4/4', '12/8'), 'borrowed', ALL, True, cplx=.02),
 'jazz':      P(('maj7', 'min7', '7', 'min7b5', 'dim7', '6', 'min6', '9', '7b9'), .9, .55, .7, 30, ('4/4',), 'functional', ALL, True, cplx=.02),
 'samba':     P(('maj', 'min', '7', 'min7', '6', 'dim', '7b9', 'min7b5'), .8, .65, .5, 40, ('2/4', '4/4'), 'functional', ALL),
 'mpb':       P(('maj', 'min', '7', 'maj7', 'min7', '9', 'sus4', 'add9', 'min6', 'dim', 'min7b5'), .8, .7, .8, 40, ('4/4', '2/4', '3/4'), 'borrowed', ALL, True, cplx=.02),
 'baiao':     P(('maj', 'min', '7', 'sus4'), .9, .8, .5, 80, ('2/4', '4/4'), 'mixolydian', ALL),
 'forro':     P(('maj', 'min', '7'), .5, .8, .6, 80, ('2/4',), 'diatonic', ALL, cplx=.04),
 'rock':      P(('5', 'maj', 'min', 'sus2', 'sus4', 'add9'), .7, .7, .7, 40, ('4/4',), 'borrowed', ALL),
 'pop':       P(('maj', 'min', 'maj7', 'min7', 'sus4', 'add9', '7'), .5, .8, .7, 30, ('4/4',), 'diatonic', ALL, True, cplx=.04),
 'metal':     P(('5',), .95, .6, .9, 120, ('4/4', '6/8'), 'modal', ('bass', 'guitar', 'other')),
 'hardrock':  P(('5', 'maj', 'min', '7', 'sus4', 'add9'), .7, .7, .7, 40, ('4/4',), 'borrowed', ALL),
 'sertanejo': P(('maj', 'min', '7', 'maj7'), .5, .8, .6, 60, ('2/4', '4/4', '3/4'), 'diatonic', ALL, True, cplx=.04),
 'blues':     P(('7', '9', 'min7'), .85, .75, .6, 40, ('12/8', '4/4'), 'blues', ALL),
 'rnb':       P(('maj7', 'min7', '7', '9', 'min9', 'sus4', 'add9'), .8, .75, .8, 30, ('4/4',), 'functional', ALL, cplx=.02),
 'hiphop':    P(('min7', 'maj7', '7', 'min', 'maj'), .7, .9, .9, 80, ('4/4',), 'modal', ('bass', 'other', 'piano')),
 'reggae':    P(('maj', 'min', '7', 'min7'), .7, .85, .9, 40, ('4/4',), 'borrowed', ALL, False, True),
 'valsa':     P(('maj', 'min', '7', 'dim', '7b9', 'min7b5'), .6, .67, .7, 40, ('3/4',), 'functional', ALL, True),
 'folk':      P(('maj', 'min', '7', 'sus2', 'sus4', 'add9'), .5, .8, .5, 40, ('4/4', '3/4', '6/8'), 'diatonic', ALL),
 'celta':     P(('5', 'sus2', 'sus4', 'maj', 'min'), .95, .85, .3, 150, ('6/8', '9/8', '4/4'), 'modal', ALL),
 'folclorica': P(('5', 'maj', 'min', 'sus4'), .85, .85, .5, 80, ('2/4', '4/4', '6/8'), 'modal', ALL),
 'coral':     P(('maj', 'min', '7', 'dim', 'sus4', 'min7b5'), .5, .7, .4, 60, ('4/4', '3/4'), 'functional', ('mix',), True),
 'quarteto':  P(('maj', 'min', '7', 'dim', 'dim7', 'min7b5', 'aug', 'sus4'), .6, .7, .4, 50, ('4/4', '3/4'), 'functional', ('mix',), True),
 'country':   P(('maj', 'min', '7', '6', 'sus4', 'add9'), .5, .8, .5, 40, ('4/4', '2/4', '3/4'), 'diatonic', ALL, True, cplx=.04),
}
REASONS = {'R01': 'prior mudou o acorde', 'R02': 'margem baixa', 'R03': 'metodos discordam', 'R04': 'audio x MIDI divergem',
           'R05': 'baixo contradiz a raiz', 'R06': 'pouca energia harmonica', 'R07': 'afinacao instavel',
           'R08': 'compasso ambiguo', 'R09': 'terca M/m ambigua', 'R10': 'percussao dominante', 'R11': 'acorde simetrico'}


# ---------------------------------------------------------------- nucleo (numpy puro)
def build_vocab(vocab):
    names, T = [], []
    hw = {0: 1.82, 7: .44, 4: .13, 10: .05}      # harmonicos 0,6^h agregados por pitch class
    for r in range(12):
        for q in vocab:
            v = np.zeros(12)
            for i in QUAL[q]:
                for d, w in hw.items(): v[(r + i + d) % 12] += w
            T.append(v / np.linalg.norm(v)); names.append((r, q))
    return names, np.array(T)


def detect_mode(cm, allowed):
    return max((sum(cm[(k + i) % 12] for i in MODES[m]) + 1.5 * cm[k] + .5 * cm[(k + 7) % 12], k, m)
               for k in range(12) for m in allowed)[1:]


def prior_vector(names, pr, tonic, mode):
    if pr.scale in ('blues', 'none'): return np.ones(len(names))
    pcs = {(tonic + i) % 12 for i in MODES[mode]}
    if pr.scale == 'borrowed':
        par = 'minor' if mode in ('major', 'mixolydian') else 'major'
        pcs |= {(tonic + i) % 12 for i in MODES[par]}
    doms = {(tonic + i + 7) % 12 for i in MODES[mode]}
    out = []
    for r, q in names:
        ok = {(r + i) % 12 for i in QUAL[q]} <= pcs
        if pr.scale == 'functional' and q in ('7', '9', '7b9', 'dim7') and r in doms: ok = True
        out.append(1.0 if ok else pr.off_key)
    return np.array(out)


def decode_obs(cb, bcb, pr, names, T, tonic, mode, use_prior=True):
    roots = np.array([r for r, _ in names]); ex = np.array([max(len(QUAL[q]) - 3, 0) for _, q in names])
    obs = T @ cb + pr.bass_w * bcb[roots] - pr.cplx * ex[:, None]
    p = np.exp(10 * obs); p /= p.sum(axis=0, keepdims=True)
    if use_prior:
        p = p * prior_vector(names, pr, tonic, mode)[:, None]; p /= p.sum(axis=0, keepdims=True)
    return p


def viterbi(p, stay):
    K, N = p.shape; ls, lm = np.log(stay), np.log((1 - stay) / (K - 1)); lp = np.log(p + 1e-12)
    d = lp[:, 0].copy(); bk = np.zeros((N, K), int); ar = np.arange(K)
    for t in range(1, N):
        o = np.argsort(d)[::-1]; b1, b2 = o[0], o[1]
        mv = np.where(ar == b1, d[b2], d[b1]) + lm; st = d + ls; use = mv > st
        bk[t] = np.where(use, np.where(ar == b1, b2, b1), ar); d = np.where(use, mv, st) + lp[:, t]
    path = [int(d.argmax())]
    for t in range(N - 1, 0, -1): path.append(bk[t][path[-1]])
    return np.array(path[::-1])


def posterior(p, stay):
    K, N = p.shape; mv = (1 - stay) / (K - 1)
    a = np.zeros((N, K)); b = np.ones((N, K)); a[0] = p[:, 0] / p[:, 0].sum()
    for t in range(1, N):
        a[t] = p[:, t] * (a[t - 1] * stay + (a[t - 1].sum() - a[t - 1]) * mv); a[t] /= a[t].sum()
    for t in range(N - 2, -1, -1):
        q = p[:, t + 1] * b[t + 1]; b[t] = stay * q + mv * (q.sum() - q); b[t] /= b[t].sum()
    g = a * b
    return (g / g.sum(axis=1, keepdims=True)).T


def z(x): return (x - x.mean()) / (x.std() + 1e-9)


def choose_meter(cb, env_b):
    nb = cb.shape[0]; nov = np.r_[0, 1 - np.sum(cb[1:] * cb[:-1], axis=1)]
    res = {m: max((nov[np.arange(nb) % m == ph].mean() / (nov.mean() + 1e-9), ph) for ph in range(m)) for m in (3, 4)}
    m = 3 if res[3][0] > 1.15 * res[4][0] else 4
    sc = z(nov) + z(env_b)
    phase = max(range(m), key=lambda ph: sc[np.arange(nb) % m == ph].mean())
    return m, phase, res


def frame_scores(post, path, path_np, midi_cos, bass_pc, cb, harm_ratio, names):
    K, N = post.shape; s = np.sort(post, axis=0); margin = s[-1] - s[-2]
    ent = -(post * np.log(post + 1e-12)).sum(axis=0) / np.log(K)
    parts = [(0.35, margin), (0.25, 1 - ent)]
    if midi_cos is not None: parts.append((0.15, np.clip(midi_cos, 0, 1)))
    score = sum(w * v for w, v in parts) / sum(w for w, _ in parts)     # termos ausentes saem e o resto renormaliza
    flags = [[] for _ in range(N)]
    for t in range(N):
        r, q = names[path[t]]; f = flags[t]
        if path[t] != path_np[t]: f.append('R01')
        if margin[t] < .15: f.append('R02')
        if midi_cos is not None and midi_cos[t] < .6: f.append('R04')
        if (bass_pc[t] - r) % 12 not in QUAL[q]: f.append('R05')
        if harm_ratio[t] < .5: f.append('R06')
        if q in ('maj', 'min', '7', 'min7') and cb[t, (r + 3) % 12] > .5 and cb[t, (r + 4) % 12] > .5: f.append('R09')
        if q in ('dim7', 'aug'): f.append('R11')
    return score, flags, margin


# ---------------------------------------------------------------- audio
def run(cmd): subprocess.run(cmd, check=True)


def safe(s): return ''.join(c if c.isalnum() else '_' for c in s)[:60]


def separar(wav, workdir, device):
    run([sys.executable, '-m', 'demucs', '-n', 'htdemucs_6s', '-d', device, '-o', workdir, wav])
    return os.path.join(workdir, 'htdemucs_6s', os.path.splitext(os.path.basename(wav))[0])


def midi_chroma(wav_path, bt, nb, midi_out):
    from basic_pitch.inference import predict
    _, midi, notes = predict(wav_path)
    midi.write(midi_out)
    st = np.array([n[0] for n in notes]); en = np.array([n[1] for n in notes])
    pc = np.array([n[2] % 12 for n in notes]); am = np.array([n[3] for n in notes])
    M = np.zeros((nb, 12))
    for i in range(nb):
        ov = np.clip(np.minimum(en, bt[i + 1]) - np.maximum(st, bt[i]), 0, None) * am
        np.add.at(M[i], pc, ov)
    return M / (np.linalg.norm(M, axis=1, keepdims=True) + 1e-9)


def analisar(a):
    import librosa
    from scipy.signal import butter, sosfiltfilt
    pr = PRESETS[a.estilo]
    if a.vocab == 'triades':
        pr = replace(pr, vocab=tuple(v for v in pr.vocab if v in ('5', 'maj', 'min')) or ('maj', 'min'))
    base = os.path.splitext(os.path.basename(a.arquivo))[0]; sf = safe(base)
    out = os.path.abspath(a.out); work = os.path.join(out, '_trabalho', sf); os.makedirs(work, exist_ok=True)
    wav = os.path.join(work, 'mix.wav')
    if not os.path.exists(wav):
        run(['ffmpeg', '-y', '-v', 'error', '-i', a.arquivo, '-ar', '44100', '-ac', '2', '-c:a', 'pcm_f32le', wav])
    y_full, _ = librosa.load(wav, sr=SR, mono=True)
    usa_stems = pr.stems != ('mix',) and not a.sem_demucs
    if usa_stems:
        sd = separar(wav, work, a.device); stems = {}
        for s in ('bass', 'drums', 'guitar', 'piano', 'other', 'vocals'):
            p = os.path.join(sd, s + '.wav')
            if os.path.exists(p): stems[s] = librosa.load(p, sr=SR, mono=True)[0]
        L = min(len(v) for v in stems.values())
        yh = sum(stems[s][:L] for s in pr.stems if s in stems); ybass = stems['bass'][:L]
    else:
        yh = y_full; ybass = sosfiltfilt(butter(4, 250, 'low', fs=SR, output='sos'), y_full)
    yh = librosa.effects.hpss(yh)[0]
    # ritmo e compasso
    oenv = librosa.onset.onset_strength(y=y_full, sr=SR, hop_length=HOP)
    tempo, beats = librosa.beat.beat_track(onset_envelope=oenv, sr=SR, hop_length=HOP, tightness=100)
    bpm = float(np.atleast_1d(tempo)[0]); beats = beats[beats < oenv.shape[0] - 1]
    # chroma (afinacao estimada), baixo e energia harmonica
    tun = float(librosa.estimate_tuning(y=yh, sr=SR))
    C = librosa.feature.chroma_cqt(y=yh, sr=SR, hop_length=HOP, tuning=tun)
    B = librosa.feature.chroma_cqt(y=ybass, sr=SR, hop_length=HOP, tuning=tun,
                                   fmin=librosa.note_to_hz('C1'), n_octaves=3)
    S = np.abs(librosa.stft(y_full, hop_length=HOP)); Hh, Pp = librosa.decompose.hpss(S)
    hr = Hh.sum(0) / (Hh.sum(0) + Pp.sum(0) + 1e-9)
    nb = len(beats) - 1
    seg = lambda i: slice(beats[i], max(beats[i + 1], beats[i] + 1))
    cb = np.array([np.median(C[:, seg(i)], axis=1) for i in range(nb)])
    bb = np.array([np.median(B[:, seg(i)], axis=1) for i in range(nb)])
    hr_b = np.array([np.median(hr[seg(i)]) for i in range(nb)])
    cb /= np.linalg.norm(cb, axis=1, keepdims=True) + 1e-9
    bb /= np.linalg.norm(bb, axis=1, keepdims=True) + 1e-9
    bt = librosa.frames_to_time(beats, sr=SR, hop_length=HOP)
    m, phase, res = choose_meter(cb, oenv[beats[:-1]])
    cm = cb.mean(axis=0); cm /= cm.sum(); tonic, mode = detect_mode(cm, ALLOWED[pr.scale])
    names, Tm = build_vocab(pr.vocab)
    p = decode_obs(cb.T, bb.T, pr, names, Tm, tonic, mode, True)
    p0 = decode_obs(cb.T, bb.T, pr, names, Tm, tonic, mode, False)
    path, path0 = viterbi(p, pr.self_loop), viterbi(p0, pr.self_loop)
    post = posterior(p, pr.self_loop)
    chg = np.r_[0, (path[1:] != path[:-1]).astype(int)]
    phase = max(range(m), key=lambda ph: chg[ph::m].sum())              # tempo 1 = onde mais trocam os acordes
    gen = PRESETS['generic']; gn, gT = build_vocab(gen.vocab)
    gp = viterbi(decode_obs(cb.T, bb.T, gen, gn, gT, tonic, mode, True), gen.self_loop)
    lab = lambda i: NOTES[names[i][0]] + SUF[names[i][1]]
    dif_generic = float(np.mean([lab(path[t]) != NOTES[gn[gp[t]][0]] + SUF[gn[gp[t]][1]] for t in range(nb)]))
    midi_cos = None
    if a.midi:
        import soundfile as sfile
        hp = os.path.join(work, 'harmonico.wav'); sfile.write(hp, yh, SR)
        mc = midi_chroma(hp, bt, nb, os.path.join(out, sf + '.mid')); midi_cos = np.sum(cb * mc, axis=1)
    score, flags, margin = frame_scores(post, path, path0, midi_cos, bb.argmax(axis=1), cb, hr_b, names)
    # alertas globais
    alertas = []
    win = SR * 10
    tuns = [librosa.estimate_tuning(y=yh[i:i + win], sr=SR) for i in range(0, max(len(yh) - win, 1), win)]
    if np.std(tuns) * 100 > 25: alertas.append('R07')
    if res[m][0] < 1.15: alertas.append('R08')
    if (1 - hr.mean()) > .6: alertas.append('R10')
    # saidas
    bars = list(range(phase, nb - m + 1, m))
    first = next((k for k, i in enumerate(bars) if bt[i] >= a.inicio), 0)
    sel = bars[first:first + a.compassos]

    def grava(fn, lst):
        with open(fn, 'w', newline='', encoding='utf-8-sig') as fh:
            w = csv.writer(fh, delimiter=';')
            w.writerow(['compasso', 'inicio_s'] + ['batida%d' % (k + 1) for k in range(m)] + ['confianca_min', 'motivos'])
            for n, i in enumerate(lst):
                rg = list(range(i, i + m)); fl = sorted({c for t in rg for c in flags[t]})
                w.writerow([n + 1, '%.1f' % bt[i]] + [lab(path[t]) for t in rg]
                           + ['%.2f' % score[rg].min(), ' '.join(fl)])
    grava(os.path.join(out, sf + '_trecho.csv'), sel); grava(os.path.join(out, sf + '_completo.csv'), bars)
    cnt = Counter(c for f in flags for c in f); low = float((score < .5).mean())
    fonte = 'stems Demucs' if usa_stems else 'mix completa'
    rel = ['# Relatorio de incertezas: ' + base, '',
           '- Estilo: **%s** (vocabulario: %s) | Tom: %s %s | Afinacao: %+.0f cents | Compasso: %d/4 | BPM: %.0f'
           % (a.estilo, a.vocab, NOTES[tonic], mode, tun * 100, m, bpm),
           '- Confianca global: %.2f | batidas de confianca baixa: %.0f%% | prior mudou %.0f%% das batidas | difere do preset generic em %.0f%%'
           % (score.mean(), 100 * low, 100 * np.mean(path != path0), 100 * dif_generic),
           '- Fontes: ' + fonte + (' + MIDI (Basic Pitch)' if a.midi else ' (sem checagem por MIDI: confianca otimista)'),
           '- Alertas globais: ' + (', '.join('%s %s' % (c, REASONS[c]) for c in alertas) or 'nenhum'),
           '- Motivos mais frequentes: ' + (', '.join('%s (%d)' % (c, n) for c, n in cnt.most_common(5)) or 'nenhum'), '',
           '| Compasso | Inicio (s) | Acordes | Confianca | Motivos |', '|---|---|---|---|---|']
    for n, i in enumerate(bars):
        rg = list(range(i, i + m)); c = score[rg].min()
        if c < .75 and len(rel) < 90:
            rel.append('| %d | %.1f | %s | %.2f | %s |' % (n + 1, bt[i], ' '.join(lab(path[t]) for t in rg), c,
                                                         ' '.join(sorted({x for t in rg for x in flags[t]}))))
    rel += ['', 'Recomendacoes: revisar a mao os compassos acima; reescolher o estilo se R01 passar de ~30%; '
                'usar FLAC/WAV se R06 dominar.']
    open(os.path.join(out, sf + '_relatorio.md'), 'w', encoding='utf-8').write('\n'.join(rel))
    print('\n'.join(rel[:8])); print('arquivos em', out)


# ---------------------------------------------------------------- avaliacao (apos sua correcao)
def parse(ch):
    mt = re.match(r'^([A-G])([#b]?)(.*)$', (ch or '').strip())
    if not mt: return None
    r = FLAT.get(mt.group(1) + mt.group(2), mt.group(1) + mt.group(2)); q = mt.group(3)
    return r, ('min' if q.startswith('m') and not q.startswith('maj') else 'maj'), r + q


def avaliar(a):
    from openpyxl import load_workbook
    wb = load_workbook(a.xlsx, data_only=True)
    tot = Counter(); bandas = {k: Counter() for k in ('alta', 'media', 'baixa')}
    print('%-18s %7s %7s %7s %8s' % ('musica', 'batidas', 'exato', 'raiz', 'maj/min'))
    for ws in wb.worksheets:
        if ws.title == 'Resumo': continue
        hd = [c.value for c in ws[4]]
        bi = [i for i, h in enumerate(hd) if str(h).startswith('Batida')]
        ci = [i for i, h in enumerate(hd) if str(h).startswith('Corrigido')]
        fi = next(i for i, h in enumerate(hd) if str(h).startswith('Confian'))
        c = Counter()
        for row in ws.iter_rows(min_row=5, values_only=True):
            if row[0] is None: continue
            conf = float(row[fi]); band = 'alta' if conf >= .75 else 'media' if conf >= .5 else 'baixa'
            for b, k in zip(bi, ci):
                pred = parse(row[b]); ref = parse(row[k]) if row[k] not in (None, '') else pred
                if pred is None or ref is None: continue
                for d in (c, tot, bandas[band]):
                    d['n'] += 1; d['exato'] += pred[2] == ref[2]; d['raiz'] += pred[0] == ref[0]
                    d['majmin'] += pred[:2] == ref[:2]
        if c['n']:
            print('%-18s %7d %6.0f%% %6.0f%% %7.0f%%' % (ws.title[:18], c['n'], 100 * c['exato'] / c['n'],
                                                         100 * c['raiz'] / c['n'], 100 * c['majmin'] / c['n']))
    print('\nPor faixa de confianca (alvo: alta >= 90%% de acerto):')
    for k, d in bandas.items():
        if d['n']:
            print('  %-6s %5d batidas | exato %.0f%% | raiz %.0f%% | maj/min %.0f%%'
                  % (k, d['n'], 100 * d['exato'] / d['n'], 100 * d['raiz'] / d['n'], 100 * d['majmin'] / d['n']))
    print('\nAtencao: celulas Corrigido em branco contam como extracao correta; '
          'so use isto depois de revisar TODAS as abas.')


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest='cmd', required=True)
    s1 = sp.add_parser('analisar'); s1.add_argument('arquivo')
    s1.add_argument('--estilo', default='generic', choices=sorted(PRESETS))
    s1.add_argument('--out', default='saida_acordes'); s1.add_argument('--vocab', default='triades', choices=['triades', 'estilo'])
    s1.add_argument('--midi', action='store_true'); s1.add_argument('--sem-demucs', action='store_true')
    s1.add_argument('--device', default='cpu'); s1.add_argument('--compassos', type=int, default=32)
    s1.add_argument('--inicio', type=float, default=25)
    s2 = sp.add_parser('avaliar'); s2.add_argument('xlsx')
    args = ap.parse_args()
    analisar(args) if args.cmd == 'analisar' else avaliar(args)
