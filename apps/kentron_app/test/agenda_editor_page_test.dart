import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/escolher_musicas_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

/// A biblioteca de mentira: as obras com o id e o tom que o núcleo declara hoje.
/// O teste não toca em FFI — a prova com o cdylib real vive em `bridge_test.dart`.
const obrasDaBiblioteca = <SongSummary>[
  SongSummary(
    id: 'santo',
    title: 'Santo',
    titulo: 'Santo',
    key: 'C',
    sections: 1,
    chords: <String>[],
    core: 'falso 0.0.0',
    temGravacao: false,
  ),
  SongSummary(
    id: 'arranjo-coral',
    title: 'Santo (arranjo do coral)',
    titulo: 'Santo (arranjo do coral)',
    key: 'E',
    sections: 1,
    chords: <String>[],
    core: 'falso 0.0.0',
    temGravacao: false,
  ),
];

Future<List<SongSummary>> _biblioteca(String baseDir) async =>
    obrasDaBiblioteca;

Future<List<String>> _tons() async => const <String>['C', 'D', 'E'];

/// Espião de gravação: guarda o que a tela mandou e devolve o evento como o
/// núcleo devolveria. Com [erro] informado, recusa como o núcleo recusa.
class SalvarEspiao {
  String? baseDir;
  String? id;
  String? nome;
  String? data;
  String? tipo;
  String? horaInicio;
  String? horaFim;
  String? linksReuniao;
  String? ancora;
  String? substitutos;
  List<EntradaAgenda>? execucoes;
  List<ParticipanteAgenda>? participantes;
  Object? erro;
  int chamadas = 0;

  Future<EventoAgenda> chamar({
    required String baseDir,
    required String id,
    required String nome,
    String? data,
    String? tipo,
    String? horaInicio,
    String? horaFim,
    String? linksReuniao,
    String? ancora,
    String? substitutos,
    required List<EntradaAgenda> execucoes,
    required List<ParticipanteAgenda> participantes,
  }) async {
    chamadas++;
    this.baseDir = baseDir;
    this.id = id;
    this.nome = nome;
    this.data = data;
    this.tipo = tipo;
    this.horaInicio = horaInicio;
    this.horaFim = horaFim;
    this.linksReuniao = linksReuniao;
    this.ancora = ancora;
    this.substitutos = substitutos;
    this.execucoes = execucoes;
    this.participantes = participantes;
    final Object? falha = erro;
    if (falha != null) throw falha;
    return EventoAgenda(
      id: id,
      nome: nome,
      data: data,
      tipo: tipo,
      horaInicio: horaInicio,
      horaFim: horaFim,
      linksReuniao: linksReuniao,
      ancora: ancora,
      substitutos: substitutos,
      execucoes: const <ExecucaoAgenda>[],
      participantes: <ParticipanteAgenda>[],
      core: 'falso 0.0.0',
    );
  }
}

/// Monta o editor **dentro** de uma rota: o editor volta com o evento salvo, e o
/// pop precisa de uma tela embaixo.
Widget _montar(Widget editor, {void Function(EventoAgenda?)? aoVoltar}) =>
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        CoreL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CoreL10n.supportedLocales,
      home: Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                final resultado = await Navigator.of(context)
                    .push<EventoAgenda>(
                      MaterialPageRoute<EventoAgenda>(builder: (_) => editor),
                    );
                aoVoltar?.call(resultado);
              },
              child: const Text('abrir editor'),
            ),
          ),
        ),
      ),
    );

/// O evento que a agenda já tem: usado para provar a edição (mesmo id) e o que
/// o seletor esconde.
const eventoNaAgenda = EventoAgenda(
  id: 'culto-1',
  nome: 'Culto da manhã',
  data: '2026-11-22',
  tipo: 'culto',
  execucoes: <ExecucaoAgenda>[
    ExecucaoAgenda(
      songId: 'santo',
      titulo: 'Santo',
      versao: 'versão do coral',
      tom: 'D',
      atribuicoes: <AtribuicaoAgenda>[],
    ),
  ],
  core: 'falso 0.0.0',

  participantes: <ParticipanteAgenda>[],
);

Future<void> _abrirEditor(
  WidgetTester tester,
  Widget editor, {
  void Function(EventoAgenda?)? aoVoltar,
}) async {
  // O editor ganhou a linha de horário (ADR-0066): a tela alta evita que o
  // botão Salvar fique abaixo da dobra nos testes de validação.
  tester.view.physicalSize = const Size(1000, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_montar(editor, aoVoltar: aoVoltar));
  await tester.pumpAndSettle();
  await tester.tap(find.text('abrir editor'));
  await tester.pumpAndSettle();
}

/// Escolhe uma música na tela de várias e abre os campos dela no editor.
Future<void> _adicionar(WidgetTester tester, String nome) async {
  await tester.tap(find.byKey(const Key('agenda-adicionar-musicas')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(nome));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('escolher-adicionar')));
  await tester.pumpAndSettle();
  await _abrirMusica(tester, nome);
}

