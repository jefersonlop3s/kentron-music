#!/usr/bin/env python3
"""Valida o relatório do motor contra uma referência harmônica (cifra simples).

Uso:
    python3 tools/bench/validar_cifras.py \
        --referencia tools/bench/referencias/tudo_e_teu.json \
        --relatorio /tmp/tudo_teu.json

O relatório é o JSON de `mir <audio> --json`. A referência é uma lista de
trechos `{secao, inicio_s, fim_s, acorde}` (sem letra). Mede, amostrando o tempo:
- **raiz**: a classe da fundamental coincide;
- **básico**: raiz + tríade (maior/menor) coincide, depois de aplicar a mesma
  regra de nome pelo tom que a cifra entregue usa (`5`/`sus` em grau estável
  viram a tríade do grau; extensões contam pela tríade, não pela cor);
- **centro/maioria**: acorde no meio do trecho e moda por tempo (imune à
  divisão aproximada da linha);
- **tolerante(±t)**: o alvo aparece no motor dentro de `±t` s do instante
  amostrado (fronteira/antecipação expressiva, não acorde errado);
- **sequência**: LCS por seção da ordem colapsada dos acordes.

Também imprime, quando o relatório os traz, a `grade_ritmica` (fonte, BPM
local, faixa de período, compasso/tatum) e a distribuição de
`deslocamento_tatum` (push/on/late) — ADR-0042.

As condições (sus/power em grau instável, inversão, dimensão) contam como
`outro` na qualidade e não passam em `básico` — é o que o músico vê na cifra.
"""
import argparse
import json
from collections import Counter

NOTAS = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5,
         "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
NOMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def dividir(nome):
    nome = nome.strip()
    if not nome:
        return None
    # sufixo depois da primeira maiúscula + acidentes
    i = 1
    while i < len(nome) and nome[i] in "#b":
        i += 1
    raiz, sufixo = nome[:i], nome[i:]
    if raiz not in NOTAS:
        return None
    return NOTAS[raiz], sufixo


def tom_do_relatorio(r):
    fundida = r.get("fundida")
    if isinstance(fundida, dict) and fundida.get("nome"):
        return fundida["nome"]
    ciclo = r.get("ciclo")
    if isinstance(ciclo, dict) and ciclo.get("nome"):
        return ciclo["nome"]
    tonal = r.get("tonalidade") or {}
    return tonal.get("nome") or tonal.get("rotulo") or "?"


def escala_do_tom(tom):
    """Devolve (tonica, menor)."""
    nome = (tom or "").strip()
    menor = nome.endswith("m") and not nome.endswith("bm")  # Am, Em... (não é usado com bm)
    base = nome[:-1] if nome.endswith("m") else nome
    # fallback: usar mapa do tom por nome do relatório (G, Em...)
    if base in NOTAS:
        return NOTAS[base], base != nome
    return None, False


def nome_pelo_tom_app(nome, tom):
    """Espelha sheet::nome_do_acorde_no_tom (regra estável: I/IV/V no maior;
    i/III/VI/VII no menor)."""
    d = dividir(nome)
    if d is None:
        return nome
    raiz, sufixo = d
    if sufixo not in ("5", "sus4", "sus2"):
        return nome
    if not tom or tom == "—":
        return nome
    tonica, menor = escala_do_tom(tom)
    if tonica is None:
        return nome
    grau = (raiz - tonica) % 12
    estaveis = [0, 3, 8, 10] if menor else [0, 5, 7]
    if grau not in estaveis:
        return nome
    if menor:
        q = {0: "m", 3: "", 8: "", 10: ""}[grau]
    else:
        q = {0: "", 5: "", 7: ""}[grau]
    return NOMES[raiz] + q


def transpor(nome, semitons):
    """Transpõe um acorde (raiz e baixo da barra) em semitons, mantendo o sufixo.

    Serve para comparar uma cifra escrita em forma de capotraste (ex.: G com
    capotraste 4 soa B) com o tom que o motor entrega. `referencia.json` pode
    declarar `"transposicao_semitons": 4` (ou o CLI passar `--transpor 4`).
    """
    if not semitons:
        return nome
    partes = nome.split("/")
    saida = []
    for i, parte in enumerate(partes):
        d = dividir(parte.strip())
        if d is None:
            saida.append(parte)
            continue
        raiz, sufixo = d
        nova = NOMES[(raiz + semitons) % 12]
        # baixo da barra mantém o acidente se não houver sufixo; o resto preserva o sufixo
        saida.append(nova + sufixo if i == 0 else nova)
    return "/".join(saida)


