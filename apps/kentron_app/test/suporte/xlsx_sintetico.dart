//! Gera um `.xlsx` mínimo em memória para os testes (sem o repertório real).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Cria um ZIP (método deflate ou armazenado) com as entradas dadas.
List<int> ziparEntradas(
  List<({String nome, List<int> dados})> entradas, {
  bool comprimir = true,
}) {
  final saida = BytesBuilder();
  final centrais = <List<int>>[];
  var offset = 0;

  void u16(BytesBuilder b, int v) {
    b.add(<int>[v & 0xff, (v >> 8) & 0xff]);
  }

  void u32(BytesBuilder b, int v) {
    b.add(<int>[v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]);
  }

  for (final entrada in entradas) {
    final nome = utf8.encode(entrada.nome);
    final dados = comprimir
        ? ZLibEncoder(raw: true).convert(entrada.dados)
        : entrada.dados;
    final metodo = comprimir ? 8 : 0;
    final local = BytesBuilder()..add(<int>[0x50, 0x4b, 0x03, 0x04]);
    u16(local, 20);
    u16(local, 0);
    u16(local, metodo);
    u16(local, 0);
    u16(local, 0);
    u32(local, 0);
    u32(local, dados.length);
    u32(local, entrada.dados.length);
    u16(local, nome.length);
    u16(local, 0);
    local.add(nome);
    local.add(dados);
    final bytesLocais = local.toBytes();
    saida.add(bytesLocais);

    final central = BytesBuilder()..add(<int>[0x50, 0x4b, 0x01, 0x02]);
    u16(central, 20);
    u16(central, 20);
    u16(central, 0);
    u16(central, metodo);
    u16(central, 0);
    u16(central, 0);
    u32(central, 0);
    u32(central, dados.length);
    u32(central, entrada.dados.length);
    u16(central, nome.length);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u32(central, 0);
    u32(central, offset);
    central.add(nome);
    centrais.add(central.toBytes());
    offset += bytesLocais.length;
  }

  final inicioCentral = offset;
  var tamanhoCentral = 0;
  for (final c in centrais) {
    saida.add(c);
    tamanhoCentral += c.length;
  }

  final eocd = BytesBuilder()..add(<int>[0x50, 0x4b, 0x05, 0x06]);
  u16(eocd, 0);
  u16(eocd, 0);
  u16(eocd, entradas.length);
  u16(eocd, entradas.length);
  u32(eocd, tamanhoCentral);
  u32(eocd, inicioCentral);
  u16(eocd, 0);
  saida.add(eocd.toBytes());
  return saida.toBytes();
}

String _escaparXml(String texto) => texto
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _coluna(int indice) {
  var n = indice + 1;
  final letras = <String>[];
  while (n > 0) {
    final resto = (n - 1) % 26;
    letras.add(String.fromCharCode(65 + resto));
    n = (n - 1) ~/ 26;
  }
  return letras.reversed.join();
}

/// Um `.xlsx` mínimo: uma aba `Songs`, cabeçalho na linha 1, valores nas
/// linhas seguintes (strings em `sharedStrings` ou inline; números em `<v>`).
List<int> xlsxSintetico({
  required List<String> cabecalhos,
  required List<List<String>> linhas,
  bool sharedStrings = true,
  bool comprimir = true,
}) {
  final todas = <List<String>>[cabecalhos, ...linhas];
  final compartilhadas = <String, int>{};
  final lista = <String>[];
  int? indiceDe(String texto) {
    final existente = compartilhadas[texto];
    if (existente != null) return existente;
    final idx = lista.length;
    compartilhadas[texto] = idx;
    lista.add(texto);
    return idx;
  }

  final sheet = StringBuffer()
    ..write(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetData>',
    );
  for (var r = 0; r < todas.length; r++) {
    final linha = todas[r];
    sheet.write('<row r="${r + 1}">');
    for (var c = 0; c < linha.length; c++) {
      final ref = '${_coluna(c)}${r + 1}';
      final valor = linha[c];
      if (sharedStrings) {
        final idx = indiceDe(valor);
        sheet.write('<c r="$ref" t="s"><v>$idx</v></c>');
      } else if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(valor)) {
        sheet.write('<c r="$ref"><v>$valor</v></c>');
      } else {
        sheet.write(
          '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">'
          '${_escaparXml(valor)}</t></is></c>',
        );
      }
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData></worksheet>');

  final entradas = <({String nome, List<int> dados})>[
    (
      nome: 'xl/workbook.xml',
      dados: utf8.encode(
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="Songs" sheetId="1" r:id="rId1"/></sheets>'
        '</workbook>',
      ),
    ),
    (
      nome: 'xl/_rels/workbook.xml.rels',
      dados: utf8.encode(
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
        'Target="worksheets/sheet1.xml"/>'
        '</Relationships>',
      ),
    ),
    (nome: 'xl/worksheets/sheet1.xml', dados: utf8.encode(sheet.toString())),
  ];
  if (sharedStrings) {
    final ss = StringBuffer()
      ..write(
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'count="${lista.length}" uniqueCount="${lista.length}">',
      );
    for (final texto in lista) {
      ss.write('<si><t xml:space="preserve">${_escaparXml(texto)}</t></si>');
    }
    ss.write('</sst>');
    entradas.add((
      nome: 'xl/sharedStrings.xml',
      dados: utf8.encode(ss.toString()),
    ));
  }
  return ziparEntradas(entradas, comprimir: comprimir);
}
