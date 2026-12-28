//! E-016, F3.4: na tela Banda, “Seguir” aparece sempre que alguém conduz, e o
//! próximo evento vem logo abaixo.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_no_palco.dart';
import 'package:kentron_app/src/stage/funcao_no_palco.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/cifras_falsas.dart';
import 'suporte/palco_de_teste.dart';

final _agora = DateTime(2026, 12, 26, 9);
final _seguir = find.byKey(const Key('banda-seguir'));
final _cartao = find.byKey(const Key('banda-ao-vivo'));

EventoAgenda _evento(String nome, String? data, List<String> ids) =>
    EventoAgenda(
      id: nome,
      nome: nome,
      data: data,
      execucoes: <ExecucaoAgenda>[
        for (final id in ids)
          ExecucaoAgenda(
            songId: id,
            titulo: 'Música $id',
            atribuicoes: const <AtribuicaoAgenda>[],
          ),
      ],
      participantes: const <ParticipanteAgenda>[],
      core: 'teste',
    );

SongSummary _musica(String id) => SongSummary(
  id: id,
  title: 'Música $id',
  titulo: 'Música $id',
  artist: '',
  sections: 1,
  chords: const <String>[],
  core: 'teste',
  temGravacao: false,
);

void main() {
  setUpAll(carregarFontesDoPalco);

  (TransporteEmMemoria, void Function(String musica, int indice)) ana() {
    final (dela, dele) = TransporteEmMemoria.par();
    var seq = 0;
    return (
      dele,
      (musica, indice) => dela.enviar(
        MensagemDeSessao.estado(
          sessao: 's1',
          lider: 'chave-Ana',
          seq: ++seq,
          musica: musica,
          indice: indice,
        ).codificar(),
      ),
    );
  }

  BandaFalsa doBruno(TransporteDeSessao rede) => bandaDaAna(rede)
    ..papel = PapelNaBanda.membro
    ..possoPublicar = false
    ..minhaChave = 'chave-Bruno';

  final manha = _evento('Culto da manhã', '2026-12-27', idsDoPalco);

  Future<List<(ListaParaSeguir, int)>> montar(
    WidgetTester tester,
    BandaFalsa banda, {
    List<EventoAgenda> Function()? eventos,
    List<String> musicas = idsDoPalco,
    Widget Function(ListaParaSeguir lista, int indice)? palco,
  }) async {
    final abertas = <(ListaParaSeguir, int)>[];
    await montarPalco(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: BandaNoPalco(
            banda: banda,
            diretorio: '/tmp/biblioteca',
            relogio: () => _agora,
            carregarAgenda: ({required baseDir}) async =>
                eventos?.call() ?? <EventoAgenda>[manha],
            carregarBiblioteca: ({required baseDir}) async => <SongSummary>[
              for (final id in musicas) _musica(id),
            ],
            abrir: (lista, indice, _) {
              abertas.add((lista, indice));
              return palco?.call(lista, indice) ?? const Text('palco');
            },
          ),
        ),
      ),
      banda: banda,
    );
    return abertas;
  }

  testWidgets('alguém conduz: a música, o lugar dela e “Seguir Ana”', (
    tester,
  ) async {
    final (rede, passar) = ana();
    final abertas = await montar(tester, doBruno(rede));
    expect(_cartao, findsNothing, reason: 'ninguém conduz ainda');
    expect(find.text('Próximo com a banda'), findsOneWidget);

    passar('c', 2);
    await tester.pumpAndSettle();
    expect(find.text('Ana está no palco agora'), findsOneWidget);
    expect(find.text('Música c'), findsOneWidget);
    expect(find.text('3 de 6 · Culto da manhã'), findsOneWidget);
    expect(find.text('Seguir Ana'), findsOneWidget);
    expect(
      find.text('Próximo com a banda'),
      findsNothing,
      reason: 'o evento em curso já está no cartão',
    );

    passar('d', 3);
    await tester.pumpAndSettle();
    expect(find.text('Música d'), findsOneWidget, reason: 'a banda virou');

    await tester.tap(_seguir);
    await tester.pumpAndSettle();
    expect(abertas.single.$1.evento?.nome, 'Culto da manhã');
    expect(abertas.single.$2, 3);
  });

  testWidgets('um toque abre a música já seguindo', (tester) async {
    final (rede, passar) = ana();
    late SessaoDePalco sessao;
    await montar(
      tester,
      doBruno(rede),
      palco: (lista, indice) => palcoDeTeste(
        sessao: sessao = SessaoDePalco(musicas: lista.ids, atual: indice),
        seguirAoAbrir: true,
      ),
    );
    passar('b', 1);
    await tester.pumpAndSettle();
    await tester.tap(_seguir);
    await tester.pumpAndSettle();
    expect(sessao.local, 1);
    passar('e', 4);
    await tester.pumpAndSettle();
    expect(sessao.local, 4, reason: 'acompanha sem outro toque');
    expect(find.textContaining('Seguindo Ana'), findsOneWidget);
  });

  test('o Palco de verdade nasce seguindo, com o tom do evento', () {
    const evento = EventoAgenda(
      id: 'e',
      nome: 'Ensaio',
      execucoes: <ExecucaoAgenda>[
        ExecucaoAgenda(songId: 'a', titulo: 'A', tom: 'D', atribuicoes: []),
      ],
      participantes: <ParticipanteAgenda>[],
      core: 'teste',
    );
    final comEvento =
        abrirSeguindo(
              const ListaParaSeguir(ids: <String>['a'], evento: evento),
              0,
              '/tmp/biblioteca',
            )
            as EventoNoPalco;
    // O evento vai junto: é dele que sai a função de quem segue.
    expect(comEvento.evento, evento);
    final palco = comEvento.child as SongReaderPage;
    expect(palco.seguirAoAbrir, isTrue);
    expect(palco.tonsDoEvento, <String?>['D']);
  });

  testWidgets('quem conduz parou: o cartão some', (tester) async {
    final (rede, passar) = ana();
    await montar(tester, doBruno(rede));
    passar('a', 0);
    await tester.pumpAndSettle();
    expect(_cartao, findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(_cartao, findsNothing);
  });

  testWidgets('quem conduz não vê o convite; quem passou a condução vê', (
    tester,
  ) async {
    final (rede, passar) = ana();
    final banda = bandaDaAna(rede);
    await montar(tester, banda);
    passar('a', 0);
    await tester.pumpAndSettle();
    expect(_cartao, findsNothing);

    banda.mudar(
      () => banda
        ..possoPublicar = false
        ..condutor = 'chave-Bruno',
    );
    passar('b', 1);
    await tester.pumpAndSettle();
    expect(find.text('Seguir Bruno'), findsOneWidget);
  });

  testWidgets('música que não está aqui: diz isso e não abre outra', (
    tester,
  ) async {
    final (rede, passar) = ana();
    await montar(
      tester,
      doBruno(rede),
      eventos: () => <EventoAgenda>[],
      musicas: const <String>['a'],
    );
    passar('c', 2);
    await tester.pumpAndSettle();
    expect(find.text('uma música que você não tem'), findsOneWidget);
    expect(_seguir, findsNothing);
    passar('a', 0);
    await tester.pumpAndSettle();
    expect(_seguir, findsOneWidget, reason: 'esta ele tem');
  });

  testWidgets('o evento que chega da banda aparece sem sair da tela', (
    tester,
  ) async {
    final (rede, _) = ana();
    final cifras = CifrasFalsas();
    final banda = doBruno(rede)..cifras = cifras;
    var eventos = <EventoAgenda>[];
    await montar(tester, banda, eventos: () => eventos);
    expect(find.text('Próximo com a banda'), findsNothing);
    eventos = <EventoAgenda>[manha];
    cifras.mostrar();
    await tester.pumpAndSettle();
    expect(find.text('Culto da manhã'), findsOneWidget);
  });

  group('que lista abrir', () {
    ListaParaSeguir? lista(String musica, int? indice, List<EventoAgenda> e) =>
        listaParaSeguir(
          musica: musica,
          indice: indice,
          eventos: e,
          biblioteca: const <String>['z', 'a', 'b'],
          agora: _agora,
        );

    test('o evento mais próximo com a música naquela posição', () {
      final eventos = <EventoAgenda>[
        _evento('Passado', '2026-12-20', const <String>['a', 'b']),
        _evento('Outra ordem', '2026-12-27', const <String>['b', 'a']),
        _evento('Certo', '2026-12-28', const <String>['a', 'b']),
      ];
      expect(lista('b', 1, eventos)?.evento?.nome, 'Certo');
      expect(lista('b', 1, eventos.take(2).toList())?.evento?.nome, 'Passado');
    });

    test('sem evento, a biblioteca; sem a música, nada', () {
      expect(lista('b', 1, const [])?.evento, isNull);
      expect(lista('b', 1, const [])?.ids, <String>['z', 'a', 'b']);
      expect(lista('nao-tenho', 0, const []), isNull);
    });
  });
}
