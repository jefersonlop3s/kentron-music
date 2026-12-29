import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';

/// As categorias que o catálogo do núcleo usa (ADR-0034).
///
/// O `caminho` de cada item é a **chave** da seleção: é o que o manifesto
/// registra e o que a restauração compara.
const String categoriaTexto = 'texto';
const String categoriaAgenda = 'agenda';
const String categoriaPessoas = 'pessoas';
const String categoriaStem = 'stem';
const String categoriaAudio = 'audio';

/// O caminho das pessoas e formações no backup.
const String arquivoDasPessoas = 'comunidade.json';

const List<String> categoriasDoBackup = <String>[
  categoriaTexto,
  categoriaAgenda,
  categoriaPessoas,
  categoriaStem,
  categoriaAudio,
];

/// As três partes que a pessoa liga e desliga na tela de Backup.
enum ParteDoBackup {
  leve(<String>{categoriaTexto, categoriaAgenda, categoriaPessoas}),
  gravacoes(<String>{categoriaAudio}),
  stems(<String>{categoriaStem});

  const ParteDoBackup(this.categorias);
  final Set<String> categorias;

  List<ItemDeBackupVisto> de(List<ItemDeBackupVisto> itens) => itens
      .where((item) => categorias.contains(item.categoria))
      .toList(growable: false);
}

String rotuloDaCategoria(CoreL10n l10n, String categoria) =>
    switch (categoria) {
      categoriaTexto => l10n.backupCategoriaTexto,
      categoriaAgenda => l10n.backupCategoriaAgenda,
      categoriaPessoas => l10n.backupCategoriaPessoas,
      categoriaStem => l10n.backupCategoriaStem,
      categoriaAudio => l10n.backupCategoriaAudio,
      _ => categoria,
    };

/// O padrão da ADR-0034 (emenda 1): **texto, agenda, pessoas e gravações
/// marcados**, stems desmarcados. A gravação mora dentro do app no celular e não
/// pode ser perdida por esquecimento; o stem pesa e se separa de novo.
Set<String> selecaoPadrao(List<ItemDeBackupVisto> itens) => <String>{
  for (final item in itens)
    if (item.categoria == categoriaTexto ||
        item.categoria == categoriaAgenda ||
        item.categoria == categoriaPessoas ||
        item.categoria == categoriaAudio)
      item.caminho,
};

/// O "total estimado antes de gerar" — soma só do que está marcado.
///
/// O núcleo expõe `u64` como `BigInt`, então a soma não perde precisão no Dart.
BigInt totalMarcado(List<ItemDeBackupVisto> itens, Set<String> marcados) =>
    itens
        .where((item) => marcados.contains(item.caminho))
        .fold(BigInt.zero, (soma, item) => soma + item.bytes);

/// Tamanho legível para a tela. Sem casa decimal quando o número é inteiro
/// (`12 MB`), com uma quando não é: `1.4 MB`, ou `1,4 MB` quando [idioma] pede.
String formatarBytes(BigInt bytes, [String? idioma]) {
  String umaCasa(double valor) =>
      idioma == null ? valor.toStringAsFixed(1) : comUmaCasa(valor, idioma);
  if (bytes < BigInt.from(1024)) return '${bytes.toInt()} B';
  final b = bytes.toDouble();
  if (b < 1024 * 1024) return '${(b / 1024).round()} KB';
  if (b < 1024 * 1024 * 1024) {
    final valor = b / (1024 * 1024);
    final inteiro = valor.round();
    return (valor - inteiro).abs() < 0.05
        ? '$inteiro MB'
        : '${umaCasa(valor)} MB';
  }
  final valor = b / (1024 * 1024 * 1024);
  final inteiro = valor.round();
  return (valor - inteiro).abs() < 0.05
      ? '$inteiro GB'
      : '${umaCasa(valor)} GB';
}

/// O nome do arquivo do backup: `backup-AAAA-MM-DD-HHMMSS.zip`.
///
/// A data entra no **nome** porque o usuário vive com vários backups na pasta e
/// `backup.zip` sobrescreveria o anterior sem perguntar.
String nomeDoBackup(DateTime quando) {
  String dois(int n) => n.toString().padLeft(2, '0');
  final data =
      '${quando.year}-${dois(quando.month)}-${dois(quando.day)}'
      '-${dois(quando.hour)}${dois(quando.minute)}${dois(quando.second)}';
  return 'backup-$data.zip';
}
