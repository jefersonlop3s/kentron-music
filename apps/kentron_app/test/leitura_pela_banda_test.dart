import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/banda.dart' show MembroVisto;
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';

/// A leitura **segue a banda** (ADR-0037, fatia E, A-13): no app o transporte da
/// sessão é o da banda do aparelho (cifrado e autenticado), nunca o unicast em
/// claro. Sem banda não há rede; quem não conduz só segue; sair da leitura não
/// derruba a banda.
const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  artist: 'Autor',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[SongLine(text: 'Santo, santo', chords: <ChordMark>[])],
    ),
  ],
  core: 'falso 0.0.0',
);

/// O transporte da banda, com a conta de quantas vezes alguém o fechou.
class _TransporteDaBanda implements TransporteDeSessao {
  _TransporteDaBanda(this._lado);

  final TransporteEmMemoria _lado;
  int fechamentos = 0;

  @override
  void enviar(String dados) => _lado.enviar(dados);

  @override
  Stream<String> get recebidas => _lado.recebidas;

  @override
  Future<void> fechar() async {
    fechamentos++;
  }
}

class _Cena {
  _Cena(this.banda, this.sessao, this.transporte, this.outroLado);

  final BandaFalsa banda;
  final SessaoDePalco sessao;
  final _TransporteDaBanda transporte;

  /// O outro aparelho da banda: o que ele envia chega à leitura e vice-versa.
  final TransporteEmMemoria outroLado;
}

