#!/usr/bin/env python3
"""planilha.py — gera o **CSV de gabarito** de uma música a partir do motor.

O dono lê e edita CSV; o `pipeline.py avaliar` lê XLSX — o `csv_para_xlsx.py`
faz a ponte no fim.

Fluxo:

    python tools/bench/planilha.py --audio "musica.mp3" \
        --out ~/Documents/kentron-gabaritos
    # edite as colunas Corrigido1..N (só as que estiverem erradas)
    python tools/bench/csv_para_xlsx.py ~/Documents/kentron-gabaritos/*.csv

A grade vem do **compasso medido pelo motor** (`inicio_s`, `periodo_s`,
`compasso_s`), não do BPM: o motor já avisa quando BPM e grade divergem em
oitava (143,9 × 71,9 = 2,00 no *Agnus Dei*), e a barra é a que manda.
"""
import argparse
import csv
import json
import os
import re
import subprocess
import sys
import unicodedata

NOTES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']
FLAT = {'Db': 'C#', 'Eb': 'D#', 'Gb': 'F#', 'Ab': 'G#', 'Bb': 'A#', 'Cb': 'B', 'Fb': 'E'}


def slug(texto: str) -> str:
    """Nome de arquivo estável e legível (sem acento, sem barra)."""
    base = unicodedata.normalize('NFKD', texto)
    base = ''.join(c for c in base if not unicodedata.combining(c))
    base = re.sub(r'[^A-Za-z0-9]+', '-', base).strip('-').lower()
    return base[:80] or 'musica'


def tom_do_arquivo(caminho: str) -> str:
    """O título de exibição: o nome do arquivo sem o sufixo de bitrate."""
    nome = os.path.basename(caminho)
    nome = re.sub(r'\.[^.]+$', '', nome)
    nome = re.sub(r'-\s*\(\s*\d*\s*k(?:bps)?\s*\)\s*$', '', nome, flags=re.I)
    return nome.strip()


def acorde_em(acordes: list[dict], t: float) -> dict | None:
    """O acorde **que está soando** em `t` (o último trecho que o contém)."""
    achado = None
    for trecho in acordes:
        if trecho['inicio_s'] <= t + 0.001 and trecho['fim_s'] > t:
            achado = trecho
    return achado


def compasso_por_nome(nome: str) -> tuple[int, int] | None:
    mt = re.match(r'^\s*(\d+)\s*/\s*(\d+)\s*$', nome or '')
    if not mt:
        return None
    num, den = int(mt.group(1)), int(mt.group(2))
    return (num, den) if num > 0 and den > 0 else None


