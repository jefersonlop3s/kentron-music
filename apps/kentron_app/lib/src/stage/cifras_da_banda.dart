import 'dart:convert';

/// A **caixa de cifras** da banda (ADR-0039): o que um membro manda à banda
/// fica aqui, na âncora, até os outros buscarem.
///
/// A caixa vive **em memória** e tem limites duros de entradas e de bytes; não
/// tem servidor, catálogo nem busca. Cada pedido chega **já aberto** pela âncora
/// (selado com a chave do par), e o autor é **a chave que selou**, nunca o que o
/// pedido alega (a lição do A-14). Esta camada não sabe de rede nem de
/// biblioteca: só de texto, limites e conversa.

/// O maior texto de uma obra (ou de um evento) que a caixa aceita, em bytes.
const int cifraMaximaEmBytes = 12 * 1024;

/// O maior JSON (pedido ou resposta) que a conversa carrega. O quadro cifrado do
/// transporte tem 16 KiB e o selo gasta 61 bytes; a folga cobre o cabeçalho.
const int quadroDeCifraMaximo = 15 * 1024;

/// Quantas entradas e quantos bytes a caixa guarda; passou, as mais antigas saem.
const int caixaMaximaDeEntradas = 64;
const int caixaMaximaDeBytes = 512 * 1024;

/// Cota por autor (N-17 da auditoria do envio à banda; ADR-0040 ponto c):
/// um membro aprovado não pode encher a caixa e expulsar as cifras dos outros.
/// Cada autor ocupa no máximo um quarto da caixa; ao passar disso, saem as
/// entradas **dele** mais antigas, nunca as de outro. Caixas pequenas de teste
/// têm a cota limitada pelo próprio teto total.
const int caixaMaximaDeEntradasPorAutor = 16;
const int caixaMaximaDeBytesPorAutor = 128 * 1024;

int _cota(int? pedida, int total, int padrao) {
  final valor = pedida ?? padrao;
  if (valor <= 0) return total == 0 ? 1 : total;
  return valor > total ? total : valor;
}

/// Quantas entradas uma resposta de lista carrega. A caixa guarda mais que isso
/// e cada resumo tem uns 240 bytes no pior caso: a lista **pagina**, para nunca
/// passar do quadro cifrado.
const int paginaDaLista = 24;

/// Uma identidade de revisão da cifra: o sha256 do texto, 64 dígitos hexadecimais
/// minúsculos. É o que o `hash` e o `pai` do envio precisam ser para valerem.
final RegExp _padraoDeRev = RegExp(r'^[0-9a-f]{64}$');

/// A [rev] quando tem a forma de uma identidade de revisão; `null` quando não tem
/// (o campo é **aditivo**: um valor que não serve é como se não tivesse vindo).
String? revDeEnvio(Object? rev) =>
    rev is String && _padraoDeRev.hasMatch(rev) ? rev : null;

/// O id de obra ou de evento que a caixa aceita: um nome de arquivo simples,
/// sem barra, sem espaço, sem ponto na frente. É **mais estreito** que o da
/// biblioteca de propósito: o que a caixa recusa o músico vê, o que ela aceitaria
/// por engano chegaria ao disco de todos.
final RegExp _padraoDeId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,95}$');

/// Diz se [id] serve de id de obra ou de evento para a caixa.
bool idDeCifraValido(String id) => _padraoDeId.hasMatch(id);

enum TipoDeEnvio {
  obra('obra'),
  evento('evento');

  const TipoDeEnvio(this.codigo);

  /// O que viaja no JSON.
  final String codigo;

  static TipoDeEnvio? de(Object? codigo) {
    for (final TipoDeEnvio tipo in values) {
      if (tipo.codigo == codigo) return tipo;
    }
    return null;
  }
}

enum MotivoDaRecusa {
  idInvalido('id'),
  conteudoInvalido('conteudo'),
  grandeDemais('grande'),
  tipoInvalido('tipo'),
  pedidoInvalido('pedido'),
  inexistente('inexistente');

  const MotivoDaRecusa(this.codigo);

  /// O que viaja no JSON.
  final String codigo;

  static MotivoDaRecusa? de(Object? codigo) {
    for (final MotivoDaRecusa motivo in values) {
      if (motivo.codigo == codigo) return motivo;
    }
    return null;
  }
}