Future<_Cena> _montar(
  WidgetTester tester, {
  required bool naBanda,
  bool conduz = false,
}) async {
  final (eu, outro) = TransporteEmMemoria.par();
  final transporte = _TransporteDaBanda(eu);
  final banda = BandaFalsa();
  if (naBanda) {
    banda.papel = conduz ? PapelNaBanda.ancora : PapelNaBanda.membro;
    banda.transporte = transporte;
    banda.possoPublicar = conduz;
  }
  final sessao = SessaoDePalco(
    musicas: const <String>['santo', 'arranjo-coral'],
  );
  await tester.pumpWidget(
    KentronApp(
      locale: const Locale('en'),
      banda: banda,
      home: SongReaderPage(
        input: '',
        ler: (_) async => _cifra,
        transpor: (_, __) async => _cifra,
        tons: () async => const <String>['C', 'D'],
        idsBiblioteca: const <String>['santo', 'arranjo-coral'],
        diretorioBase: '/tmp/biblioteca',
        carregarCifra: (_, __) async => '{title: Santo}\n[C]x\n',
        carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
        sessao: sessao,
        intervaloRede: const Duration(hours: 1),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Cena(banda, sessao, transporte, outro);
}

Future<void> _abrirMenuDaRede(WidgetTester tester) async {
  // O diálogo anterior ainda se despede (o título "Network" some com ele).
  await tester.pumpAndSettle();
  await tester.tap(find.text('Network'));
  await tester.pumpAndSettle();
}

Future<void> _fecharMenu(WidgetTester tester) async {
  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();
}

void main() {
  test('no app a leitura não abre transporte por conta própria', () {
    const pagina = SongReaderPage(input: '');
    expect(
      pagina.abrirTransporte,
      isNull,
      reason: 'o unicast em claro não é mais o caminho do app (A-13)',
    );
  });

  test(
    'o transporte emprestado passa envio e recepção e não fecha o dono',
    () async {
      final (a, b) = TransporteEmMemoria.par();
      final dono = _TransporteDaBanda(a);
      final emprestado = TransporteEmprestado(dono);
      final recebidas = <String>[];
      emprestado.recebidas.listen(recebidas.add);
      final doOutro = <String>[];
      b.recebidas.listen(doOutro.add);

      emprestado.enviar('de-mim');
      b.enviar('do-outro');
      await Future<void>.delayed(Duration.zero);
      expect(doOutro, <String>['de-mim']);
      expect(recebidas, <String>['do-outro']);

      await emprestado.fechar();
      expect(dono.fechamentos, 0, reason: 'quem pediu emprestado não fecha');
      emprestado.enviar('depois');
      await Future<void>.delayed(Duration.zero);
      expect(doOutro, <String>['de-mim', 'depois'], reason: 'segue aberto');
    },
  );

  group('sem banda', () {
    testWidgets('não há rede: o menu manda para a tela Banda', (tester) async {
      await _montar(tester, naBanda: false);
      await _abrirMenuDaRede(tester);

      expect(
        find.text('Join or create a band to sync the reading with it.'),
        findsOneWidget,
      );
      expect(find.text('Publish this session'), findsNothing);
      expect(find.text('Follow the band'), findsNothing);
      expect(find.text('Join the band session'), findsNothing);

      await tester.tap(find.text('Open Band'));
      await tester.pumpAndSettle();
      expect(find.byType(BandaPage), findsOneWidget);
    });
  });

  group('quem não conduz', () {
    testWidgets('só pode seguir, e o menu diz por quê', (tester) async {
      await _montar(tester, naBanda: true);
      await _abrirMenuDaRede(tester);

      expect(find.text('Follow the band'), findsOneWidget);
      expect(find.text('Publish this session'), findsNothing);
      expect(
        find.text(
          'Only the anchor or the musician leading can publish the session.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('segue a posição que o condutor publica pela banda', (
      tester,
    ) async {
      final cena = await _montar(tester, naBanda: true);
      await _abrirMenuDaRede(tester);
      await tester.tap(find.text('Follow the band'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      cena.outroLado.enviar(
        MensagemDeSessao.estado(
          sessao: 's1',
          lider: 'condutor',
          seq: 1,
          musica: 'arranjo-coral',
          indice: 1,
        ).codificar(),
      );
      await tester.pumpAndSettle();

      expect(cena.sessao.local, 1, reason: 'o seguidor acompanhou o condutor');
      expect(find.textContaining('Following'), findsOneWidget);
    });
  });

  group('quem conduz', () {
    testWidgets('publica pela banda, e não oferece seguir', (tester) async {
      final cena = await _montar(tester, naBanda: true, conduz: true);
      await _abrirMenuDaRede(tester);
      expect(find.text('Follow the band'), findsNothing);

      final recebidas = <String>[];
      cena.outroLado.recebidas.listen(recebidas.add);
      await tester.tap(find.text('Publish this session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(recebidas, isNotEmpty, reason: 'o estado saiu pelo transporte');
      expect(MensagemDeSessao.decodificar(recebidas.last)!.musica, 'santo');
    });
  });

  group('quem está sem a música, pelo nome (F5.3c)', () {
    testWidgets('o líder vê o nome do membro que avisou a falta, não a chave', (
      tester,
    ) async {
      final cena = await _montar(tester, naBanda: true, conduz: true);
      cena.banda.mudar(() {
        cena.banda.membros = <MembroVisto>[membroDe('k-ana', 'Ana')];
      });
      await _abrirMenuDaRede(tester);

      final recebidas = <String>[];
      cena.outroLado.recebidas.listen(recebidas.add);
      await tester.tap(find.text('Publish this session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final estado = MensagemDeSessao.decodificar(recebidas.last)!;
      cena.outroLado.enviar(
        MensagemDeSessao.falta(
          sessao: estado.sessao,
          device: 'k-ana',
          seq: estado.seq,
          musica: estado.musica!,
        ).codificar(),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('1 without the song'), findsOneWidget);
      expect(find.byTooltip('Ana'), findsOneWidget);
    });
  });

  group('a guarda de quem publica', () {
    testWidgets('perdeu a condução com o menu aberto: não publica', (
      tester,
    ) async {
      final cena = await _montar(tester, naBanda: true, conduz: true);
      await _abrirMenuDaRede(tester);
      expect(find.text('Publish this session'), findsOneWidget);

      cena.banda.mudar(() => cena.banda.possoPublicar = false);
      await tester.tap(find.text('Publish this session'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Only the anchor or the musician leading can publish the session.',
        ),
        findsOneWidget,
        reason: 'o botão ainda estava na tela, mas a guarda recusa',
      );
      await _abrirMenuDaRede(tester);
      expect(
        find.text('Turn off network'),
        findsNothing,
        reason: 'nenhuma rede foi ligada',
      );
    });
  });

  group('o transporte é da banda', () {
    testWidgets('desligar a rede da leitura não fecha o transporte da banda', (
      tester,
    ) async {
      final cena = await _montar(tester, naBanda: true);
      await _abrirMenuDaRede(tester);
      await tester.tap(find.text('Follow the band'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await _abrirMenuDaRede(tester);
      await tester.tap(find.text('Turn off network'));
      await tester.pumpAndSettle();
      expect(cena.transporte.fechamentos, 0);
    });

    testWidgets('desligar cala de vez, mesmo de quem tentou publicar outra vez', (
      tester,
    ) async {
      final cena = await _montar(tester, naBanda: true, conduz: true);
      for (var i = 0; i < 2; i++) {
        await _abrirMenuDaRede(tester);
        final publicar = find.text('Publish this session');
        if (publicar.evaluate().isEmpty) {
          await _fecharMenu(tester);
          continue;
        }
        await tester.tap(publicar);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }
      await _abrirMenuDaRede(tester);
      expect(
        find.text('Publish this session'),
        findsNothing,
        reason: 'já publica: o menu só oferece desligar',
      );
      await tester.tap(find.text('Turn off network'));
      await tester.pumpAndSettle();

      final depois = <String>[];
      cena.outroLado.recebidas.listen(depois.add);
      cena.sessao.proxima();
      await tester.pumpAndSettle();
      expect(depois, isEmpty, reason: 'nada mais sai deste aparelho');
    });

    testWidgets('quem seguia e recebe a condução publica no lugar de seguir', (
      tester,
    ) async {
      final cena = await _montar(tester, naBanda: true);
      await _abrirMenuDaRede(tester);
      await tester.tap(find.text('Follow the band'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('1 of 2 · Waiting for the band'), findsOneWidget);

      cena.banda.mudar(() => cena.banda.possoPublicar = true);
      await _abrirMenuDaRede(tester);
      await tester.tap(find.text('Publish this session'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 2 · Conducting'), findsOneWidget);
    });

    testWidgets('sair da leitura também não o fecha', (tester) async {
      final cena = await _montar(tester, naBanda: true);
      await _abrirMenuDaRede(tester);
      await tester.tap(find.text('Follow the band'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(
        cena.transporte.fechamentos,
        0,
        reason: 'a banda abre e fecha o próprio transporte',
      );
    });

    testWidgets('sair da banda desliga a rede da leitura', (tester) async {
      final cena = await _montar(tester, naBanda: true);
      await _abrirMenuDaRede(tester);
      await tester.tap(find.text('Follow the band'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await _abrirMenuDaRede(tester);
      expect(find.text('Turn off network'), findsOneWidget, reason: 'ligada');
      await _fecharMenu(tester);

      cena.banda.mudar(() {
        cena.banda.papel = PapelNaBanda.nenhum;
        cena.banda.transporte = null;
      });
      await tester.pumpAndSettle();

      await _abrirMenuDaRede(tester);
      expect(
        find.text('Turn off network'),
        findsNothing,
        reason: 'sem banda a leitura não segue uma rede morta',
      );
      expect(find.text('Open Band'), findsOneWidget);
    });

    testWidgets('perder a condução desliga a publicação', (tester) async {
      final cena = await _montar(tester, naBanda: true, conduz: true);
      await _abrirMenuDaRede(tester);
      await tester.tap(find.text('Publish this session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await _abrirMenuDaRede(tester);
      expect(find.text('Turn off network'), findsOneWidget, reason: 'ligada');
      await _fecharMenu(tester);

      cena.banda.mudar(() => cena.banda.possoPublicar = false);
      await tester.pumpAndSettle();

      await _abrirMenuDaRede(tester);
      expect(find.text('Turn off network'), findsNothing);
      expect(
        find.text('Follow the band'),
        findsOneWidget,
        reason: 'quem deixou de conduzir passa a seguir',
      );
    });
  });
}