def gerar(
    json_path: str,
    saida: str,
    compasso_forcado: str | None,
    titulo: str,
    bpm_forcado: float | None = None,
    inicio_forcado: float | None = None,
) -> str:
    dados = json.load(open(json_path, encoding='utf-8'))
    if 'report' in dados and isinstance(dados['report'], dict):
        dados = dados['report']
    audio = dados.get('audio', {})
    compasso = dados.get('compasso', {})
    acordes = dados.get('chords') or []
    duracao = float(audio.get('duracao_s') or 0.0)
    if duracao <= 0 or not acordes:
        raise SystemExit('JSON sem duração ou sem acordes')

    batidas = int(compasso.get('batidas_por_compasso') or 0)
    # O começo do compasso 1: o medido, ou o que o músico indica (o primeiro
    # compasso pode começar em 0 s, com palmas e guitarra, e o motor não ver).
    inicio = float(compasso.get('inicio_s') or 0.0)
    if inicio_forcado is not None:
        inicio = float(inicio_forcado)
    periodo = float(compasso.get('periodo_s') or 0.0)
    barra = float(compasso.get('compasso_s') or 0.0)
    metro_nome = (compasso.get('leitura') or {}).get('nome') or ''

    # O **usuário** pode indicar o andamento: a batida passa a ser `60/bpm`.
    if bpm_forcado and bpm_forcado > 0:
        periodo = 60.0 / bpm_forcado
        barra = periodo * batidas if batidas > 0 else 0.0
    # O **usuário** pode indicar o compasso: a barra dele é `batidas × batida`.
    # A batida continua a medida (é o pulso do áudio); só a contagem muda.
    if compasso_forcado:
        forcado = compasso_por_nome(compasso_forcado)
        if not forcado:
            raise SystemExit(f'compasso inválido: {compasso_forcado}')
        batidas = forcado[0]
        if periodo > 0:
            barra = periodo * batidas
        metro_nome = compasso_forcado
    if batidas <= 0 or periodo <= 0 or barra <= 0:
        raise SystemExit(
            'o motor não tem grade utilizável — indique o compasso '
            '(--compasso 3/4, 4/4 ou 6/8) ou use uma gravação com pulso firme'
        )

    linhas = []
    n = 0
    while True:
        inicio_barra = inicio + n * barra
        if inicio_barra >= duracao:
            break
        n += 1
        batidas_do_compasso = []
        confiancas = []
        for k in range(batidas):
            t = inicio_barra + k * periodo
            trecho = acorde_em(acordes, t)
            batidas_do_compasso.append(trecho['acorde'] if trecho else '')
            if trecho:
                confiancas.append(float(trecho.get('confianca') or 0.0))
        linhas.append((n, inicio_barra, batidas_do_compasso, confiancas))

    os.makedirs(saida, exist_ok=True)
    destino = os.path.join(saida, slug(titulo) + '.csv')
    with open(destino, 'w', newline='', encoding='utf-8') as fh:
        w = csv.writer(fh, delimiter=';')
        cabecalho = ['Compasso', 'Início (s)']
        cabecalho += [f'Batida{k + 1}' for k in range(batidas)]
        cabecalho += [f'Corrigido{k + 1}' for k in range(batidas)]
        cabecalho += ['Confiança', 'Motivos']
        w.writerow(cabecalho)
        for numero, inicio_barra, chords, confs in linhas:
            motivo = 'R02' if confs and min(confs) < 0.15 else ''
            w.writerow(
                [numero, f'{inicio_barra:.1f}']
                + chords
                + [''] * batidas
                + [f'{min(confs):.2f}' if confs else '', motivo]
            )
    print(f'{destino}  ({len(linhas)} compassos de {batidas} tempos, '
          f'{metro_nome or "sem nome"}, BPM {float((dados.get("tempo") or {}).get("bpm") or 0):.1f})')
    return destino


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    origem = ap.add_mutually_exclusive_group(required=True)
    origem.add_argument('--json', help='JSON já gerado por `mir <audio> --json`')
    origem.add_argument('--audio', help='caminho do áudio: o script roda o `mir --json`')
    ap.add_argument('--mir', default=os.path.join('target', 'release', 'mir'),
                    help='binário do motor (default: target/release/mir)')
    ap.add_argument('--compasso', default=None,
                    help='indica o compasso do gabarito (3/4, 4/4, 6/8)')
    ap.add_argument('--bpm', type=float, default=None,
                    help='indica o andamento (a batida vira 60/BPM; útil quando o motor lê dobrado)')
    ap.add_argument('--inicio', type=float, default=None,
                    help='segundo em que começa o compasso 1 (default: o medido pelo motor)')
    ap.add_argument('--out', default=os.path.expanduser('~/Documents/kentron-gabaritos'),
                    help='pasta do gabarito (default: ~/Documents/kentron-gabaritos)')
    args = ap.parse_args()

    json_path = args.json
    titulo = tom_do_arquivo(args.audio) if args.audio else tom_do_arquivo(args.json)
    if args.audio:
        os.makedirs(os.path.join(args.out, '_json'), exist_ok=True)
        json_path = os.path.join(args.out, '_json', slug(titulo) + '.json')
        if not os.path.exists(args.mir):
            print(f'✗ motor não encontrado em {args.mir} — rode `cargo build --release -p mir_engine --bin mir`',
                  file=sys.stderr)
            return 2
        with open(json_path, 'w', encoding='utf-8') as fh:
            subprocess.run([args.mir, args.audio, '--json'], check=True, stdout=fh)
    gerar(json_path, args.out, args.compasso, titulo, args.bpm, args.inicio)
    return 0


if __name__ == '__main__':
    sys.exit(main())
