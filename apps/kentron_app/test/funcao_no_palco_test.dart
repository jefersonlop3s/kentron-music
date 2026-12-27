//! O Palco pela função (ADR-0038, emenda 2): quem só canta vê a letra; os outros,
//! a cifra completa. Na dúvida, a cifra.
library;

import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/funcao_no_palco.dart';
import 'package:kentron_app/src/stage/funcoes_da_banda.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:kentron_app/src/stage/quem_sou.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

final CoreL10n _pt = lookupCoreL10n(const Locale('pt'));

Pessoa _pessoa(String nome, List<String> funcoes, {String? principal}) =>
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

ComunidadeVista _vista(List<Pessoa> pessoas, {List<Funcao>? funcoes}) =>
    ComunidadeVista(
      pessoas: pessoas,
      formacoes: const <Formacao>[],
      dispositivos: const <VinculoDispositivo>[],
      funcoes: funcoes,
    );

ExecucaoAgenda _musica(
  String id, [
  Map<String, List<String>> escala = const <String, List<String>>{},
]) => ExecucaoAgenda(
  songId: id,
  titulo: id,
  atribuicoes: <AtribuicaoAgenda>[
    for (final MapEntry(:key, :value) in escala.entries)
      AtribuicaoAgenda(papel: key, nomes: value),
  ],
);

EventoAgenda _evento(
  List<ParticipanteAgenda> participantes,
  List<ExecucaoAgenda> execucoes,
) => EventoAgenda(
  id: 'e',
  nome: 'Culto',
  execucoes: execucoes,
  participantes: participantes,
  core: 'teste',
);

const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Intro',
      lines: <SongLine>[
        SongLine(
          text: '',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'Am7')],
        ),
      ],
    ),
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: 'Primeira   linha',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'G7')],
        ),
      ],
    ),
  ],
  core: 'teste',
);

const _semLetra = SongDetail(
  title: 'Tema',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      lines: <SongLine>[
        SongLine(
          text: '',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'Am7')],
        ),
      ],
    ),
  ],
  core: 'teste',
);

