//! Exclusão de um evento da agenda na **plataforma** (aparelho físico ou desktop), pela tela real: a
//! agenda lista o evento, abre a tabela, o botão Excluir evento pede
//! confirmação, a ponte apaga o arquivo do evento e a lista recarrega vazia.
//!
//!   flutter test integration_test/agenda_excluir_plataforma_test.dart -d <aparelho|desktop>
//!
//! Usa um diretório temporário dentro do sandbox (não toca nos dados do dono).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('exclui um evento criado pela tela e recarrega a agenda', (
    tester,
  ) async {
    final temp = await Directory.systemTemp.createTemp('kentron-agenda-del');
    addTearDown(() async {
      if (temp.existsSync()) await temp.delete(recursive: true);
    });
    await salvarNaBiblioteca(
      baseDir: temp.path,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n',
    );
    await salvarEventoAgenda(
      baseDir: temp.path,
      id: 'culto-teste',
      nome: 'Culto Teste',
      data: '2026-12-30',
      tipo: 'culto',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(songId: 'santo', atribuicoes: <AtribuicaoAgenda>[]),
      ],
      participantes: const <ParticipanteAgenda>[],
    );
    expect(await listarAgenda(baseDir: temp.path), hasLength(1));

    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: AgendaPage(diretorioBase: temp.path),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Culto Teste'), findsOneWidget);
    // O botão visível de importar também está na agenda com eventos.
    expect(find.byKey(const Key('agenda-importar-visivel')), findsOneWidget);

    await tester.tap(find.text('Culto Teste'));
    await tester.pumpAndSettle();
    // No celular, excluir mora em "Mais opções"; na tela larga, na barra.
    final mais = find.byKey(const Key('agenda-mais'));
    if (mais.evaluate().isNotEmpty) {
      await tester.tap(mais);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('agenda-excluir-evento')));
    await tester.pumpAndSettle();
    expect(find.text('Excluir este evento?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('agenda-excluir-confirmar')));
    await tester.pumpAndSettle();

    expect(await listarAgenda(baseDir: temp.path), isEmpty);
    expect(
      File('${temp.path}/setlists/culto-teste.json').existsSync(),
      isFalse,
    );
    expect(find.text('Culto Teste'), findsNothing);
    expect(find.text('Nenhum evento na agenda ainda.'), findsOneWidget);
    expect(find.text('Evento excluído.'), findsOneWidget);
    expect(find.byKey(const Key('agenda-importar-visivel')), findsOneWidget);

    // ignore: avoid_print
    print('AGENDA_EXCLUIR_OK evento_removido=culto-teste');
  });
}
