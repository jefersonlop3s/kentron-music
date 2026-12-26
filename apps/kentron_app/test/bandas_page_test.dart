//! A tela Banda com vários grupos (ADR-0063): "Minhas bandas e corais", escolher
//! o ativo, criar um grupo com tipo (banda/coral/conjunto) e entrar em outro.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/entrar_na_banda.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/palco_de_teste.dart' show carregarFontesDoPalco;

const _a = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _b = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

Future<BandasFalsa> _montar(WidgetTester tester) async {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bandas = BandasFalsa()
    ..restaurada = true
    ..papel = PapelNaBanda.ancora
    ..nomeDaBanda = 'Louvor'
    ..minhaChave = 'aa11'
    ..grupoAtivoId = _a
    ..grupos = const <GrupoDaTela>[
      GrupoDaTela(
        bandaId: _a,
        nome: 'Louvor',
        tipo: TipoDeGrupo.banda,
        papel: PapelGuardado.ancora,
        ativa: true,
        membros: 2,
      ),
      GrupoDaTela(
        bandaId: _b,
        nome: 'Coral',
        tipo: TipoDeGrupo.coral,
        papel: PapelGuardado.membro,
        ativa: false,
        membros: 12,
      ),
    ];
  await tester.pumpWidget(
    KentronApp(
      locale: const Locale('en'),
      home: BandaPage(
        banda: bandas,
        lerQr: (_) async => null,
        cameraDisponivel: false,
        nomeDoAparelhoPadrao: 'iPhone',
        deQueBanda: (_) => 'Coral da Praça',
        lembrarNome: (_) {},
      ),
    ),
  );
  await tester.pumpAndSettle();
  return bandas;
}

void main() {
  setUpAll(carregarFontesDoPalco);

  testWidgets('lista os grupos, mostra o ativo e troca ao tocar em outro', (
    tester,
  ) async {
    final bandas = await _montar(tester);
    expect(find.text('My bands and choirs'), findsOneWidget);
    expect(find.byKey(const Key('banda-grupo-$_a')), findsOneWidget);
    expect(find.byKey(const Key('banda-grupo-$_b')), findsOneWidget);
    expect(find.text('Louvor'), findsWidgets);
    expect(find.text('Coral'), findsOneWidget);
    expect(find.text('12 members'), findsOneWidget);

    await tester.tap(find.byKey(const Key('banda-grupo-$_b')));
    await tester.pumpAndSettle();
    expect(bandas.chamadas, <String>['selecionarGrupo($_b)']);
  });

  testWidgets('criar grupo pede o tipo e manda tipo coral', (tester) async {
    final bandas = await _montar(tester);
    await tester.tap(find.byKey(const Key('banda-mais')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('banda-criar-grupo')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Create another band'),
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('banda-campo-nome-da-banda')),
      'Novo Coral',
    );
    await tester.tap(find.byKey(const Key('banda-tipo-grupo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choir').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('banda-criar-confirmar')));
    await tester.pumpAndSettle();
    expect(
      bandas.chamadas,
      <String>['criarGrupo(Novo Coral|iPhone|coral)'],
    );
  });

  testWidgets('entrar em outra banda pede só o convite e o nome', (
    tester,
  ) async {
    areaDeTransferencia();
    final bandas = await _montar(tester);
    await tester.tap(find.byKey(const Key('banda-mais')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('banda-entrar-grupo')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('banda-campo-convite')),
      'kentron://banda/1/abc',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('banda-colar-continuar')));
    await tester.pumpAndSettle();
    expect(find.text('Coral da Praça'), findsOneWidget);
    await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
    await tester.pumpAndSettle();
    expect(
      bandas.chamadas,
      <String>['entrarEmGrupo(kentron://banda/1/abc|iPhone|banda)'],
    );
  });

  testWidgets('à espera de outra banda, a atual continua na tela', (
    tester,
  ) async {
    final bandas = await _montar(tester);
    bandas.mudar(() => bandas.entrada = const EntradaEmCurso(codigo: '4821'));
    await tester.pumpAndSettle();
    expect(find.text('4821'), findsOneWidget);
    expect(find.byKey(const Key('banda-gerar-convite')), findsOneWidget);
    // Um pedido de cada vez: criar outra banda pode, pedir outra não.
    await tester.tap(find.byKey(const Key('banda-mais')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('banda-criar-grupo')), findsOneWidget);
    expect(find.byKey(const Key('banda-entrar-grupo')), findsNothing);
  });

  group('à espera de quem conduz', () {
    Future<BandaQueEspera> pedir(WidgetTester tester) async {
      areaDeTransferencia('kentron://banda/1/abc');
      final banda = BandaQueEspera();
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: BandaPage(
            banda: banda,
            cameraDisponivel: false,
            nomeDoAparelhoPadrao: 'Bruno',
            deQueBanda: (_) => 'Banda Quintal',
            lembrarNome: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-colar-convite')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
      await tester.pumpAndSettle();
      expect(find.text('4821'), findsOneWidget, reason: 'na mesma tela');
      expect(find.text('Diga este número a quem convidou você'), findsOne);
      return banda;
    }

    const recusa = ErroDePareamento('x', falha: FalhaDaBanda.semRede);

    testWidgets('aprovado, volta para a Banda', (tester) async {
      final banda = await pedir(tester);
      banda.decisao.complete();
      await tester.pumpAndSettle();
      expect(find.byType(EntrarNaBandaPage), findsNothing);
      expect(find.byType(BandaPage), findsOneWidget);
    });

    testWidgets('se falha, diz por quê ali mesmo, com o nome no lugar', (
      tester,
    ) async {
      final banda = await pedir(tester);
      banda.decisao.completeError(recusa);
      await tester.pumpAndSettle();
      expect(find.byType(FraseDeErro), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Bruno'), findsOneWidget);
    });

    testWidgets('cancelar volta para a Banda e confirma, sem falar em erro', (
      tester,
    ) async {
      await pedir(tester);
      await tester.tap(find.byKey(const Key('banda-cancelar-pedido')));
      await tester.pumpAndSettle();
      expect(find.byType(EntrarNaBandaPage), findsNothing);
      expect(find.byKey(const Key('banda-comecar')), findsOneWidget);
      expect(find.text('Pedido cancelado.'), findsOneWidget);
      expect(find.text('Ver detalhe'), findsNothing);
      expect(find.byType(FraseDeErro), findsNothing);
    });

    testWidgets('quem saiu da tela cancela pela Banda', (tester) async {
      await pedir(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-cancelar-pedido')));
      await tester.pumpAndSettle();
      expect(find.text('4821'), findsNothing);
      expect(find.byKey(const Key('banda-comecar')), findsOneWidget);
      expect(find.text('Pedido cancelado.'), findsOneWidget);
      expect(find.byType(BandaPage), findsOneWidget);
    });

    testWidgets('no iPhone 8 com letra em 200%, cancelar está à vista e o dedo '
        'acerta', (tester) async {
      await pedir(tester);
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      final botao = tester.getRect(
        find.byKey(const Key('banda-cancelar-pedido')),
      );
      expect(botao.height, greaterThanOrEqualTo(48));
      expect(botao.bottom, lessThanOrEqualTo(667));
      expect(tester.takeException(), isNull);
    });

    testWidgets('quem saiu da tela vê o número na Banda e a falha no rodapé', (
      tester,
    ) async {
      final banda = await pedir(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EntrarNaBandaPage), findsNothing);
      expect(find.text('4821'), findsOneWidget);
      banda.decisao.completeError(recusa);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.byKey(const Key('banda-comecar')), findsOneWidget);
    });
  });
}
