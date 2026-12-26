import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/evento_na_lista.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/lista_paginada.dart';
import 'package:material_ui/material_ui.dart';

/// Paginação da Biblioteca e da Agenda (residual do insight de 2026-12-10): a
/// lista só ganha rodapé quando passa de [kItensPorPagina], e a página nunca
/// aponta para fora do que existe.
SongSummary _obra(int i) => SongSummary(
  id: 'obra-$i',
  title: 'Obra ${i.toString().padLeft(3, '0')}',
  titulo: 'Obra ${i.toString().padLeft(3, '0')}',
  artist: 'Banda',
  core: 'kentron_ffi',
  sections: 0,
  chords: const <String>[],
  temGravacao: false,
);

EventoAgenda _evento(int i) => EventoAgenda(
  id: 'evento-$i',
  nome: 'Evento ${i.toString().padLeft(3, '0')}',
  data: DateTime(2026, 12, 1 + i).toIso8601String().substring(0, 10),
  tipo: 'culto',
  execucoes: const <ExecucaoAgenda>[],
  core: 'falso 0.0.0',
  participantes: const <ParticipanteAgenda>[],
);

void main() {
  group('contas da paginação', () {
    test('total de páginas: vazio e exato têm uma e a sobra abre outra', () {
      expect(totalDePaginas(0), 1);
      expect(totalDePaginas(1), 1);
      expect(totalDePaginas(kItensPorPagina), 1);
      expect(totalDePaginas(kItensPorPagina + 1), 2);
      expect(totalDePaginas(kItensPorPagina * 3), 3);
      expect(totalDePaginas(7, tamanho: 3), 3);
    });

    test('a página pedida é presa ao que existe', () {
      expect(paginaValida(-4, 100), 0);
      expect(paginaValida(2, 100), 2);
      expect(paginaValida(9, 100), 3, reason: '100 itens = 4 páginas (0..3)');
      expect(paginaValida(5, 0), 0);
    });

    test('a faixa cobre todos os itens, sem repetir nem pular', () {
      const itens = 62;
      final vistos = <int>[];
      for (var p = 0; p < totalDePaginas(itens); p++) {
        final faixa = faixaDaPagina(p, itens);
        for (var i = faixa.inicio; i < faixa.fim; i++) {
          vistos.add(i);
        }
      }
      expect(vistos, List<int>.generate(itens, (i) => i));
      expect(faixaDaPagina(2, itens), (inicio: 50, fim: 62));
      expect(faixaDaPagina(99, itens), (inicio: 50, fim: 62), reason: 'presa');
      expect(faixaDaPagina(0, 0), (inicio: 0, fim: 0));
    });
  });

  group('Biblioteca', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('kentron-paginas');
      definirBibliotecaDirParaTeste(temp.path);
    });

    tearDown(() async {
      definirBibliotecaDirParaTeste(null);
      if (temp.existsSync()) await temp.delete(recursive: true);
    });

    Future<void> montar(
      WidgetTester tester,
      int quantas, {
      required Size tamanho,
    }) async {
      tester.view.physicalSize = tamanho;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final obras = List<SongSummary>.generate(quantas, _obra);
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: LibraryPage(listar: ({required String baseDir}) async => obras),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('com poucas obras não há rodapé', (tester) async {
      await montar(tester, 5, tamanho: const Size(390, 2400));
      expect(find.byKey(const Key('biblioteca-pagina-anterior')), findsNothing);
      expect(find.text('Obra 004'), findsOneWidget);
    });

    testWidgets('celular: 60 obras viram 3 páginas e navegam', (tester) async {
      await montar(tester, 60, tamanho: const Size(390, 6000));
      expect(find.text('Página 1 de 3'), findsOneWidget);
      expect(find.text('Obra 000'), findsOneWidget);
      expect(find.text('Obra 024'), findsOneWidget);
      expect(find.text('Obra 025'), findsNothing, reason: 'é da página 2');
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const Key('biblioteca-pagina-anterior')),
            )
            .onPressed,
        isNull,
        reason: 'primeira página não volta',
      );

      await tester.tap(find.byKey(const Key('biblioteca-pagina-proxima')));
      await tester.pumpAndSettle();
      expect(find.text('Página 2 de 3'), findsOneWidget);
      expect(find.text('Obra 024'), findsNothing);
      expect(find.text('Obra 025'), findsOneWidget);

      await tester.tap(find.byKey(const Key('biblioteca-pagina-proxima')));
      await tester.pumpAndSettle();
      expect(find.text('Página 3 de 3'), findsOneWidget);
      expect(find.text('Obra 059'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const Key('biblioteca-pagina-proxima')),
            )
            .onPressed,
        isNull,
        reason: 'última página não avança',
      );

      await tester.tap(find.byKey(const Key('biblioteca-pagina-anterior')));
      await tester.pumpAndSettle();
      expect(find.text('Página 2 de 3'), findsOneWidget);
    });

    // Na tela grande, a música aberta ao lado repete o nome.
    Finder naLista(String nome) => find.descendant(
      of: find.byType(ListTile),
      matching: find.text(nome),
    );

    testWidgets('tela larga: a lista mostra só a página', (tester) async {
      await montar(tester, 60, tamanho: const Size(1400, 4000));
      expect(find.text('Página 1 de 3'), findsOneWidget);
      expect(naLista('Obra 000'), findsOneWidget);
      expect(naLista('Obra 025'), findsNothing);
      await tester.tap(find.byKey(const Key('biblioteca-pagina-proxima')));
      await tester.pumpAndSettle();
      expect(naLista('Obra 025'), findsOneWidget);
      expect(naLista('Obra 000'), findsNothing);
    });

    for (final (tela, tamanho) in const <(String, Size)>[
      ('celular', Size(393, 851)),
      ('notebook', Size(1440, 900)),
    ]) {
      testWidgets('$tela: a página nova abre no topo', (tester) async {
        await montar(tester, 60, tamanho: tamanho);
        // O campo de busca também rola por dentro: aqui é a lista.
        final lista = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        final proxima = find.byKey(const Key('biblioteca-pagina-proxima'));
        final anterior = find.byKey(const Key('biblioteca-pagina-anterior'));
        await tester.scrollUntilVisible(proxima, 400, scrollable: lista);
        await tester.ensureVisible(proxima);
        await tester.pumpAndSettle();
        await tester.tap(proxima);
        await tester.pumpAndSettle();
        expect(naLista('Obra 025').hitTestable(), findsOneWidget);

        await tester.scrollUntilVisible(anterior, 400, scrollable: lista);
        await tester.ensureVisible(anterior);
        await tester.pumpAndSettle();
        await tester.tap(anterior);
        await tester.pumpAndSettle();
        expect(naLista('Obra 000').hitTestable(), findsOneWidget);
      });
    }

    testWidgets('as setas dizem que viram a página', (tester) async {
      await montar(tester, 60, tamanho: const Size(390, 6000));
      expect(find.byTooltip('Página anterior'), findsOneWidget);
      expect(find.byTooltip('Próxima página'), findsOneWidget);
    });
  });

  group('Agenda', () {
    Future<void> montar(
      WidgetTester tester,
      int quantos, {
      Size tamanho = const Size(390, 9000),
    }) async {
      tester.view.physicalSize = tamanho;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final eventos = List<EventoAgenda>.generate(quantos, _evento);
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: AgendaPage(
            diretorioBase: '/tmp/biblioteca',
            carregarAgenda: (String _) async => eventos,
            relogio: () => DateTime(2026, 11, 30),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('poucos eventos: sem rodapé', (tester) async {
      await montar(tester, 3);
      expect(find.byKey(const Key('agenda-pagina-proxima')), findsNothing);
      expect(find.text('Evento 002'), findsOneWidget);
    });

    testWidgets('30 eventos: 2 páginas', (tester) async {
      await montar(tester, 30);
      expect(find.text('Página 1 de 2'), findsOneWidget);
      expect(find.text('Evento 024'), findsOneWidget);
      expect(find.text('Evento 025'), findsNothing);
      await tester.tap(find.byKey(const Key('agenda-pagina-proxima')));
      await tester.pumpAndSettle();
      expect(find.text('Página 2 de 2'), findsOneWidget);
      expect(find.text('Evento 029'), findsOneWidget);
      expect(find.text('Evento 000'), findsNothing);
    });

    // “Novo evento” flutua sobre a lista: no fim da rolagem, o último evento e as
    // setas das páginas têm de ficar acima dele.
    for (final quantos in const <int>[6, 7, 25, 60]) {
      testWidgets('com $quantos eventos, “Novo evento” não cobre o último', (
        tester,
      ) async {
        await montar(tester, quantos, tamanho: const Size(393, 851));
        await tester.drag(find.byType(ListView), const Offset(0, -9000));
        await tester.pumpAndSettle();
        final novo = tester.getRect(find.byType(FloatingActionButton));
        expect(
          tester.getRect(find.byType(EventoNaLista).last).bottom,
          lessThanOrEqualTo(novo.top),
        );
        if (quantos <= kItensPorPagina) return;
        final proxima = find.byKey(const Key('agenda-pagina-proxima'));
        expect(tester.getRect(proxima).bottom, lessThanOrEqualTo(novo.top));
        await tester.tap(proxima);
        await tester.pumpAndSettle();
        expect(
          find.text('Evento 025').hitTestable(),
          findsOneWidget,
          reason: 'a página nova abre no topo',
        );
      });
    }
  });
}
