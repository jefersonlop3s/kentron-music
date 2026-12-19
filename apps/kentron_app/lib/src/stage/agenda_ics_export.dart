import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';

/// Como o `.ics` é entregue ao usuário. Injetável: o teste da tela não abre
/// diálogo do sistema.
typedef SalvarIcs = Future<String?> Function(String conteudo);

/// O nome do arquivo, com a data — dois exports no mesmo dia não se
/// sobrescrevem.
String nomeDoIcs(DateTime quando) {
  String dois(int n) => n.toString().padLeft(2, '0');
  return 'agenda-${quando.year}-${dois(quando.month)}-${dois(quando.day)}.ics';
}

/// Salva o `.ics` onde o usuário escolher.
///
/// No **desktop** o diálogo nativo de salvar abre (`file_selector`); no
/// **celular** (onde o diálogo de salvar não está implementado) o arquivo é
/// gravado em `<raiz do app>/exports/` e a **folha de compartilhamento** do
/// sistema abre já com ele — dali o usuário manda para o Calendário, o e-mail ou
/// o Drive. Nota: no **iPad** a folha exige âncora (`sharePositionOrigin`); o
/// escopo atual são iPhone e Android.
Future<String?> salvarIcsPadrao(String conteudo) async {
  final nome = nomeDoIcs(DateTime.now());
  final temDialogo = Platform.isMacOS || Platform.isLinux || Platform.isWindows;
  if (temDialogo) {
    final destino = await getSaveLocation(
      suggestedName: nome,
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(
          label: 'iCalendar',
          extensions: <String>['ics'],
          uniformTypeIdentifiers: <String>['com.apple.ical.ics'],
        ),
      ],
    );
    if (destino == null) return null; // o usuário cancelou: nada a dizer
    await File(destino.path).writeAsString(conteudo);
    return destino.path;
  }
  final pasta = Directory('${raizDoApp()}/exports')
    ..createSync(recursive: true);
  final arquivo = File('${pasta.path}/$nome');
  await arquivo.writeAsString(conteudo);
  // Compartilhar é o caminho do celular para o calendário/e-mail; o arquivo
  // continua na pasta (o usuário pode reenviar depois).
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(arquivo.path, mimeType: 'text/calendar')],
      subject: nome,
    ),
  );
  return arquivo.path;
}
