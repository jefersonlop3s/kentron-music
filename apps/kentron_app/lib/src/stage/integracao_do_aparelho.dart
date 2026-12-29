import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// Canal nativo `kentron/nativo`: contatos/calendário no Android (Kotlin em
/// `MainActivity.kt`) e no iOS (`AppDelegate.swift`); desktop/navegador não
/// implementam e respondem com falha explícita em vez de fingir sucesso. A tela
/// acesa (`tela_acesa.dart`) usa o mesmo canal e vale também no macOS
/// (`MainFlutterWindow.swift`).
const MethodChannel canalNativo = MethodChannel('kentron/nativo');

class ContatoDoAparelho {
  const ContatoDoAparelho({
    required this.nome,
    this.telefones = const <String>[],
    this.emails = const <String>[],
  });

  final String nome;
  final List<String> telefones;
  final List<String> emails;
}

/// Abre o picker nativo de contato (Android/iOS) e devolve o contato escolhido;
/// `null` = cancelado. Não lê a agenda de contatos inteira.
Future<ContatoDoAparelho?> escolherContatoDoAparelho() async {
  if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
    throw UnsupportedError(
      'contatos do aparelho disponíveis só no Android e no iOS',
    );
  }
  final dados = await canalNativo.invokeMapMethod<String, Object?>(
    'escolherContato',
  );
  if (dados == null) return null;
  final nome = (dados['nome'] as String? ?? '').trim();
  if (nome.isEmpty) return null;
  List<String> lista(Object? bruto) => bruto is List
      ? bruto
            .map((Object? v) => '$v'.trim())
            .where((String v) => v.isNotEmpty)
            .toList(growable: false)
      : const <String>[];
  return ContatoDoAparelho(
    nome: nome,
    telefones: lista(dados['telefones']),
    emails: lista(dados['emails']),
  );
}

/// Abre o calendário do aparelho já com o evento preenchido (`ACTION_INSERT`
/// no Android; EventKit no iOS). Sem OAuth.
Future<bool> adicionarEventoNoCalendario({
  required String titulo,
  required String descricao,
  required bool diaInteiro,
  int? inicioMs,
  int? fimMs,
}) async {
  if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
    throw UnsupportedError(
      'calendário do aparelho disponível só no Android e no iOS',
    );
  }
  final ok = await canalNativo
      .invokeMethod<bool>('adicionarAoCalendario', <String, Object?>{
        'titulo': titulo,
        'descricao': descricao,
        'diaInteiro': diaInteiro,
        'inicioMs': inicioMs,
        'fimMs': fimMs,
      });
  return ok ?? false;
}

/// Avista o Dart quando chega um `.ics` com o app já aberto (`onNewIntent` no
/// Android). O texto é buscado por [consumirIcsRecebidoDoAparelho]; isto só
/// acorda a tela para consumir e importar.
void ouvirIcsRecebidoDoAparelho(void Function() aoReceber) {
  if (kIsWeb || !Platform.isAndroid) return;
  canalNativo.setMethodCallHandler((MethodCall call) async {
    if (call.method == 'icsRecebido') aoReceber();
    return null;
  });
}

/// Consome um `.ics` recebido por compartilhamento/abertura no Android
/// (`ACTION_VIEW`/`ACTION_SEND`), se houver; `null` quando nada chegou. O texto
/// ainda passa pelo validador de marcador do núcleo.
Future<String?> consumirIcsRecebidoDoAparelho() async {
  if (kIsWeb || !Platform.isAndroid) return null;
  try {
    final texto = await canalNativo.invokeMethod<String>('consumirIcsRecebido');
    if (texto == null || texto.trim().isEmpty) return null;
    return texto;
  } on MissingPluginException {
    return null;
  }
}
