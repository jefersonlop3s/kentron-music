import 'package:kentron_app/src/stage/ajuste_local.dart';

/// Sem uso por tantos dias, os stems entram no “Liberar espaço”.
const int kDiasDeStemParado = 60;

/// Quando os stems de cada gravação foram abertos no Estudo pela última vez, para
/// a tela de Stems saber o que está parado. Fica só neste aparelho, no
/// `ajustes.json`.
///
/// Sem [raiz] vale só enquanto o app está aberto. É assim nos testes, que não
/// podem escrever na pasta de quem os roda.
class UsoDosStems {
  UsoDosStems({this.raiz, DateTime Function() agora = DateTime.now})
    : _agora = agora {
    final lido = raiz == null ? null : lerAjuste(_chave, raiz: raiz);
    if (lido is Map<String, dynamic>) {
      _desde = DateTime.tryParse('${lido['desde']}');
      if (lido['usos'] case final Map<String, dynamic> usos) {
        for (final MapEntry(:key, :value) in usos.entries) {
          if (DateTime.tryParse('$value') case final quando?) {
            _usos[key] = quando;
          }
        }
      }
    }
    if (_desde != null) return;
    _desde = _agora();
    _gravar();
  }

  static const String _chave = 'stems_usados';

  final String? raiz;
  final DateTime Function() _agora;
  final Map<String, DateTime> _usos = <String, DateTime>{};

  /// Desde quando o app anota. O uso de antes disso ninguém sabe.
  DateTime? _desde;

  void usou(String hash) {
    _usos[hash] = _agora();
    _gravar();
  }

  /// O último uso anotado; `null` quando o app não viu nenhum.
  DateTime? ultimoUso(String hash) => _usos[hash];

  /// Há quantos dias os stems de [hash] estão parados, sem afirmar o que o app
  /// não viu: sem uso anotado, conta da separação ou do começo da anotação, o
  /// que for mais novo.
  int diasParado(String hash, {DateTime? separadoEm}) {
    var desde = _desde!;
    if (_usos[hash] case final uso?) {
      desde = uso;
    } else if (separadoEm != null && separadoEm.isAfter(desde)) {
      desde = separadoEm;
    }
    return diasDesde(desde, _agora());
  }

  void _gravar() {
    if (raiz == null) return;
    try {
      gravarAjuste(_chave, <String, Object?>{
        'desde': _desde?.toIso8601String(),
        'usos': <String, String>{
          for (final MapEntry(:key, :value) in _usos.entries)
            key: value.toIso8601String(),
        },
      }, raiz: raiz);
    } on Object {
      // Perder a anotação não vale interromper quem vai estudar.
    }
  }
}

/// Dias de calendário entre [antes] e [agora]: ontem à noite é um dia.
int diasDesde(DateTime antes, DateTime agora) => DateTime.utc(
  agora.year,
  agora.month,
  agora.day,
).difference(DateTime.utc(antes.year, antes.month, antes.day)).inDays;

/// As do app inteiro. O `main` troca por uma que grava.
UsoDosStems usoDosStems = UsoDosStems();
