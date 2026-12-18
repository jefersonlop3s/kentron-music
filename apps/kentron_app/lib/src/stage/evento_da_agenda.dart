import 'dart:convert';

import 'package:kentron_app/src/rust/bridge.dart';

/// O evento da agenda como texto que **viaja**: os mesmos campos que o núcleo
/// aceita para salvar, em ordem fixa, para dois aparelhos compararem o texto.
String eventoParaTexto(EventoAgenda evento) => jsonEncode(<String, Object?>{
  'id': evento.id,
  'nome': evento.nome,
  'data': evento.data,
  'tipo': evento.tipo,
  'execucoes': <Map<String, Object?>>[
    for (final ExecucaoAgenda e in evento.execucoes)
      <String, Object?>{
        'song_id': e.songId,
        'versao': e.versao,
        'tom': e.tom,
        'atribuicoes': <Map<String, Object?>>[
          for (final AtribuicaoAgenda a in e.atribuicoes)
            <String, Object?>{'papel': a.papel, 'nomes': a.nomes},
        ],
      },
  ],
  'participantes': <Map<String, Object?>>[
    for (final ParticipanteAgenda p in evento.participantes)
      <String, Object?>{'nome': p.nome, 'papeis': p.papeis},
  ],
});

/// O evento lido do texto que viajou, ou `null` se o texto não é um evento.
class EventoRecebido {
  const EventoRecebido({
    required this.id,
    required this.nome,
    required this.data,
    required this.tipo,
    required this.execucoes,
    required this.participantes,
  });

  final String id;
  final String nome;
  final String? data;
  final String? tipo;
  final List<EntradaAgenda> execucoes;
  final List<ParticipanteAgenda> participantes;

  static EventoRecebido? ler(String texto) {
    try {
      final json = jsonDecode(texto);
      if (json is! Map<String, dynamic>) return null;
      final id = json['id'];
      final nome = json['nome'];
      final data = json['data'];
      final tipo = json['tipo'];
      final execucoes = json['execucoes'];
      final participantes = json['participantes'];
      if (id is! String ||
          nome is! String ||
          nome.trim().isEmpty ||
          (data != null && data is! String) ||
          (tipo != null && tipo is! String) ||
          execucoes is! List<dynamic> ||
          participantes is! List<dynamic>) {
        return null;
      }
      final entradas = <EntradaAgenda>[];
      for (final Object? bruta in execucoes) {
        if (bruta is! Map<String, dynamic>) return null;
        final songId = bruta['song_id'];
        final versao = bruta['versao'];
        final tom = bruta['tom'];
        final atribuicoes = _atribuicoes(bruta['atribuicoes']);
        if (songId is! String ||
            (versao != null && versao is! String) ||
            (tom != null && tom is! String) ||
            atribuicoes == null) {
          return null;
        }
        entradas.add(
          EntradaAgenda(
            songId: songId,
            versao: versao as String?,
            tom: tom as String?,
            atribuicoes: atribuicoes,
          ),
        );
      }
      final gente = <ParticipanteAgenda>[];
      for (final Object? bruto in participantes) {
        if (bruto is! Map<String, dynamic>) return null;
        final pessoa = bruto['nome'];
        final papeis = _textos(bruto['papeis']);
        if (pessoa is! String || papeis == null) return null;
        gente.add(ParticipanteAgenda(nome: pessoa, papeis: papeis));
      }
      return EventoRecebido(
        id: id,
        nome: nome,
        data: data as String?,
        tipo: tipo as String?,
        execucoes: entradas,
        participantes: gente,
      );
    } on FormatException {
      return null;
    }
  }

  /// O mesmo texto que [eventoParaTexto] escreve, para comparar.
  String paraTexto() => jsonEncode(<String, Object?>{
    'id': id,
    'nome': nome,
    'data': data,
    'tipo': tipo,
    'execucoes': <Map<String, Object?>>[
      for (final EntradaAgenda e in execucoes)
        <String, Object?>{
          'song_id': e.songId,
          'versao': e.versao,
          'tom': e.tom,
          'atribuicoes': <Map<String, Object?>>[
            for (final AtribuicaoAgenda a in e.atribuicoes)
              <String, Object?>{'papel': a.papel, 'nomes': a.nomes},
          ],
        },
    ],
    'participantes': <Map<String, Object?>>[
      for (final ParticipanteAgenda p in participantes)
        <String, Object?>{'nome': p.nome, 'papeis': p.papeis},
    ],
  });
}

List<String>? _textos(Object? bruto) {
  if (bruto is! List<dynamic>) return null;
  final saida = <String>[];
  for (final Object? item in bruto) {
    if (item is! String) return null;
    saida.add(item);
  }
  return saida;
}

List<AtribuicaoAgenda>? _atribuicoes(Object? bruto) {
  if (bruto is! List<dynamic>) return null;
  final saida = <AtribuicaoAgenda>[];
  for (final Object? item in bruto) {
    if (item is! Map<String, dynamic>) return null;
    final papel = item['papel'];
    final nomes = _textos(item['nomes']);
    if (papel is! String || nomes == null) return null;
    saida.add(AtribuicaoAgenda(papel: papel, nomes: nomes));
  }
  return saida;
}

/// As linhas legíveis do evento para a comparação visual (ADR-0043): nome,
/// data, tipo, obras com tom/versão/escala e participantes, uma linha por item.
List<String> linhasLegiveisDoEvento(String texto) {
  final evento = EventoRecebido.ler(texto);
  if (evento == null) return texto.split('\n');
  return <String>[
    'nome: ${evento.nome}',
    if ((evento.data ?? '').isNotEmpty) 'data: ${evento.data}',
    if ((evento.tipo ?? '').isNotEmpty) 'tipo: ${evento.tipo}',
    for (final EntradaAgenda e in evento.execucoes)
      <String>[
        'obra: ${e.songId}',
        if ((e.tom ?? '').isNotEmpty) ' · tom ${e.tom}',
        if ((e.versao ?? '').isNotEmpty) ' · versão ${e.versao}',
        for (final AtribuicaoAgenda a in e.atribuicoes)
          if (a.nomes.isNotEmpty) ' · ${a.papel}: ${a.nomes.join(', ')}',
      ].join(),
    for (final ParticipanteAgenda p in evento.participantes)
      'participante: ${p.nome}${p.papeis.isEmpty ? '' : ' (${p.papeis.join(', ')})'}',
  ];
}
