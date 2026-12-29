//! O que o aparelho faz com o que a banda mandou (ADR-0039 §5), sobre a ponte e
//! a biblioteca de verdade: obra nova entra com o texto como veio, a igual não
//! muda nada, a diferente **fica retida** (a biblioteca não é tocada) e o evento
//! só entra com as obras dele.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';

import 'suporte/ponte_real.dart';

const _santo =
    '{title: Santo}\n{artist: Autor}\n{lyrics_source: hinário do grupo}\n'
    '{lyrics_scope: grupo}\n{key: C}\n\n[C]Santo, santo, [G]santo\n';
const _outro = '{title: Santo}\n{key: D}\n\n[D]Santo, santo\n';

EnvioDeCifra _envio(
  TipoDeEnvio tipo,
  String id,
  String conteudo, {
  int n = 1,
}) => EnvioDeCifra(
  n: n,
  tipo: tipo,
  id: id,
  conteudo: conteudo,
  autor: 'k-ana',
  emMs: 0,
  bytes: conteudo.length,
);

void main() {
  setUpAll(abrirPonteReal);

  late Directory raiz;
  late String remetente;
  late String receptor;
  late AplicadorDeCifras aplicador;

  setUp(() async {
    raiz = await Directory.systemTemp.createTemp('cifras-recebidas-');
    remetente = (await Directory('${raiz.path}/remetente').create()).path;
    receptor = (await Directory('${raiz.path}/receptor').create()).path;
    aplicador = AplicadorDeCifras(diretorioBase: receptor);
  });

  tearDown(() async {
    await raiz.delete(recursive: true);
  });

  /// O texto que o remetente mandaria: o que a biblioteca dele devolve.
  Future<String> textoDoRemetente(String id, String cho) async {
    await salvarNaBiblioteca(baseDir: remetente, id: id, chordpro: cho);
    return carregarDaBiblioteca(baseDir: remetente, id: id);
  }

  Future<List<String>> idsDoReceptor() async => (await listarBiblioteca(
    baseDir: receptor,
  )).map((SongSummary o) => o.id).toList();

  group('a obra', () {
    test('que o aparelho não tem entra com o texto como veio', () async {
      final texto = await textoDoRemetente('santo', _santo);
      final r = await aplicador.aplicar(
        _envio(TipoDeEnvio.obra, 'santo', texto),
      );
      expect(r.destino, DestinoDoRecebido.nova);
      expect(await idsDoReceptor(), <String>['santo']);
      expect(
        await carregarDaBiblioteca(baseDir: receptor, id: 'santo'),
        texto,
        reason: 'byte a byte: o que o remetente mandou é o que ficou',
      );
    });

    test('a origem e o escopo da letra chegam, e o portão de publicação '
        'continua fechado para quem recebeu', () async {
      final texto = await textoDoRemetente('santo', _santo);
      expect(
        texto,
        contains('lyrics_scope'),
        reason: 'o escopo viaja no texto',
      );
      expect(texto, contains('grupo'));
      await aplicador.aplicar(_envio(TipoDeEnvio.obra, 'santo', texto));
      final guardado = await carregarDaBiblioteca(
        baseDir: receptor,
        id: 'santo',
      );
      expect(guardado, contains('lyrics_scope'));
      await expectLater(
        podePublicar(input: guardado),
        throwsA(anything),
        reason: 'escopo "grupo" não vai para publicação, nem em quem recebeu',
      );
    });

    test('igual: nada muda', () async {
      final texto = await textoDoRemetente('santo', _santo);
      await aplicador.aplicar(_envio(TipoDeEnvio.obra, 'santo', texto));
      final r = await aplicador.aplicar(
        _envio(TipoDeEnvio.obra, 'santo', texto, n: 2),
      );
      expect(r.destino, DestinoDoRecebido.igual);
      expect(await idsDoReceptor(), <String>['santo']);
    });

    test('diferente: fica retida e a biblioteca não é tocada', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      final dele = await carregarDaBiblioteca(baseDir: receptor, id: 'santo');
      final texto = await textoDoRemetente('santo', _santo);
      expect(texto, isNot(dele), reason: 'a pré-condição do teste');

      final r = await aplicador.aplicar(
        _envio(TipoDeEnvio.obra, 'santo', texto),
      );
      expect(r.destino, DestinoDoRecebido.retida);
      expect(
        await carregarDaBiblioteca(baseDir: receptor, id: 'santo'),
        dele,
        reason: 'o que o músico tem não é trocado sem ele ver',
      );
    });

    test('uma falha ao gravar vira recusa, e nada fica pela metade', () async {
      final falho = AplicadorDeCifras(
        diretorioBase: receptor,
        receber:
            ({
              required baseDir,
              required id,
              required chordpro,
              required autor,
              hash,
              pai,
              required aceitarAtualizacao,
            }) async => throw StateError('disco cheio'),
      );
      final texto = await textoDoRemetente('santo', _santo);
      final r = await falho.aplicar(_envio(TipoDeEnvio.obra, 'santo', texto));
      expect(r.destino, DestinoDoRecebido.recusada);
      expect(r.erro, contains('disco cheio'));
      expect(await idsDoReceptor().catchError((_) => <String>[]), isEmpty);
    });

    test(
      'um id que escaparia da pasta é recusado antes de tocar o disco',
      () async {
        final r = await aplicador.aplicar(
          _envio(TipoDeEnvio.obra, '../fora', _santo),
        );
        expect(r.destino, DestinoDoRecebido.recusada);
        expect(
          raiz
              .listSync()
              .map((e) => e.path.split(RegExp(r'[/\\]')).last)
              .toSet(),
          <String>{'remetente', 'receptor'},
          reason: 'nada foi criado fora da pasta do aparelho',
        );
        expect(Directory('$receptor/../fora').existsSync(), isFalse);
      },
    );

    test('o aparelho confere o id por conta própria: o núcleo aceitaria estes, '
        'o aparelho não', () async {
      for (final id in <String>['.oculto', 'com espaço', 'a b']) {
        final r = await aplicador.aplicar(_envio(TipoDeEnvio.obra, id, _santo));
        expect(r.destino, DestinoDoRecebido.recusada, reason: id);
        expect(Directory('$receptor/$id').existsSync(), isFalse, reason: id);
      }
    });

    test('um texto que não é cifra é recusado', () async {
      final r = await aplicador.aplicar(
        _envio(TipoDeEnvio.obra, 'lixo', '   \n  '),
      );
      expect(r.destino, DestinoDoRecebido.recusada);
    });
  });

  group('o evento', () {
    Future<String> eventoDoRemetente() async {
      await textoDoRemetente('santo', _santo);
      await salvarNaBiblioteca(
        baseDir: remetente,
        id: 'quao-grande',
        chordpro: '{title: Quão Grande}\n[D]Quão grande\n',
      );
      final salvo = await salvarEventoAgenda(
        baseDir: remetente,
        id: 'domingo',
        nome: 'Culto de domingo',
        data: '2026-12-20',
        tipo: 'culto',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(
            songId: 'santo',
            tom: 'D',
            atribuicoes: <AtribuicaoAgenda>[
              AtribuicaoAgenda(papel: 'voz', nomes: <String>['Ana']),
            ],
          ),
          EntradaAgenda(
            songId: 'quao-grande',
            versao: 'acústica',
            atribuicoes: [],
          ),
        ],
        participantes: const <ParticipanteAgenda>[
          ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
        ],
      );
      return eventoParaTexto(salvo);
    }

    test('sem as obras dele, aguarda e diz quais faltam', () async {
      final texto = await eventoDoRemetente();
      final r = await aplicador.aplicar(
        _envio(TipoDeEnvio.evento, 'domingo', texto),
      );
      expect(r.destino, DestinoDoRecebido.aguardaObras);
      expect(r.faltam, <String>['santo', 'quao-grande']);
      expect(
        await listarAgenda(
          baseDir: receptor,
        ).catchError((Object _) => const <EventoAgenda>[]),
        isEmpty,
      );
    });

    test(
      'com as obras, entra com o tom, a versão e a escala; depois é igual',
      () async {
        final texto = await eventoDoRemetente();
        for (final id in <String>['santo', 'quao-grande']) {
          await aplicador.aplicar(
            _envio(
              TipoDeEnvio.obra,
              id,
              await carregarDaBiblioteca(baseDir: remetente, id: id),
            ),
          );
        }
        final r = await aplicador.aplicar(
          _envio(TipoDeEnvio.evento, 'domingo', texto),
        );
        expect(r.destino, DestinoDoRecebido.nova);
        final agenda = await listarAgenda(baseDir: receptor);
        expect(agenda.single.nome, 'Culto de domingo');
        expect(eventoParaTexto(agenda.single), texto, reason: 'o mesmo evento');
        expect(agenda.single.execucoes.first.tom, 'D');
        expect(agenda.single.execucoes.last.versao, 'acústica');

        final denovo = await aplicador.aplicar(
          _envio(TipoDeEnvio.evento, 'domingo', texto, n: 2),
        );
        expect(denovo.destino, DestinoDoRecebido.igual);
      },
    );

    test(
      'outro evento com o mesmo id fica retido, e o do aparelho não muda',
      () async {
        final texto = await eventoDoRemetente();
        for (final id in <String>['santo', 'quao-grande']) {
          await aplicador.aplicar(
            _envio(
              TipoDeEnvio.obra,
              id,
              await carregarDaBiblioteca(baseDir: remetente, id: id),
            ),
          );
        }
        await aplicador.aplicar(_envio(TipoDeEnvio.evento, 'domingo', texto));
        final mudado = texto.replaceFirst('Culto de domingo', 'Culto da tarde');
        final r = await aplicador.aplicar(
          _envio(TipoDeEnvio.evento, 'domingo', mudado, n: 2),
        );
        expect(r.destino, DestinoDoRecebido.retida);
        expect(
          (await listarAgenda(baseDir: receptor)).single.nome,
          'Culto de domingo',
        );
        final h = await RepositorioDeRevisoesDoEvento(
          diretorioBase: receptor,
        ).ler('domingo');
        expect(h!.revisoes, hasLength(2), reason: 'o dele e o da banda');
        final pendente = h.revisoes.singleWhere((x) => x.pendente);
        expect(pendente.origem, OrigemDaRevisaoDeEvento.banda);
        expect(pendente.autor, 'k-ana');
        expect(pendente.texto, mudado);
        expect(h.atualRevisao!.texto, texto);
      },
    );

    test(
      'um evento cujo id não é o da entrada, ou que não é JSON, é recusado',
      () async {
        final texto = await eventoDoRemetente();
        final trocado = await aplicador.aplicar(
          _envio(TipoDeEnvio.evento, 'outro-id', texto),
        );
        expect(trocado.destino, DestinoDoRecebido.recusada);
        final lixo = await aplicador.aplicar(
          _envio(TipoDeEnvio.evento, 'domingo', '{"nome":"x"}'),
        );
        expect(lixo.destino, DestinoDoRecebido.recusada);
      },
    );

    test('um evento que aponta para obra de id estranho é recusado', () async {
      final texto = (await eventoDoRemetente()).replaceFirst(
        '"santo"',
        '"../santo"',
      );
      final r = await aplicador.aplicar(
        _envio(TipoDeEnvio.evento, 'domingo', texto),
      );
      expect(r.destino, DestinoDoRecebido.recusada);
    });
  });
}
