#!/usr/bin/env python3
"""Gate de l10n: código NOVO não hardcoda string de interface (padrão 2026-12-01).

O `flutter analyze` não vê string de interface hardcoded; este gate vê. Ele é
**escopado ao diff** — dívida antiga não vira bloqueio retroativo, como os demais
gates do projeto. A regra (AGENTS.md): **toda string de interface nasce no ARB**
(`packages/core_l10n/lib/l10n/app_{en,pt,es}.arb`); o `check_arb.py` cuida da
paridade, este cuida de o texto chegar lá.

Fonte: o dono pediu que "a tela nova já nasceu certa" (E-005 F1.2) virasse
**padrão a ser seguido** (2026-12-01).

  uso: tools/verificar_l10n.py --range <base..novo>   # linhas ADICIONADAS do diff
       tools/verificar_l10n.py --arquivo <path>...     # um ou mais arquivos
       tools/verificar_l10n.py --tudo                  # relatório da dívida (exit 0)
       tools/verificar_l10n.py --autoteste             # prova os padrões nos dois sentidos

Sai 0 quando não há achado (ou em `--tudo`), 1 quando há, 2 quando não mede.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
# Só o app tem interface; a ponte gerada e a prévia (artefato descartável, dívida
# da F7) ficam de fora — a prévia é removida tela a tela, não l10nizada.
ALVO = "apps/kentron_app/lib"
ISENTOS = ("apps/kentron_app/lib/src/rust/", "apps/kentron_app/lib/src/preview/")

# Padrões de string de interface: o widget de texto cru e os parâmetros que o
# Material usa para rótulo/dica. `label:` puro fica de fora (amplo demais: casa
# também XTypeGroup etc.); `title:` idem — o `Text(...)` já pega o caso comum.
PADROES = [
    re.compile(r"""\bText\(\s*(?P<q>['"])(?P<lit>.*?)(?P=q)"""),
    re.compile(
        r"""\b(hintText|labelText|tooltip|semanticLabel|helperText|errorText|prefixText|suffixText)\s*"""
        r"""[:=]\s*(?P<q>['"])(?P<lit>.*?)(?P=q)"""
    ),
]

# `\$\{[^}]*\}?` cobre a interpolação truncada quando o literal tem aspas
# aninhadas (`'${a}: ${b ?? ''}'` — o `.*?` para na primeira aspa interna).
INTERPOLACAO = re.compile(r"\$\{[^}]*\}?|\$[A-Za-z_]\w*")
# `À-ÖØ-öø-ÿ` exclui de propósito `×` (U+00D7) e `÷` (U+00F7), que **não** são
# letras — o `À-ÿ` cru os incluía (falso positivo medido em 2026-12-01 no `0.8×`).
LETRA = re.compile(r"[A-Za-zÀ-ÖØ-öø-ÿ]")
# O nome da marca é a ÚNICA string de interface permitida no código (AGENTS/pubspec).
MARCAS = {"kentron", "kentron music hub"}


def _tem_texto(literal: str) -> bool:
    """Sobra texto (não só interpolação `$x`/`${...}`)? Então há string hardcoded."""
    if literal.strip().lower() in MARCAS:
        return False
    sem_interp = INTERPOLACAO.sub("", literal).strip()
    # Um único caractere não é texto traduzível (os marcadores `A`/`B` do loop, `×`).
    if len(sem_interp) <= 1:
        return False
    return bool(LETRA.search(sem_interp))


def _achados_em_texto(caminho: str, conteudo: str) -> list[tuple[int, str]]:
    achados: list[tuple[int, str]] = []
    for n, linha in enumerate(conteudo.splitlines(), 1):
        for padrao in PADROES:
            for m in padrao.finditer(linha):
                lit = m.group("lit")
                if _tem_texto(lit):
                    achados.append((n, lit.strip()[:80]))
    return achados


def _isentos(caminho: str) -> bool:
    return any(caminho.startswith(prefixo) for prefixo in ISENTOS)


def _arquivos_dart() -> list[str]:
    base = RAIZ / ALVO
    return [
        str(p.relative_to(RAIZ))
        for p in sorted(base.rglob("*.dart"))
        if not _isentos(str(p.relative_to(RAIZ)))
    ]


def _linhas_adicionadas(range_spec: str):
    """(arquivo, linha, texto) das linhas ADICIONADAS no diff, dentro do ALVO."""
    proc = subprocess.run(
        ["git", "diff", "--unified=0", "--diff-filter=ACMR", range_spec, "--", ALVO],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"git diff falhou: {proc.stderr.strip()}")
    arquivo: str | None = None
    linha = 0
    for raw in proc.stdout.splitlines():
        if raw.startswith("+++ b/"):
            arquivo = raw[6:]
        elif raw.startswith("@@"):
            m = re.search(r"\+(\d+)", raw)
            linha = int(m.group(1)) if m else 0
        elif raw.startswith("+") and not raw.startswith("+++"):
            if arquivo and not _isentos(arquivo):
                yield arquivo, linha, raw[1:]
            linha += 1


def autoteste() -> int:
    """Prova os padrões nos DOIS sentidos — o gate que não reprova o positivo é inútil."""
    positivos = [
        ("Widget", "  Text('Importar áudio'),"),
        ("Widget", '  hintText: "Digite o tom",'),
        ("Widget", "  Text('Tom $x'),"),  # tem texto além da interpolação
    ]
    negativos = [
        ("Widget", "  Text(titulo),"),
        ("Widget", "  Text('$x'),"),  # só interpolação
        ("Widget", "  const chave = 'homeWelcome';"),
        ("Widget", "  Text('${a}${b}'),"),
        ("Widget", "  Text('0.8×'),"),  # `×` não é letra
        ("Widget", "  Text('A'),"),  # um caractere não é texto traduzível
    ]
    falhas = 0
    for nome, linha in positivos:
        if not _achados_em_texto(nome, linha):
            print(f"❌ autoteste: deveria reprovar {linha!r}", file=sys.stderr)
            falhas += 1
    for nome, linha in negativos:
        if _achados_em_texto(nome, linha):
            print(f"❌ autoteste: falso positivo em {linha!r}", file=sys.stderr)
            falhas += 1
    if falhas == 0:
        print("✅ autoteste: os padrões reprovam o literal e ignoram o dinâmico")
    return 1 if falhas else 0


def _imprimir(achados: list[tuple[str, int, str]]) -> None:
    for arquivo, linha, lit in achados:
        print(f"  {arquivo}:{linha} — {lit!r}")


def main() -> int:
    ap = argparse.ArgumentParser(description="Gate de l10n (skill/padrão de 2026-12-01).")
    modo = ap.add_mutually_exclusive_group(required=True)
    modo.add_argument("--range", help="faixa de commits (base..novo); checa linhas ADICIONADAS")
    modo.add_argument("--arquivo", nargs="+", help="arquivo(s) a checar por inteiro")
    modo.add_argument("--tudo", action="store_true", help="relatório da dívida (não bloqueia)")
    modo.add_argument("--autoteste", action="store_true", help="prova os padrões")
    args = ap.parse_args()

    if args.autoteste:
        return autoteste()

    achados: list[tuple[str, int, str]] = []
    if args.range:
        for arquivo, linha, texto in _linhas_adicionadas(args.range):
            for _, lit in _achados_em_texto(arquivo, texto):
                achados.append((arquivo, linha, lit))
    elif args.arquivo:
        for caminho in args.arquivo:
            p = RAIZ / caminho
            if p.is_file():
                for linha, lit in _achados_em_texto(caminho, p.read_text(encoding="utf-8")):
                    achados.append((caminho, linha, lit))
    else:  # --tudo: relatório da dívida, sem bloquear
        for caminho in _arquivos_dart():
            for linha, lit in _achados_em_texto(
                caminho, (RAIZ / caminho).read_text(encoding="utf-8", errors="replace")
            ):
                achados.append((caminho, linha, lit))
        if achados:
            print(f"📋 dívida de l10n: {len(achados)} string(s) de interface fora do ARB (quita na F7):")
            _imprimir(achados[:40])
            if len(achados) > 40:
                print(f"  … e mais {len(achados) - 40}")
        else:
            print("✅ nenhuma string de interface fora do ARB.")
        return 0

    if not achados:
        print("✅ l10n: nenhuma string de interface hardcoded no que foi checado.")
        return 0

    print("❌ l10n: string de interface hardcoded — nasce no ARB (app_{en,pt,es}.arb):")
    _imprimir(achados)
    print("\nSe a exceção for consciente: HARNESS_SKIP=l10n git push")
    return 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as erro:  # noqa: BLE001 — falha alta, nunca silenciosa
        print(f"verificar_l10n: não consegui medir: {erro}", file=sys.stderr)
        sys.exit(2)
