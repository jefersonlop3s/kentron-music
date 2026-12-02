#!/usr/bin/env python3
"""csv_para_xlsx.py — converte os gabaritos em CSV para o XLSX do `pipeline.py avaliar`.

O avaliador espera, em cada aba:

- cabeçalho na **linha 4** com colunas `Batida*`, `Corrigido*` e `Confian*`;
- dados a partir da **linha 5**, com o número do compasso na primeira coluna;
- uma aba chamada `Resumo` (ignorada pelo avaliador).

O CSV do `planilha.py` já tem essas colunas; aqui só se troca o formato e se
acrescenta a aba `Resumo` com o que foi avaliado.

Uso:

    python tools/bench/csv_para_xlsx.py ~/Documents/kentron-gabaritos/*.csv
    # gera ~/Documents/kentron-gabaritos/gabaritos.xlsx
"""
import argparse
import csv
import glob
import os
import sys

CABECALHO_ESPERADO = ('Compasso',)


def ler_csv(caminho: str) -> list[list[str]]:
    with open(caminho, encoding='utf-8-sig', newline='') as fh:
        return [linha for linha in csv.reader(fh, delimiter=';') if linha]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('csvs', nargs='+', help='um ou mais CSVs de gabarito')
    ap.add_argument('--out', default=None,
                    help='xlsx de saída (default: gabaritos.xlsx na pasta do primeiro CSV)')
    args = ap.parse_args()
    try:
        from openpyxl import Workbook
    except ImportError:
        print('✗ falta openpyxl: ./venv/bin/pip install openpyxl', file=sys.stderr)
        return 2

    arquivos = []
    for padrao in args.csvs:
        arquivos.extend(sorted(glob.glob(padrao)) or [padrao])
    arquivos = [a for a in arquivos if a.lower().endswith('.csv') and os.path.isfile(a)]
    if not arquivos:
        print('✗ nenhum CSV encontrado', file=sys.stderr)
        return 2

    wb = Workbook()
    resumo = wb.active
    resumo.title = 'Resumo'
    resumo.append(['Gabaritos de acordes — anotação humana'])
    resumo.append(['Preencha as colunas Corrigido no CSV; esta planilha é só a ponte para o avaliador.'])
    resumo.append([])
    resumo.append(['Música', 'Compassos', 'Batidas', 'Arquivo'])

    for caminho in arquivos:
        linhas = ler_csv(caminho)
        if not linhas:
            print(f'! vazio: {caminho}', file=sys.stderr)
            continue
        cabecalho = linhas[0]
        if cabecalho[0] != 'Compasso':
            print(f'! cabeçalho inesperado em {caminho}: {cabecalho[:3]}', file=sys.stderr)
            continue
        titulo = os.path.splitext(os.path.basename(caminho))[0][:28] or 'musica'
        ws = wb.create_sheet(titulo)
        # Metadados nas linhas 1-3 (o avaliador ignora; o humano lê).
        ws.append([f'Gabarito: {titulo}'])
        ws.append([f'Fonte: {os.path.basename(caminho)} · colunas Corrigido em branco = extração correta'])
        ws.append([])
        ws.append(cabecalho)
        batidas = 0
        for linha in linhas[1:]:
            ws.append(linha)
            batidas += 1
        resumo.append([titulo, len(linhas) - 1, batidas, os.path.basename(caminho)])

    destino = args.out or os.path.join(os.path.dirname(arquivos[0]), 'gabaritos.xlsx')
    wb.save(destino)
    print(f'{destino}  ({len(wb.sheetnames) - 1} música(s))')
    print('agora: python tools/bench/pipeline.py avaliar ' + destino)
    return 0


if __name__ == '__main__':
    sys.exit(main())
