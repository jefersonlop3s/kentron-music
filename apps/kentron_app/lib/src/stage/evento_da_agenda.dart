import 'dart:convert';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';

/// Os campos da F1.1 (E-006) de uma execução, só quando declarados: evento
/// antigo sem eles continua com o mesmo texto canônico (o histórico compara
/// texto), e o campo ausente é "não declarado", nunca um valor inventado.
Map<String, Object?> _extrasDaExecucao({
  int? capo,
  int? bpm,
  String? compasso,
  bool? medley,
  String? notaTransicao,
}) => <String, Object?>{
  if (capo != null) 'capo': capo,
  if (bpm != null) 'bpm': bpm,
  if (compasso != null && compasso.trim().isNotEmpty)
    'compasso': compasso.trim(),
  if (medley == true) 'medley': true,
  if (notaTransicao != null && notaTransicao.trim().isNotEmpty)
    'nota_transicao': notaTransicao.trim(),
};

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
        ..._extrasDaExecucao(
          capo: e.capo,
          bpm: e.bpm,
          compasso: e.compasso,
          medley: e.medley,
          notaTransicao: e.notaTransicao,
        ),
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
        final capo = bruta['capo'];
        final bpm = bruta['bpm'];
        final compasso = bruta['compasso'];
        final medley = bruta['medley'];
        final notaTransicao = bruta['nota_transicao'];
        final atribuicoes = _atribuicoes(bruta['atribuicoes']);
        if (songId is! String ||
            (versao != null && versao is! String) ||
            (tom != null && tom is! String) ||
            (capo != null && (capo is! int || capo < 0 || capo > 12)) ||
            (bpm != null && (bpm is! int || bpm < 20 || bpm > 400)) ||
            (compasso != null && compasso is! String) ||
            (medley != null && medley is! bool) ||
            (notaTransicao != null && notaTransicao is! String) ||
            atribuicoes == null) {
          return null;
        }
        entradas.add(
          EntradaAgenda(
            songId: songId,
            versao: versao as String?,
            tom: tom as String?,
            capo: capo as int?,
            bpm: bpm as int?,
            compasso: compasso as String?,
            medley: medley as bool?,
            notaTransicao: notaTransicao as String?,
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
          ..._extrasDaExecucao(
            capo: e.capo,
            bpm: e.bpm,
            compasso: e.compasso,
            medley: e.medley,
            notaTransicao: e.notaTransicao,
          ),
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

/// As linhas do evento para a comparação visual (ADR-0043), uma por item e na
/// língua da tela. [data] escreve a data por extenso; [nomes] dá o nome da música
/// pelo id — sem nome conhecido, fica o id.
List<String> linhasLegiveisDoEvento(
  CoreL10n l10n,
  String texto, {
  String Function(String iso)? data,
  Map<String, String> nomes = const <String, String>{},
}) {
  final evento = EventoRecebido.ler(texto);
  if (evento == null) return texto.split('\n');
  bool tem(String? valor) => (valor ?? '').isNotEmpty;
  return <String>[
    '${l10n.agendaParticipantName}: ${evento.nome}',
    if (tem(evento.data))
      '${l10n.agendaEventDate}: ${data?.call(evento.data!) ?? evento.data}',
    if (tem(evento.tipo)) '${l10n.agendaEventType}: ${evento.tipo}',
    for (final EntradaAgenda e in evento.execucoes)
      <String>[
        '${l10n.ordemMusica}: ${nomes[e.songId] ?? e.songId}',
        if (tem(e.tom)) l10n.eventoLinhaTom(e.tom!),
        if (e.capo case final capo?) l10n.eventoCapo(capo),
        if (e.bpm != null) '${e.bpm} BPM',
        if (tem(e.compasso)) e.compasso!,
        if (e.medley ?? false) l10n.agendaExecutionMedley.toLowerCase(),
        if (tem(e.notaTransicao)) l10n.eventoLinhaTransicao(e.notaTransicao!),
        if (tem(e.versao)) e.versao!,
        for (final AtribuicaoAgenda a in e.atribuicoes)
          if (a.nomes.isNotEmpty) '${a.papel}: ${a.nomes.join(', ')}',
      ].join(' · '),
    for (final ParticipanteAgenda p in evento.participantes)
      l10n.eventoLinhaParticipante(
        p.papeis.isEmpty ? p.nome : '${p.nome} (${p.papeis.join(', ')})',
      ),
  ];
}
