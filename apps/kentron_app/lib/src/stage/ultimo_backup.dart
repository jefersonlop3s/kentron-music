import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Quando foi o último backup e se uma cópia dele já saiu do aparelho.
typedef UltimoBackup = ({DateTime quando, bool saiu});

/// A pasta dos backups: fica ao lado da biblioteca, na raiz do app.
String pastaDeBackupsDe(String dirDaBiblioteca) => kIsWeb
    // No navegador não há disco, e `Directory.parent` consulta a plataforma.
    ? '$dirDaBiblioteca/backups'
    : '${Directory(dirDaBiblioteca).parent.path}/backups';

/// Diz qual foi o último backup que saiu do aparelho. Mora na própria pasta:
/// apagar os backups apaga também o que se sabe deles.
File _marca(String pasta) => File('$pasta/ultima-copia.txt');

String _nome(String caminho) => caminho.split(RegExp(r'[/\\]')).last;

final RegExp _dataNoNome = RegExp(
  r'^backup-(\d{4})-(\d{2})-(\d{2})-(\d{2})(\d{2})(\d{2})\.zip$',
);

/// A hora em que o backup [nome] foi feito; `null` se o nome não diz.
DateTime? dataDoNome(String nome) {
  final m = _dataNoNome.firstMatch(nome);
  if (m == null) return null;
  final n = <int>[for (var i = 1; i <= 6; i++) int.parse(m[i]!)];
  return DateTime(n[0], n[1], n[2], n[3], n[4], n[5]);
}

/// O backup mais novo de [pasta], ou `null` se não há nenhum. Pasta que não se
/// lê também dá `null`: a frase vira “nenhum backup”, que leva a fazer um.
UltimoBackup? lerUltimoBackup(String pasta) {
  if (kIsWeb) return null;
  try {
    final dir = Directory(pasta);
    if (!dir.existsSync()) return null;
    ({DateTime quando, String nome})? novo;
    for (final arquivo in dir.listSync().whereType<File>()) {
      final nome = _nome(arquivo.path);
      if (!nome.toLowerCase().endsWith('.zip')) continue;
      final quando = dataDoNome(nome) ?? arquivo.lastModifiedSync();
      if (novo == null || quando.isAfter(novo.quando)) {
        novo = (quando: quando, nome: nome);
      }
    }
    if (novo == null) return null;
    final marca = _marca(pasta);
    return (
      quando: novo.quando,
      saiu: marca.existsSync() && marca.readAsStringSync().trim() == novo.nome,
    );
  } on FileSystemException {
    return null;
  }
}

/// Anota que uma cópia de [arquivo] saiu do aparelho.
void anotarCopiaFora(String pasta, String arquivo) =>
    _marca(pasta).writeAsStringSync('${_nome(arquivo)}\n');

/// “Último backup há 3 dias”, e que ele só existe aqui quando for o caso.
String fraseDoUltimoBackup(
  CoreL10n l10n,
  UltimoBackup? ultimo,
  DateTime agora,
) {
  if (ultimo == null) return l10n.backupNenhum;
  final dias = DateTime.utc(agora.year, agora.month, agora.day)
      .difference(
        DateTime.utc(
          ultimo.quando.year,
          ultimo.quando.month,
          ultimo.quando.day,
        ),
      )
      .inDays;
  final frase = l10n.backupUltimo(dias < 0 ? 0 : dias);
  return ultimo.saiu ? frase : l10n.backupUltimoSoAqui(frase);
}
