import 'dart:convert';

import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';

/// O que o aparelho faz com o que a banda mandou (ADR-0039 §5): **nunca
/// sobrescreve em silêncio**.
///
/// - obra que o aparelho não tem: entra na biblioteca, com o texto **como veio**
///   (a origem e o escopo da letra seguem nele);
/// - obra que o aparelho já tem, igual (ou que já é uma revisão dela): nada acontece;
/// - obra que o aparelho já tem, diferente: **fica retida**. A cifra da banda
///   **entra no histórico da obra** (origem `banda`, autor = a chave do par), mas a
///   em uso não muda; quem decide qual fica em uso é o músico (ADR-0040, fatia 4);
/// - evento: só entra com **todas** as obras dele já na biblioteca (o núcleo
///   recusa o evento que aponta para obra que não existe); sem elas, aguarda.
enum DestinoDoRecebido {
  /// Entrou na biblioteca (ou na agenda) agora.
  nova,

  /// O aparelho já tinha exatamente isto.
  igual,

  /// O aparelho tem **outra** versão: a recebida está no histórico da obra, e **não
  /// é a em uso**.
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
    this.rev,
    this.classe,
  });

  final EnvioDeCifra envio;
  final DestinoDoRecebido destino;

  /// Das obras: a identidade da revisão que o núcleo calculou (não a que a banda
  /// declarou).
  final String? rev;

  /// Das obras: o que a cifra é para a obra do músico. [ClasseDaRecebida.atualizacao]
  /// parte da cifra que ele usa; [ClasseDaRecebida.outroCaminho] não parte.
  final ClasseDaRecebida? classe;

  /// Para [DestinoDoRecebido.aguardaObras]: os ids que o evento pede e o
  /// aparelho não tem.
  final List<String> faltam;

  /// Para [DestinoDoRecebido.recusada]: o motivo, em português técnico.
  final String? erro;
}

/// O que aconteceu quando o músico escolheu **usar a versão da banda** no lugar
/// da dele (ADR-0039 §5).
enum ResultadoDaTroca {
  /// A versão da banda está no lugar da dele. Na obra, a dele segue no histórico da
  /// cifra; no evento, ficou guardada numa cópia ([DecisaoAplicada.copia]).
  trocada,

  /// O aparelho já tinha exatamente a da banda: nada a trocar.
  jaIgual,

  /// Um evento cujas obras ainda não estão todas na biblioteca: nada mudou.
  faltamObras,

  /// Não deu: a versão do músico segue onde estava.
  falhou,
}

class DecisaoAplicada {
  const DecisaoAplicada(
    this.resultado, {
    this.copia,
    this.faltam = const <String>[],
  }) : erro = null;

  const DecisaoAplicada.falhou(String this.erro, {this.copia})
    : resultado = ResultadoDaTroca.falhou,
      faltam = const <String>[];

  final ResultadoDaTroca resultado;

  /// O id da cópia em que a versão do músico ficou guardada, quando houve uma.
  final String? copia;

  /// Para [ResultadoDaTroca.faltamObras]: os ids que o evento pede e o aparelho
  /// não tem.
  final List<String> faltam;

