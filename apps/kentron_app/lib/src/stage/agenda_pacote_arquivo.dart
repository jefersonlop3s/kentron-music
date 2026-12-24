import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:share_plus/share_plus.dart';

/// Como o pacote de agenda (`.zip`) é entregue ao usuário. Injetável: o teste da
/// tela não abre diálogo do sistema nem a folha de compartilhamento.
typedef SalvarPacoteAgenda =
    Future<String?> Function({
      required String nome,
      required Future<void> Function(String destino) gerar,
      String? texto,
    });

/// Tira os acentos das letras portuguesas/espanholas comuns antes do slug: o
/// nome do arquivo diz "manha", não "manh".
String _semAcento(String texto) {
  const mapa = <String, String>{
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
    'ñ': 'n',
  };
  final saida = StringBuffer();
  for (final caractere in texto.toLowerCase().split('')) {
    saida.write(mapa[caractere] ?? caractere);
  }
  return saida.toString();
}

/// O nome do arquivo do pacote: `agenda-<slug>[-<data do evento>].zip`.
///
/// Com data no nome, dois eventos de mesmo nome não se sobrescrevem no diálogo
/// de salvar; sem data, o relógio entra para o nome não colidir.
String nomeDoPacoteAgenda(EventoAgenda evento, DateTime quando) {
  final slug = _semAcento(
    evento.nome,
  ).replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  final base = slug.isEmpty ? 'agenda' : 'agenda-$slug';
  final data = (evento.data ?? '').trim();
  if (data.isNotEmpty) return '$base-$data.zip';
  String dois(int n) => n.toString().padLeft(2, '0');
  return '$base-${quando.year}${dois(quando.month)}${dois(quando.day)}.zip';
}

/// Salva/compartilha o pacote de agenda.
///
/// No **desktop** o diálogo nativo de salvar abre (`file_selector`) e o ZIP é
/// gerado no destino escolhido; no **celular** o arquivo é gerado em
/// `<raiz do app>/exports/` e a folha de compartilhamento do sistema abre com
/// ele (WhatsApp, e-mail, Drive…). Cancelar o diálogo não chama [gerar]: nada é
/// gerado nem dito.
Future<String?> salvarPacotePadrao({
  required String nome,
  required Future<void> Function(String destino) gerar,
  String? texto,
}) async {
  final temDialogo = Platform.isMacOS || Platform.isLinux || Platform.isWindows;
  if (temDialogo) {
    final destino = await getSaveLocation(
      suggestedName: nome,
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(
          label: 'Agenda Kentron',
          extensions: <String>['zip'],
          uniformTypeIdentifiers: <String>['public.zip-archive'],
        ),
      ],
    );
    if (destino == null) return null;
    await gerar(destino.path);
    return destino.path;
  }
  final pasta = Directory('${raizDoApp()}/exports')
    ..createSync(recursive: true);
  final arquivo = File('${pasta.path}/$nome');
  await gerar(arquivo.path);
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(arquivo.path, mimeType: 'application/zip')],
      subject: nome,
      text: texto,
    ),
  );
  return arquivo.path;
}

/// Escolhe um pacote `.zip` de agenda para importar. `null` = cancelou.
Future<String?> abrirPacotePadrao() async {
  final arquivo = await openFile(
    acceptedTypeGroups: const <XTypeGroup>[
      XTypeGroup(
        label: 'Agenda Kentron',
        extensions: <String>['zip', 'ics'],
        uniformTypeIdentifiers: <String>[
          'public.zip-archive',
          'com.apple.ical.ics',
        ],
      ),
    ],
  );
  return arquivo?.path;
}
