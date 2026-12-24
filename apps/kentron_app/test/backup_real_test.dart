//! O Backup com a **ponte de verdade** (ADR-0040, fatia 5): o `.zip` leva o
//! histórico de revisões da cifra, a restauração num aparelho novo **recria o
//! índice da biblioteca** (`library.json`, que o backup não leva) e uma obra que
//! o app não abriria fica de fora sem derrubar as outras. O dublê da tela
//! (`backup_page_test.dart`) prova o que a tela faz com o que recebe; este prova
//! que o que o núcleo devolve é o que a tela espera.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';

import 'suporte/ponte_real.dart';

const _primeira = '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n';
const _segunda = '{title: Santo}\n{key: D}\n\n[Verso]\n[D]Santo\n';

void main() {
  setUpAll(abrirPonteReal);

  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-backup-real');
  });

  tearDown(() async {
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<String> obraComHistorico(String origem) async {
    for (final texto in <String>[_primeira, _segunda]) {
      await salvarNaBiblioteca(
        baseDir: origem,
        id: 'santo',
        chordpro: texto,
        origem: OrigemDaCifra.colada,
      );
    }
    return origem;
  }

  test(
    'o backup leva o histórico e a restauração o devolve num aparelho novo',
    () async {
      final origem = await obraComHistorico('${temp.path}/origem');
      final catalogo = await backupSelecionar(baseDir: origem);
      expect(
        catalogo.any((i) => i.categoria == 'texto' && i.nome == 'Santo'),
        isTrue,
        reason: 'o catálogo usa o título da obra, não o id técnico',
      );
      final zip = '${temp.path}/backup.zip';
      await backupCriar(
        baseDir: origem,
        destino: zip,
        marcados: const <String>['santo'],
      );

      final novo = '${temp.path}/aparelho-novo';
      final previa = await backupConferir(baseDir: novo, arquivo: zip);
      expect(previa.podeAplicar, isTrue);
      expect(previa.obrasRecusadas, isEmpty);

      final r = await backupAplicar(
        baseDir: novo,
        arquivo: zip,
        substituir: const <String>[],
      );
      expect(r.recusadas, isEmpty);
      expect(r.foraDoIndice, isEmpty);
      expect(r.indexadas, <String>['santo']);

      // A prova que importa: a biblioteca do aparelho novo abre...
      final lista = await listarBiblioteca(baseDir: novo);
      expect(lista.map((o) => o.id), <String>['santo']);
      // ...e o histórico voltou inteiro, com a revisão em uso do backup.
      final volta = await listarRevisoesDaCifra(baseDir: novo, id: 'santo');
      final antes = await listarRevisoesDaCifra(baseDir: origem, id: 'santo');
      expect(volta.revisoes.length, 2);
      expect(
        volta.revisoes.map((r) => r.rev).toList(),
        antes.revisoes.map((r) => r.rev).toList(),
      );
      expect(volta.emUso, antes.emUso);
    },
  );

  test('uma obra que o app não abre fica de fora e as outras voltam', () async {
    final origem = await obraComHistorico('${temp.path}/origem');
    // Uma pasta que parece obra mas o núcleo recusa: o backup a leva (é só um recorte).
    File('$origem/quebrada/meta.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('isto nao e um bundle');
    File('$origem/quebrada/song.cho').writeAsStringSync('{title: Quebrada}');
    final zip = '${temp.path}/backup.zip';
    await backupCriar(
      baseDir: origem,
      destino: zip,
      marcados: const <String>['santo', 'quebrada'],
    );

    final novo = '${temp.path}/aparelho-novo';
    final previa = await backupConferir(baseDir: novo, arquivo: zip);
    expect(previa.podeAplicar, isTrue, reason: 'o backup em si está inteiro');
    expect(previa.obrasRecusadas.map((o) => o.obra), <String>['quebrada']);
    expect(previa.obrasRecusadas.single.motivo, isNotEmpty);

    final r = await backupAplicar(
      baseDir: novo,
      arquivo: zip,
      substituir: const <String>[],
    );
    expect(r.recusadas.map((o) => o.obra), <String>['quebrada']);
    expect(Directory('$novo/quebrada').existsSync(), isFalse);
    // A biblioteca segue abrindo, só com a obra boa.
    final lista = await listarBiblioteca(baseDir: novo);
    expect(lista.map((o) => o.id), <String>['santo']);
  });
  test(
    'restauração parcial aplica só o item escolhido e a prévia lista os itens',
    () async {
      final origem = '${temp.path}/origem';
      await salvarNaBiblioteca(
        baseDir: origem,
        id: 'santo',
        chordpro: _primeira,
        origem: OrigemDaCifra.colada,
      );
      await salvarNaBiblioteca(
        baseDir: origem,
        id: 'outra',
        chordpro: '{title: Outra}\n{key: G}\n\n[Verso]\n[G]Outra\n',
        origem: OrigemDaCifra.digitada,
      );
      final zip = '${temp.path}/backup.zip';
      await backupCriar(
        baseDir: origem,
        destino: zip,
        marcados: const <String>['santo', 'outra'],
      );

      final novo = '${temp.path}/aparelho-novo';
      final previa = await backupConferir(baseDir: novo, arquivo: zip);
      expect(previa.podeAplicar, isTrue);
      expect(
        previa.itens.map((i) => i.chave),
        containsAll(<String>['obra:santo', 'obra:outra']),
      );
      expect(
        previa.itens.map((i) => i.nome),
        containsAll(<String>['Santo', 'Outra']),
      );

      final r = await backupAplicar(
        baseDir: novo,
        arquivo: zip,
        selecionar: const <String>['obra:santo'],
        substituir: const <String>[],
      );
      expect(r.escritos.any((c) => c.startsWith('santo/')), isTrue);
      expect(r.escritos.any((c) => c.startsWith('outra/')), isFalse);
      expect(Directory('$novo/outra').existsSync(), isFalse);

      final lista = await listarBiblioteca(baseDir: novo);
      expect(lista.map((o) => o.id), <String>['santo']);
    },
  );
}