  /// Para [ResultadoDaTroca.falhou]: o motivo, em português técnico.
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
    Future<RecebidaDaBanda> Function({
      required String baseDir,
      required String id,
      required String chordpro,
      required String autor,
      String? hash,
      String? pai,
      required bool aceitarAtualizacao,
    })?
    receber,
    Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
      required String rev,
    })?
    usarRevisao,
    Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
      required String rev,
    })?
    manterRevisao,
    Future<bool> Function()? aceitarAtualizacao,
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
       _receber = receber ?? receberCifraDaBanda,
       _usarRevisao = usarRevisao ?? usarRevisaoDaCifra,
       _manterRevisao = manterRevisao ?? manterRevisaoDaCifra,
       _aceitarAtualizacao = aceitarAtualizacao ?? _nuncaAceitaSozinha,
       _listarEventos = listarEventos ?? listarAgenda,
       _salvarEvento = salvarEvento ?? salvarEventoAgenda;

  /// O padrão do ponto 5 da ADR-0040: a atualização que parte da cifra do músico
  /// **não entra em uso sozinha**, a não ser que ele ligue a opção.
  static Future<bool> _nuncaAceitaSozinha() async => false;

  final String diretorioBase;
  final Future<List<SongSummary>> Function({required String baseDir}) _listar;
  final Future<String> Function({required String baseDir, required String id})
  _carregar;
  final Future<RecebidaDaBanda> Function({
    required String baseDir,
    required String id,
    required String chordpro,
    required String autor,
    String? hash,
    String? pai,
    required bool aceitarAtualizacao,
  })
  _receber;
  final Future<HistoricoDaCifra> Function({
    required String baseDir,
    required String id,
    required String rev,
  })
  _usarRevisao;
  final Future<HistoricoDaCifra> Function({
    required String baseDir,
    required String id,
    required String rev,
  })
  _manterRevisao;

  /// Se o músico escolheu aceitar sozinha a atualização que parte da cifra dele.
  /// Lida **a cada recebimento**: ligar ou desligar a opção vale na hora, e uma
  /// leitura que falha é "desligada" (na dúvida, a banda pergunta).
  final Future<bool> Function() _aceitarAtualizacao;

  Future<bool> _aceitaSozinha() async {
    try {
      return await _aceitarAtualizacao();
    } on Object {
      return false;
    }
  }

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

  Future<List<SongSummary>> _obrasDaBiblioteca() async {
    try {
      return await _listar(baseDir: diretorioBase);
    } on Object {
      // Biblioteca sem índice ainda: nenhuma obra. Um índice corrompido
      // aparece no `salvar`, que não o recria em silêncio.
      return const <SongSummary>[];
    }
  }

  Future<Set<String>> _idsDasObras() async => <String>{
    for (final SongSummary o in await _obrasDaBiblioteca()) o.id,
  };

  /// Entrega a cifra ao núcleo, que a **põe no histórico** (origem `banda`, autor = a
  /// chave do par que a mandou) e diz o que ela é para a obra do músico. O que a banda
  /// declara de si (`hash`, `pai`) o núcleo confere: aqui só se repassa.
  Future<RecebidaDaBanda> _entregar(
    EnvioDeCifra envio, {
    required bool aceitarSozinha,
  }) => _receber(
    baseDir: diretorioBase,
    id: envio.id,
    chordpro: envio.conteudo,
    autor: envio.autor,
    hash: envio.hash,
    pai: envio.pai,
    aceitarAtualizacao: aceitarSozinha,
  );

  Future<Recebido> _aplicarObra(EnvioDeCifra envio) async {
    final r = await _entregar(envio, aceitarSozinha: await _aceitaSozinha());
    Recebido como(DestinoDoRecebido destino, {String? erro}) => Recebido(
      envio: envio,
      destino: destino,
      rev: r.rev,
      classe: r.classe,
      erro: erro,
    );
    return switch (r.classe) {
      ClasseDaRecebida.nova ||
      ClasseDaRecebida.atualizadaSozinha => como(DestinoDoRecebido.nova),
      ClasseDaRecebida.jaTinha => como(DestinoDoRecebido.igual),
      ClasseDaRecebida.atualizacao ||
      ClasseDaRecebida.outroCaminho => como(DestinoDoRecebido.retida),
      ClasseDaRecebida.semCifra => como(
        DestinoDoRecebido.recusada,
        erro: 'o texto não tem cifra',
      ),
    };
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

  /// O que o aparelho tem **hoje** no lugar do que a banda mandou (o músico
  /// compara antes de escolher): o texto da obra, ou o evento como texto.
  /// `null` quando já não há nada ali.
  Future<String?> minhaVersao(EnvioDeCifra envio) async {
    try {
      switch (envio.tipo) {
        case TipoDeEnvio.obra:
          if (!(await _idsDasObras()).contains(envio.id)) return null;
          return await _carregar(baseDir: diretorioBase, id: envio.id);
        case TipoDeEnvio.evento:
          final eventos = await _eventosDaAgenda();
          for (final EventoAgenda e in eventos) {
            if (e.id == envio.id) return eventoParaTexto(e);
          }
          return null;
      }
    } on Object {
      return null;
    }
  }

  /// O músico escolheu **usar a versão da banda** (ADR-0039 §5). Nunca troca em
  /// silêncio e nunca deixa o músico sem a dele.
  ///
  /// Na **obra**, a da banda já está no histórico (ADR-0040): usar é mover o ponteiro
  /// da cifra em uso, e a dele continua lá, a um toque de distância; não há cópia.
  /// No **evento**, que não tem histórico, a dele é guardada antes numa cópia de
  /// título `"<título> <sufixoDaCopia>"` e id `<id>-minha`.
  Future<DecisaoAplicada> usarDaBanda(
    EnvioDeCifra envio, {
    required String sufixoDaCopia,
  }) async {
    // O aparelho não acredita na âncora nem no que ficou retido: o id vira nome
    // de pasta e o texto vira arquivo.
    final recusa = validarEnvio(
      tipo: envio.tipo,
      id: envio.id,
      conteudo: envio.conteudo,
    );
    if (recusa != null) {
      return DecisaoAplicada.falhou('não aceito (${recusa.codigo})');
    }
    try {
      return switch (envio.tipo) {
        TipoDeEnvio.obra => await _trocarObra(envio),
        TipoDeEnvio.evento => await _trocarEvento(envio, sufixoDaCopia),
      };
    } on Object catch (erro) {
      return DecisaoAplicada.falhou('$erro');
    }
  }

  Future<DecisaoAplicada> _trocarObra(EnvioDeCifra envio) async {
    // O núcleo põe a da banda no histórico se ainda não está (uma obra que o músico
    // apagou depois de a banda mandar volta como nova) e diz onde ela está.
    final r = await _entregar(envio, aceitarSozinha: false);
    switch (r.classe) {
      case ClasseDaRecebida.semCifra:
        return const DecisaoAplicada.falhou('o texto não tem cifra');
      case ClasseDaRecebida.nova || ClasseDaRecebida.atualizadaSozinha:
        return const DecisaoAplicada(ResultadoDaTroca.trocada);
      case ClasseDaRecebida.jaTinha when r.emUso:
        return const DecisaoAplicada(ResultadoDaTroca.jaIgual);
      case ClasseDaRecebida.jaTinha ||
          ClasseDaRecebida.atualizacao ||
          ClasseDaRecebida.outroCaminho:
        await _usarRevisao(baseDir: diretorioBase, id: envio.id, rev: r.rev);
        return const DecisaoAplicada(ResultadoDaTroca.trocada);
    }
  }

  /// O músico escolheu **manter a dele** (ADR-0040, fatia 4): a revisão da banda
  /// **continua no histórico** da obra e deixa de esperar decisão — a pergunta não
  /// volta, nem depois de fechar o app. A em uso não muda. O evento não tem histórico:
  /// quem chama o lembra só enquanto o app está aberto.
  Future<void> manterDaBanda(EnvioDeCifra envio) async {
    final recusa = validarEnvio(
      tipo: envio.tipo,
      id: envio.id,
      conteudo: envio.conteudo,
    );
    if (recusa != null) {
      throw StateError('não aceito (${recusa.codigo})');
    }
    if (envio.tipo != TipoDeEnvio.obra) return;
    final r = await _entregar(envio, aceitarSozinha: false);
    if (r.classe == ClasseDaRecebida.atualizacao ||
        r.classe == ClasseDaRecebida.outroCaminho) {
      await _manterRevisao(baseDir: diretorioBase, id: envio.id, rev: r.rev);
    }
  }

  Future<DecisaoAplicada> _trocarEvento(
    EnvioDeCifra envio,
    String sufixoDaCopia,
  ) async {
    final evento = EventoRecebido.ler(envio.conteudo);
    if (evento == null || evento.id != envio.id) {
      return const DecisaoAplicada.falhou(
        'o texto não é um evento desta entrada',
      );
    }
    for (final EntradaAgenda e in evento.execucoes) {
      if (!idDeCifraValido(e.songId)) {
        return const DecisaoAplicada.falhou(
          'o evento aponta para uma obra de id inválido',
        );
      }
    }
    final ids = await _idsDasObras();
    final faltam = <String>{
      for (final EntradaAgenda e in evento.execucoes)
        if (!ids.contains(e.songId)) e.songId,
    }.toList();
    if (faltam.isNotEmpty) {
      return DecisaoAplicada(ResultadoDaTroca.faltamObras, faltam: faltam);
    }
    final existentes = await _eventosDaAgenda();
    final minho = existentes
        .where((EventoAgenda e) => e.id == envio.id)
        .firstOrNull;
    if (minho != null && eventoParaTexto(minho) == evento.paraTexto()) {
      return const DecisaoAplicada(ResultadoDaTroca.jaIgual);
    }
    String? copia;
    try {
      if (minho != null) {
        final meu = EventoRecebido.ler(eventoParaTexto(minho));
        copia = _idDaCopia(minho.id, <String>{
          for (final EventoAgenda e in existentes) e.id,
        });
        if (meu == null || copia == null) {
          return const DecisaoAplicada.falhou(
            'não consegui guardar o evento do músico',
          );
        }
        await _salvarEvento(
          baseDir: diretorioBase,
          id: copia,
          nome: '${minho.nome} $sufixoDaCopia',
          data: minho.data,
          tipo: minho.tipo,
          execucoes: meu.execucoes,
          participantes: meu.participantes,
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
      return DecisaoAplicada(ResultadoDaTroca.trocada, copia: copia);
    } on Object catch (erro) {
      return DecisaoAplicada.falhou('$erro', copia: copia);
    }
  }
}

/// O tamanho máximo de um id de cifra (o mesmo que o transporte e o núcleo
/// aceitam).
const int _maximoDoId = 96;

/// O id da cópia em que a versão do músico fica guardada: `<id>-minha`, depois
/// `<id>-minha-2`, e assim por diante; `null` se nenhum serve.
String? _idDaCopia(String id, Set<String> ocupados) {
  for (var n = 1; n < 100; n++) {
    final sufixo = n == 1 ? '-minha' : '-minha-$n';
    final raiz = id.length + sufixo.length > _maximoDoId
        ? id.substring(0, _maximoDoId - sufixo.length)
        : id;
    final candidato = '$raiz$sufixo';
    if (!ocupados.contains(candidato) && idDeCifraValido(candidato)) {
      return candidato;
    }
  }
  return null;
}
