import 'package:kentron_app/src/stage/ajuste_local.dart';

/// Uma música que a pessoa abriu neste aparelho.
class UltimaAberta {
  const UltimaAberta({required this.id, required this.quando, this.estudoEm});

  final String id;
  final DateTime quando;

  /// Onde o Estudo parou. `null` quando a última coisa aberta foi a cifra.
  final Duration? estudoEm;

  Map<String, Object?> _json() => <String, Object?>{
    'id': id,
    'quando': quando.toIso8601String(),
    if (estudoEm case final em?) 'estudo_s': em.inSeconds,
  };

  static UltimaAberta? _de(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final id = json['id'];
    final quando = DateTime.tryParse('${json['quando']}');
    if (id is! String || quando == null) return null;
    final segundos = json['estudo_s'];
    return UltimaAberta(
      id: id,
      quando: quando,
      estudoEm: segundos is int ? Duration(seconds: segundos) : null,
    );
  }
}

/// As últimas músicas abertas, da mais nova para a mais antiga: é o “Continuar”
/// do Início (ADR-0056, emenda 1). Fica só neste aparelho, no `ajustes.json`.
///
/// Sem [raiz] vale só enquanto o app está aberto. É assim nos testes, que não
/// podem escrever na pasta de quem os roda.
class UltimasAbertas {
  UltimasAbertas({this.raiz}) {
    if (raiz == null) return;
    final salvas = lerAjuste(_chave, raiz: raiz);
    if (salvas is List) {
      _lista.addAll(salvas.map(UltimaAberta._de).nonNulls);
    }
  }

  static const String _chave = 'ultimas_abertas';

  /// Mais do que o Início mostra: cobre músicas que saíram da biblioteca.
  static const int _maximo = 10;

  final String? raiz;
  final List<UltimaAberta> _lista = <UltimaAberta>[];

  List<UltimaAberta> get lista => List<UltimaAberta>.unmodifiable(_lista);

  void abriu(String id, {Duration? estudoEm, DateTime? quando}) {
    final parou = estudoEm != null && estudoEm.inSeconds > 0;
    _lista
      ..removeWhere((aberta) => aberta.id == id)
      ..insert(
        0,
        UltimaAberta(
          id: id,
          quando: quando ?? DateTime.now(),
          estudoEm: parou ? estudoEm : null,
        ),
      );
    if (_lista.length > _maximo) _lista.removeLast();
    if (raiz == null) return;
    try {
      gravarAjuste(
        _chave,
        <Object>[for (final aberta in _lista) aberta._json()],
        raiz: raiz,
      );
    } on Object {
      // Perder o “Continuar” não vale interromper quem está lendo a cifra.
    }
  }
}

/// As do app inteiro. O `main` troca por uma que grava.
UltimasAbertas ultimasAbertas = UltimasAbertas();