void main() {
  group('a regra', () {
    final tabela = tabelaDeFuncoes(_pt, null);

    test('as prontas são as vinte da ADR, sem repetir', () {
      expect(tabela, hasLength(20));
      expect(<String>{
        for (final f in tabela) f.nome.toLowerCase(),
      }, hasLength(20));
    });

    test('só letra para quem só canta', () {
      expect(soCanta(<String>['voz'], tabela), isTrue);
      expect(soCanta(<String>['Backing Vocal', 'tenor'], tabela), isTrue);
      expect(soCanta(<String>['voz', 'violão'], tabela), isFalse);
      expect(soCanta(<String>['bateria', 'backing vocal'], tabela), isFalse);
      expect(soCanta(<String>['baixo'], tabela), isFalse);
      expect(soCanta(<String>['ministro de louvor'], tabela), isFalse);
    });

    test('na dúvida, a cifra completa', () {
      expect(soCanta(const <String>[], tabela), isFalse);
      expect(soCanta(<String>[' '], tabela), isFalse);
      expect(soCanta(<String>['berimbau'], tabela), isFalse);
    });

    test('a tabela da banda manda, e a agenda em outro idioma vale', () {
      const minha = <Funcao>[Funcao(nome: 'Voz', canta: false)];
      expect(soCanta(<String>['voz'], minha), isFalse);
      expect(soCanta(<String>['vocals'], tabela), isTrue);
    });

    test('função digitada antes entra na tabela', () {
      final com = tabelaDeFuncoes(
        _pt,
        _vista(<Pessoa>[
          _pessoa('Ana', <String>['Zabumba', 'coros', 'VOZ']),
        ]),
      );
      expect(com, hasLength(22));
      expect(com, contains(const Funcao(nome: 'Zabumba', canta: false)));
      expect(com, contains(const Funcao(nome: 'coros', canta: true)));
    });

    test('sem função no evento, vale a principal da pessoa', () {
      final com = participantesComPadrao(
        const <ParticipanteAgenda>[
          ParticipanteAgenda(nome: 'ana', papeis: <String>[]),
          ParticipanteAgenda(nome: 'Bruno', papeis: <String>['baixo']),
          ParticipanteAgenda(nome: 'Caio', papeis: <String>[]),
        ],
        <Pessoa>[
          _pessoa('Ana', <String>['voz', 'violão'], principal: 'violão'),
          _pessoa('Bruno', <String>['voz']),
        ],
      );
      expect(com.map((p) => p.papeis), <List<String>>[
        <String>['violão'],
        <String>['baixo'],
        <String>[],
      ]);
    });
  });

  group('onde só canto', () {
    late Directory pasta;
    setUp(() => pasta = Directory.systemTemp.createTempSync('kentron-canto-'));
    tearDown(() => pasta.deleteSync(recursive: true));

    OndeSoCanto onde(ComunidadeVista vista, [EventoAgenda? evento]) =>
        ondeSoCanto(l10n: _pt, vista: vista, evento: evento, raiz: pasta.path);

    test('sem dizer quem sou, ninguém perde os acordes', () {
      final vista = _vista(<Pessoa>[
        _pessoa('Ana', <String>['voz']),
      ]);
      final evento = _evento(
        const <ParticipanteAgenda>[
          ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
        ],
        <ExecucaoAgenda>[_musica('a')],
      );
      expect(onde(vista).em(0), isFalse);
      expect(onde(vista, evento).em(0), isFalse);
    });

    test('fora de evento valem todas as funções do perfil', () {
      guardarQuemSou('Ana', raiz: pasta.path);
      Pessoa ana(List<String> f) => _pessoa('Ana', f, principal: 'voz');
      expect(
        onde(
          _vista(<Pessoa>[
            ana(<String>['voz']),
          ]),
        ).em(3),
        isTrue,
      );
      expect(
        onde(
          _vista(<Pessoa>[
            ana(<String>['voz', 'violão']),
          ]),
        ).em(3),
        isFalse,
      );
    });

    test('no evento vale a função do dia, e a da música quando há', () {
      guardarQuemSou('Ana', raiz: pasta.path);
      final vista = _vista(<Pessoa>[
        _pessoa('Ana', <String>['violão', 'voz'], principal: 'violão'),
      ]);
      final evento = _evento(
        const <ParticipanteAgenda>[
          ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
          ParticipanteAgenda(nome: 'Bruno', papeis: <String>['violão']),
        ],
        <ExecucaoAgenda>[
          _musica('a'),
          // A mesma música de novo, com ela tocando.
          _musica('a', <String, List<String>>{
            'voz': <String>['ana'],
            'violão': <String>['Ana'],
          }),
          _musica('b', <String, List<String>>{
            'violão': <String>['Bruno'],
          }),
        ],
      );
      final lido = onde(vista, evento);
      expect(
        <bool>[lido.em(0), lido.em(1), lido.em(2)],
        <bool>[
          true,
          false,
          // Fora da escala desta, ela continua sendo quem canta no dia.
          true,
        ],
      );
      expect(lido.em(9), isFalse, reason: 'fora da lista vale o perfil');
    });

    test('evento sem função para mim usa a principal', () {
      guardarQuemSou('Ana', raiz: pasta.path);
      final evento = _evento(
        const <ParticipanteAgenda>[
          ParticipanteAgenda(nome: 'Ana', papeis: <String>[]),
        ],
        <ExecucaoAgenda>[_musica('a')],
      );
      ComunidadeVista com(String principal) => _vista(<Pessoa>[
        _pessoa('Ana', <String>['violão', 'voz'], principal: principal),
      ]);
      expect(onde(com('voz'), evento).em(0), isTrue);
      expect(onde(com('violão'), evento).em(0), isFalse);
    });

    test(
      'o ajuste do Palco se guarda; o que não se conhece é a função',
      () async {
        expect(
          (await carregarPreferenciasDoPalco(raiz: pasta.path)).ver,
          VerNoPalco.funcao,
        );
        await salvarPreferenciasDoPalco(
          const PreferenciasDoPalco(ver: VerNoPalco.letra),
          raiz: pasta.path,
        );
        expect(
          (await carregarPreferenciasDoPalco(raiz: pasta.path)).ver,
          VerNoPalco.letra,
        );
      },
    );
  });

  group('a tela', () {
    Future<void> abrir(
      WidgetTester tester, {
      OndeSoCanto onde = const OndeSoCanto(),
      VerNoPalco ver = VerNoPalco.funcao,
      SongDetail cifra = _cifra,
      EventoAgenda? evento,
      void Function(EventoAgenda?)? aoLer,
    }) async {
      final leitor = SongReaderPage(
        input: '',
        idsBiblioteca: const <String>['a', 'b'],
        diretorioBase: '/tmp/nada',
        carregarCifra: (_, id) async => id,
        ler: (_) async => cifra,
        transpor: (_, _) async => cifra,
        tons: () async => const <String>['C', 'D'],
        carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
        carregarPreferencias: () async => PreferenciasDoPalco(ver: ver),
        salvarPreferencias: (_) async {},
        lerContagemDeCue: () async => false,
        lerOndeSoCanto: (_, _, lido) async {
          aoLer?.call(lido);
          return onde;
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            CoreL10n.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CoreL10n.supportedLocales,
          home: evento == null
              ? leitor
              : EventoNoPalco(evento: evento, child: leitor),
        ),
      );
      await tester.pumpAndSettle();
    }

    final acorde = find.textContaining('G7', findRichText: true);
    const troca = Key('leitura-letra-ou-cifra');

    testWidgets('quem toca vê a cifra, e a barra não ganha nada', (
      tester,
    ) async {
      await abrir(tester);
      expect(acorde, findsOneWidget);
      expect(find.byKey(troca), findsNothing);
      // A troca existe para todos, na barra.
      await tester.tap(find.byKey(const Key('leitura-so-letra')));
      await tester.pumpAndSettle();
      expect(acorde, findsNothing);
      expect(find.text('Primeira linha'), findsOneWidget);
    });

    testWidgets('quem só canta vê a letra, e um toque traz os acordes', (
      tester,
    ) async {
      await abrir(tester, onde: const OndeSoCanto(noPerfil: true));
      expect(acorde, findsNothing);
      expect(find.text('Am7'), findsNothing);
      expect(find.text('Primeira linha'), findsOneWidget);
      expect(
        find.text('Intro'),
        findsOneWidget,
        reason: 'quem canta precisa saber que vem um trecho sem letra',
      );
      await tester.tap(find.byKey(troca));
      await tester.pumpAndSettle();
      expect(acorde, findsOneWidget);
      expect(find.text('Ver só a letra'), findsOneWidget);
    });

    testWidgets('a função muda com a música, e o evento chega ao leitor', (
      tester,
    ) async {
      final evento = _evento(const <ParticipanteAgenda>[], <ExecucaoAgenda>[
        _musica('a'),
        _musica('b'),
      ]);
      EventoAgenda? lido;
      await abrir(
        tester,
        onde: const OndeSoCanto(noEvento: <bool>[true, false]),
        evento: evento,
        aoLer: (e) => lido = e,
      );
      expect(lido, evento);
      expect(acorde, findsNothing);
      // Espiar os acordes e voltar não prende a letra na música em que ela toca.
      for (final esperado in <Matcher>[findsOneWidget, findsNothing]) {
        await tester.tap(find.byKey(troca));
        await tester.pumpAndSettle();
        expect(acorde, esperado);
      }
      await tester.tap(find.byKey(const Key('leitura-proxima')));
      await tester.pumpAndSettle();
      expect(acorde, findsOneWidget);
    });

    testWidgets('o ajuste vence a função', (tester) async {
      await abrir(
        tester,
        onde: const OndeSoCanto(noPerfil: true),
        ver: VerNoPalco.cifra,
      );
      expect(acorde, findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await abrir(tester, ver: VerNoPalco.letra);
      expect(acorde, findsNothing);
    });

    testWidgets('música sem letra nunca fica em branco', (tester) async {
      await abrir(
        tester,
        onde: const OndeSoCanto(noPerfil: true),
        cifra: _semLetra,
      );
      expect(find.textContaining('Am7', findRichText: true), findsOneWidget);
      expect(find.byKey(troca), findsNothing);
    });
  });
}