def simples(nome, tom):
    """Normaliza para (raiz, qualidade_simples M/m/outro)."""
    nome = nome_pelo_tom_app(nome, tom)
    # ignora barra (inversão) para a comparação básica? não: mantém a raiz do acorde
    sem_baixo = nome.split("/")[0]
    d = dividir(sem_baixo)
    if d is None:
        return None, "?"
    raiz, sufixo = d
    if sufixo == "" or sufixo.startswith("maj") or sufixo in ("7", "9", "6", "add9", "7(9)", "M", "M7"):
        q = "M"
    elif sufixo.startswith("m") and not sufixo.startswith("maj"):
        q = "m"
    else:
        q = "outro"  # sus4/sus2/5/dim/aug/...
    return NOMES[raiz], q


def avaliar(referencia, relatorio, transpor_semitons=None, tolerancia=0.3):
    tom = tom_do_relatorio(relatorio)
    desloc = referencia.get("transposicao_semitons", 0) if transpor_semitons is None else transpor_semitons
    acordes = relatorio.get("chords", [])
    # função que acha o trecho ativo no instante
    inicios = [c["inicio_s"] for c in acordes]

    def ativo(t):
        lo, hi = 0, len(acordes)
        while lo < hi:
            m = (lo + hi) // 2
            if inicios[m] <= t:
                lo = m + 1
            else:
                hi = m
        if lo == 0:
            return None
        return acordes[lo - 1]

    def alvo_perto(t, alvo, tol):
        if tol <= 0:
            return False
        a, b = t - tol, t + tol
        for c in acordes:
            if c["fim_s"] <= a or c["inicio_s"] >= b:
                continue
            if simples(c.get("acorde", ""), tom) == alvo:
                return True
        return False

    total = 0.0
    acertos_raiz = 0.0
    acertos_basico = 0.0
    acertos_centro = 0.0
    acertos_maioria = 0.0
    acertos_tolerante = 0.0
    por_secao = {}
    sequencias = {}
    erros = Counter()
    passo = 0.1
    for ev in referencia["acordes"]:
        ini, fim = ev["inicio_s"], ev["fim_s"]
        duracao = fim - ini
        alvo_r, alvo_q = simples(transpor(ev["acorde"], desloc), tom)
        alvo = (alvo_r, alvo_q)
        sec = por_secao.setdefault(
            ev["secao"],
            {"total": 0.0, "raiz": 0.0, "basico": 0.0, "centro": 0.0, "maioria": 0.0,
             "tolerante": 0.0},
        )
        # Centro do evento: independente da divisão aproximada da linha.
        c_centro = ativo((ini + fim) / 2.0)
        if c_centro is not None and simples(c_centro.get("acorde", ""), tom) == alvo:
            acertos_centro += duracao
            sec["centro"] += duracao
        # Maioria por tempo dentro do evento: tolera troca ligeiramente deslocada.
        contagem = Counter()
        t = ini
        while t < fim - 1e-9:
            dt = min(0.05, fim - t)
            c = ativo(t)
            if c is not None:
                contagem[simples(c.get("acorde", ""), tom)] += dt
            t += dt
        if contagem and contagem.most_common(1)[0][0] == alvo:
            acertos_maioria += duracao
            sec["maioria"] += duracao
        sequencias.setdefault(ev["secao"], []).append(alvo)
        t = ini
        while t < fim - 1e-9:
            dt = min(passo, fim - t)
            c = ativo(t)
            if c is not None:
                r, q = simples(c.get("acorde", ""), tom)
                ok_r = (r == alvo_r)
                ok_b = ok_r and (q == alvo_q)
                if ok_r:
                    acertos_raiz += dt
                    sec["raiz"] += dt
                if ok_b:
                    acertos_basico += dt
                    sec["basico"] += dt
                if ok_b or alvo_perto(t, alvo, tolerancia):
                    acertos_tolerante += dt
                    sec["tolerante"] += dt
                if not ok_b:
                    erros[(ev["acorde"], c.get("acorde", "?"))] += dt
            total += dt
            sec["total"] += dt
            t += dt
    # Sequência por seção: colapsa repetições e mede a similaridade de ordem (LCS).
    def colapsar(seq):
        saida = []
        for x in seq:
            if not saida or saida[-1] != x:
                saida.append(x)
        return saida

    sequencia_nota = {}
    for sec, seq in sequencias.items():
        ref_seq = colapsar(seq)
        evs = [e for e in referencia["acordes"] if e["secao"] == sec]
        a = min(e["inicio_s"] for e in evs)
        b = max(e["fim_s"] for e in evs)
        eng = []
        for c in acordes:
            ov = min(b, c["fim_s"]) - max(a, c["inicio_s"])
            if ov > 0.25:
                eng.append(simples(c.get("acorde", ""), tom))
        eng_seq = colapsar(eng)
        dp = [[0] * (len(eng_seq) + 1) for _ in range(len(ref_seq) + 1)]
        for i, x in enumerate(ref_seq, 1):
            for j, y in enumerate(eng_seq, 1):
                dp[i][j] = dp[i - 1][j - 1] + 1 if x == y else max(dp[i - 1][j], dp[i][j - 1])
        lcs = dp[-1][-1]
        similar = (
            2.0 * lcs / (len(ref_seq) + len(eng_seq)) if (ref_seq or eng_seq) else 1.0
        )
        sequencia_nota[sec] = (similar, ref_seq, eng_seq)
    return (
        tom,
        total,
        acertos_raiz,
        acertos_basico,
        (acertos_centro, acertos_maioria, acertos_tolerante),
        por_secao,
        erros,
        sequencia_nota,
    )


