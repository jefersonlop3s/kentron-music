//! Prova no aparelho físico da **digitação de horário** no editor do evento
//! (ADR-0066/0067): os campos Início e Fim recebem HH:MM, a validação recusa
//! horário inválido e fim não posterior ao início, e o evento gravado pelo
//! núcleo real volta da agenda com os horários persistidos.
//!
//!   flutter test integration_test/agenda_editor_hora_plataforma_test.dart -d <aparelho>
//!
//! Usa um diretório temporário dentro do sandbox do app (não toca nos dados do
//! dono) e o núcleo Rust real (`RustLib.init()` + `salvarEventoAgenda`/
//! `listarAgenda`).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart' show dataIso;
import 'package:material_ui/material_ui.dart';

class _Host extends StatelessWidget {
  const _Host({required this.diretorio});

  final String diretorio;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: FilledButton(
          key: const Key('abrir-editor-teste'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AgendaEditorPage(
                diretorioBase: diretorio,
                tons: () async => const <String>['C'],
                carregarBiblioteca: (_) async => const <SongSummary>[],
              ),
            ),
          ),
          child: const Text('abrir-editor-teste'),
        ),
      ),
    );
  }
}

ScrollPosition _posicaoDaLista(WidgetTester tester) {
  final scroll = find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;
  return tester.state<ScrollableState>(scroll).position;
}

Future<void> _salvar(WidgetTester tester) async {
  final posicao = _posicaoDaLista(tester);
  for (var i = 0; i < 3; i++) {
    posicao.jumpTo(posicao.maxScrollExtent);
    await tester.pumpAndSettle();
  }
  final botao = find.byKey(const Key('agenda-salvar'));
  expect(botao, findsOneWidget);
  await tester.tap(botao);
  await tester.pumpAndSettle();
}

Future<void> _topo(WidgetTester tester) async {
  _posicaoDaLista(tester).jumpTo(0);
  await tester.pumpAndSettle();
}

/// Com o teclado aberto, a tela do iPhone só monta o campo quando a lista rola.
Future<void> _escreverHora(
  WidgetTester tester,
  String chave,
  String hora,
) async {
  final campo = find.byKey(Key(chave));
  await tester.scrollUntilVisible(
    campo,
    80,
    scrollable: find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.enterText(campo, hora);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('digita HH:MM, valida e grava o evento no núcleo real', (
    tester,
  ) async {
    final temp = await Directory.systemTemp.createTemp(
      'kentron-agenda-hora-fisica',
    );
    addTearDown(() async {
      if (temp.existsSync()) await temp.delete(recursive: true);
    });
    await salvarNaBiblioteca(
      baseDir: temp.path,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n',
    );

    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: _Host(diretorio: temp.path),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('abrir-editor-teste')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Nome do evento'),
      'Culto Hora Fisica',
    );
    await tester.tap(find.byKey(const Key('agenda-domingo-0')));
    // Tipo Culto no dropdown (o menu fecha e o valor fica selecionado).
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Culto').last);
    await tester.pumpAndSettle();

    // 1) Hora inválida recusada na tela, sem gravar arquivo.
    await _escreverHora(tester, 'agenda-hora-inicio', '25:00');
    await _escreverHora(tester, 'agenda-hora-fim', '21:00');
    await _salvar(tester);
    expect(find.text('Horário inválido — use HH:MM.'), findsOneWidget);
    expect(await listarAgenda(baseDir: temp.path), isEmpty);
    await _topo(tester);

    // 2) Fim não posterior ao início também é recusado.
    await _escreverHora(tester, 'agenda-hora-inicio', '21:00');
    await _escreverHora(tester, 'agenda-hora-fim', '21:00');
    await _salvar(tester);
    expect(find.text('O fim precisa ser depois do início.'), findsOneWidget);
    expect(await listarAgenda(baseDir: temp.path), isEmpty);
    await _topo(tester);

    // 3) Horários válidos digitados: grava pelo núcleo real e volta à agenda.
    await _escreverHora(tester, 'agenda-hora-inicio', '19:30');
    await _escreverHora(tester, 'agenda-hora-fim', '21:00');
    await _salvar(tester);
    expect(find.byKey(const Key('abrir-editor-teste')), findsOneWidget);

    final lista = await listarAgenda(baseDir: temp.path);
    expect(lista, hasLength(1));
    expect(lista.single.nome, 'Culto Hora Fisica');
    final hoje = DateTime.now();
    final domingo = DateTime(
      hoje.year,
      hoje.month,
      hoje.day + (DateTime.sunday - hoje.weekday) % 7,
    );
    expect(lista.single.data, dataIso(domingo));
    expect(lista.single.tipo, 'culto');
    expect(lista.single.horaInicio, '19:30');
    expect(lista.single.horaFim, '21:00');

    // O disco do sandbox contém os horários persistidos.
    final arquivos = temp
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    expect(arquivos, isNotEmpty);
    final conteudo = arquivos.map((f) => f.readAsStringSync()).join('\n');
    expect(conteudo, contains('19:30'));
    expect(conteudo, contains('21:00'));

    // ignore: avoid_print
    print(
      'AGENDA_HORA_FISICA_OK evento=${lista.single.id} '
      'inicio=${lista.single.horaInicio} fim=${lista.single.horaFim} '
      'arquivos_json=${arquivos.length}',
    );
  });
}
