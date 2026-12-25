import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';

/// O filtro do `.zip` de backup no seletor: extensão para Android/desktop e o
/// UTI do ZIP para iOS/macOS (`file_selector_ios` exige `uniformTypeIdentifiers`).
const XTypeGroup tipoDeBackup = XTypeGroup(
  label: 'Backup Kentron',
  extensions: <String>['zip'],
  uniformTypeIdentifiers: <String>['public.zip-archive'],
);

/// Abre o seletor de arquivo do sistema para escolher um backup `.zip` que
/// esteja no armazenamento local (Downloads, Drive, outro aparelho…).
///
/// Injetável no `BackupPage` para o teste da tela não abrir o diálogo do sistema.
typedef EscolherArquivoDeBackup = Future<String?> Function();

/// Para onde a cópia foi: um [caminho] que a pessoa escolheu, ou `null` quando
/// a folha do sistema entregou o arquivo a outro app (não dá para saber se ele
/// guardou, e a tela diz isso).
typedef DestinoDaCopia = ({String? caminho});

/// Como uma cópia do backup sai da pasta privada do app. `null` = a pessoa
/// cancelou, e o backup continua só no app. Injetável no teste.
typedef SalvarCopiaDeBackup =
    Future<DestinoDaCopia?> Function({
      required String arquivo,
      required String nome,
    });

/// Escolha padrão: o `file_selector` devolve o caminho local do `.zip` (ou o
/// cache do arquivo escolhido no Android/iOS), que o núcleo lê como qualquer
/// arquivo. `null` = o usuário cancelou.
Future<String?> escolherArquivoDeBackupPadrao() async {
  final arquivo = await openFile(
    acceptedTypeGroups: const <XTypeGroup>[tipoDeBackup],
  );
  return arquivo?.path;
}

/// Salva uma cópia do backup fora da pasta privada do app.
///
/// No **desktop** abre o diálogo nativo de salvar; no **celular** abre a folha
/// do sistema com o `.zip` (Arquivos, Drive, e-mail…), porque a pasta de
/// backups do app não aparece no gerenciador de arquivos. `null` = cancelou.
Future<DestinoDaCopia?> salvarCopiaDeBackupPadrao({
  required String arquivo,
  required String nome,
}) async {
  final temDialogo = Platform.isMacOS || Platform.isLinux || Platform.isWindows;
  if (temDialogo) {
    final destino = await getSaveLocation(
      suggestedName: nome,
      acceptedTypeGroups: const <XTypeGroup>[tipoDeBackup],
    );
    if (destino == null) return null;
    final origem = File(arquivo);
    // Escolher o próprio arquivo não tira nada do app.
    if (origem.absolute.path == File(destino.path).absolute.path) return null;
    await origem.copy(destino.path);
    return (caminho: destino.path);
  }
  final resposta = await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(arquivo, mimeType: 'application/zip')],
      subject: nome,
    ),
  );
  return destinoDoCompartilhamento(resposta.status);
}

/// Só `success` quer dizer que a pessoa escolheu um destino. Sem resposta do
/// sistema (`unavailable`) a tela não afirma que a cópia saiu.
DestinoDaCopia? destinoDoCompartilhamento(ShareResultStatus status) =>
    status == ShareResultStatus.success ? (caminho: null) : null;