Future<void> _abrirMusica(WidgetTester tester, String nome) async {
  await tester.ensureVisible(find.text(nome));
  await tester.pumpAndSettle();
  await tester.tap(find.text(nome));
  await tester.pumpAndSettle();
}

/// Entra em “Quem toca”, no rodapé do editor.
Future<void> _quemToca(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('agenda-quem-toca')));
  await tester.pumpAndSettle();
}

Future<void> _voltar(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('o evento novo chega ao núcleo com nome, data, tipo e execuções', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    EventoAgenda? devolvido;
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
        salvar: espiao.chamar,
      ),
      aoVoltar: (EventoAgenda? evento) => devolvido = evento,
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Culto da noite',
    );
    await tester.tap(find.byKey(const Key('agenda-domingo-0')));
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rehearsal').last);
    await tester.pumpAndSettle();

    await _adicionar(tester, 'Santo');

    await tester.enterText(
      find.widgetWithText(TextField, 'Version'),
      'versão do coral',
    );
    await tester.tap(find.byType(DropdownButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('D').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(espiao.chamadas, 1);
    expect(espiao.baseDir, '/tmp/biblioteca');
    // O id vem do nome, da data e da hora: o núcleo exige um id que sirva de
    // arquivo, e dois cultos no mesmo dia não podem ter o mesmo.
    expect(espiao.id, 'culto-da-noite-2026-11-29-193005');
    expect(espiao.nome, 'Culto da noite');
    expect(espiao.data, '2026-11-29');
    expect(espiao.tipo, 'ensaio');
    expect(espiao.execucoes, hasLength(1));
    expect(espiao.execucoes!.single.songId, 'santo');
    expect(espiao.execucoes!.single.versao, 'versão do coral');
    expect(espiao.execucoes!.single.tom, 'D');

    // O editor fechou devolvendo o evento: a agenda recarrega com o que foi salvo.
    expect(find.text('abrir editor'), findsOneWidget);
    expect(devolvido?.id, 'culto-da-noite-2026-11-29-193005');
  });

  testWidgets('a execução começa no tom que a biblioteca declara hoje', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
        salvar: espiao.chamar,
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Ensaio de quinta',
    );
    // A obra está em `E` na biblioteca: é o tom que a execução já traz.
    await _adicionar(tester, 'Santo (arranjo do coral)');
    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(espiao.execucoes!.single.songId, 'arranjo-coral');
    expect(espiao.execucoes!.single.tom, 'E');
    // Sem data, o id leva o relógio: dois eventos de mesmo nome não se
    // sobrescrevem.
    expect(espiao.id, 'ensaio-de-quinta-20261127-193005');
    expect(espiao.data, isNull, reason: 'data não informada não é inventada');
  });

  testWidgets('a escala desta música vai para o núcleo recortada', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
        salvar: espiao.chamar,
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Culto da noite',
    );
    await _adicionar(tester, 'Santo');

    // A escala do evento: Ana e Bia no vocal.
    await _quemToca(tester);
    await tester.tap(find.text('Add participant'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name').first, 'Ana');
    await tester.enterText(
      find.widgetWithText(TextField, 'Roles (keys, vocals…)').first,
      'voz',
    );
    await tester.tap(find.text('Add participant'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name').last, 'Bia');
    await tester.enterText(
      find.widgetWithText(TextField, 'Roles (keys, vocals…)').last,
      'voz',
    );

    // Nesta música, só a Ana canta.
    await _voltar(tester);
    await tester.ensureVisible(find.text("This song's roster"));
    await tester.tap(find.text("This song's roster"));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('voz')),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilterChip, 'Ana'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
    await tester.pumpAndSettle();

    // O resumo aparece no cartão da execução.
    expect(find.text('voz: Ana'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    final atribuicoes = espiao.execucoes!.single.atribuicoes;
    expect(atribuicoes, hasLength(1));
    expect(atribuicoes.single.papel, 'voz');
    expect(atribuicoes.single.nomes, <String>['Ana']);
  });

  testWidgets('o substituto troca quem toca sem mudar a escala do evento', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
        salvar: espiao.chamar,
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Culto da noite',
    );
    await _adicionar(tester, 'Santo');

    // A escala do evento tem só a Ana no vocal.
    await _quemToca(tester);
    await tester.tap(find.text('Add participant'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name').first, 'Ana');
    await tester.enterText(
      find.widgetWithText(TextField, 'Roles (keys, vocals…)').first,
      'voz',
    );
    await tester.tap(find.text('Add participant'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name').last, 'Bia');
    await tester.enterText(
      find.widgetWithText(TextField, 'Roles (keys, vocals…)').last,
      'teclado',
    );

    // Nesta música o vocal é da Bia — a escala do evento continua Ana.
    await _voltar(tester);
    await tester.ensureVisible(find.text("This song's roster"));
    await tester.tap(find.text("This song's roster"));
    await tester.pumpAndSettle();
    expect(find.text('Event roster: Ana'), findsOneWidget);
    expect(find.text('Event roster: Bia'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Bia').last);
    await tester.pumpAndSettle();
    expect(find.text('voz: Bia (replaces Ana)'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
    await tester.pumpAndSettle();
    expect(find.text('voz: Bia (replaces Ana)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();
    expect(espiao.participantes!.map((p) => p.nome), <String>['Ana', 'Bia']);
    expect(espiao.participantes!.first.papeis, <String>['voz']);
    expect(espiao.execucoes!.single.atribuicoes.single.nomes, <String>['Bia']);
  });

  testWidgets('sem nome a tela recusa antes de chamar o núcleo', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        salvar: espiao.chamar,
      ),
    );

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(find.text('Name the event before saving.'), findsOneWidget);
    expect(espiao.chamadas, 0, reason: 'nada foi ao núcleo');
  });

  testWidgets('data que não existe é recusada, sem pedir formato', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        // Só um arquivo de fora traz isto: a tela oferece dias que existem.
        evento: const EventoAgenda(
          id: 'culto-1',
          nome: 'Culto',
          data: '29/11/2026',
          core: 'falso 0.0.0',
          execucoes: <ExecucaoAgenda>[],
          participantes: <ParticipanteAgenda>[],
        ),
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        salvar: espiao.chamar,
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Culto da noite',
    );
    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(
      find.text('This date does not exist. Pick another one.'),
      findsOneWidget,
    );
    expect(espiao.chamadas, 0);
  });

  testWidgets(
    'a recusa do núcleo aparece na tela e o formulário continua ali',
    (tester) async {
      final espiao = SalvarEspiao()
        ..erro = StateError('obra usada na agenda: Santo');
      EventoAgenda? devolvido;
      await _abrirEditor(
        tester,
        AgendaEditorPage(
          diretorioBase: '/tmp/biblioteca',
          carregarBiblioteca: _biblioteca,
          tons: _tons,
          salvar: espiao.chamar,
        ),
        aoVoltar: (EventoAgenda? evento) => devolvido = evento,
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Event name'),
        'Culto da noite',
      );
      await tester.tap(find.byKey(const Key('agenda-salvar')));
      await tester.pumpAndSettle();

      expect(find.text('Could not save the event'), findsOneWidget);
      // A mensagem do núcleo vem inteira, sem resumo, em “See details”.
      await esperarDetalheDoErro(tester, 'obra usada na agenda: Santo');
      // O editor continua aberto com o que foi digitado: nada se perdeu.
      expect(find.text('abrir editor'), findsNothing);
      expect(find.text('Culto da noite'), findsOneWidget);
      // E nada foi dado como salvo.
      expect(devolvido, isNull);
    },
  );

  testWidgets('editar grava no id do evento e não cria outro', (tester) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        evento: eventoNaAgenda,
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27),
        salvar: espiao.chamar,
      ),
    );

    // O formulário chega preenchido com o que está na agenda.
    expect(find.text('Edit event'), findsOneWidget);
    expect(find.text('Culto da manhã'), findsOneWidget);
    expect(find.text('Sun, Nov 22'), findsOneWidget);
    expect(find.text('Santo'), findsOneWidget);
    expect(find.textContaining('versão do coral'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(espiao.id, 'culto-1', reason: 'o id é o do evento: isto é edição');
    expect(espiao.nome, 'Culto da manhã');
    expect(espiao.data, '2026-11-22');
    expect(espiao.tipo, 'culto');
    expect(espiao.execucoes!.single.songId, 'santo');
    expect(espiao.execucoes!.single.versao, 'versão do coral');
    expect(espiao.execucoes!.single.tom, 'D');
  });

  testWidgets('a música que já chega entra no fim, no tom dela, por salvar', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        evento: eventoNaAgenda,
        acrescentar: obrasDaBiblioteca.last,
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        salvar: espiao.chamar,
      ),
    );
    expect(find.text('Santo (arranjo do coral)'), findsOneWidget);

    // Sair sem salvar pergunta: a música nova ainda não está no evento.
    await _voltar(tester);
    expect(espiao.chamadas, 0);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();
    expect(
      <(String, String?)>[
        for (final execucao in espiao.execucoes!)
          (execucao.songId, execucao.tom),
      ],
      <(String, String?)>[('santo', 'D'), ('arranjo-coral', 'E')],
    );
  });

  testWidgets('tocar de novo na data deixa o evento sem ela', (tester) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        evento: eventoNaAgenda,
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27),
        salvar: espiao.chamar,
      ),
    );
    // 22 de novembro já passou: fica em "Outra data", escrita por extenso.
    final outra = find.byKey(const Key('agenda-outra-data'));
    expect(tester.widget<ChoiceChip>(outra).selected, isTrue);
    await tester.tap(outra);
    await tester.pumpAndSettle();
    expect(find.text('Another date'), findsOneWidget);
    await tester.tap(find.byKey(const Key('agenda-domingo-1')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('agenda-domingo-1')))
          .selected,
      isTrue,
    );
    expect(find.text('Sun, Dec 6'), findsOneWidget);
    await tester.tap(find.byKey(const Key('agenda-domingo-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();
    expect(espiao.data, isNull);
  });

  testWidgets('remover a execução tira a obra do evento gravado', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        evento: eventoNaAgenda,
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        salvar: espiao.chamar,
      ),
    );

    await _abrirMusica(tester, 'Santo');
    await tester.tap(find.text('Remove song'));
    await tester.pumpAndSettle();
    expect(find.text('No song in this event yet.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(espiao.execucoes, isEmpty, reason: 'o evento fica sem execução');
  });

  testWidgets('o seletor não oferece a obra que já está no evento', (
    tester,
  ) async {
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        evento: eventoNaAgenda,
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        salvar: SalvarEspiao().chamar,
      ),
    );

    await tester.tap(find.byKey(const Key('agenda-adicionar-musicas')));
    await tester.pumpAndSettle();

    // `santo` já está no evento: o núcleo recusaria a execução repetida, então a
    // tela não a oferece — mas a outra obra continua ali.
    expect(
      find.descendant(
        of: find.byType(EscolherMusicasPage),
        matching: find.text('Santo'),
      ),
      findsNothing,
    );
    expect(find.text('Santo (arranjo do coral)'), findsOneWidget);
  });

  testWidgets('biblioteca ilegível aparece no seletor, não como lista vazia', (
    tester,
  ) async {
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: (String _) async =>
            throw StateError('sem library.json'),
        tons: _tons,
        salvar: SalvarEspiao().chamar,
      ),
    );

    await tester.tap(find.byKey(const Key('agenda-adicionar-musicas')));
    await tester.pumpAndSettle();

    expect(find.text('Could not list the library'), findsOneWidget);
    await esperarDetalheDaArea(tester, 'sem library.json');
    expect(find.text('The library has no chord chart yet.'), findsNothing);
  });

  testWidgets('filtro sem resultado não diz que a biblioteca está vazia', (
    tester,
  ) async {
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        salvar: SalvarEspiao().chamar,
      ),
    );

    await tester.tap(find.byKey(const Key('agenda-adicionar-musicas')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'zzz',
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('No song matches “zzz”'), findsOneWidget);
    expect(find.text('The library has no chord chart yet.'), findsNothing);
  });

  testWidgets('biblioteca vazia é o vazio do seletor', (tester) async {
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: (String _) async => const <SongSummary>[],
        tons: _tons,
        salvar: SalvarEspiao().chamar,
      ),
    );

    await tester.tap(find.byKey(const Key('agenda-adicionar-musicas')));
    await tester.pumpAndSettle();

    expect(find.text('The library has no chord chart yet.'), findsOneWidget);
    expect(find.textContaining('No song matches'), findsNothing);
  });

  testWidgets('participantes chegam ao núcleo com os papéis', (tester) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27),
        salvar: espiao.chamar,
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Culto',
    );
    await _quemToca(tester);
    await tester.tap(find.text('Add participant'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Jeferson');
    await tester.enterText(
      find.widgetWithText(TextField, 'Roles (keys, vocals…)'),
      'teclado, violão',
    );
    await _voltar(tester);
    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(espiao.participantes!.single.nome, 'Jeferson');
    expect(espiao.participantes!.single.papeis, <String>['teclado', 'violão']);
  });

  const eventoDuplo = EventoAgenda(
    id: 'culto-duplo',
    nome: 'Culto',
    data: '2026-12-21',
    tipo: 'culto',
    execucoes: <ExecucaoAgenda>[
      ExecucaoAgenda(
        songId: 'santo',
        titulo: 'Santo',
        tom: 'D',
        capo: 2,
        bpm: 72,
        compasso: '4/4',
        medley: true,
        notaTransicao: 'Emenda direta',
        atribuicoes: <AtribuicaoAgenda>[],
      ),
      ExecucaoAgenda(
        songId: 'arranjo-coral',
        titulo: 'Santo (arranjo do coral)',
        tom: 'E',
        atribuicoes: <AtribuicaoAgenda>[],
      ),
    ],
    participantes: <ParticipanteAgenda>[],
    core: 'falso 0.0.0',
  );

  Future<List<String>> dozeTons() async => const <String>[
    'C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B',
  ];

  testWidgets('a transposição coletiva anda ±1 semitom e não inventa tom', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        evento: eventoDuplo,
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: dozeTons,
        salvar: espiao.chamar,
      ),
    );

    await tester.tap(find.byKey(const Key('agenda-transpor-mais')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-transpor-mais')));
    await tester.pumpAndSettle();
    // D +2 = E; E +2 = Gb (grafia do círculo da tela).
    expect(find.textContaining('E'), findsWidgets);
    expect(find.textContaining('Gb'), findsWidgets);

    await tester.tap(find.byKey(const Key('agenda-transpor-menos')));
    await tester.pumpAndSettle();
    // E -1 = Eb; Gb -1 = F.
    expect(find.textContaining('Eb'), findsWidgets);
    expect(find.textContaining('F'), findsWidgets);

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();
    expect(espiao.execucoes![0].tom, 'Eb');
    expect(espiao.execucoes![1].tom, 'F');
    // A transposição preserva o capo e os demais campos do setlist.
    expect(espiao.execucoes![0].capo, 2);
    expect(espiao.execucoes![0].bpm, 72);
    expect(espiao.execucoes![0].compasso, '4/4');
    expect(espiao.execucoes![0].medley, true);
    expect(espiao.execucoes![0].notaTransicao, 'Emenda direta');
  });

  testWidgets('os campos do setlist operacional chegam ao núcleo', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
        salvar: espiao.chamar,
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Culto com setlist',
    );
    await _adicionar(tester, 'Santo');

    await tester.scrollUntilVisible(
      find.byKey(const Key('agenda-bpm-santo')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('agenda-capo-santo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('agenda-bpm-santo')), '72');
    await tester.enterText(
      find.byKey(const Key('agenda-compasso-santo')),
      '6/8',
    );
    await tester.enterText(
      find.byKey(const Key('agenda-transicao-santo')),
      'Ponte direta em Em',
    );
    await tester.tap(find.byKey(const Key('agenda-medley-santo')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    final salva = espiao.execucoes!.single;
    expect(salva.capo, 2);
    expect(salva.bpm, 72);
    expect(salva.compasso, '6/8');
    expect(salva.medley, true);
    expect(salva.notaTransicao, 'Ponte direta em Em');
  });

  testWidgets('BPM e compasso inválidos não gravam o evento', (tester) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        salvar: espiao.chamar,
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Culto inválido',
    );
    await _adicionar(tester, 'Santo');
    await tester.scrollUntilVisible(
      find.byKey(const Key('agenda-bpm-santo')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byKey(const Key('agenda-bpm-santo')), '10');
    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Santo: Invalid BPM (use 20–400)'), findsOneWidget);
    expect(espiao.chamadas, 0);

    await tester.enterText(find.byKey(const Key('agenda-bpm-santo')), '72');
    await tester.scrollUntilVisible(
      find.byKey(const Key('agenda-compasso-santo')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const Key('agenda-compasso-santo')),
      '4/5',
    );
    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Santo: Invalid measure (use N/D, e.g. 4/4)'), findsOneWidget);
    expect(espiao.chamadas, 0);
  });

  testWidgets('arrastar a alça reordena as músicas do evento', (tester) async {
    final espiao = SalvarEspiao();
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        evento: eventoDuplo,
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: dozeTons,
        salvar: espiao.chamar,
      ),
    );

    // Arrasta a alça da primeira música para baixo da segunda.
    final alca = find.byIcon(Icons.drag_handle).first;
    await tester.ensureVisible(alca);
    await tester.pumpAndSettle();
    final gesto = await tester.startGesture(tester.getCenter(alca));
    await tester.pump(const Duration(milliseconds: 100));
    await gesto.moveBy(const Offset(0, 180));
    await tester.pump(const Duration(milliseconds: 100));
    await gesto.up();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();
    expect(espiao.execucoes![0].songId, 'arranjo-coral');
    expect(espiao.execucoes![1].songId, 'santo');
  });

  testWidgets('o evento novo envia hora de início e fim ao núcleo', (
    tester,
  ) async {
    final espiao = SalvarEspiao();
    EventoAgenda? devolvido;
    await _abrirEditor(
      tester,
      AgendaEditorPage(
        diretorioBase: '/tmp/biblioteca',
        carregarBiblioteca: _biblioteca,
        tons: _tons,
        relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
        salvar: espiao.chamar,
      ),
      aoVoltar: (EventoAgenda? evento) => devolvido = evento,
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Culto com hora',
    );
    await tester.tap(find.byKey(const Key('agenda-domingo-0')));
    await tester.enterText(
      find.byKey(const Key('agenda-hora-inicio')),
      '17:00',
    );
    await tester.enterText(find.byKey(const Key('agenda-hora-fim')), '18:30');
    await tester.tap(find.byKey(const Key('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(espiao.chamadas, 1);
    expect(espiao.data, '2026-11-29');
    expect(espiao.horaInicio, '17:00');
    expect(espiao.horaFim, '18:30');
    expect(devolvido?.horaInicio, '17:00');
    expect(devolvido?.horaFim, '18:30');
  });

  testWidgets('valida hora: formato, data, início e ordem do fim', (
    tester,
  ) async {
    Future<void> preencher({
      String? nome = 'Culto',
      bool data = true,
      String? inicio,
      String? fim,
    }) async {
      if (nome != null) {
        await tester.enterText(
          find.widgetWithText(TextField, 'Event name'),
          nome,
        );
      }
      if (data) {
        await tester.tap(find.byKey(const Key('agenda-domingo-0')));
      }
      if (inicio != null) {
        await tester.enterText(
          find.byKey(const Key('agenda-hora-inicio')),
          inicio,
        );
      }
      if (fim != null) {
        await tester.enterText(find.byKey(const Key('agenda-hora-fim')), fim);
      }
      await tester.tap(find.byKey(const Key('agenda-salvar')));
      await tester.pumpAndSettle();
    }

    Future<SalvarEspiao> abrirEditor() async {
      final espiao = SalvarEspiao();
      // Desmonta a rota anterior para o próximo caso começar no botão.
      await tester.pumpWidget(const SizedBox.shrink());
      await _abrirEditor(
        tester,
        AgendaEditorPage(
          diretorioBase: '/tmp/biblioteca',
          carregarBiblioteca: _biblioteca,
          tons: _tons,
          relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
          salvar: espiao.chamar,
        ),
      );
      return espiao;
    }

    // Fim sem início.
    var espiao = await abrirEditor();
    await preencher(fim: '18:00');
    expect(find.text('Enter the start before the end.'), findsOneWidget);
    expect(espiao.chamadas, 0);

    // Hora sem data.
    espiao = await abrirEditor();
    await preencher(data: false, inicio: '17:00');
    expect(find.text('Enter the date before the time.'), findsOneWidget);
    expect(espiao.chamadas, 0);

    // Formato inválido.
    espiao = await abrirEditor();
    await preencher(inicio: '25:00');
    expect(find.text('Invalid time — use HH:MM.'), findsOneWidget);
    expect(espiao.chamadas, 0);

    // Fim não posterior ao início.
    espiao = await abrirEditor();
    await preencher(inicio: '18:00', fim: '18:00');
    expect(find.text('End must be after start.'), findsOneWidget);
    expect(espiao.chamadas, 0);

    // Fim inválido.
    espiao = await abrirEditor();
    await preencher(inicio: '17:00', fim: '18:99');
    expect(find.text('Invalid time — use HH:MM.'), findsOneWidget);
    expect(espiao.chamadas, 0);
  });

  test('dois cultos no mesmo dia não gravam um por cima do outro', () {
    final manha = DateTime(2026, 12, 25, 9);
    expect(
      idDoEvento('Culto', '2026-12-27', manha),
      isNot(
        idDoEvento(
          'Culto',
          '2026-12-27',
          manha.add(const Duration(minutes: 2)),
        ),
      ),
    );
  });

  group('sair com mudança por salvar', () {
    final nomeDoEvento = find.widgetWithText(TextField, 'Event name');
    final pergunta = find.byType(AlertDialog);

    AgendaEditorPage editor(
      SalvarEspiao espiao, {
      EventoAgenda? evento = eventoNaAgenda,
      ComunidadeVista? comunidade,
    }) => AgendaEditorPage(
      evento: evento,
      diretorioBase: '/tmp/biblioteca',
      carregarBiblioteca: _biblioteca,
      carregarComunidade: ({required String baseDir}) async => comunidade!,
      tons: _tons,
      relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
      salvar: espiao.chamar,
    );

    for (final (caminho, sair)
        in <(String, Future<void> Function(WidgetTester))>[
          ('seta', (tester) => tester.tap(find.byType(BackButton))),
          (
            'Voltar do Android',
            (tester) => tester.binding.handlePopRoute(),
          ),
        ]) {
      testWidgets('$caminho pergunta, e continuar mantém o que foi digitado', (
        tester,
      ) async {
        final espiao = SalvarEspiao();
        await _abrirEditor(tester, editor(espiao));
        await tester.enterText(nomeDoEvento, 'Culto de Natal');
        await tester.pump();
        await sair(tester);
        await tester.pumpAndSettle();
        expect(pergunta, findsOneWidget);

        await tester.tap(find.byKey(const Key('sair-continuar')));
        await tester.pumpAndSettle();
        expect(find.text('Culto de Natal'), findsOneWidget);
        expect(espiao.chamadas, 0);
      });
    }

    testWidgets(
      'no iPhone, o gesto só sai quando não há o que perder',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        await _abrirEditor(tester, editor(SalvarEspiao()));
        await tester.enterText(nomeDoEvento, 'Culto de Natal');
        await tester.pump();
        await tester.dragFrom(const Offset(5, 700), const Offset(900, 0));
        await tester.pumpAndSettle();
        expect(find.text('Culto de Natal'), findsOneWidget);

        await tester.enterText(nomeDoEvento, eventoNaAgenda.nome);
        await tester.pump();
        await tester.dragFrom(const Offset(5, 700), const Offset(900, 0));
        await tester.pumpAndSettle();
        expect(nomeDoEvento, findsNothing);
      },
    );

    testWidgets('sem mudança, sai direto', (tester) async {
      await _abrirEditor(tester, editor(SalvarEspiao()));
      await tester.enterText(nomeDoEvento, 'Culto de Natal');
      await tester.enterText(nomeDoEvento, eventoNaAgenda.nome);
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(pergunta, findsNothing);
      expect(nomeDoEvento, findsNothing);
    });

    testWidgets('descartar sai sem gravar; salvar grava e devolve o evento', (
      tester,
    ) async {
      final espiao = SalvarEspiao();
      final devolvidos = <EventoAgenda?>[];
      await _abrirEditor(tester, editor(espiao), aoVoltar: devolvidos.add);
      for (final botao in <String>['descartar', 'salvar']) {
        await tester.enterText(nomeDoEvento, 'Culto de Natal');
        await tester.pump();
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('sair-$botao')));
        await tester.pumpAndSettle();
        expect(nomeDoEvento, findsNothing);
        expect(espiao.chamadas, botao == 'salvar' ? 1 : 0);
        if (botao == 'salvar') continue;
        await tester.tap(find.text('abrir editor'));
        await tester.pumpAndSettle();
      }
      expect(devolvidos.map((e) => e?.nome), <String?>[null, 'Culto de Natal']);
    });

    testWidgets('salvar sem o nome fica no editor e mostra o motivo', (
      tester,
    ) async {
      final espiao = SalvarEspiao();
      await _abrirEditor(tester, editor(espiao));
      tester.view.physicalSize = const Size(375, 667);
      await tester.pumpAndSettle();
      await tester.enterText(nomeDoEvento, '');
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sair-salvar')));
      await tester.pumpAndSettle();
      expect(espiao.chamadas, 0);
      expect(find.textContaining('Name the event before saving.').hitTestable(), findsOneWidget);
    });

    testWidgets('mudar qualquer coisa do evento conta como mudança', (
      tester,
    ) async {
      Future<void> digitar(Finder campo, String texto) async {
        await tester.ensureVisible(campo);
        await tester.enterText(campo, texto);
      }

      Future<void> escolher(Finder lista, String opcao) async {
        await tester.ensureVisible(lista);
        await tester.tap(lista);
        await tester.pumpAndSettle();
        await tester.tap(find.text(opcao).last);
        await tester.pumpAndSettle();
      }

      Finder campo(String rotulo) => find.widgetWithText(TextField, rotulo);
      Finder chave(String nome) => find.byKey(Key('agenda-$nome'));
      final mudancas = <String, Future<void> Function()>{
        'data': () => tester.tap(find.byKey(const Key('agenda-domingo-0'))),
        'tipo': () =>
            escolher(find.byType(DropdownButton<String>).first, 'Rehearsal'),
        'início': () => digitar(chave('hora-inicio'), '18:00'),
        'fim': () => digitar(chave('hora-fim'), '20:00'),
        'link': () => digitar(chave('links-reuniao'), 'https://exemplo.test'),
        'versão': () => digitar(campo('Version'), 'ao vivo'),
        'tom': () => escolher(find.byType(DropdownButton<String>).last, 'E'),
        'capo': () => escolher(chave('capo-santo'), '2'),
        'BPM': () => digitar(chave('bpm-santo'), '92'),
        'compasso': () => digitar(chave('compasso-santo'), '3/4'),
        'transição': () => digitar(chave('transicao-santo'), 'emendar'),
        'medley': () => tester.tap(chave('medley-santo')),
        'músicas': () => tester.tap(find.text('Remove song')),
        'participantes': () async {
          await _quemToca(tester);
          await tester.tap(find.text('Add participant'));
          await tester.pumpAndSettle();
          await digitar(campo('Name'), 'Ana');
          await _voltar(tester);
        },
      };
      await _abrirEditor(tester, editor(SalvarEspiao()));
      for (final MapEntry(key: nome, value: mudar) in mudancas.entries) {
        await _abrirMusica(tester, 'Santo');
        await mudar();
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(pergunta, findsOneWidget, reason: 'mudou: $nome');
        await tester.tap(find.byKey(const Key('sair-descartar')));
        await tester.pumpAndSettle();
        // O aviso de “saiu do evento” não sobra para a tela de baixo.
        expect(find.byType(SnackBar), findsNothing, reason: nome);
        await tester.tap(find.text('abrir editor'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a formação soma à lista, e desfazer tira só quem ela pôs', (
      tester,
    ) async {
      Pessoa pessoa(String id, String nome) => Pessoa(
        id: id,
        nome: nome,
        telefones: const <String>[],
        emails: const <String>[],
        funcoes: const <String>['teclado'],
        lider: false,
        administrador: false,
      );
      final espiao = SalvarEspiao();
      await _abrirEditor(
        tester,
        editor(
          espiao,
          evento: const EventoAgenda(
            id: 'culto-1',
            nome: 'Culto da manhã',
            execucoes: <ExecucaoAgenda>[],
            participantes: <ParticipanteAgenda>[
              ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
            ],
            core: 'falso 0.0.0',
          ),
          comunidade: ComunidadeVista(
            pessoas: <Pessoa>[pessoa('p-1', 'Ana'), pessoa('p-2', 'Beto')],
            formacoes: const <Formacao>[
              Formacao(
                id: 'f-1',
                bandaId: 'b-1',
                nome: 'Domingo',
                integrantes: <String>['p-1', 'p-2'],
              ),
            ],
            dispositivos: const <VinculoDispositivo>[],
          ),
        ),
      );
      Future<void> carregar() async {
        await tester.tap(find.byKey(const Key('agenda-carregar-formacao')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Domingo'));
        await tester.pumpAndSettle();
      }

      await _quemToca(tester);
      await carregar();
      expect(find.text('1 person added to the list'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Beto'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Beto'), findsNothing);

      // Tocar no nome põe e tira, com o que a pessoa costuma tocar.
      final beto = find.byKey(const Key('agenda-pessoa-p-2'));
      await tester.tap(beto);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Beto'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'teclado'), findsOneWidget);
      await tester.tap(beto);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Beto'), findsNothing);

      await carregar();
      await _voltar(tester);
      expect(find.text('Ana, Beto'), findsOneWidget, reason: 'no rodapé');
      await tester.tap(find.byKey(const Key('agenda-salvar')));
      await tester.pumpAndSettle();
      expect(
        <String, List<String>>{
          for (final p in espiao.participantes!) p.nome: p.papeis,
        },
        <String, List<String>>{
          'Ana': <String>['voz'],
          'Beto': <String>['teclado'],
        },
      );
    });

    testWidgets('quem entra no evento leva a função principal; o resto se '
        'escolhe na tabela', (tester) async {
      Pessoa pessoa(String nome, List<String> funcoes, String? principal) =>
          Pessoa(
            id: nome,
            nome: nome,
            telefones: const <String>[],
            emails: const <String>[],
            funcoes: funcoes,
            principal: principal,
            lider: false,
            administrador: false,
          );
      final espiao = SalvarEspiao();
      await _abrirEditor(
        tester,
        editor(
          espiao,
          evento: const EventoAgenda(
            id: 'culto-1',
            nome: 'Culto da manhã',
            execucoes: <ExecucaoAgenda>[],
            // Escrito à mão, sem dizer o que faz.
            participantes: <ParticipanteAgenda>[
              ParticipanteAgenda(nome: 'caio', papeis: <String>[]),
              ParticipanteAgenda(nome: 'Dora', papeis: <String>[]),
            ],
            core: 'falso 0.0.0',
          ),
          comunidade: ComunidadeVista(
            pessoas: <Pessoa>[
              pessoa('Ana', const <String>['voz', 'violão'], 'violão'),
              pessoa('Beto', const <String>['baixo', 'voz'], null),
              pessoa('Caio', const <String>['bateria'], 'bateria'),
            ],
            formacoes: const <Formacao>[],
            dispositivos: const <VinculoDispositivo>[],
          ),
        ),
      );
      await _quemToca(tester);
      for (final nome in <String>['Ana', 'Beto']) {
        await tester.tap(find.byKey(Key('agenda-pessoa-$nome')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('agenda-funcoes-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda-funcao-voz')));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(FilterChip).last)).pop();
      await tester.pumpAndSettle();
      await _voltar(tester);
      await tester.tap(find.byKey(const Key('agenda-salvar')));
      await tester.pumpAndSettle();
      expect(
        <String, List<String>>{
          for (final p in espiao.participantes!) p.nome: p.papeis,
        },
        <String, List<String>>{
          'caio': <String>['bateria'],
          'Dora': <String>[],
          'Ana': <String>['violão', 'voz'],
          'Beto': <String>['baixo'],
        },
      );
    });

    testWidgets('várias músicas de uma vez, na ordem em que se marcou, e uma '
        'aberta por vez', (tester) async {
      final espiao = SalvarEspiao();
      await _abrirEditor(
        tester,
        AgendaEditorPage(
          diretorioBase: '/tmp/biblioteca',
          carregarBiblioteca: _biblioteca,
          tons: _tons,
          relogio: () => DateTime.utc(2026, 11, 27, 19, 30, 5),
          salvar: espiao.chamar,
        ),
      );
      tester.view.physicalSize = const Size(360, 640);
      await tester.pumpAndSettle();
      await tester.enterText(nomeDoEvento, 'Culto');
      final adicionar = find.byKey(const Key('agenda-adicionar-musicas'));
      await tester.scrollUntilVisible(
        adicionar,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(adicionar);
      await tester.pumpAndSettle();
      await tester.tap(adicionar);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Santo (arranjo do coral)'));
      await tester.tap(find.text('Santo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 2 songs'));
      await tester.pumpAndSettle();

      // Fechadas: nenhum campo de música à vista. Abrir uma fecha a outra.
      Finder bpm(String id) => find.byKey(Key('agenda-bpm-$id'));
      expect(bpm('santo'), findsNothing);
      await _abrirMusica(tester, 'Santo');
      expect(bpm('santo'), findsOneWidget);
      await _abrirMusica(tester, 'Santo (arranjo do coral)');
      expect(bpm('arranjo-coral'), findsOneWidget);
      expect(bpm('santo'), findsNothing);

      // Tirar pergunta depois, não antes: “Undo” a devolve ao lugar dela.
      await tester.ensureVisible(find.text('Remove song'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove song'));
      await tester.pumpAndSettle();
      expect(find.text('Santo (arranjo do coral)'), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('agenda-salvar')).hitTestable(),
        findsOneWidget,
        reason: 'Salvar nunca sai da tela',
      );
      await tester.tap(find.byKey(const Key('agenda-salvar')));
      await tester.pumpAndSettle();
      expect(espiao.execucoes!.map((e) => e.songId), <String>[
        'arranjo-coral',
        'santo',
      ]);
    });
  });
}
