import 'dart:convert';

import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';

/// O que o aparelho faz com o que a banda mandou (ADR-0039 §5): **nunca
/// sobrescreve em silêncio**.
///
/// - obra que o aparelho não tem: entra na biblioteca, com o texto **como veio**
///   (a origem e o escopo da letra seguem nele);
/// - obra que o aparelho já tem, igual: nada acontece;
/// - obra que o aparelho já tem, diferente: **fica retida**, e a biblioteca não
///   muda; quem decide é o músico;
/// - evento: só entra com **todas** as obras dele já na biblioteca (o núcleo
///   recusa o evento que aponta para obra que não existe); sem elas, aguarda.
enum DestinoDoRecebido {
  /// Entrou na biblioteca (ou na agenda) agora.
  nova,

  /// O aparelho já tinha exatamente isto.
  igual,

  /// O aparelho tem **outra** versão: a recebida não foi aplicada.
  retida,

  /// Um evento cujas obras ainda não estão todas na biblioteca.
  aguardaObras,

  /// Não é uma cifra (ou um evento) que o aparelho aceite; nada foi gravado.
  recusada,
}

class Recebido {
  const Recebido({
    required this.envio,
    required this.destino,
    this.faltam = const <String>[],
    this.erro,
  });

  final EnvioDeCifra envio;
  final DestinoDoRecebido destino;

  /// Para [DestinoDoRecebido.aguardaObras]: os ids que o evento pede e o
  /// aparelho não tem.
  final List<String> faltam;

  /// Para [DestinoDoRecebido.recusada]: o motivo, em português técnico.
  final String? erro;
}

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

/// Grava o que a banda mandou na biblioteca e na agenda do aparelho. As funções
/// da ponte entram por parâmetro só para o teste poder trocá-las; o padrão é a
/// ponte de verdade.
class AplicadorDeCifras {
  AplicadorDeCifras({
    required this.diretorioBase,
    Future<List<SongSummary>> Function({required String baseDir})? listar,
    Future<String> Function({required String baseDir, required String id})?
    carregar,
    Future<void> Function({
      required String baseDir,
      required String id,
      required String chordpro,
    })?
    salvar,
    Future<List<EventoAgenda>> Function({required String baseDir})?
    listarEventos,
    Future<EventoAgenda> Function({
      required String baseDir,
      required String id,
      required String nome,
      String? data,
      String? tipo,
      required List<EntradaAgenda> execucoes,
      required List<ParticipanteAgenda> participantes,
    })?
    salvarEvento,
  }) : _listar = listar ?? listarBiblioteca,
       _carregar = carregar ?? carregarDaBiblioteca,
       _salvar = salvar ?? salvarNaBiblioteca,
       _listarEventos = listarEventos ?? listarAgenda,
       _salvarEvento = salvarEvento ?? salvarEventoAgenda;

  final String diretorioBase;
  final Future<List<SongSummary>> Function({required String baseDir}) _listar;
  final Future<String> Function({required String baseDir, required String id})
  _carregar;
  final Future<void> Function({
    required String baseDir,
    required String id,
    required String chordpro,
  })
  _salvar;
  final Future<List<EventoAgenda>> Function({required String baseDir})
  _listarEventos;
  final Future<EventoAgenda> Function({
    required String baseDir,
    required String id,
    required String nome,
    String? data,
    String? tipo,
    required List<EntradaAgenda> execucoes,
    required List<ParticipanteAgenda> participantes,
  })
  _salvarEvento;

  /// Aplica uma entrada que veio da banda. Nunca lança por causa do conteúdo:
  /// o que não serve volta como [DestinoDoRecebido.recusada].
  Future<Recebido> aplicar(EnvioDeCifra envio) async {
    // A âncora já conferiu, mas este aparelho não acredita nela: o id vira nome
    // de pasta aqui, e o texto vira arquivo.
    final recusa = validarEnvio(
      tipo: envio.tipo,
      id: envio.id,
      conteudo: envio.conteudo,
    );
    if (recusa != null) {
      return Recebido(
        envio: envio,
        destino: DestinoDoRecebido.recusada,
        erro: 'não aceito (${recusa.codigo})',
      );
    }
    try {
      return switch (envio.tipo) {
        TipoDeEnvio.obra => await _aplicarObra(envio),
        TipoDeEnvio.evento => await _aplicarEvento(envio),
      };
    } on Object catch (erro) {
      return Recebido(
        envio: envio,
        destino: DestinoDoRecebido.recusada,
        erro: '$erro',
      );
    }
  }

  Future<Set<String>> _idsDasObras() async {
    try {
      final obras = await _listar(baseDir: diretorioBase);
      return <String>{for (final SongSummary o in obras) o.id};
    } on Object {
      // Biblioteca sem índice ainda: nenhuma obra. Um índice corrompido
      // aparece no `salvar`, que não o recria em silêncio.
      return <String>{};
    }
  }

  Future<Recebido> _aplicarObra(EnvioDeCifra envio) async {
    final ids = await _idsDasObras();
    if (ids.contains(envio.id)) {
      final atual = await _carregar(baseDir: diretorioBase, id: envio.id);
      return Recebido(
        envio: envio,
        destino: atual == envio.conteudo
            ? DestinoDoRecebido.igual
            : DestinoDoRecebido.retida,
      );
    }
    await _salvar(
      baseDir: diretorioBase,
      id: envio.id,
      chordpro: envio.conteudo,
    );
    return Recebido(envio: envio, destino: DestinoDoRecebido.nova);
  }

  Future<Recebido> _aplicarEvento(EnvioDeCifra envio) async {
    final evento = EventoRecebido.ler(envio.conteudo);
    if (evento == null || evento.id != envio.id) {
      return Recebido(
        envio: envio,
        destino: DestinoDoRecebido.recusada,
        erro: 'o texto não é um evento desta entrada',
      );
    }
    for (final EntradaAgenda e in evento.execucoes) {
      if (!idDeCifraValido(e.songId)) {
        return Recebido(
          envio: envio,
          destino: DestinoDoRecebido.recusada,
          erro: 'o evento aponta para uma obra de id inválido',
        );
      }
    }
    final existentes = await _eventosDaAgenda();
    final jaTem = existentes.where((EventoAgenda e) => e.id == envio.id);
    if (jaTem.isNotEmpty) {
      final igual = eventoParaTexto(jaTem.first) == evento.paraTexto();
      return Recebido(
        envio: envio,
        destino: igual ? DestinoDoRecebido.igual : DestinoDoRecebido.retida,
      );
    }
    final ids = await _idsDasObras();
    final faltam = <String>[
      for (final EntradaAgenda e in evento.execucoes)
        if (!ids.contains(e.songId)) e.songId,
    ];
    if (faltam.isNotEmpty) {
      return Recebido(
        envio: envio,
        destino: DestinoDoRecebido.aguardaObras,
        faltam: faltam,
      );
    }
    await _salvarEvento(
      baseDir: diretorioBase,
      id: evento.id,
      nome: evento.nome,
      data: evento.data,
      tipo: evento.tipo,
      execucoes: evento.execucoes,
      participantes: evento.participantes,
    );
    return Recebido(envio: envio, destino: DestinoDoRecebido.nova);
  }

  Future<List<EventoAgenda>> _eventosDaAgenda() async {
    try {
      return await _listarEventos(baseDir: diretorioBase);
    } on Object {
      return const <EventoAgenda>[];
    }
  }
}
