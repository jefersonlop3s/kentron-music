//! Leitor hermético do `.xlsx`: fixture sintética em memória, sem o repertório real.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/export_xlsx.dart';

import 'suporte/xlsx_sintetico.dart';

void main() {
  test('lê sharedStrings, acentos e entidades XML', () {
    final bytes = xlsxSintetico(
      cabecalhos: const <String>['Song name', 'Artist', 'BPM', 'Key'],
      linhas: <List<String>>[
        <String>['Santo & Glória', 'Heloísa <Rosa>', '136', 'C'],
        <String>['Outra', 'Banda', '120', 'G'],
      ],
    );
    final planilha = lerPlanilhaXlsx(bytes);
    expect(planilha.cabecalhos, <String>['Song name', 'Artist', 'BPM', 'Key']);
    expect(planilha.linhas, hasLength(2));
    expect(planilha.linhas[0], <String>[
      'Santo & Glória',
      'Heloísa <Rosa>',
      '136',
      'C',
    ]);
    expect(planilha.linhas[1][1], 'Banda');
  });

  test('lê inlineStr e células numéricas sem sharedStrings', () {
    final bytes = xlsxSintetico(
      cabecalhos: const <String>['Song name', 'Artist', 'BPM'],
      linhas: <List<String>>[
        <String>['Santo', 'Banda', '136'],
      ],
      sharedStrings: false,
    );
    final planilha = lerPlanilhaXlsx(bytes);
    expect(planilha.linhas.single, <String>['Santo', 'Banda', '136']);
  });

  test('lê ZIP armazenado (sem deflate) e ignora linhas vazias', () {
    final bytes = xlsxSintetico(
      cabecalhos: const <String>['Song name', 'Artist'],
      linhas: <List<String>>[
        <String>['Santo', 'Banda'],
        <String>['', ''],
        <String>['Outra', ''],
      ],
      comprimir: false,
    );
    final planilha = lerPlanilhaXlsx(bytes);
    expect(planilha.linhas, <List<String>>[
      <String>['Santo', 'Banda'],
      <String>['Outra', ''],
    ]);
  });

  test('recusa arquivo que não é ZIP', () {
    expect(
      () => lerPlanilhaXlsx(utf8.encode('isto não é um xlsx')),
      throwsA(isA<PlanilhaInvalida>()),
    );
  });

  test('recusa ZIP sem aba de planilha', () {
    final bytes = ziparEntradas(<({String nome, List<int> dados})>[
      (nome: 'a.txt', dados: utf8.encode('x')),
    ]);
    expect(() => lerPlanilhaXlsx(bytes), throwsA(isA<PlanilhaInvalida>()));
  });

  test('respeita o caminho da aba declarado em workbook.xml.rels', () {
    const sheet =
        '<?xml version="1.0"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>Song name</t></is></c></row>'
        '<row r="2"><c r="A2" t="inlineStr"><is><t>Minha Música</t></is></c></row></sheetData></worksheet>';
    final bytes = ziparEntradas(<({String nome, List<int> dados})>[
      (
        nome: 'xl/workbook.xml',
        dados: utf8.encode(
          '<workbook xmlns:r="r"><sheets><sheet name="X" sheetId="1" r:id="rId7"/></sheets></workbook>',
        ),
      ),
      (
        nome: 'xl/_rels/workbook.xml.rels',
        dados: utf8.encode(
          '<Relationships><Relationship Id="rId7" Target="worksheets/minha.xml"/></Relationships>',
        ),
      ),
      (nome: 'xl/worksheets/minha.xml', dados: utf8.encode(sheet)),
    ]);
    final planilha = lerPlanilhaXlsx(bytes);
    expect(planilha.cabecalhos, <String>['Song name']);
    expect(planilha.linhas.single, <String>['Minha Música']);
  });

  test('o número da linha é o da planilha, contando as vazias', () {
    String linha(int n, String texto) =>
        '<row r="$n"><c r="A$n" t="inlineStr"><is><t>$texto</t></is></c></row>';
    final bytes = ziparEntradas(<({String nome, List<int> dados})>[
      (
        nome: 'xl/worksheets/sheet1.xml',
        dados: utf8.encode(
          '<worksheet><sheetData>'
          '${linha(2, 'Música')}<row r="3"/>${linha(4, 'Um')}'
      '<row r="5"><c r="A5"/></row>${linha(14, 'Dois')}'
          '</sheetData></worksheet>',
        ),
      ),
    ]);
    final planilha = lerPlanilhaXlsx(bytes);
    expect(planilha.linhas, <List<String>>[
      <String>['Um'],
      <String>['Dois'],
    ]);
    expect(planilha.numeros, <int>[4, 14]);
    expect(planilha.numeroDaLinha(1), 14);
  });
}
