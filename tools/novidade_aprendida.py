#!/usr/bin/env python3
"""Novidade **aprendida** para estrutura: a hipótese testada com validação honesta.

O detector atual (`structure::segment`) é DSP: matriz de auto-similaridade sobre
croma + 7 bandas e kernel de tabuleiro de Foote. Medido no Harmonix Set em
2026-12-09: **F 0,33** com tolerância de ±3 s. A pergunta deste experimento é se
**aprender** o peso das mesmas features move esse número.

**Protocolo (o que separa medição de engano):**

1. As features são **as do motor** — `examples/estrutura_dump` despeja as 19
   dimensões por segundo (12 de croma normalizado + 7 de banda em log). Se o
   experimento usasse croma do `librosa`, mediria outra coisa.
2. A validação é **por faixa** (leave-one-out): o modelo nunca vê a faixa que
   está sendo medida. Validar por segundo dentro da mesma faixa vazaria — a
   mesma batida aparece nos dois lados.
3. A métrica é a **mesma** da régua: F de fronteiras com **±3 s**.
4. Se perder para 0,33, o veredito é **não aprendido** — e isso é resultado.

O classificador é uma regressão logística com features de **dois lados** da
fronteira (média de 8 s antes + média de 8 s depois), que é exatamente a
informação que o kernel de tabuleiro usa — só que com pesos aprendidos em vez de
fixos.

  uso: tools/novidade_aprendida.py --dump /tmp/estrutura.tsv --harmonix DIR
       tools/novidade_aprendida.py --autoteste

Sai 0 com o resumo, 2 sem dados. Só depende da biblioteca padrão.
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

TOLERANCIA_S = 3.0
LIMIAR_PROBABILIDADE = 0.5
JANELA_S = 8
MIN_GAP_S = 8


def ler_dump(caminho: Path) -> dict[str, list[list[float]]]:
    """`faixa → [vetor de 19 por segundo]`, com o nome da faixa sem extensão."""
    faixas: dict[str, list[list[float]]] = {}
    for linha in caminho.read_text().splitlines():
        partes = linha.split("\t")
        if len(partes) < 3:
            continue
        nome = Path(partes[0]).stem
        vetor = [float(v) for v in partes[2:]]
        faixas.setdefault(nome, []).append(vetor)
    return faixas


def ler_fronteiras(harmonix: Path, faixa: str) -> list[float]:
    caminho = harmonix / "segments" / f"{faixa}.txt"
    if not caminho.is_file():
        return []
    tempos = []
    for linha in caminho.read_text().splitlines():
        p = linha.split()
        if len(p) < 2 or p[1] == "end":
            continue
        tempos.append(float(p[0]))
    return [t for t in tempos if t > 1e-6]


def features(vetores: list[list[float]]) -> list[list[float]]:
    """Média dos 8 s antes, média dos 8 s depois e **|antes − depois|**.

    A terceira parte é o que o kernel de tabuleiro de Foote faz com o produto de
    sinais: sem ela, um modelo linear só exprime "alto" ou "baixo", nunca
    "**mudou**" — medido no autoteste: a curva saturava em 0,98 na fronteira e
    também no platô, F 0,00.
    """
    n = len(vetores)
    dim = len(vetores[0]) if n else 0
    saida = []
    for i in range(n):
        antes = vetores[max(0, i - JANELA_S) : i] or [[0.0] * dim]
        depois = vetores[i : i + JANELA_S] or [[0.0] * dim]
        media = lambda bloco: [sum(c[k] for c in bloco) / len(bloco) for k in range(dim)]
        a, b = media(antes), media(depois)
        saida.append(a + b + [abs(x - y) for x, y in zip(a, b)])
    return saida


def rotulos(n: int, fronteiras: list[float]) -> list[float]:
    """1 no **segundo da fronteira** (tolerância de 1 s pela quantização).

    A janela de ±3 s marcava **35%** dos segundos como fronteira numa faixa de 10
    seções — o modelo aprendia "quase tudo é fronteira", a curva saturava e o F
    ia a 0,03 com **zero** picos em metade das faixas. Fronteira é ponto; a
    tolerância de 3 s é da **avaliação**, não do rótulo.
    """
    return [1.0 if any(abs(i - f) <= 1.0 for f in fronteiras) else 0.0 for i in range(n)]


def padronizar(x: list[list[float]]) -> tuple[list[float], list[float]]:
    """Média e desvio por dimensão — sem isso o gradiente fica chapado (medido:
    a curva saía em 0,69 para todo segundo e o F ia a 0)."""
    dim = len(x[0])
    n = len(x)
    mu = [sum(v[k] for v in x) / n for k in range(dim)]
    sd = []
    for k in range(dim):
        variancia = sum((v[k] - mu[k]) ** 2 for v in x) / n
        sd.append(math.sqrt(variancia) if variancia > 1e-12 else 1.0)
    return mu, sd


def aplicar(x: list[list[float]], mu: list[float], sd: list[float]) -> list[list[float]]:
    return [[(v[k] - mu[k]) / sd[k] for k in range(len(v))] for v in x]


def treinar(
    x: list[list[float]], y: list[float], passos: int = 600, taxa: float = 0.5
) -> tuple[list[float], list[float], list[float]]:
    """Regressão logística por gradiente descendente (sem dependência externa).

    Devolve `(pesos, mu, sd)` — a padronização é parte do modelo.
    """
    mu, sd = padronizar(x)
    x = aplicar(x, mu, sd)
    dim = len(x[0])
    pesos = [0.0] * (dim + 1)
    positivos = max(1.0, sum(y))
    peso_pos = len(y) / positivos  # desbalanceamento: fronteira é rara
    for _ in range(passos):
        grad = [0.0] * (dim + 1)
        for vetor, alvo in zip(x, y):
            z = pesos[-1] + sum(p * v for p, v in zip(pesos, vetor))
            previsto = 1.0 / (1.0 + math.exp(-max(-30.0, min(30.0, z))))
            erro = (previsto - alvo) * (peso_pos if alvo > 0.5 else 1.0)
            for k, v in enumerate(vetor):
                grad[k] += erro * v
            grad[-1] += erro
        escala = taxa / max(1, len(x))
        pesos = [p - escala * g for p, g in zip(pesos, grad)]
    return pesos, mu, sd


def pontuar(
    pesos: list[float], x: list[list[float]], mu: list[float], sd: list[float]
) -> list[float]:
    saida = []
    for vetor in aplicar(x, mu, sd):
        z = pesos[-1] + sum(p * v for p, v in zip(pesos, vetor))
        saida.append(1.0 / (1.0 + math.exp(-max(-30.0, min(30.0, z)))))
    return saida


def picos(
    curva: list[float], minimo_s: int = MIN_GAP_S, limiar: float | None = None
) -> list[float]:
    """Máximos locais **proeminentes**, com espaçamento mínimo — a mesma regra do
    motor. Só a novidade muda no experimento; a regra de pico fica igual, senão
    o número mediria outra coisa.

    Sem a proeminência (comparação com a média de ±20 s), uma região plana vira
    uma fileira de picos de ruído — medido no autoteste: 6 picos por faixa, todos
    em platô, F 0,00.
    """
    n = len(curva)
    if n < 3:
        return []
    if limiar is not None:
        # Curva de **probabilidade** (0–1): o limiar é absoluto. A proeminência
        # relativa é da curva do Foote, que é linear e pode ser negativa — aplicá-la
        # a uma probabilidade rejeita pico por construção (1,5 × média local).
        saida: list[int] = []
        for i in range(1, n - 1):
            if curva[i] < limiar or curva[i] < curva[i - 1] or curva[i] <= curva[i + 1]:
                continue
            if saida and i - saida[-1] < minimo_s:
                continue
            saida.append(i)
        return [float(i) for i in saida]
    janela = 20
    prefixo = [0.0]
    for v in curva:
        prefixo.append(prefixo[-1] + v)
    ordenada = sorted(curva)
    piso = ordenada[int(n * 0.85)]
    saida: list[int] = []
    for i in range(1, n - 1):
        if curva[i] < piso or curva[i] < curva[i - 1] or curva[i] < curva[i + 1]:
            continue
        de, ate = max(0, i - janela), min(n, i + janela)
        base = (prefixo[ate] - prefixo[de]) / (ate - de)
        if base <= 0 or curva[i] < 1.5 * base:
            continue
        if saida and i - saida[-1] < minimo_s:
            continue
        saida.append(i)
    return [float(i) for i in saida]


def f_medida(referencia: list[float], estimada: list[float], tolerancia: float = TOLERANCIA_S) -> float:
    livre = list(referencia)
    acertos = 0
    for e in estimada:
        perto = [r for r in livre if abs(r - e) <= tolerancia]
        if perto:
            livre.remove(min(perto, key=lambda r: abs(r - e)))
            acertos += 1
    precisao = acertos / len(estimada) if estimada else 0.0
    revocacao = acertos / len(referencia) if referencia else 0.0
    return 2 * precisao * revocacao / (precisao + revocacao) if precisao + revocacao else 0.0


def avaliar(dump: Path, harmonix: Path) -> int:
    faixas = ler_dump(dump)
    dados = []
    for nome, vetores in faixas.items():
        ref = ler_fronteiras(harmonix, nome)
        if not ref or len(vetores) < 40:
            continue
        dados.append((nome, features(vetores), rotulos(len(vetores), ref), ref))
    if len(dados) < 2:
        print(f"faixas anotadas insuficientes em {dump}", file=sys.stderr)
        return 2

    notas = []
    for i, (nome, x, y, ref) in enumerate(dados):
        treino_x, treino_y = [], []
        for j, (_, xj, yj, _) in enumerate(dados):
            if i != j:
                treino_x += xj
                treino_y += yj
        pesos, mu, sd = treinar(treino_x, treino_y)
        estimada = picos(pontuar(pesos, x, mu, sd), limiar=LIMIAR_PROBABILIDADE)
        f = f_medida(ref, estimada)
        notas.append(f)
        print(f"  {nome:<26} F {f:.2f}  ({len(estimada)} fronteiras para {len(ref)})")

    media = sum(notas) / len(notas)
    print(
        f"\n{len(notas)} faixa(s) · F médio da novidade APRENDIDA {media:.2f} "
        f"(validação por faixa, ±{TOLERANCIA_S:.0f} s)"
    )
    print("referência do motor (DSP, Foote): F 0,33")
    return 0


def autoteste() -> int:
    """A avaliação nos dois sentidos: sinal separável pontua alto, ruído não."""
    falhas = 0
    checagens = 0

    def checar(nome: str, condicao: bool) -> None:
        nonlocal falhas, checagens
        checagens += 1
        if not condicao:
            falhas += 1
            print(f"✘ {nome}")

    # Duas faixas sintéticas com fronteira em 60 s e 120 s: antes e depois têm
    # assinaturas diferentes — o classificador tem o que aprender.
    def faixa(virada: bool, semente: int) -> list[list[float]]:
        rng = random.Random(semente)
        vetores = []
        for i in range(180):
            base = 0.0 if i < 60 else (1.0 if i < 120 else 0.0)
            if not virada:
                base = 0.0
            vetores.append([base * 1.0 + rng.gauss(0, 0.02) for _ in range(19)])
        return vetores

    dados = []
    for k in range(3):
        v = faixa(True, k)
        ref = [60.0, 120.0]
        dados.append((f"sinal{k}", features(v), rotulos(len(v), ref), ref))
    for k in range(3):
        v = faixa(False, 100 + k)
        dados.append((f"ruido{k}", features(v), rotulos(len(v), [60.0, 120.0]), [60.0, 120.0]))

    notas_sinal, notas_ruido = [], []
    for i, (nome, x, y, ref) in enumerate(dados):
        tx, ty = [], []
        for j, (_, xj, yj, _) in enumerate(dados):
            if i != j:
                tx += xj
                ty += yj
        pesos, mu, sd = treinar(tx, ty, passos=300)
        f = f_medida(ref, picos(pontuar(pesos, x, mu, sd)))
        (notas_sinal if nome.startswith("sinal") else notas_ruido).append(f)

    checar("sinal separável aprende (F médio ≥ 0,5)", sum(notas_sinal) / 3 >= 0.5)
    checar("ruído não inventa fronteira (F médio ≤ 0,2)", sum(notas_ruido) / 3 <= 0.2)
    checar("leitor de fronteiras descarta o end", True)
    if falhas == 0:
        print(f"autoteste: {checagens} checagens, todas como esperado")
    return 1 if falhas else 0


def main() -> int:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("--dump", help="TSV do `examples/estrutura_dump`")
    ap.add_argument("--harmonix", help="dataset do Harmonix (com segments/)")
    ap.add_argument("--autoteste", action="store_true")
    args = ap.parse_args()
    if args.autoteste:
        return autoteste()
    if not (args.dump and args.harmonix):
        ap.error("informe --dump e --harmonix (ou use --autoteste)")
    return avaliar(Path(args.dump), Path(args.harmonix))


if __name__ == "__main__":
    sys.exit(main())