/// Uma entrada da caixa: o que alguém mandou, com a chave de quem mandou.
class EnvioDeCifra {
  const EnvioDeCifra({
    required this.n,
    required this.tipo,
    required this.id,
    required this.conteudo,
    required this.autor,
    required this.emMs,
    required this.bytes,
    this.hash,
    this.pai,
  });

  /// A numeração da caixa: só cresce, mesmo quando uma entrada sai.
  final int n;
  final TipoDeEnvio tipo;
  final String id;
  final String conteudo;

  /// A chave de quem selou o pedido (hexadecimal).
  final String autor;
  final int emMs;
  final int bytes;

  /// A identidade da revisão que quem mandou diz estar mandando (ADR-0040,
  /// fatia 4; evento pela ADR-0043): uma **declaração**, não uma prova — quem
  /// recebe recalcula o hash do texto. `null` no envio de um aparelho antigo.
  final String? hash;

  /// A revisão de que a que foi mandada partiu, segundo quem mandou. Serve para quem
  /// recebe dizer se é uma atualização da cifra dele ou outro caminho.
  final String? pai;

  Map<String, Object?> paraJson({bool comConteudo = true}) => <String, Object?>{
    'n': n,
    'tipo': tipo.codigo,
    'id': id,
    'autor': autor,
    'em': emMs,
    'bytes': bytes,
    // A lista (sem conteúdo) é só o índice: a identidade e a ascendência viajam com o
    // texto, no pedido do item, e não pesam nas páginas da lista.
    if (comConteudo && hash != null) 'hash': hash,
    if (comConteudo && pai != null) 'pai': pai,
    if (comConteudo) 'cho': conteudo,
  };
}

/// O que a lista da caixa diz de cada entrada (sem o conteúdo).
class ResumoDeEnvio {
  const ResumoDeEnvio({
    required this.n,
    required this.tipo,
    required this.id,
    required this.autor,
    required this.bytes,
    required this.emMs,
  });

  final int n;
  final TipoDeEnvio tipo;
  final String id;
  final String autor;
  final int bytes;
  final int emMs;
}

/// Diz se um envio cabe na caixa. `null` quando cabe.
///
/// O mesmo teste vale para quem manda (recusa na hora, antes de abrir conexão)
/// e para a âncora (recusa de novo: ela não acredita no remetente).
MotivoDaRecusa? validarEnvio({
  required TipoDeEnvio tipo,
  required String id,
  required String conteudo,
}) {
  if (!idDeCifraValido(id)) return MotivoDaRecusa.idInvalido;
  if (conteudo.trim().isEmpty || conteudo.contains('\u0000')) {
    return MotivoDaRecusa.conteudoInvalido;
  }
  if (utf8.encode(conteudo).length > cifraMaximaEmBytes) {
    return MotivoDaRecusa.grandeDemais;
  }
  if (tipo == TipoDeEnvio.evento && !_ehObjetoJson(conteudo)) {
    return MotivoDaRecusa.conteudoInvalido;
  }
  // O pior formato que este conteúdo toma na conversa é a **resposta** com o
  // item inteiro (tem a chave de 64 dígitos, a numeração e a hora): se ele
  // cabe, o pedido e a lista também cabem. Aspas e quebras de linha dobram de
  // tamanho no JSON, e é por isso que o limite do quadro não é o do texto.
  final pior = jsonEncode(<String, Object?>{
    'ok': true,
    'item': EnvioDeCifra(
      n: 999999999,
      tipo: tipo,
      id: id,
      conteudo: conteudo,
      autor: 'f' * 64,
      emMs: 9999999999999,
      bytes: cifraMaximaEmBytes,
      hash: 'f' * 64,
      pai: 'f' * 64,
    ).paraJson(),
  });
  if (utf8.encode(pior).length > quadroDeCifraMaximo) {
    return MotivoDaRecusa.grandeDemais;
  }
  return null;
}

bool _ehObjetoJson(String texto) {
  try {
    return jsonDecode(texto) is Map<String, dynamic>;
  } on FormatException {
    return false;
  }
}

/// Os pedidos que um membro faz à caixa, já em JSON (é o que a âncora recebe
/// depois de abrir o selo).
abstract final class PedidoDaCaixa {
  static String enviar({
    required TipoDeEnvio tipo,
    required String id,
    required String conteudo,
    String? hash,
    String? pai,
  }) => jsonEncode(<String, Object?>{
    'v': 1,
    'op': 'enviar',
    'tipo': tipo.codigo,
    'id': id,
    'cho': conteudo,
    if (hash != null) 'hash': hash,
    if (pai != null) 'pai': pai,
  });