def resumo_expressivo(relatorio):
    """Diagnóstico de grade/expressão do relatório (ADR-0042), se presente."""
    linhas = []
    grade = relatorio.get("grade_ritmica")
    if isinstance(grade, dict):
        linhas.append(
            "grade: {} · {:.1f} BPM local ({:.2f}–{:.2f} s) · {}/4 fase {} · tatum 1/{} · "
            "conf {:.2f}".format(
                grade.get("fonte"),
                grade.get("bpm_mediano", 0),
                grade.get("periodo_min_s", 0),
                grade.get("periodo_max_s", 0),
                grade.get("batidas_por_compasso", 0),
                grade.get("fase_compasso", 0),
                grade.get("tatum_divisor", 0),
                grade.get("confianca", 0),
            )
        )
    offs = [
        c["deslocamento_tatum"]
        for c in relatorio.get("chords", [])
        if c.get("deslocamento_tatum") is not None
    ]
    if offs:
        push = sum(1 for x in offs if x < -0.25)
        on = sum(1 for x in offs if -0.25 <= x <= 0.25)
        late = sum(1 for x in offs if x > 0.25)
        ordenados = sorted(offs)
        mediana = ordenados[len(ordenados) // 2]
        linhas.append(
            "expressão: {} acorde(s) com offset de tatum · push {} · on {} · late {} · "
            "mediana {:+.2f} tatum".format(len(offs), push, on, late, mediana)
        )
    return linhas


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--referencia", required=True)
    ap.add_argument("--relatorio", required=True)
    ap.add_argument("--transpor", type=int, default=None,
                    help="transpõe os acordes da referência (sobrepõe transposicao_semitons)")
    ap.add_argument("--tolerancia", type=float, default=0.3,
                    help="janela (s) da métrica tolerante de fronteira/antecipação (0 desliga)")
    args = ap.parse_args()
    ref = json.load(open(args.referencia, encoding="utf-8"))
    r = json.load(open(args.relatorio, encoding="utf-8"))
    tom, total, ar, ab, (ac, am, at), por_secao, erros, seqs = avaliar(
        ref, r, args.transpor, args.tolerancia
    )
    seq_media = sum(v[0] for v in seqs.values()) / max(1, len(seqs))
    print(
        f"obra: {ref.get('obra')} · tom do relatório: {tom} · {total:.1f} s avaliados\n"
        f"raiz {ar/total:.1%} · básico (raiz+tríade) {ab/total:.1%} · centro {ac/total:.1%} · "
        f"maioria {am/total:.1%} · tolerante(±{args.tolerancia:g}s) {at/total:.1%} · "
        f"sequência (LCS/Seção) {seq_media:.1%}"
    )
    for linha in resumo_expressivo(r):
        print(linha)
    for sec, v in sorted(por_secao.items()):
        if v["total"] > 0:
            sim, ref_seq, eng_seq = seqs[sec]
            rtxt = "".join(f"{a}{'' if b == 'M' else ('m' if b == 'm' else '?')}" for a, b in ref_seq)
            etxt = "".join(f"{a}{'' if b == 'M' else ('m' if b == 'm' else '?')}" for a, b in eng_seq)
            print(
                f"  {sec:10s} básico {v['basico']/v['total']:5.1%}  centro {v['centro']/v['total']:5.1%}  "
                f"seq {sim:5.1%}  ref[{rtxt}] motor[{etxt}]"
            )
    print("principais trocas (referência → motor):")
    for (alvo, c), dur in erros.most_common(12):
        print(f"  {alvo:5s} → {c:8s} {dur:5.1f} s")


if __name__ == "__main__":
    main()
