//! A seleção do backup sem widget nem disco: o padrão, o total e o nome.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/backup_arquivo.dart';
import 'package:kentron_app/src/stage/backup_selecao.dart';
import 'package:share_plus/share_plus.dart';

ItemDeBackupVisto item(String categoria, String caminho, int bytes) =>
    ItemDeBackupVisto(
      categoria: categoria,
      nome: caminho,
      caminho: caminho,
      bytes: BigInt.from(bytes),
    );

void main() {
  test(
    'o padrão marca texto, agenda, pessoas e gravações; stems ficam de fora',
    () {
      final itens = <ItemDeBackupVisto>[
        item(categoriaTexto, 'obra-a', 100),
        item(categoriaAgenda, 'setlists/culto.json', 200),
        item(categoriaPessoas, arquivoDasPessoas, 50),
        item(categoriaStem, 'stems/h1', 3_000),
        item(categoriaAudio, 'audio/obra-a/g.wav', 4_000),
      ];
      expect(selecaoPadrao(itens), <String>{
        'obra-a',
        'setlists/culto.json',
        arquivoDasPessoas,
        'audio/obra-a/g.wav',
      });
    },
  );

  test('só a escolha de um destino conta como cópia fora do app', () {
    expect(destinoDoCompartilhamento(ShareResultStatus.success), isNotNull);
    expect(destinoDoCompartilhamento(ShareResultStatus.dismissed), isNull);
    expect(destinoDoCompartilhamento(ShareResultStatus.unavailable), isNull);
  });

  test('o total é só do que está marcado', () {
    final itens = <ItemDeBackupVisto>[
      item(categoriaTexto, 'obra-a', 100),
      item(categoriaAgenda, 'setlists/culto.json', 200),
      item(categoriaStem, 'stems/h1', 3_000),
    ];
    expect(
      totalMarcado(itens, <String>{'obra-a', 'stems/h1'}),
      BigInt.from(3_100),
    );
    expect(totalMarcado(itens, <String>{}), BigInt.zero);
  });

  test('tamanho legível muda de unidade e arredonda', () {
    expect(formatarBytes(BigInt.from(512)), '512 B');
    expect(formatarBytes(BigInt.from(1024)), '1 KB');
    expect(formatarBytes(BigInt.from(1536 * 1024)), '1.5 MB');
    expect(formatarBytes(BigInt.from(12 * 1024 * 1024)), '12 MB');
    expect(formatarBytes(BigInt.from(2 * 1024 * 1024 * 1024)), '2 GB');
  });

  test('o nome do backup carrega a data e não sobrescreve o anterior', () {
    final nome = nomeDoBackup(DateTime(2026, 12, 11, 3, 7, 9));
    expect(nome, 'backup-2026-12-11-030709.zip');
  });
}