  /// Tudo o que a caixa recebeu **depois** da numeração [desde] (0 = tudo).
  static String listar({required int desde}) =>
      jsonEncode(<String, Object?>{'v': 1, 'op': 'listar', 'desde': desde});

  static String pedir({required int n}) =>
      jsonEncode(<String, Object?>{'v': 1, 'op': 'pedir', 'n': n});
}

/// A resposta a um envio.
class RespostaDoEnvio {
  const RespostaDoEnvio._({required this.ok, this.n, this.motivo});

  const RespostaDoEnvio.guardado(int n) : this._(ok: true, n: n);
  const RespostaDoEnvio.recusado(MotivoDaRecusa motivo)
    : this._(ok: false, motivo: motivo);

  final bool ok;
  final int? n;
  final MotivoDaRecusa? motivo;

  String codificar() => jsonEncode(<String, Object?>{
    'ok': ok,
    if (n != null) 'n': n,
    if (motivo != null) 'motivo': motivo!.codigo,
  });

  static RespostaDoEnvio? ler(String texto) {
    final json = _objeto(texto);
    if (json == null) return null;
    if (json['ok'] == true) {
      final n = json['n'];
      return n is int ? RespostaDoEnvio.guardado(n) : null;
    }
    final motivo = MotivoDaRecusa.de(json['motivo']);
    return motivo == null ? null : RespostaDoEnvio.recusado(motivo);
  }
}

/// A resposta a um pedido de lista.
class RespostaDaLista {
  const RespostaDaLista({
    required this.ultimo,
    required this.itens,
    this.mais = false,
    this.caixa,
  });

  /// Quem é a caixa que respondeu. Quando a âncora muda (um sucessor assume), a
  /// caixa é outra e a numeração recomeça: quem tem um cursor guardado o zera.
  final String? caixa;

  /// O próximo cursor: a numeração da última entrada **desta** resposta (ou, se
  /// não há mais nada, a da última que a caixa já viu).
  final int ultimo;
  final List<ResumoDeEnvio> itens;

  /// Há mais entradas depois destas: o cliente pede de novo a partir de [ultimo].
  final bool mais;

  static RespostaDaLista? ler(String texto) {
    final json = _objeto(texto);
    if (json == null || json['ok'] != true) return null;
    final ultimo = json['ultimo'];
    final bruto = json['itens'];
    if (ultimo is! int || bruto is! List<dynamic>) return null;
    final itens = <ResumoDeEnvio>[];
    for (final Object? entrada in bruto) {
      if (entrada is! Map<String, dynamic>) return null;
      final n = entrada['n'];
      final tipo = TipoDeEnvio.de(entrada['tipo']);
      final id = entrada['id'];
      final autor = entrada['autor'];
      final bytes = entrada['bytes'];
      final em = entrada['em'];
      if (n is! int ||
          tipo == null ||
          id is! String ||
          autor is! String ||
          bytes is! int ||
          em is! int) {
        return null;
      }
      itens.add(
        ResumoDeEnvio(
          n: n,
          tipo: tipo,
          id: id,
          autor: autor,
          bytes: bytes,
          emMs: em,
        ),
      );
    }
    final caixa = json['caixa'];
    return RespostaDaLista(
      ultimo: ultimo,
      itens: itens,
      mais: json['mais'] == true,
      caixa: caixa is String ? caixa : null,
    );
  }
}

/// A âncora respondeu algo que não faz sentido (uma página que diz "tem mais"
/// sem avançar o cursor, por exemplo): o app desiste em vez de ficar em laço.
class RespostaIncoerente implements Exception {
  const RespostaIncoerente(this.mensagem);

  final String mensagem;

  @override
  String toString() => 'RespostaIncoerente: $mensagem';
}

/// A lista da caixa com as páginas já juntas.
class ListaJuntada {
  const ListaJuntada({required this.itens, required this.ultimo, this.caixa});

  final List<ResumoDeEnvio> itens;

  /// A numeração da última entrada que a caixa já viu: o próximo cursor.
  final int ultimo;

  /// Quem é a caixa (a da primeira página); `null` numa âncora que não diz.
  final String? caixa;
}

