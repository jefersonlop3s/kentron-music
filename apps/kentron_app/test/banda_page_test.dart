import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/convite_da_banda.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/votacao_de_emergencia.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'apoio_de_erro.dart';
import 'suporte/banda_falsa.dart';
import 'suporte/palco_de_teste.dart' show contarVibracoes;

/// A tela **Banda** (ADR-0037, fatia E). O controlador é provado em
/// `banda_no_app_test.dart`, sobre a ponte real; aqui se prova a **tela**, com uma
/// banda falsa: o que mostra para cada estado e o que pede quando o usuário toca.
/// Em inglês, o idioma-modelo, para o teste não depender de acento.
const _minha = 'aa11';
const _ancora = 'bb22';
const _teclado = 'cc33';

/// Os nomes que a tela mandou guardar; nada vai para os ajustes de verdade.
final List<String> nomesLembrados = <String>[];

/// Cola [convite] pelo campo e para na confirmação do nome.
Future<void> _colar(WidgetTester tester, String convite) async {
  areaDeTransferencia();
  await tester.tap(find.byKey(const Key('banda-colar-convite')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('banda-campo-convite')), convite);
  await tester.pump();
  await tester.tap(find.byKey(const Key('banda-colar-continuar')));
  await tester.pumpAndSettle();
}

Future<BandaFalsa> _montar(
  WidgetTester tester, {
  void Function(BandaFalsa)? estado,
  Future<String?> Function()? lerQr,
  bool camera = false,
  String nomeDoAparelho = 'iPhone',
  Size tela = const Size(600, 2400),
  // Indicador de progresso infinito (restaurando, conectando) nunca "assenta".
  bool assentar = true,
}) async {
  tester.view.physicalSize = tela;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final banda = BandaFalsa();
  estado?.call(banda);
  await tester.pumpWidget(
    KentronApp(
      locale: const Locale('en'),
      home: BandaPage(
        banda: banda,
        lerQr: (_) async => lerQr?.call(),
        cameraDisponivel: camera,
        nomeDoAparelhoPadrao: nomeDoAparelho,
        deQueBanda: (_) => 'Louvor',
        lembrarNome: nomesLembrados.add,
      ),
    ),
  );
  if (assentar) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return banda;
}

void _comoAncora(BandaFalsa b) {
  b.papel = PapelNaBanda.ancora;
  b.nomeDaBanda = 'Louvor';
  b.minhaChave = _ancora;
  b.membros = <MembroVisto>[
    membroDe(_ancora, 'iPhone do líder', ehHost: true),
    membroDe(_teclado, 'Teclado'),
  ];
}

void _comoMembro(BandaFalsa b) {
  b.papel = PapelNaBanda.membro;
  b.nomeDaBanda = 'Louvor';
  b.minhaChave = _minha;
  b.membros = <MembroVisto>[
    membroDe(_ancora, 'iPhone do líder', ehHost: true),
    membroDe(_minha, 'Baixo'),
  ];
}

/// Os pixels do QR que a tela desenhou (o `QrImageView` não expõe o texto).
Future<Uint8List> _pixelsDoQrNaTela(WidgetTester tester) async {
  final pintura = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(QrImageView),
      matching: find.byType(CustomPaint),
    ),
  );
  return _bytesDe(tester, pintura.painter! as QrPainter);
}

/// Os pixels que o QR de [texto] teria, no mesmo nível de correção da tela.
Future<Uint8List> _pixelsDoQr(WidgetTester tester, String texto) => _bytesDe(
  tester,
  QrPainter(
    data: texto,
    version: QrVersions.auto,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
    gapless: true,
  ),
);

Future<Uint8List> _bytesDe(WidgetTester tester, QrPainter pintor) async {
  final dados = await tester.runAsync(() => pintor.toImageData(232));
  return dados!.buffer.asUint8List();
}

Future<void> _escolher(WidgetTester tester, String chave, String acao) async {
  await tester.tap(find.byKey(Key('banda-menu-$chave')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(acao)));
  await tester.pumpAndSettle();
}

