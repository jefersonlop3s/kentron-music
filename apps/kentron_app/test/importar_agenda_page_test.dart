import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/importar_agenda_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

Widget _montar(Widget filho) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: filho,
);

/// Abre a [ImportarAgendaPage] por um botão e guarda o resultado do pop.
Widget _abrirPorBotao({
  required ImportarAgendaPage Function() construir,
  required void Function(ResultadoDaImportacaoDaAgenda?) aoVoltar,
}) => _Abertura(construir: construir, aoVoltar: aoVoltar);

class _Abertura extends StatefulWidget {
  const _Abertura({required this.construir, required this.aoVoltar});

  final ImportarAgendaPage Function() construir;
  final void Function(ResultadoDaImportacaoDaAgenda?) aoVoltar;

  @override
  State<_Abertura> createState() => _AberturaState();
}

class _AberturaState extends State<_Abertura> {
  Future<void> _abrir() async {
    final r = await Navigator.of(context).push<ResultadoDaImportacaoDaAgenda>(
      MaterialPageRoute<ResultadoDaImportacaoDaAgenda>(
        builder: (_) => widget.construir(),
      ),
    );
    widget.aoVoltar(r);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: _abrir,
        child: const Text('abrir'),
      ),
    ),
  );
}

const _previaNovo = PreviaDoPacoteAgenda(
  eventoId: 'culto-1',
  eventoNome: 'Culto da manhã',
  eventoData: '2026-11-22',
  eventoTipo: 'culto',
  eventoEstado: EstadoDoEventoAgenda.novo,
  obrasNovas: <String>['santo'],
  musicas: <MusicaDoPacoteVista>[
    MusicaDoPacoteVista(
      id: 'santo',
      titulo: 'Santo',
      tom: 'D',
      estado: EstadoDoEventoAgenda.novo,
    ),
  ],
  obrasIguais: <String>[],
  obrasConflito: <String>[],
  obrasRecusadas: <ObraRecusadaVista>[],
  obrasFaltantes: <String>[],
  corrompidos: <String>[],
  totalArquivos: 2,
  podeAplicar: true,
);

const _previaConflito = PreviaDoPacoteAgenda(
  eventoId: 'culto-1',
  eventoNome: 'Culto da manhã',
  eventoData: '2026-11-22',
  eventoTipo: 'culto',
  eventoEstado: EstadoDoEventoAgenda.conflito,
  obrasNovas: <String>['hino'],
  musicas: <MusicaDoPacoteVista>[
    MusicaDoPacoteVista(
      id: 'santo',
      titulo: 'Santo',
      tom: 'D',
      estado: EstadoDoEventoAgenda.conflito,
    ),
    MusicaDoPacoteVista(
      id: 'hino',
      titulo: 'Hino da Manhã',
      estado: EstadoDoEventoAgenda.novo,
    ),
    MusicaDoPacoteVista(
      id: 'paz',
      titulo: 'Paz',
      tom: 'G',
      estado: EstadoDoEventoAgenda.igual,
    ),
  ],
  obrasIguais: <String>[],
  obrasConflito: <String>['santo'],
  obrasRecusadas: <ObraRecusadaVista>[],
  obrasFaltantes: <String>[],
  corrompidos: <String>[],
  totalArquivos: 4,
  podeAplicar: true,
);