/// Junta as páginas da lista da caixa a partir de [desde]. [buscar] pede uma
/// página (a conversa com a âncora); aqui só se confere que o cursor avança.
Future<ListaJuntada> juntarPaginas({
  required int desde,
  required Future<RespostaDaLista> Function(int desde) buscar,
  int maximoDePaginas = 64,
}) async {
  final todas = <ResumoDeEnvio>[];
  var cursor = desde;
  String? caixa;
  for (var i = 0; i < maximoDePaginas; i++) {
    final pagina = await buscar(cursor);
    if (i == 0) caixa = pagina.caixa;
    todas.addAll(pagina.itens);
    if (!pagina.mais) {
      return ListaJuntada(itens: todas, ultimo: pagina.ultimo, caixa: caixa);
    }
    if (pagina.ultimo <= cursor) {
      throw const RespostaIncoerente('a lista diz que há mais e não avança');
    }
    cursor = pagina.ultimo;
  }
  throw const RespostaIncoerente('a lista não acaba');
}

/// A resposta a um pedido de uma entrada.
class RespostaDoItem {
  const RespostaDoItem._({this.item, this.motivo});

  final EnvioDeCifra? item;
  final MotivoDaRecusa? motivo;

  static RespostaDoItem? ler(String texto) {
    final json = _objeto(texto);
    if (json == null) return null;
    if (json['ok'] != true) {
      final motivo = MotivoDaRecusa.de(json['motivo']);
      return motivo == null ? null : RespostaDoItem._(motivo: motivo);
    }
    final bruto = json['item'];
    if (bruto is! Map<String, dynamic>) return null;
    final n = bruto['n'];
    final tipo = TipoDeEnvio.de(bruto['tipo']);
    final id = bruto['id'];
    final autor = bruto['autor'];
    final cho = bruto['cho'];
    final em = bruto['em'];
    final bytes = bruto['bytes'];
    if (n is! int ||
        tipo == null ||
        id is! String ||
        autor is! String ||
        cho is! String ||
        em is! int ||
        bytes is! int) {
      return null;
    }
    return RespostaDoItem._(
      item: EnvioDeCifra(
        n: n,
        tipo: tipo,
        id: id,
        conteudo: cho,
        autor: autor,
        emMs: em,
        bytes: bytes,
        hash: revDeEnvio(bruto['hash']),
        pai: revDeEnvio(bruto['pai']),
      ),
    );
  }
}

Map<String, dynamic>? _objeto(String texto) {
  try {
    final json = jsonDecode(texto);
    return json is Map<String, dynamic> ? json : null;
  } on FormatException {
    return null;
  }
}

int _contadorDeCaixas = 0;

String _novoIdDeCaixa() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
    '${(_contadorDeCaixas++).toRadixString(36)}';

/// A caixa da âncora. Uma por aparelho que ancora a banda; some com o app.
class CaixaDeCifras {
  CaixaDeCifras({
    this.maxEntradas = caixaMaximaDeEntradas,
    this.maxBytes = caixaMaximaDeBytes,
    int? maxEntradasPorAutor,
    int? maxBytesPorAutor,
    int Function()? agora,
    String? id,
    List<EnvioDeCifra> iniciais = const <EnvioDeCifra>[],
    this.aoMudar,
  }) : maxEntradasPorAutor = _cota(
         maxEntradasPorAutor,
         maxEntradas,
         caixaMaximaDeEntradasPorAutor,
       ),
       maxBytesPorAutor = _cota(
         maxBytesPorAutor,
         maxBytes,
         caixaMaximaDeBytesPorAutor,
       ),
       _agora = agora ?? (() => DateTime.now().millisecondsSinceEpoch),
       id = id ?? _novoIdDeCaixa() {
    _itens.addAll(iniciais);
    _ultimo = _itens.fold(0, (m, e) => e.n > m ? e.n : m);
    _bytes = _itens.fold(0, (s, e) => s + e.bytes);
  }

  /// Identifica **esta** caixa: uma âncora nova, uma caixa nova.
  final String id;

  /// Chamado depois de uma entrada entrar/sair/mudar (é onde o aparelho grava
  /// a caixa em disco — F5.1; o modelo continua sem saber de arquivo).
  void Function()? aoMudar;

  final int maxEntradas;
  final int maxBytes;
  final int maxEntradasPorAutor;
  final int maxBytesPorAutor;
  final int Function() _agora;

  final List<EnvioDeCifra> _itens = <EnvioDeCifra>[];
  int _ultimo = 0;
  int _bytes = 0;

  /// A numeração da última entrada aceita (0 = a caixa nunca recebeu nada).
  int get ultimo => _ultimo;
  int get entradas => _itens.length;
  int get bytes => _bytes;

