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

/// Como uma cópia do backup sai da pasta privada do app. Injetável no teste.
typedef SalvarCopiaDeBackup =
    Future<String?> Function({required String arquivo, required String nome});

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
Future<String?> salvarCopiaDeBackupPadrao({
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
    if (origem.absolute.path != File(destino.path).absolute.path) {
      await origem.copy(destino.path);
    }
    return destino.path;
  }
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(arquivo, mimeType: 'application/zip')],
      subject: nome,
    ),
  );
  return arquivo;
}
