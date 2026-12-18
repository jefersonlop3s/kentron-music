import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/evento_da_agenda.dart';
export 'package:kentron_app/src/stage/evento_da_agenda.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento.dart';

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
  /// A versão da banda está no lugar da dele; a dele segue no histórico da cifra
  /// (obra, ADR-0040) ou do evento (ADR-0043), sem cópia.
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
    RepositorioDeRevisoesDoEvento? revisoesDeEventos,
  }) : _listar = listar ?? listarBiblioteca,
       _carregar = carregar ?? carregarDaBiblioteca,
       _receber = receber ?? receberCifraDaBanda,
       _usarRevisao = usarRevisao ?? usarRevisaoDaCifra,
       _manterRevisao = manterRevisao ?? manterRevisaoDaCifra,
       _aceitarAtualizacao = aceitarAtualizacao ?? _nuncaAceitaSozinha,
       _listarEventos = listarEventos ?? listarAgenda,
       _salvarEvento = salvarEvento ?? salvarEventoAgenda,
       _revisoesDeEventos =
           revisoesDeEventos ??
           RepositorioDeRevisoesDoEvento(diretorioBase: diretorioBase);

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
  final RepositorioDeRevisoesDoEvento _revisoesDeEventos;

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

  String _agoraDoEvento() => DateTime.now().toUtc().toIso8601String();

  /// Confere o evento e o transforma em texto canônico; devolve `null` e o
  /// motivo quando o texto não é um evento desta entrada ou tem id inválido.
  ({EventoRecebido? evento, String? texto, String? erro}) _lerEventoDaBanda(
    EnvioDeCifra envio,
  ) {
    final evento = EventoRecebido.ler(envio.conteudo);
    if (evento == null || evento.id != envio.id) {
      return (
        evento: null,
        texto: null,
        erro: 'o texto não é um evento desta entrada',
      );
    }
    for (final EntradaAgenda e in evento.execucoes) {
      if (!idDeCifraValido(e.songId)) {
        return (
          evento: evento,
          texto: null,
          erro: 'o evento aponta para uma obra de id inválido',
        );
      }
    }
    return (evento: evento, texto: evento.paraTexto(), erro: null);
  }

  Future<HistoricoDoEvento> _historicoComEventoAtual(
    EventoAgenda atual,
    String textoAtual,
  ) => _revisoesDeEventos.garantirComEvento(atual, em: _agoraDoEvento());

  Future<Recebido> _aplicarEvento(EnvioDeCifra envio) async {
    final lido = _lerEventoDaBanda(envio);
    if (lido.erro != null) {
      return Recebido(
        envio: envio,
        destino: DestinoDoRecebido.recusada,
        erro: lido.erro,
      );
    }
    final evento = lido.evento!;
    final textoBanda = lido.texto!;
    final revBanda = revDoConteudoDoEvento(textoBanda);
    final existentes = await _eventosDaAgenda();
    final jaTem = existentes
        .where((EventoAgenda e) => e.id == envio.id)
        .firstOrNull;

    if (jaTem != null) {
      final textoAtual = eventoParaTexto(jaTem);
      final h = await _historicoComEventoAtual(jaTem, textoAtual);
      if (textoAtual == textoBanda) {
        final igual = h.buscar(revBanda);
        if (igual != null && igual.pendente) {
          igual.pendente = false;
          await _revisoesDeEventos.salvar(h);
        }
        return Recebido(envio: envio, destino: DestinoDoRecebido.igual);
      }
      final existente = h.buscar(revBanda);
      if (existente != null) {
        return Recebido(
          envio: envio,
          destino: existente.pendente
              ? DestinoDoRecebido.retida
              : DestinoDoRecebido.igual,
          rev: revBanda,
        );
      }
      final hashConfere = envio.hash == null || envio.hash == revBanda;
      final pai = hashConfere ? revDeEnvio(envio.pai) : null;
      final eAtualizacao = pai != null && pai == h.atual;
      final aceitaSozinha = eAtualizacao && await _aceitaSozinha();
      final revisao = RevisaoDeEvento(
        rev: revBanda,
        texto: textoBanda,
        origem: OrigemDaRevisaoDeEvento.banda,
        pai: pai,
        autor: envio.autor,
        em: _agoraDoEvento(),
        pendente: !aceitaSozinha,
      );
      if (aceitaSozinha) {
        // Salva o evento e o histórico juntos: se o evento não grava, o
        // histórico volta ao que era.
        final antes = await _revisoesDeEventos.ler(envio.id);
        h.registrar(revisao, moveAtual: true);
        await _revisoesDeEventos.salvar(h);
        try {
          await _salvarEvento(
            baseDir: diretorioBase,
            id: evento.id,
            nome: evento.nome,
            data: evento.data,
            tipo: evento.tipo,
            execucoes: evento.execucoes,
            participantes: evento.participantes,
          );
        } on Object catch (erro) {
          if (antes != null) await _revisoesDeEventos.salvar(antes);
          return Recebido(
            envio: envio,
            destino: DestinoDoRecebido.recusada,
            erro: '$erro',
          );
        }
        return Recebido(
          envio: envio,
          destino: DestinoDoRecebido.nova,
          rev: revBanda,
          classe: ClasseDaRecebida.atualizadaSozinha,
        );
      }
      h.registrar(revisao, moveAtual: false);
      await _revisoesDeEventos.salvar(h);
      return Recebido(
        envio: envio,
        destino: DestinoDoRecebido.retida,
        rev: revBanda,
        classe: eAtualizacao
            ? ClasseDaRecebida.atualizacao
            : ClasseDaRecebida.outroCaminho,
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
    final h = HistoricoDoEvento(
      id: evento.id,
      atual: revBanda,
      revisoes: <RevisaoDeEvento>[
        RevisaoDeEvento(
          rev: revBanda,
          texto: textoBanda,
          origem: OrigemDaRevisaoDeEvento.banda,
          autor: envio.autor,
          em: _agoraDoEvento(),
        ),
      ],
    );
    await _revisoesDeEventos.salvar(h);
    try {
      await _salvarEvento(
        baseDir: diretorioBase,
        id: evento.id,
        nome: evento.nome,
        data: evento.data,
        tipo: evento.tipo,
        execucoes: evento.execucoes,
        participantes: evento.participantes,
      );
    } on Object {
      await _revisoesDeEventos.remover(evento.id).catchError((Object _) {});
      rethrow;
    }
    return Recebido(
      envio: envio,
      destino: DestinoDoRecebido.nova,
      rev: revBanda,
    );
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
  /// Na **obra** (ADR-0040) e no **evento** (ADR-0043), a da banda já está no
  /// histórico: usar é mover o ponteiro da revisão em uso, e a anterior continua lá,
  /// a um toque de distância; não há cópia `<id>-minha`.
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

  /// O músico escolheu **manter a dele** (ADR-0040, fatia 4; evento pela
  /// ADR-0043): a revisão da banda **continua no histórico** e deixa de esperar
  /// decisão — a pergunta não volta, nem depois de fechar o app. A em uso não muda.
  Future<void> manterDaBanda(EnvioDeCifra envio) async {
    final recusa = validarEnvio(
      tipo: envio.tipo,
      id: envio.id,
      conteudo: envio.conteudo,
    );
    if (recusa != null) {
      throw StateError('não aceito (${recusa.codigo})');
    }
    if (envio.tipo == TipoDeEnvio.obra) {
      final r = await _entregar(envio, aceitarSozinha: false);
      if (r.classe == ClasseDaRecebida.atualizacao ||
          r.classe == ClasseDaRecebida.outroCaminho) {
        await _manterRevisao(baseDir: diretorioBase, id: envio.id, rev: r.rev);
      }
      return;
    }
    final lido = _lerEventoDaBanda(envio);
    if (lido.erro != null) throw StateError(lido.erro!);
    final existentes = await _eventosDaAgenda();
    final atual = existentes
        .where((EventoAgenda e) => e.id == envio.id)
        .firstOrNull;
    if (atual == null) return;
    final textoAtual = eventoParaTexto(atual);
    final h = await _historicoComEventoAtual(atual, textoAtual);
    final textoBanda = lido.texto!;
    final revBanda = revDoConteudoDoEvento(textoBanda);
    final existente = h.buscar(revBanda);
    if (existente == null) {
      h.registrar(
        RevisaoDeEvento(
          rev: revBanda,
          texto: textoBanda,
          origem: OrigemDaRevisaoDeEvento.banda,
          autor: envio.autor,
          em: _agoraDoEvento(),
        ),
        moveAtual: false,
      );
    } else {
      existente.pendente = false;
      h.limitar();
    }
    await _revisoesDeEventos.salvar(h);
  }

  Future<DecisaoAplicada> _trocarEvento(
    EnvioDeCifra envio,
    String sufixoDaCopia,
  ) async {
    final lido = _lerEventoDaBanda(envio);
    if (lido.erro != null) return DecisaoAplicada.falhou(lido.erro!);
    final evento = lido.evento!;
    final textoBanda = lido.texto!;
    final revBanda = revDoConteudoDoEvento(textoBanda);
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
    if (minho != null && eventoParaTexto(minho) == textoBanda) {
      final h = await _historicoComEventoAtual(minho, eventoParaTexto(minho));
      final existente = h.buscar(revBanda);
      if (existente != null && existente.pendente) {
        existente.pendente = false;
        await _revisoesDeEventos.salvar(h);
      }
      return const DecisaoAplicada(ResultadoDaTroca.jaIgual);
    }
    HistoricoDoEvento? antes;
    if (minho != null) {
      final textoAtual = eventoParaTexto(minho);
      final h = await _historicoComEventoAtual(minho, textoAtual);
      antes = await _revisoesDeEventos.ler(envio.id);
      final hashConfere = envio.hash == null || envio.hash == revBanda;
      final pai = hashConfere ? revDeEnvio(envio.pai) : null;
      final existente = h.buscar(revBanda);
      if (existente == null) {
        h.registrar(
          RevisaoDeEvento(
            rev: revBanda,
            texto: textoBanda,
            origem: OrigemDaRevisaoDeEvento.banda,
            pai: pai,
            autor: envio.autor,
            em: _agoraDoEvento(),
          ),
          moveAtual: true,
        );
      } else {
        existente.pendente = false;
        h.atual = revBanda;
        h.limitar();
      }
      await _revisoesDeEventos.salvar(h);
    } else {
      await _revisoesDeEventos.salvar(
        HistoricoDoEvento(
          id: evento.id,
          atual: revBanda,
          revisoes: <RevisaoDeEvento>[
            RevisaoDeEvento(
              rev: revBanda,
              texto: textoBanda,
              origem: OrigemDaRevisaoDeEvento.banda,
              autor: envio.autor,
              em: _agoraDoEvento(),
            ),
          ],
        ),
      );
    }
    try {
      await _salvarEvento(
        baseDir: diretorioBase,
        id: evento.id,
        nome: evento.nome,
        data: evento.data,
        tipo: evento.tipo,
        execucoes: evento.execucoes,
        participantes: evento.participantes,
      );
    } on Object catch (erro) {
      if (minho == null) {
        await _revisoesDeEventos.remover(evento.id).catchError((Object _) {});
      } else if (antes != null) {
        await _revisoesDeEventos.salvar(antes).catchError((Object _) {});
      }
      return DecisaoAplicada.falhou('$erro');
    }
    return const DecisaoAplicada(ResultadoDaTroca.trocada);
  }
}