  /// Guarda o que [autor] mandou. O mesmo conteúdo do mesmo autor não duplica;
  /// uma versão nova dele troca a **dele**, nunca a de outro autor.
  RespostaDoEnvio guardar({
    required String autor,
    required TipoDeEnvio tipo,
    required String id,
    required String conteudo,
    String? hash,
    String? pai,
  }) {
    final recusa = validarEnvio(tipo: tipo, id: id, conteudo: conteudo);
    if (recusa != null) return RespostaDoEnvio.recusado(recusa);
    // `hash` e `pai` são declarações aditivas das revisões (obra e evento): o que
    // não tem a forma de uma revisão é como se não tivesse vindo.
    final hashValido = revDeEnvio(hash);
    final paiValido = revDeEnvio(pai);
    final anterior = _itens
        .where(
          (EnvioDeCifra e) => e.autor == autor && e.tipo == tipo && e.id == id,
        )
        .firstOrNull;
    if (anterior != null) {
      if (anterior.conteudo == conteudo) {
        return RespostaDoEnvio.guardado(anterior.n);
      }
      _itens.remove(anterior);
      _bytes -= anterior.bytes;
    }
    final tamanho = utf8.encode(conteudo).length;
    _ultimo += 1;
    _itens.add(
      EnvioDeCifra(
        n: _ultimo,
        tipo: tipo,
        id: id,
        conteudo: conteudo,
        autor: autor,
        emMs: _agora(),
        bytes: tamanho,
        hash: hashValido,
        pai: paiValido,
      ),
    );
    _bytes += tamanho;
    _aplicarLimites(autor);
    aoMudar?.call();
    return RespostaDoEnvio.guardado(_ultimo);
  }

  /// Retrato serializável da caixa (para persistir em disco, F5.1): a mesma
  /// numeração, o mesmo id e as entradas com conteúdo, hash e pai.
  Map<String, Object?> paraJson() => <String, Object?>{
    'v': 1,
    'id': id,
    'ultimo': _ultimo,
    'itens': <Map<String, Object?>>[
      for (final EnvioDeCifra e in _itens) e.paraJson(),
    ],
  };

  /// Reconstrói uma caixa persistida; `null` se o JSON não tiver a forma
  /// esperada (arquivo adulterado/corrompido não derruba a banda).
  static CaixaDeCifras? deJson(
    Map<String, Object?> json, {
    int? maxEntradas,
    int? maxBytes,
    int? maxEntradasPorAutor,
    int? maxBytesPorAutor,
    int Function()? agora,
    void Function()? aoMudar,
  }) {
    if (json['v'] != 1) return null;
    final id = json['id'];
    final itensBrutos = json['itens'];
    if (id is! String || id.isEmpty || itensBrutos is! List) return null;
    final entradas = <EnvioDeCifra>[];
    var ultimo = 0;
    for (final bruto in itensBrutos) {
      if (bruto is! Map) return null;
      final m = Map<String, Object?>.from(bruto);
      final n = m['n'];
      final tipo = TipoDeEnvio.de(m['tipo']);
      final idObra = m['id'];
      final autor = m['autor'];
      final em = m['em'];
      final conteudo = m['cho'];
      if (n is! int ||
          n <= ultimo ||
          tipo == null ||
          idObra is! String ||
          autor is! String ||
          em is! int ||
          conteudo is! String ||
          !idDeCifraValido(idObra) ||
          conteudo.trim().isEmpty) {
        return null;
      }
      final bytes = utf8.encode(conteudo).length;
      if (bytes > cifraMaximaEmBytes) return null;
      ultimo = n;
      entradas.add(
        EnvioDeCifra(
          n: n,
          tipo: tipo,
          id: idObra,
          conteudo: conteudo,
          autor: autor,
          emMs: em,
          bytes: bytes,
          hash: revDeEnvio(m['hash']),
          pai: revDeEnvio(m['pai']),
        ),
      );
    }
    return CaixaDeCifras(
      maxEntradas: maxEntradas ?? caixaMaximaDeEntradas,
      maxBytes: maxBytes ?? caixaMaximaDeBytes,
      maxEntradasPorAutor: maxEntradasPorAutor,
      maxBytesPorAutor: maxBytesPorAutor,
      agora: agora,
      id: id,
      iniciais: entradas,
      aoMudar: aoMudar,
    );
  }

