import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:kentron_app/src/rust/bridge.dart';

import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/evento_da_agenda.dart';

/// O histórico de revisões do **evento** da agenda (ADR-0043, o ponto 7 da
/// ADR-0040): cada evento ganha um retrato imutável do seu texto canônico, com
/// quem o mandou e quando, e a agenda guarda qual revisão está em uso.
///
/// O `setlists/<id>.json` continua sendo o evento que a agenda lê; o histórico
/// mora ao lado, em `setlists/<id>.revs` (a extensão não é `.json`, então o
/// leitor de agendas e o app antigo ignoram o arquivo; o Backup o leva junto
/// porque é um arquivo da pasta `setlists`). O id é conferido antes de virar
/// caminho; `@` não entra em id de evento, mas o sufixo `.revs` já basta para
/// não colidir com `<id>.json`.
const int limiteDeRevisoesDoEvento = 20;
const int limiteDePendentesDoEvento = 8;
const int limiteDePendentesPorAutorDoEvento = 4;

/// A extensão dos arquivos de histórico de eventos, dentro de `setlists/`.
const String extensaoDeRevisoesDoEvento = '.revs';

/// O sha256 do texto canônico do evento: a identidade da revisão.
String revDoConteudoDoEvento(String texto) =>
    sha256.convert(utf8.encode(texto)).toString();

/// De onde veio a revisão do evento.
enum OrigemDaRevisaoDeEvento {
  /// O evento que já existia quando o histórico nasceu.
  anterior('anterior'),

  /// Salvo/editado neste aparelho (inclui mudanças locais feitas fora da banda).
  local('local'),

  /// Recebido da banda, com o autor = a chave autenticada do par.
  banda('banda');

  const OrigemDaRevisaoDeEvento(this.codigo);

  final String codigo;

  static OrigemDaRevisaoDeEvento? deCodigo(Object? codigo) {
    for (final OrigemDaRevisaoDeEvento origem in values) {
      if (origem.codigo == codigo) return origem;
    }
    return null;
  }
}

/// Uma revisão do evento: um retrato imutável do texto que viajou.
class RevisaoDeEvento {
  RevisaoDeEvento({
    required this.rev,
    required this.texto,
    required this.origem,
    this.pai,
    this.autor,
    this.em,
    this.pendente = false,
    this.fixa = false,
  });

  /// O sha256 do [texto] canônico.
  final String rev;

  /// O texto canônico do evento (o mesmo que `eventoParaTexto` escreve).
  final String texto;

  /// De onde veio.
  final OrigemDaRevisaoDeEvento origem;

  /// A revisão de que esta partiu, quando conhecida.
  final String? pai;

  /// A chave autenticada do par que mandou, quando veio da banda.
  final String? autor;

  /// Quando (texto livre; o núcleo não tem relógio).
  final String? em;

  /// `true` quando veio da banda e o músico ainda não decidiu.
  bool pendente;

  /// `true` quando o músico fixou a revisão: a poda e o apagar não a levam.
  bool fixa;

  Map<String, Object?> paraJson() => <String, Object?>{
    'rev': rev,
    'texto': texto,
    'origem': origem.codigo,
    if (pai != null) 'pai': pai,
    if (autor != null) 'autor': autor,
    if (em != null) 'em': em,
    'pendente': pendente,
    'fixa': fixa,
  };

  static RevisaoDeEvento? ler(Object? bruto) {
    if (bruto is! Map<String, dynamic>) return null;
    final rev = bruto['rev'];
    final texto = bruto['texto'];
    final origem = OrigemDaRevisaoDeEvento.deCodigo(bruto['origem']);
    final pai = bruto['pai'];
    final autor = bruto['autor'];
    final em = bruto['em'];
    final pendente = bruto['pendente'];
    final fixa = bruto['fixa'] ?? false;
    if (rev is! String ||
        revDeEnvio(rev) != rev ||
        texto is! String ||
        revDoConteudoDoEvento(texto) != rev ||
        origem == null ||
        (pai != null && (pai is! String || revDeEnvio(pai) != pai)) ||
        (autor != null && autor is! String) ||
        (em != null && em is! String) ||
        pendente is! bool ||
        fixa is! bool) {
      return null;
    }
    return RevisaoDeEvento(
      rev: rev,
      texto: texto,
      origem: origem,
      pai: pai as String?,
      autor: autor as String?,
      em: em as String?,
      pendente: pendente,
      fixa: fixa,
    );
  }
}

/// O histórico de um evento: as revisões, da mais antiga para a mais nova, e a
/// que a agenda está usando.
class HistoricoDoEvento {
  HistoricoDoEvento({
    required this.id,
    required this.atual,
    required this.revisoes,
  });

  final String id;

  /// O identificador da revisão em uso (a que corresponde ao `<id>.json`).
  String atual;

  final List<RevisaoDeEvento> revisoes;