void main() {
  testWidgets('conflito pergunta e aplica só o escolhido', (tester) async {
    List<String>? substituirPedido;
    ResultadoDaImportacaoDaAgenda? resultado;
    await tester.pumpWidget(
      _montar(
        _abrirPorBotao(
          aoVoltar: (r) => resultado = r,
          construir: () => ImportarAgendaPage(
            arquivo: '/tmp/pacote.zip',
            diretorioBase: '/tmp/biblioteca',
            conferir:
                ({required String baseDir, required String arquivo}) async {
                  expect(baseDir, '/tmp/biblioteca');
                  expect(arquivo, '/tmp/pacote.zip');
                  return _previaConflito;
                },
            aplicar:
                ({
                  required String baseDir,
                  required String arquivo,
                  required List<String> substituir,
                }) async {
                  substituirPedido = substituir;
                  return const ResultadoDaImportacaoDaAgenda(
                    eventoGravado: false,
                    eventoMantido: true,
                    eventoIgual: false,
                    obrasEscritas: <String>['hino'],
                    obrasMantidas: <String>['santo'],
                    obrasIguais: <String>[],
                    indexadas: <String>['hino'],
                  );
                },
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    // Cada música pelo nome, com o que ela muda aqui; nunca pelo código.
    expect(find.text('Santo'), findsOneWidget);
    expect(find.text('santo'), findsNothing);
    expect(find.text('D · different from yours\nYours stays'), findsOneWidget);
    expect(find.text('Hino da Manhã'), findsOneWidget);
    expect(find.text('new'), findsOneWidget);
    expect(find.text('G · same as yours'), findsOneWidget);
    // Só o que difere pede escolha: o evento e o Santo.
    expect(find.byType(SwitchListTile), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('conflito-obra:santo')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Replaced by the received one'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-importar-aplicar')));
    await tester.pumpAndSettle();

    expect(substituirPedido, <String>['obra:santo']);
    expect(resultado, isNotNull);
    expect(resultado!.eventoMantido, isTrue);
    expect(resultado!.obrasEscritas, <String>['hino']);
    expect(find.byType(ImportarAgendaPage), findsNothing);
  });

  testWidgets('pacote danificado desabilita o botão e diz o motivo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        _abrirPorBotao(
          aoVoltar: (_) {},
          construir: () => ImportarAgendaPage(
            arquivo: '/tmp/quebrado.zip',
            diretorioBase: '/tmp/biblioteca',
            conferir:
                ({required String baseDir, required String arquivo}) async =>
                    const PreviaDoPacoteAgenda(
                      eventoId: 'culto-1',
                      eventoNome: 'Culto da manhã',
                      eventoEstado: EstadoDoEventoAgenda.novo,
                      obrasNovas: <String>[],
                      musicas: <MusicaDoPacoteVista>[],
                      obrasIguais: <String>[],
                      obrasConflito: <String>[],
                      obrasRecusadas: <ObraRecusadaVista>[],
                      obrasFaltantes: <String>[],
                      corrompidos: <String>['cifras/santo/song.cho'],
                      totalArquivos: 2,
                      podeAplicar: false,
                    ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(
      find.text('Damaged package: 1 file does not match. Nothing will be received.'),
      findsOneWidget,
    );
    final botao = tester.widget<FilledButton>(
      find.byKey(const Key('agenda-importar-aplicar')),
    );
    expect(botao.onPressed, isNull);
  });

  testWidgets('erro na conferência aparece e o tentar de novo recarrega', (
    tester,
  ) async {
    var chamadas = 0;
    await tester.pumpWidget(
      _montar(
        ImportarAgendaPage(
          arquivo: '/tmp/pacote.zip',
          diretorioBase: '/tmp/biblioteca',
          conferir: ({required String baseDir, required String arquivo}) async {
            chamadas++;
            if (chamadas == 1) throw StateError('zip sem agenda.json');
            return _previaNovo;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not check the schedule package.'), findsOneWidget);
    await esperarDetalheDaArea(tester, 'zip sem agenda.json');

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(chamadas, 2);
    expect(find.text('Culto da manhã'), findsOneWidget);
    expect(find.text('D · new'), findsOneWidget);
  });

  testWidgets('falha ao aplicar mostra o motivo e mantém a tela aberta', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        _abrirPorBotao(
          aoVoltar: (_) {},
          construir: () => ImportarAgendaPage(
            arquivo: '/tmp/pacote.zip',
            diretorioBase: '/tmp/biblioteca',
            conferir:
                ({required String baseDir, required String arquivo}) async =>
                    _previaNovo,
            aplicar:
                ({
                  required String baseDir,
                  required String arquivo,
                  required List<String> substituir,
                }) async => throw StateError('disco cheio'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-importar-aplicar')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not import the schedule.'), findsOneWidget);
    await esperarDetalheDoErro(tester, 'disco cheio');
    expect(find.byType(ImportarAgendaPage), findsOneWidget);
  });
}