  bool _excedeCota(String autor) {
    var entradas = 0;
    var bytes = 0;
    for (final EnvioDeCifra item in _itens) {
      if (item.autor != autor) continue;
      entradas++;
      bytes += item.bytes;
    }
    return entradas > maxEntradasPorAutor || bytes > maxBytesPorAutor;
  }

  void _aplicarLimites(String autor) {
    // Primeiro a cota de quem mandou: a sobrecarga dele não expulsa ninguém
    // (N-17). Só depois o teto global, que é o último recurso da caixa.
    while (_excedeCota(autor)) {
      final i = _itens.indexWhere((e) => e.autor == autor);
      if (i < 0) break;
      _bytes -= _itens.removeAt(i).bytes;
    }
    while (_itens.length > maxEntradas || _bytes > maxBytes) {
      _bytes -= _itens.removeAt(0).bytes;
    }
  }

  /// Tira da caixa tudo o que [autor] mandou (N-19: remover o músico não deixa
  /// as cifras dele na caixa para os outros buscarem). A numeração não recua.
  int removerAutor(String autor) {
    final antes = _itens.length;
    _itens.removeWhere((e) {
      if (e.autor != autor) return false;
      _bytes -= e.bytes;
      return true;
    });
    final removidas = antes - _itens.length;
    if (removidas > 0) aoMudar?.call();
    return removidas;
  }

  /// Tira da caixa o que veio de quem não está mais em [ativos] (o mesmo que
  /// [removerAutor] para vários autores de uma vez).
  int removerAutoresFora(Set<String> ativos) {
    final removidos = <String>{
      for (final EnvioDeCifra e in _itens)
        if (!ativos.contains(e.autor)) e.autor,
    };
    var total = 0;
    for (final autor in removidos) {
      total += removerAutor(autor);
    }
    return total;
  }

  /// As entradas com numeração **maior** que [n], da mais antiga para a nova.
  List<EnvioDeCifra> desde(int n) => <EnvioDeCifra>[
    for (final EnvioDeCifra item in _itens)
      if (item.n > n) item,
  ];

  EnvioDeCifra? porN(int n) =>
      _itens.where((EnvioDeCifra e) => e.n == n).firstOrNull;

  /// A conversa: [pedido] é o JSON que o membro [autor] mandou (já aberto pela
  /// âncora, com a chave que selou) e a volta é o JSON da resposta.
  String responder({required String autor, required String pedido}) {
    final json = _objeto(pedido);
    if (json == null || json['v'] != 1) {
      return _recusa(MotivoDaRecusa.pedidoInvalido);
    }
    switch (json['op']) {
      case 'enviar':
        final tipo = TipoDeEnvio.de(json['tipo']);
        final id = json['id'];
        final cho = json['cho'];
        if (tipo == null) return _recusa(MotivoDaRecusa.tipoInvalido);
        if (id is! String || cho is! String) {
          return _recusa(MotivoDaRecusa.pedidoInvalido);
        }
        // O `autor` que o pedido possa trazer é ignorado: vale a chave do selo.
        return guardar(
          autor: autor,
          tipo: tipo,
          id: id,
          conteudo: cho,
          hash: revDeEnvio(json['hash']),
          pai: revDeEnvio(json['pai']),
        ).codificar();
      case 'listar':
        final desde = json['desde'];
        if (desde is! int || desde < 0) {
          return _recusa(MotivoDaRecusa.pedidoInvalido);
        }
        final todos = this.desde(desde);
        final pagina = todos.take(paginaDaLista).toList();
        final mais = todos.length > pagina.length;
        return jsonEncode(<String, Object?>{
          'ok': true,
          'caixa': id,
          'ultimo': mais ? pagina.last.n : _ultimo,
          'mais': mais,
          'itens': <Map<String, Object?>>[
            for (final EnvioDeCifra item in pagina)
              item.paraJson(comConteudo: false),
          ],
        });
      case 'pedir':
        final n = json['n'];
        if (n is! int) return _recusa(MotivoDaRecusa.pedidoInvalido);
        final item = porN(n);
        if (item == null) return _recusa(MotivoDaRecusa.inexistente);
        return jsonEncode(<String, Object?>{
          'ok': true,
          'item': item.paraJson(),
        });
      default:
        return _recusa(MotivoDaRecusa.pedidoInvalido);
    }
  }

  String _recusa(MotivoDaRecusa motivo) =>
      RespostaDoEnvio.recusado(motivo).codificar();
}