  RevisaoDeEvento? buscar(String rev) =>
      revisoes.where((r) => r.rev == rev).firstOrNull;

  RevisaoDeEvento? get atualRevisao => buscar(atual);

  int pendentes() => revisoes.where((r) => r.pendente).length;

  /// Registra [nova] sem duplicar texto igual; quando [moveAtual], o ponteiro
  /// passa a ser o dela. Aplica os limites do histórico.
  void registrar(RevisaoDeEvento nova, {required bool moveAtual}) {
    final existente = buscar(nova.rev);
    if (existente != null) {
      if (moveAtual) existente.pendente = false;
    } else {
      revisoes.add(nova);
    }
    if (moveAtual) atual = nova.rev;
    limitar();
  }

  /// Mantém o histórico em [limiteDeRevisoesDoEvento], com cota de
  /// [limiteDePendentesPorAutorDoEvento] pendentes por autor e
  /// [limiteDePendentesDoEvento] pendentes no total. A revisão em uso e as
  /// fixadas não saem; as pendentes dos outros não são expulsas por um autor só
  /// (a mesma regra da cifra na ADR-0040). Se só sobram protegidas, o histórico
  /// passa do limite.
  void limitar() {
    while (true) {
      String? alvo;
      for (final RevisaoDeEvento r in revisoes) {
        if (!r.pendente || r.fixa || r.rev == atual) continue;
        final doAutor = revisoes
            .where((x) => x.pendente && x.autor == r.autor)
            .length;
        if (doAutor > limiteDePendentesPorAutorDoEvento) {
          alvo = r.rev;
          break;
        }
      }
      if (alvo == null) break;
      revisoes.removeWhere((r) => r.rev == alvo);
    }
    while (pendentes() > limiteDePendentesDoEvento) {
      final i = revisoes.indexWhere(
        (r) => r.pendente && !r.fixa && r.rev != atual,
      );
      if (i < 0) break;
      revisoes.removeAt(i);
    }
    while (revisoes.length > limiteDeRevisoesDoEvento) {
      final i = revisoes.indexWhere(
        (r) => r.rev != atual && !r.fixa && !r.pendente,
      );
      if (i < 0) break;
      revisoes.removeAt(i);
    }
  }

  Map<String, Object?> paraJson() => <String, Object?>{
    'schema_version': 1,
    'id': id,
    'atual': atual,
    'revisoes': <Map<String, Object?>>[
      for (final RevisaoDeEvento r in revisoes) r.paraJson(),
    ],
  };

  /// Lê um histórico e confere o que o modelo garante: [id] esperado, esquema,
  /// hashes, duplicatas e a revisão em uso.
  static HistoricoDoEvento? ler(String raw, {required String esperadoId}) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic> || json['schema_version'] != 1) {
        return null;
      }
      final id = json['id'];
      final atual = json['atual'];
      final brutas = json['revisoes'];
      if (id != esperadoId ||
          atual is! String ||
          revDeEnvio(atual) != atual ||
          brutas is! List<dynamic>) {
        return null;
      }
      final revisoes = <RevisaoDeEvento>[];
      for (final Object? bruta in brutas) {
        final revisao = RevisaoDeEvento.ler(bruta);
        if (revisao == null) return null;
        if (revisoes.any((r) => r.rev == revisao.rev)) return null;
        revisoes.add(revisao);
      }
      if (!revisoes.any((r) => r.rev == atual)) return null;
      return HistoricoDoEvento(id: id, atual: atual, revisoes: revisoes);
    } on FormatException {
      return null;
    }
  }
}

/// O arquivo `<base>/setlists/<id>.revs` de um evento.
class RepositorioDeRevisoesDoEvento {
  RepositorioDeRevisoesDoEvento({required this.diretorioBase});

  final String diretorioBase;

  String caminho(String id) {
    if (!idDeCifraValido(id)) {
      throw ArgumentError.value(id, 'id', 'id de evento inválido');
    }
    return '$diretorioBase/setlists/$id$extensaoDeRevisoesDoEvento';
  }

  Future<HistoricoDoEvento?> ler(String id) async {
    final arquivo = File(caminho(id));
    if (!await arquivo.exists()) return null;
    final h = HistoricoDoEvento.ler(
      await arquivo.readAsString(),
      esperadoId: id,
    );
    if (h == null) {
      throw FormatException(
        'histórico do evento $id corrompido ou com integridade quebrada',
      );
    }
    return h;
  }

  Future<void> salvar(HistoricoDoEvento historico) async {
    final arquivo = File(caminho(historico.id));
    final pasta = arquivo.parent;
    if (!await pasta.exists()) await pasta.create(recursive: true);
    await arquivo.writeAsString(jsonEncode(historico.paraJson()), flush: true);
  }

  Future<void> remover(String id) async {
    final arquivo = File(caminho(id));
    if (await arquivo.exists()) await arquivo.delete();
  }

