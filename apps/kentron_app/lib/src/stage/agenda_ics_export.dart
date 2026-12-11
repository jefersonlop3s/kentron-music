import 'dart:io';

import 'package:file_selector/file_selector.dart';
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
/// **celular** (onde o diálogo de salvar não está implementado) o arquivo vai
/// para `<raiz do app>/exports/` e a tela diz o caminho — importar no calendário
/// fica a um toque no gerenciador de arquivos. Ser transparente sobre isso é
/// melhor que um botão que não faz nada.
Future<String?> salvarIcsPadrao(String conteudo) async {
  final nome = nomeDoIcs(DateTime.now());
  final temDialogo = Platform.isMacOS || Platform.isLinux || Platform.isWindows;
  if (temDialogo) {
    final destino = await getSaveLocation(
      suggestedName: nome,
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'iCalendar', extensions: <String>['ics']),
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
  return arquivo.path;
}
