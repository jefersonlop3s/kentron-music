//! E2E no app **real** (macOS): navega as telas com o núcleo Rust pela ponte e
//! **captura cada uma** num PNG, para a análise visual. Sem dublê de núcleo:
//! a biblioteca é a de verdade (`~/.kentron`).
//!
//! A captura é feita pelo próprio Flutter (`RepaintBoundary.toImage`), porque o
//! `takeScreenshot` do `integration_test` não é implementado no desktop. O
//! roteiro segue a regra de verdade do app: com acervo, abre na Biblioteca.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart' show KentronApp, telaInicialComRestauracao;
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:material_ui/material_ui.dart';

final _captura = GlobalKey();

/// Salva o quadro atual em `build/e2e/<nome>.png`.
Future<void> _foto(WidgetTester tester, String nome) async {
  await tester.pumpAndSettle();
  final boundary =
      _captura.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final imagem = await boundary.toImage(pixelRatio: 2);
  final dados = await imagem.toByteData(format: ui.ImageByteFormat.png);
  final pasta = Directory('${Directory.current.path}/build/e2e')
    ..createSync(recursive: true);
  final arquivo = File('${pasta.path}/$nome.png');
  await arquivo.writeAsBytes(dados!.buffer.asUint8List());
  debugPrint('CAPTURA ${arquivo.path}');
}

Future<void> _abrirMenu(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.menu).first);
  await tester.pumpAndSettle();
}

Future<void> _irPara(WidgetTester tester, String destino) async {
  // Tela larga: barra inferior; estreita: menu hambúrguer (2026-12-11).
  if (find.byIcon(Icons.menu).evaluate().isNotEmpty) {
    await _abrirMenu(tester);
  }
  await tester.tap(find.text(destino).last);
  await tester.pumpAndSettle();
}

/// Fecha o drawer tocando no **scrim** (à direita), não num item do menu.
Future<void> _fecharMenu(WidgetTester tester) async {
  await tester.tapAt(const Offset(720, 500));
  await tester.pumpAndSettle();
  expect(find.byType(Drawer), findsNothing, reason: 'o drawer deveria fechar');
}

/// Volta uma rota empilhada. Telas de topo (menu) não têm `BackButton` — nelas
/// o caminho é o próprio menu, por isso isto só é chamado após `push`.
Future<void> _voltar(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await RustLib.init();
    await inicializarBibliotecaDir();
  });

  testWidgets('E2E: telas reais navegam e são capturadas', (tester) async {
    final inicial = await telaInicialComRestauracao();
    await tester.pumpWidget(
      RepaintBoundary(
        key: _captura,
        child: KentronApp(locale: const Locale('pt'), home: inicial),
      ),
    );
    await tester.pumpAndSettle();

    final abriuNaBiblioteca = inicial.runtimeType.toString() == 'LibraryPage';
    await _foto(tester, '01-inicial');

    // Menu de topo (sem prévia de telas — ferramenta fora do produto).
    await _abrirMenu(tester);
    await _foto(tester, '02-menu');
    await _fecharMenu(tester);

    // Leitor de cifra e projeção (Palco).
    if (abriuNaBiblioteca) {
      final album = find.byIcon(Icons.album);
      final nota = find.byIcon(Icons.music_note);
      await tester.tap(
        album.evaluate().isNotEmpty ? album.first : nota.first,
      );
      await tester.pumpAndSettle();
      // Se a navegação errou, falha aqui — não captura a tela errada.
      expect(
        find.byTooltip('Projetar'),
        findsOneWidget,
        reason: 'o toque na obra deveria abrir o leitor',
      );
      await _foto(tester, '03-leitor');

      await tester.tap(find.byTooltip('Projetar'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Projetar'), findsNothing);
      await _foto(tester, '04-palco');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        find.byTooltip('Projetar'),
        findsOneWidget,
        reason: 'Esc deveria voltar do Palco para o leitor',
      );
      await _voltar(tester);
    }

    // Importação (a tela que recebe o áudio e o modelo de transcrição).
    // Desde 2026-12-11 ela mora em **Ajustes → Acesso rápido**, não no menu.
    await _irPara(tester, 'Ajustes');
    await tester.scrollUntilVisible(find.text('Importar áudio'), 300);
    await tester.ensureVisible(find.text('Importar áudio').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar áudio').last);
    await tester.pumpAndSettle();
    expect(
      find.byType(AudioImportPage),
      findsOneWidget,
      reason: 'o toque em Ajustes → Importar áudio deveria abrir a importação',
    );
    await _foto(tester, '05-importacao');
    await _voltar(tester);

    // Biblioteca e o Estudo de uma obra com gravação.
    await _irPara(tester, 'Biblioteca');
    await _foto(tester, '06-biblioteca');
    // O menu da obra é o `PopupMenuButton` (três pontos **horizontais**).
    final acoes = find.byIcon(Icons.more_horiz);
    if (acoes.evaluate().isNotEmpty) {
      await tester.tap(acoes.first);
      await tester.pumpAndSettle();
      await _foto(tester, '07-menu-da-obra');
      final estudo = find.text('Abrir no Estudo');
      if (estudo.evaluate().isNotEmpty) {
        // **Achado de plataforma (2026-12-11):** no macOS o `just_audio` dispara
        // `MissingPluginException` do equalizador ao abrir o player (assíncrono,
        // fora do try/catch). O E2E **pula** o Estudo no macOS e o GAP fica
        // registrado em docs/gaps — não se finge que passou.
        if (Platform.isMacOS) {
          debugPrint(
            'ESTUDO macOS: pulado — GAP do equalizador do just_audio (2026-12-11)',
          );
          await _fecharMenu(tester); // fecha o popup da obra antes de seguir
        } else {
          await tester.tap(estudo.first);
          await tester.pumpAndSettle();
          await _foto(tester, '08-estudo');
          await _voltar(tester);
        }
      } else {
        await _fecharMenu(tester);
      }
    }

    // Agenda e o relatório de uso.
    await _irPara(tester, 'Agenda');
    await _foto(tester, '09-agenda');
    final uso = find.byTooltip('Relatório de uso');
    if (uso.evaluate().isNotEmpty) {
      await tester.tap(uso.first);
      await tester.pumpAndSettle();
      await _foto(tester, '10-uso');
      await _voltar(tester);
    }

    // Ajustes e Início.
    await _irPara(tester, 'Ajustes');
    await _foto(tester, '11-ajustes');
    await _irPara(tester, 'Início');
    await _foto(tester, '12-inicio');
  });
}
