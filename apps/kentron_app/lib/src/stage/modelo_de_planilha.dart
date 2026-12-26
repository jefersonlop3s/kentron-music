/// O modelo de planilha que o app oferece a quem vai digitar o repertório
/// (E-016 F4.5, PLA-1): um `.xlsx` só com os cabeçalhos que o importador entende.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/stage/importar_export.dart';
import 'package:kentron_app/src/stage/resultado_da_importacao.dart';

/// Os cabeçalhos do modelo, no idioma da pessoa. O que vai entre parênteses diz
/// como escrever, e o leitor não conta com isso.
List<String> cabecalhosDoModelo(CoreL10n l10n) => <String>[
  l10n.planilhaCampoMusica,
  l10n.planilhaCampoArtista,
  '${l10n.planilhaCampoTom} (G, Am, Bb)',
  '${l10n.planilhaCampoAndamento} (BPM)',
  '${l10n.planilhaCampoDuracao} (4:28)',
  l10n.planilhaCampoAlbum,
  l10n.planilhaCampoNotas,
  '${l10n.planilhaCampoLinks} (YouTube, Deezer, Spotify)',
];

/// Entrega o modelo: no computador escolhe-se onde salvar; no celular abre a
/// folha de compartilhar. `null` quando a pessoa desiste.
Future<String?> salvarModeloDePlanilha(CoreL10n l10n) => entregarArquivo(
  '${l10n.planilhaModeloArquivo}.xlsx',
  modeloDePlanilha(cabecalhosDoModelo(l10n)),
  mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  tipo: tipoDePlanilhaXlsx,
);

/// Um `.xlsx` de uma aba com os [cabecalhos] na primeira linha.
Uint8List modeloDePlanilha(List<String> cabecalhos) {
  const cabeca = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
  const principal =
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const relacoes =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const pacote = 'http://schemas.openxmlformats.org/package/2006';
  const tipo = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final celulas = <String>[
    for (final (i, texto) in cabecalhos.indexed)
      '<c r="${String.fromCharCode(65 + i)}1" t="inlineStr"><is><t>'
          '${const HtmlEscape(HtmlEscapeMode.element).convert(texto)}'
          '</t></is></c>',
  ];
  return _zip(<String, String>{
    '[Content_Types].xml':
        '$cabeca<Types xmlns="$pacote/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="$tipo.sheet.main+xml"/>'
        '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="$tipo.worksheet+xml"/>'
        '</Types>',
    '_rels/.rels':
        '$cabeca<Relationships xmlns="$pacote/relationships">'
        '<Relationship Id="rId1" Type="$relacoes/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
    'xl/workbook.xml':
        '$cabeca<workbook xmlns="$principal" xmlns:r="$relacoes">'
        '<sheets><sheet name="Kentron" sheetId="1" r:id="rId1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '$cabeca<Relationships xmlns="$pacote/relationships">'
        '<Relationship Id="rId1" Type="$relacoes/worksheet" Target="worksheets/sheet1.xml"/>'
        '</Relationships>',
    'xl/worksheets/sheet1.xml':
        '$cabeca<worksheet xmlns="$principal">'
        '<cols><col min="1" max="${cabecalhos.length}" width="24" customWidth="1"/></cols>'
        '<sheetData><row r="1">${celulas.join()}</row></sheetData></worksheet>',
  });
}

/// Um ZIP sem compressão: o modelo tem 2 KB, e assim não entra pacote novo.
Uint8List _zip(Map<String, String> partes) {
  final saida = BytesBuilder();
  final diretorio = BytesBuilder();
  Uint8List campos(List<(int, int)> valores) {
    final b = BytesBuilder();
    for (final (valor, bytes) in valores) {
      for (var i = 0; i < bytes; i++) {
        b.addByte((valor >> (8 * i)) & 0xff);
      }
    }
    return b.toBytes();
  }

  for (final MapEntry(key: nome, value: texto) in partes.entries) {
    final dados = utf8.encode(texto);
    final nomeBytes = utf8.encode(nome);
    // Versão, opções (UTF-8), método 0, hora, data (2026-01-01), CRC, tamanhos.
    final comuns = <(int, int)>[
      (20, 2), (0x0800, 2), (0, 2), (0, 2), (0x5c21, 2), //
      (crc32(dados), 4), (dados.length, 4), (dados.length, 4),
      (nomeBytes.length, 2), (0, 2),
    ];
    diretorio
      ..add(campos(<(int, int)>[(0x02014b50, 4), (20, 2), ...comuns]))
      ..add(campos(<(int, int)>[(0, 2), (0, 2), (0, 2), (0, 4)]))
      ..add(campos(<(int, int)>[(saida.length, 4)]))
      ..add(nomeBytes);
    saida
      ..add(campos(<(int, int)>[(0x04034b50, 4), ...comuns]))
      ..add(nomeBytes)
      ..add(dados);
  }
  final inicio = saida.length;
  final tamanho = diretorio.length;
  saida
    ..add(diretorio.toBytes())
    ..add(
      campos(<(int, int)>[
        (0x06054b50, 4), (0, 2), (0, 2), //
        (partes.length, 2), (partes.length, 2),
        (tamanho, 4), (inicio, 4), (0, 2),
      ]),
    );
  return saida.toBytes();
}

/// O CRC-32 do ZIP. O Excel recusa o arquivo quando ele não confere.
int crc32(List<int> dados) {
  var crc = 0xffffffff;
  for (final byte in dados) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) == 0 ? crc >> 1 : (crc >> 1) ^ 0xedb88320;
    }
  }
  return crc ^ 0xffffffff;
}