  /// Garante o histórico do [atual] (o evento que a agenda usa): se ainda não
  /// existe, cria com ele como `anterior`; se uma edição local mudou o texto
  /// desde a última revisão, registra a edição como `local` e move a atual.
  Future<HistoricoDoEvento> garantirComEvento(
    EventoAgenda atual, {
    required String em,
  }) async {
    final textoAtual = eventoParaTexto(atual);
    final revAtual = revDoConteudoDoEvento(textoAtual);
    var h = await ler(atual.id);
    if (h == null) {
      h = HistoricoDoEvento(
        id: atual.id,
        atual: revAtual,
        revisoes: <RevisaoDeEvento>[
          RevisaoDeEvento(
            rev: revAtual,
            texto: textoAtual,
            origem: OrigemDaRevisaoDeEvento.anterior,
          ),
        ],
      );
      await salvar(h);
      return h;
    }
    if (h.atual != revAtual) {
      final existente = h.buscar(revAtual);
      if (existente == null) {
        h.registrar(
          RevisaoDeEvento(
            rev: revAtual,
            texto: textoAtual,
            origem: OrigemDaRevisaoDeEvento.local,
            pai: h.atual,
            em: em,
          ),
          moveAtual: true,
        );
      } else {
        existente.pendente = false;
        h.atual = revAtual;
        h.limitar();
      }
      await salvar(h);
    }
    return h;
  }
}

/// Lê (ou cria/sincroniza) o histórico do evento que a agenda usa, para a tela.
Future<HistoricoDoEvento> listarHistoricoDoEvento({
  required String baseDir,
  required EventoAgenda evento,
}) => RepositorioDeRevisoesDoEvento(
  diretorioBase: baseDir,
).garantirComEvento(evento, em: DateTime.now().toUtc().toIso8601String());

/// Torna a revisão [rev] a em uso do evento [id]: grava o evento pela ponte
/// (`salvarEventoAgenda`) e move o ponteiro do histórico, sem cópia. Devolve o
/// evento que passou a ser o atual.
Future<EventoAgenda> usarRevisaoDoEvento({
  required String baseDir,
  required String id,
  required String rev,
}) async {
  final repo = RepositorioDeRevisoesDoEvento(diretorioBase: baseDir);
  final h = await repo.ler(id);
  if (h == null) throw StateError('o evento $id não tem histórico');
  final revisao = h.buscar(rev);
  if (revisao == null) {
    throw StateError('a revisão $rev não está no histórico do evento $id');
  }
  final evento = EventoRecebido.ler(revisao.texto);
  if (evento == null || evento.id != id) {
    throw StateError('a revisão $rev não é um evento de $id');
  }
  final salvo = await salvarEventoAgenda(
    baseDir: baseDir,
    id: evento.id,
    nome: evento.nome,
    data: evento.data,
    tipo: evento.tipo,
    execucoes: evento.execucoes,
    participantes: evento.participantes,
  );
  revisao.pendente = false;
  h.atual = rev;
  h.limitar();
  await repo.salvar(h);
  return salvo;
}

/// Fixa ou solta a revisão [rev] do evento [id]. A fixa não sai pela poda nem
/// pelo apagar; soltar aplica os limites de novo. Devolve o histórico novo.
Future<HistoricoDoEvento> fixarRevisaoDoEvento({
  required String baseDir,
  required String id,
  required String rev,
  required bool fixa,
}) async {
  final repo = RepositorioDeRevisoesDoEvento(diretorioBase: baseDir);
  final h = await repo.ler(id);
  if (h == null) throw StateError('o evento $id não tem histórico');
  final revisao = h.buscar(rev);
  if (revisao == null) {
    throw StateError('a revisão $rev não está no histórico do evento $id');
  }
  revisao.fixa = fixa;
  h.limitar();
  await repo.salvar(h);
  return h;
}

/// Apaga a revisão [rev] do evento [id] por pedido do músico. A que está em uso
/// e a fixa não saem: o evento nunca fica sem a versão que usa.
Future<HistoricoDoEvento> apagarRevisaoDoEvento({
  required String baseDir,
  required String id,
  required String rev,
}) async {
  final repo = RepositorioDeRevisoesDoEvento(diretorioBase: baseDir);
  final h = await repo.ler(id);
  if (h == null) throw StateError('o evento $id não tem histórico');
  final revisao = h.buscar(rev);
  if (revisao == null) {
    throw StateError('a revisão $rev não está no histórico do evento $id');
  }
  if (rev == h.atual) {
    throw StateError('o evento em uso não se apaga: use outro antes');
  }
  if (revisao.fixa) {
    throw StateError('solte a revisão antes de apagá-la');
  }
  h.revisoes.removeWhere((r) => r.rev == rev);
  h.limitar();
  await repo.salvar(h);
  return h;
}