void main() {
  group('sem banda', () {
    testWidgets('oferece criar e entrar, e nada de banda', (tester) async {
      await _montar(tester);

      expect(find.text('The same page on every device'), findsOneWidget);
      expect(find.byKey(const Key('banda-criar')), findsOneWidget);
      expect(find.byKey(const Key('banda-colar-convite')), findsOneWidget);
      expect(
        find.byKey(const Key('banda-ler-qr')),
        findsNothing,
        reason: 'Windows e Linux não têm leitor: só o texto',
      );
      expect(find.byKey(const Key('banda-gerar-convite')), findsNothing);
    });

    testWidgets('espera a banda ser restaurada do cofre antes de decidir', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        estado: (b) => b.restaurada = false,
        assentar: false,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const Key('banda-criar')), findsNothing);

      banda.mudar(() => banda.restaurada = true);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('banda-criar')), findsOneWidget);
    });

    testWidgets('criar pede os dois nomes e só confirma com os dois', (
      tester,
    ) async {
      final banda = await _montar(tester);

      await tester.tap(find.byKey(const Key('banda-criar')));
      await tester.pumpAndSettle();
      final confirmar = find.byKey(const Key('banda-criar-confirmar'));
      expect(
        tester.widget<FilledButton>(confirmar).onPressed,
        isNull,
        reason: 'sem o nome da banda não confirma',
      );
      expect(
        find.widgetWithText(TextField, 'iPhone'),
        findsOneWidget,
        reason: 'o nome do aparelho vem sugerido',
      );

      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-da-banda')),
        '  Louvor  ',
      );
      await tester.pump();
      await tester.tap(confirmar);
      await tester.pumpAndSettle();

      expect(banda.chamadas, <String>['criar(Louvor|iPhone)']);
    });

    testWidgets('os nomes cabem no limite do núcleo, contado em bytes', (
      tester,
    ) async {
      // 20 letras com acento: 40 bytes, mais que os 32 do nome do aparelho.
      final banda = await _montar(tester, nomeDoAparelho: 'ç' * 20);
      await tester.tap(find.byKey(const Key('banda-criar')));
      await tester.pumpAndSettle();

      String texto(String chave) =>
          tester.widget<TextField>(find.byKey(Key(chave))).controller!.text;
      expect(
        texto('banda-campo-nome-do-aparelho'),
        'ç' * 16,
        reason: 'o nome sugerido é cortado em 32 bytes, sem partir uma letra',
      );

      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-da-banda')),
        'á' * 40,
      );
      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-do-aparelho')),
        'é' * 40,
      );
      await tester.pump();
      expect(texto('banda-campo-nome-da-banda'), 'á' * 24, reason: '48 bytes');
      expect(
        texto('banda-campo-nome-do-aparelho'),
        'é' * 16,
        reason: '32 bytes',
      );

      await tester.tap(find.byKey(const Key('banda-criar-confirmar')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['criar(${'á' * 24}|${'é' * 16})']);
    });

    testWidgets('quem entra também não passa do limite do nome', (
      tester,
    ) async {
      final banda = await _montar(tester);
      await _colar(tester, 'kentron://banda/1/abc');
      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-do-aparelho')),
        '${'x' * 31}ãb',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>[
        'entrar(kentron://banda/1/abc|${'x' * 31})',
      ], reason: 'o "ã" teria o byte 32 e 33: a letra inteira fica de fora');
    });

    testWidgets('o controle de direção e o espaço invisível não entram no nome', (
      tester,
    ) async {
      // O nome sugerido já vem com um espaço de largura zero (de um nome copiado).
      final banda = await _montar(tester, nomeDoAparelho: 'iPho\u200Bne');
      await tester.tap(find.byKey(const Key('banda-criar')));
      await tester.pumpAndSettle();

      String texto(String chave) =>
          tester.widget<TextField>(find.byKey(Key(chave))).controller!.text;
      expect(texto('banda-campo-nome-do-aparelho'), 'iPhone');

      // Um U+202E no meio inverteria a ordem do nome na lista dos outros.
      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-da-banda')),
        'Lou\u202Evor',
      );
      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-do-aparelho')),
        'Te\u2066clado\u200B',
      );
      await tester.pump();
      expect(texto('banda-campo-nome-da-banda'), 'Louvor');
      expect(texto('banda-campo-nome-do-aparelho'), 'Teclado');

      await tester.tap(find.byKey(const Key('banda-criar-confirmar')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['criar(Louvor|Teclado)']);
    });

    testWidgets('quem entra também não leva formato invisível no nome', (
      tester,
    ) async {
      final banda = await _montar(tester);
      await _colar(tester, 'kentron://banda/1/abc');
      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-do-aparelho')),
        '\u202EAna',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['entrar(kentron://banda/1/abc|Ana)']);
    });

    test('cortarEmBytes não parte a letra nem mexe no que cabe', () {
      expect(cortarEmBytes('abc', 3), 'abc');
      expect(cortarEmBytes('abcd', 3), 'abc');
      expect(cortarEmBytes('aã', 2), 'a', reason: 'ã tem 2 bytes');
      expect(cortarEmBytes('aã', 3), 'aã');
      expect(cortarEmBytes('a😀', 4), 'a', reason: 'o emoji tem 4 bytes');
      expect(cortarEmBytes('', 5), '');
    });

    testWidgets('cancelar o diálogo não cria nada', (tester) async {
      final banda = await _montar(tester);
      await tester.tap(find.byKey(const Key('banda-criar')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty);
    });

    testWidgets('a mensagem colada inteira leva só o convite', (tester) async {
      final banda = await _montar(tester);
      await _colar(
        tester,
        'Convite para Louvor.\nCole tudo.\n\nkentron://banda/1/abc ',
      );
      expect(find.text('Louvor'), findsOneWidget, reason: 'de quem é');
      expect(find.widgetWithText(TextField, 'iPhone'), findsOneWidget);
      nomesLembrados.clear();
      await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['entrar(kentron://banda/1/abc|iPhone)']);
      expect(nomesLembrados, <String>['iPhone']);
    });

    testWidgets('convite já copiado entra sem abrir o campo', (tester) async {
      areaDeTransferencia('Oi! kentron://banda/1/copiado');
      final banda = await _montar(tester);
      await tester.tap(find.byKey(const Key('banda-colar-convite')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('banda-campo-convite')), findsNothing);
      await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>[
        'entrar(kentron://banda/1/copiado|iPhone)',
      ]);
    });

    testWidgets('com câmera: ler o QR e confirmar o nome, nada mais', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        camera: true,
        lerQr: () async => 'kentron://banda/1/lido-pela-camera',
      );
      await tester.tap(find.byKey(const Key('banda-ler-qr')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
      await tester.pumpAndSettle();

      expect(banda.chamadas, <String>[
        'entrar(kentron://banda/1/lido-pela-camera|iPhone)',
      ]);
    });

    testWidgets('sem nome não há pedido', (tester) async {
      final banda = await _montar(tester, nomeDoAparelho: '');
      await _colar(tester, 'kentron://banda/1/abc');
      final pedir = find.byKey(const Key('banda-entrar-confirmar'));
      expect(tester.widget<FilledButton>(pedir).onPressed, isNull);
      await tester.enterText(
        find.byKey(const Key('banda-campo-nome-do-aparelho')),
        'Bruno',
      );
      await tester.pump();
      await tester.tap(pedir);
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['entrar(kentron://banda/1/abc|Bruno)']);
    });

    testWidgets('voltar da câmera sem ler não muda nada', (tester) async {
      await _montar(tester, camera: true, lerQr: () async => null);
      await tester.tap(find.byKey(const Key('banda-ler-qr')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('banda-comecar')), findsOneWidget);
    });

    testWidgets('o que não é convite para antes de pedir o nome', (
      tester,
    ) async {
      final banda = BandaFalsa();
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('en'),
          home: BandaPage(
            banda: banda,
            cameraDisponivel: true,
            nomeDoAparelhoPadrao: 'iPhone',
            lerQr: (_) async => 'https://exemplo.invalid',
            deQueBanda: (_) => throw const FormatException('prefixo'),
            lembrarNome: nomesLembrados.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-ler-qr')));
      await tester.pumpAndSettle();
      expect(find.text('This is not a band invitation.'), findsOneWidget);
      expect(find.byKey(const Key('banda-entrar-confirmar')), findsNothing);
      expect(banda.chamadas, isEmpty);
    });

    testWidgets('a espera mostra o código para o líder conferir', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        estado: (b) => b.entrada = const EntradaEmCurso(),
        assentar: false,
      );
      expect(find.text('Sending the request…'), findsOneWidget);
      expect(find.byKey(const Key('banda-codigo')), findsNothing);
      expect(find.byKey(const Key('banda-criar')), findsNothing);

      banda.mudar(() => banda.entrada = const EntradaEmCurso(codigo: '4821'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('banda-codigo')), findsOneWidget);
      expect(find.text('4821'), findsOneWidget);
      expect(
        find.text('Tell this number to whoever invited you'),
        findsOneWidget,
      );
    });
  });

  group('falhas, no idioma do usuário', () {
    Future<void> falhar(WidgetTester tester, Object erro, String texto) async {
      final banda = await _montar(tester);
      banda.falharCom = erro;
      await _colar(tester, 'kentron://banda/1/x');
      await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
      await tester.pumpAndSettle();
      expect(find.text(texto), findsOneWidget);
      expect(
        find.textContaining('o líder'),
        findsNothing,
        reason: 'a frase técnica em português não vaza para a tela',
      );
    }

    testWidgets('o líder recusou', (tester) async {
      await falhar(
        tester,
        const ErroDePareamento(
          'o líder recusou a entrada',
          falha: FalhaDaBanda.recusado,
        ),
        'The request to join was declined.',
      );
    });

    testWidgets('texto que não é convite', (tester) async {
      await falhar(
        tester,
        const ErroDePareamento('x', falha: FalhaDaBanda.convite),
        'This is not a band invitation.',
      );
    });

    testWidgets('o líder não respondeu', (tester) async {
      await falhar(
        tester,
        const ErroDePareamento('x', falha: FalhaDaBanda.inalcancavel),
        "Could not reach the band's main device. Check that both are on the same "
        'Wi-Fi.',
      );
    });

    testWidgets('o cofre não respondeu', (tester) async {
      await falhar(
        tester,
        const ErroDeCofre('o cofre recusou'),
        'The system vault did not respond. Without it the band does not work '
        'on this device (keys are never stored in a file).',
      );
    });

    testWidgets('qualquer outra mostra o detalhe', (tester) async {
      final banda = await _montar(tester);
      banda.falharCom = StateError('quebrou');
      await _colar(tester, 'kentron://banda/1/x');
      await tester.tap(find.byKey(const Key('banda-entrar-confirmar')));
      await tester.pumpAndSettle();
      await esperarDetalheDoErro(tester, 'Bad state: quebrou');
    });
  });

  group('a âncora', () {
    testWidgets('mostra a banda, quem conduz e quem é o sucessor', (
      tester,
    ) async {
      await _montar(
        tester,
        estado: (b) {
          _comoAncora(b);
          b.sucessor = _teclado;
        },
      );

      expect(find.text('Louvor'), findsOneWidget);
      expect(find.text('2 in the band · you lead'), findsOneWidget);
      final ancora = find.byKey(const Key('banda-membro-$_ancora'));
      expect(
        find.descendant(of: ancora, matching: find.text('Main device: keeps the band and approves who joins')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ancora, matching: find.text('You')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ancora, matching: find.textContaining('Leads: ')),
        findsOneWidget,
        reason: 'sem condutor nomeado, quem conduz é a âncora',
      );
      final teclado = find.byKey(const Key('banda-membro-$_teclado'));
      expect(
        find.descendant(of: teclado, matching: find.textContaining('Backup: ')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: teclado, matching: find.textContaining('Leads: ')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('banda-menu-$_ancora')),
        findsNothing,
        reason: 'a âncora não age sobre si mesma',
      );
      expect(find.byKey(const Key('banda-menu-$_teclado')), findsOneWidget);
    });

    testWidgets('o músico nomeado condutor passa a conduzir', (tester) async {
      await _montar(
        tester,
        estado: (b) {
          _comoAncora(b);
          b.condutor = _teclado;
        },
      );
      final teclado = find.byKey(const Key('banda-membro-$_teclado'));
      final ancora = find.byKey(const Key('banda-membro-$_ancora'));
      expect(
        find.descendant(of: teclado, matching: find.textContaining('Leads: ')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ancora, matching: find.textContaining('Leads: ')),
        findsNothing,
      );
    });

    testWidgets('gera o convite e mostra o QR com a validade', (tester) async {
      final banda = await _montar(tester, estado: _comoAncora);
      expect(find.byType(QrImageView), findsNothing);

      await tester.tap(find.byKey(const Key('banda-gerar-convite')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['convidar']);
      expect(find.byType(QrImageView), findsNothing, reason: 'sem convite');

      banda.mudar(
        () => banda.convite = const ConviteGerado(
          texto: 'kentron://banda/1/convite',
          expiraEm: 1893456000,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(QrImageView),
        findsNothing,
        reason: 'o QR só abre quando se toca em convidar',
      );
      await tester.tap(find.byKey(const Key('banda-gerar-convite')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['convidar'], reason: 'o mesmo convite');
      expect(
        await _pixelsDoQrNaTela(tester),
        await _pixelsDoQr(tester, 'kentron://banda/1/convite'),
        reason: 'o QR desenhado é o do texto do convite',
      );
      expect(
        await _pixelsDoQrNaTela(tester),
        isNot(await _pixelsDoQr(tester, 'kentron://banda/1/outro')),
        reason: 'e o comparador distingue um QR do outro',
      );
      expect(
        find.textContaining('Valid until'),
        findsOneWidget,
        reason: 'o QR é temporário e a tela diz até quando',
      );

      await tester.tap(find.byKey(const Key('banda-encerrar-convite')));
      await tester.pumpAndSettle();
      expect(banda.chamadas.last, 'encerrarConvite');

      banda.mudar(() => banda.convite = null);
      await tester.pumpAndSettle();
      expect(find.byType(BandaPage), findsOneWidget, reason: 'o convite acabou');
    });

    testWidgets('o convite sai por mensagem, e a mensagem inteira serve para '
        'entrar', (tester) async {
      final mensagens = <String>[];
      final banda = BandaFalsa();
      _comoAncora(banda);
      banda.convite = const ConviteGerado(
        texto: 'kentron://banda/1/convite',
        expiraEm: 1893456000,
      );
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('en'),
          home: BandaPage(
            banda: banda,
            cameraDisponivel: false,
            enviarMensagem: (texto, origem) async {
              expect(origem!.isEmpty, isFalse, reason: 'o iPad pede o botão');
              mensagens.add(texto);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-gerar-convite')));
      await tester.pumpAndSettle();
      final enviar = find.byKey(const Key('banda-enviar-convite'));
      await tester.ensureVisible(enviar);
      await tester.pumpAndSettle();
      await tester.tap(enviar);
      await tester.pumpAndSettle();
      expect(mensagens.single, contains('Louvor'));
      expect(conviteNoTexto(mensagens.single), 'kentron://banda/1/convite');
      expect(conviteNoTexto(' outra coisa '), 'outra coisa');
    });

    testWidgets('copia o texto do convite para a área de transferência', (
      tester,
    ) async {
      String? copiado;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (chamada) async {
          if (chamada.method == 'Clipboard.setData') {
            copiado =
                (chamada.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _montar(
        tester,
        estado: (b) {
          _comoAncora(b);
          b.convite = const ConviteGerado(
            texto: 'kentron://banda/1/convite',
            expiraEm: 1893456000,
          );
        },
      );

      await tester.tap(find.byKey(const Key('banda-gerar-convite')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-copiar-convite')));
      await tester.pumpAndSettle();
      expect(copiado, 'kentron://banda/1/convite');
      expect(find.text('Copied'), findsOneWidget);
    });

    testWidgets('aprova e recusa pelo pedido, mostrando o código dele', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        estado: (b) {
          _comoAncora(b);
          b.pedidos = const <PedidoVisto>[
            PedidoVisto(id: 'p1', nome: 'Teclado', codigo: '4821', chave: 'k1'),
            PedidoVisto(id: 'p2', nome: 'Bateria', codigo: '9034', chave: 'k2'),
          ];
        },
      );
      expect(
        find.text('4821'),
        findsOneWidget,
        reason: 'o líder confere o código com o que o músico vê',
      );
      expect(find.text('9034'), findsOneWidget);
      expect(find.text('Teclado wants to join'), findsOneWidget);
      final codigo = tester.widget<Text>(
        find.byKey(const Key('banda-pedido-codigo-p1')),
      );
      expect(
        codigo.style!.fontSize,
        greaterThanOrEqualTo(18),
        reason: 'o código que o líder confere é destaque, não letra miúda',
      );
      expect(codigo.style!.fontFamily, 'JetBrainsMono');

      final vibracoes = contarVibracoes(tester);
      await tester.tap(find.byKey(const Key('banda-aprovar-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-recusar-p2')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['aprovar(p1)', 'recusar(p2)']);
      expect(vibracoes, hasLength(1), reason: 'só aprovar vibra');
    });

    testWidgets('passar e devolver a condução', (tester) async {
      final banda = await _montar(tester, estado: _comoAncora);
      await _escolher(tester, _teclado, 'banda-acao-condutor');
      expect(banda.chamadas, <String>['definirCondutor($_teclado)']);

      banda.mudar(() => banda.condutor = _teclado);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-menu-$_teclado')));
      await tester.pumpAndSettle();
      expect(find.text('Give the lead back to the main device'), findsOneWidget);
      await tester.tap(find.byKey(const Key('banda-acao-condutor')));
      await tester.pumpAndSettle();
      expect(banda.chamadas.last, 'definirCondutor(null)');
    });

    testWidgets('designar o sucessor mostra o aviso da confiança antes', (
      tester,
    ) async {
      final banda = await _montar(tester, estado: _comoAncora);
      await _escolher(tester, _teclado, 'banda-acao-sucessor');

      expect(
        find.textContaining('with the same trust as this one'),
        findsOneWidget,
        reason: 'C-4: o líder é avisado do que está entregando',
      );
      expect(banda.chamadas, isEmpty, reason: 'ainda não designou');

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty);

      await _escolher(tester, _teclado, 'banda-acao-sucessor');
      await tester.tap(find.byKey(const Key('banda-confirmar-sucessor')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['designarSucessores($_teclado)']);
    });

    testWidgets('desfazer o sucessor não pede confirmação', (tester) async {
      final banda = await _montar(
        tester,
        estado: (b) {
          _comoAncora(b);
          b.sucessor = _teclado;
        },
      );
      await tester.tap(find.byKey(const Key('banda-menu-$_teclado')));
      await tester.pumpAndSettle();
      expect(find.text('Remove as backup'), findsOneWidget);
      await tester.tap(find.byKey(const Key('banda-acao-sucessor')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['designarSucessores()']);
    });

    testWidgets('remover pede confirmação e diz quem sai', (tester) async {
      final banda = await _montar(tester, estado: _comoAncora);
      await _escolher(tester, _teclado, 'banda-acao-remover');
      expect(find.text('Remove Teclado?'), findsOneWidget);
      expect(banda.chamadas, isEmpty);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty);

      await _escolher(tester, _teclado, 'banda-acao-remover');
      await tester.tap(find.byKey(const Key('banda-confirmar-remover')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['remover($_teclado)']);
    });

    testWidgets('encerrar a banda pede confirmação', (tester) async {
      final banda = await _montar(tester, estado: _comoAncora);
      await tester.tap(find.byKey(const Key('banda-mais')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-encerrar')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty, reason: 'cancelar não encerra nada');
      await tester.tap(find.byKey(const Key('banda-mais')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-encerrar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-confirmar-encerrar')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['encerrarBanda']);
    });
  });

  group('o músico', () {
    testWidgets('vê a banda, sem menus de âncora nem convite', (tester) async {
      await _montar(tester, estado: _comoMembro);
      expect(find.text('Louvor'), findsOneWidget);
      expect(find.byKey(const Key('banda-gerar-convite')), findsNothing);
      expect(find.byKey(const Key('banda-encerrar')), findsNothing);
      expect(find.byKey(const Key('banda-menu-$_ancora')), findsNothing);
      expect(find.byKey(const Key('banda-assumir')), findsNothing);
      final eu = find.byKey(const Key('banda-membro-$_minha'));
      expect(
        find.descendant(of: eu, matching: find.text('You')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Backup: '),
        findsNothing,
        reason: 'quem não foi designado não aparece como sucessor',
      );
    });

    testWidgets('sair pede confirmação', (tester) async {
      final banda = await _montar(tester, estado: _comoMembro);
      await tester.tap(find.byKey(const Key('banda-mais')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-sair')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty, reason: 'cancelar não sai da banda');
      await tester.tap(find.byKey(const Key('banda-mais')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-sair')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-confirmar-sair')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['sair']);
    });

    testWidgets('o sucessor vê que é e pode assumir, com confirmação', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        estado: (b) {
          _comoMembro(b);
          b.souSucessor = true;
        },
      );
      expect(find.byKey(const Key('banda-voce-e-sucessor')), findsOneWidget);
      final eu = find.byKey(const Key('banda-membro-$_minha'));
      expect(
        find.descendant(of: eu, matching: find.textContaining('Backup: ')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('banda-assumir')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(banda.chamadas, isEmpty, reason: 'cancelar não assume a banda');
      await tester.tap(find.byKey(const Key('banda-assumir')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('banda-confirmar-assumir')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['assumir']);
    });

    testWidgets('o substituto abre a votação de emergência', (tester) async {
      final banda = await _montar(
        tester,
        estado: (b) {
          _comoMembro(b);
          b.souSucessor = true;
        },
      );
      expect(find.byKey(const Key('banda-votacao-abrir')), findsOneWidget);
      await tester.tap(find.byKey(const Key('banda-votacao-abrir')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['abrirVotacaoDeEmergencia(null)']);
    });

    testWidgets('votação aberta: vota num candidato e, eleito, assume', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        estado: (b) {
          _comoMembro(b);
          b.souSucessor = true;
          b.votacao = const VotacaoDaBandaVista(
            aberta: true,
            eleicaoId: '000102030405060708090a0b0c0d0e0f',
            presentes: <String>[_minha, _ancora],
            candidatos: <String>[_minha, _ancora],
            votos: 1,
            quorum: 2,
          );
        },
      );
      expect(find.text('1 of 2 votes'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('banda-votacao-candidato-$_ancora')),
      );
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['votarNaVotacao($_ancora)']);
      banda.mudar(() {
        banda.votacao = const VotacaoDaBandaVista(
          aberta: true,
          eleicaoId: '000102030405060708090a0b0c0d0e0f',
          presentes: <String>[_minha, _ancora],
          candidatos: <String>[_minha, _ancora],
          votos: 2,
          quorum: 2,
          eleito: _minha,
        );
      });
      await tester.pumpAndSettle();
      expect(find.text('Elected: Baixo'), findsOneWidget);
      await tester.tap(find.byKey(const Key('banda-votacao-assumir')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('banda-confirmar-assumir-voto')),
      );
      await tester.pumpAndSettle();
      expect(
        banda.chamadas,
        <String>['votarNaVotacao($_ancora)', 'assumir'],
      );
    });
  });

  group('avisos', () {
    testWidgets('removido pela âncora: avisa e o aviso se dispensa', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        estado: (b) => b.saida = MotivoDaSaida.removido,
      );
      expect(
        find.text('Whoever manages the band removed this device from it.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('banda-criar')),
        findsOneWidget,
        reason: 'depois de sair, pode criar ou entrar de novo',
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['reconhecerSaida']);
      expect(find.byKey(const Key('banda-aviso-saida')), findsNothing);
    });

    testWidgets('âncora superada: diz que é preciso entrar de novo', (
      tester,
    ) async {
      await _montar(tester, estado: (b) => b.saida = MotivoDaSaida.superada);
      expect(
        find.textContaining('Another device became'),
        findsOneWidget,
      );
    });

    testWidgets('cofre do sistema sem resposta: oferece esquecer a banda', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        estado: (b) {
          b.erro = 'o cofre recusou';
          b.erroDoCofre = true;
        },
      );
      expect(
        find.textContaining('The system vault did not respond'),
        findsOneWidget,
      );
      expect(
        find.textContaining('o cofre recusou'),
        findsNothing,
        reason: 'a frase técnica fica no log, não na tela',
      );
      await tester.tap(find.byKey(const Key('banda-esquecer')));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['esquecer']);
    });

    testWidgets('erro de outra origem mostra o detalhe e fecha', (
      tester,
    ) async {
      final banda = await _montar(
        tester,
        estado: (b) => b.erro = 'a renovação da chave não foi guardada',
      );
      await esperarDetalheDoErro(tester, 'a renovação da chave não foi guardada');
      expect(
        find.byKey(const Key('banda-esquecer')),
        findsNothing,
        reason: 'esquecer só se oferece quando o cofre é a causa',
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(banda.chamadas, <String>['limparErro']);
    });
  });

  group('no app', () {
    testWidgets('sem banda no app a tela fica vazia e não quebra', (
      tester,
    ) async {
      await tester.pumpWidget(
        const KentronApp(locale: Locale('en'), home: BandaPage()),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('banda-criar')), findsNothing);
    });

    testWidgets('usa a banda do app quando não recebe uma', (tester) async {
      final banda = BandaFalsa();
      _comoAncora(banda);
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('en'),
          banda: banda,
          home: const BandaPage(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Louvor'), findsOneWidget);
    });

    testWidgets('BandaScope entrega a banda e avisa quando ela muda', (
      tester,
    ) async {
      final banda = BandaFalsa();
      var construcoes = 0;
      await tester.pumpWidget(
        BandaScope(
          banda: banda,
          child: Builder(
            builder: (context) {
              construcoes++;
              expect(BandaScope.maybeOf(context), same(banda));
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(construcoes, 1);
      banda.mudar(() => banda.nomeDaBanda = 'outra');
      await tester.pump();
      expect(construcoes, 2, reason: 'quem lê a banda se reconstrói');
    });

    testWidgets('a Banda está no menu e na barra inferior', (tester) async {
      await tester.pumpWidget(
        const KentronApp(
          locale: Locale('en'),
          home: Scaffold(
            drawer: MenuPrincipal(telaAtual: TelaPrincipal.banda),
            body: SizedBox.shrink(),
            bottomNavigationBar: BarraPrincipal(telaAtual: TelaPrincipal.banda),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final barra = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(barra.destinations, hasLength(5));
      expect(
        barra.selectedIndex,
        3,
        reason: 'Início, Biblioteca, Agenda, Banda, Ajustes',
      );
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Band'),
        ),
        findsOneWidget,
      );

      tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
      await tester.pumpAndSettle();
      final item = tester.widget<ListTile>(
        find.ancestor(of: find.text('Band'), matching: find.byType(ListTile)),
      );
      expect(item.selected, isTrue);
    });

    testWidgets('a Banda abre pelo menu da barra inferior', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const KentronApp(
          locale: Locale('en'),
          home: Scaffold(
            body: SizedBox.shrink(),
            bottomNavigationBar: BarraPrincipal(
              telaAtual: TelaPrincipal.ajustes,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Band'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BandaPage), findsOneWidget);
    });
  });
}
