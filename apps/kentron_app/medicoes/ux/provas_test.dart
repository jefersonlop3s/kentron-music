//! Defeitos que a auditoria provou executando o app, e não lendo o código. Cada
//! linha de `provas.csv` diz se o defeito ainda acontece; quando a entrega do
//! E-016 fechar, ela vira “não”. Como rodar: `medidor.dart`.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/cifra_renderizada.dart';
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';

import 'exemplos.dart';
import 'medidor.dart';

void _anotar(String achado, {required bool acontece, required String visto}) =>
    registrar(achado, <Object>[if (acontece) 'sim' else 'não', visto]);

/// O que a análise ouviu: G e D/F#, dois segundos e meio cada.
class _Analise extends Fake implements ResumoAnalise {
  @override
  double get bpm => 96;
  @override
  List<TrechoAcorde> get acordes => <TrechoAcorde>[
    for (final (i, nome) in <String>['G', 'D/F#'].indexed)
      TrechoAcorde(
        inicioS: i * 2.5,
        fimS: (i + 1) * 2.5,
        acorde: nome,
        acordeAvancado: nome,
        extensoes: const <ExtensaoResumo>[],
        micro: false,
        confianca: 0.8,
        origemTerca: 'croma',
      ),
  ];
}

/// O que o Android faz no botão Voltar.
Future<void> _voltarDoAndroid(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      const MethodCall('popRoute'),
    ),
    (_) {},
  );
  await assentar(tester);
}

void main() {
  preparar('provas', colunas: const <String>['achado', 'acontece', 'visto']);

  cena('EDE-1: voltar descarta o evento digitado', (tester) async {
    await montar(tester, AgendaPage(diretorioBase: acervo), tamanho: redmi);
    await tocar(tester, find.byType(FloatingActionButton));
    await tester.enterText(find.byType(TextField).first, 'Ensaio de sábado');
    await tester.pump();
    await _voltarDoAndroid(tester);
    final saiu = find.byType(AgendaEditorPage).evaluate().isEmpty;
    final perguntou = find.byType(AlertDialog).evaluate().isNotEmpty;
    _anotar(
      'EDE-1',
      acontece: saiu && !perguntou,
      visto: saiu ? 'editor fechado sem pergunta' : 'editor aberto',
    );
  });

  cena('NAV-2: o Voltar do sistema não tem para onde ir', (tester) async {
    await montar(tester, const LibraryPage(), tamanho: redmi);
    await tocar(tester, find.byType(DrawerButton));
    await tocar(tester, find.text('Agenda'));
    await _voltarDoAndroid(tester);
    final inicio = find.byType(HomePage).evaluate().isNotEmpty;
    _anotar(
      'NAV-2',
      acontece: !inicio,
      visto: inicio ? 'passa pelo Início' : 'fecha o app',
    );
  });

  cena('ENS-1: o ensaio perde capotraste e BPM do evento', (tester) async {
    late List<EventoAgenda> eventos;
    await tester.runAsync(
      () async => eventos = await listarAgenda(baseDir: acervo),
    );
    var recebeu = '';
    await montar(
      tester,
      EnsaioPage(
        diretorioBase: acervo,
        abrirSetlist: (ids, _, _, {capos, bpms, compassos}) {
          recebeu = 'capo ${capos?.first} e BPM ${bpms?.first}';
          return const Scaffold();
        },
      ),
      tamanho: redmi,
    );
    final ensaiar = find
        .byIcon(Icons.play_circle_outline)
        .at(eventos.indexWhere((e) => e.id == culto));
    await tester.ensureVisible(ensaiar);
    await tocar(tester, ensaiar);
    _anotar('ENS-1', acontece: recebeu != 'capo 2 e BPM 92', visto: recebeu);
  });

  cena('COL-1: acorde em cima da letra vira letra', (tester) async {
    late SongDetail lida;
    await tester.runAsync(() async {
      lida = await readSong(
        input:
            'Rua da Estação\n\n'
            'G                         D/F#\n'
            'Eu deixei a janela aberta pra ouvir o trem passar\n'
            'Em                       C\n'
            'Cada vagão leva um pedaço do que eu não soube falar\n',
      );
    });
    final acordes = lida.sections
        .expand((s) => s.lines)
        .fold<int>(0, (n, l) => n + l.chords.length);
    _anotar('COL-1', acontece: acordes < 4, visto: '$acordes de 4 acordes');
  });

  // Os dois a seguir são de 2026-12-25, fora dos 144 achados (PENDING, E-016).
  cena('ESTUDO-CIFRA: os acordes que passam não seguem a cifra salva', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final antes = await carregarDaBiblioteca(baseDir: acervo, id: rua);
      await salvarCifraTexto(
        baseDir: acervo,
        id: rua,
        chordpro: antes.replaceFirst('[G]Eu deixei', '[Em7]Eu deixei'),
      );
    });
    // Sem som: o player do aparelho responde vazio.
    final canais = tester.binding.defaultBinaryMessenger;
    canais.allMessagesHandler = (canal, responder, mensagem) =>
        canal.startsWith('com.ryanheise')
        ? Future<ByteData?>.value(
            const StandardMethodCodec().encodeSuccessEnvelope(
              const <Object?, Object?>{},
            ),
          )
        : responder?.call(mensagem);
    addTearDown(() => canais.allMessagesHandler = null);
    await montar(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => abrirEstudoDaObra(
            context,
            id: rua,
            titulo: 'Rua da Estação',
            lerGravacao: (_) async => const GravacaoDaVersao(
              caminho: 'silencio.wav',
              hash: 'exemplo',
              existe: true,
            ),
            lerAnalise: (_) async => _Analise(),
          ),
          child: const Text('Abrir o Estudo'),
        ),
      ),
      tamanho: redmi,
    );
    await tocar(tester, find.text('Abrir o Estudo'));
    final salva = tester
        .widget<CifraRenderizada>(find.byType(CifraRenderizada))
        .cifra;
    final faixa = find.ancestor(
      of: find.text('Agora'),
      matching: find.byType(Row),
    );
    final agora = tester
        .widgetList<Text>(
          find.descendant(of: faixa.first, matching: find.byType(Text)),
        )
        .elementAt(1)
        .data;
    final escrito = salva.sections.first.lines.first.chords.first.chord;
    _anotar(
      'ESTUDO-CIFRA',
      acontece: agora != escrito,
      visto: 'cifra salva $escrito e acorde que passa $agora',
    );
  });

  cena('BACKUP-PESSOAS: pessoas não voltam do backup', (tester) async {
    late int voltaram;
    await tester.runAsync(() async {
      await salvarPessoa(
        baseDir: acervo,
        nome: 'Ana',
        telefones: const <String>[],
        emails: const <String>[],
        funcoes: const <String>['Voz'],
        principal: 'Voz',
        lider: true,
        administrador: true,
      );
      final itens = await backupSelecionar(baseDir: acervo);
      await backupCriar(
        baseDir: acervo,
        destino: '$raiz/tudo.zip',
        marcados: <String>[for (final i in itens) i.caminho],
      );
      await backupAplicar(
        baseDir: vazio,
        arquivo: '$raiz/tudo.zip',
        substituir: const <String>[],
      );
      voltaram = (await listarComunidade(baseDir: vazio)).pessoas.length;
    });
    _anotar(
      'BACKUP-PESSOAS',
      acontece: voltaram == 0,
      visto: '$voltaram de 1 pessoa',
    );
  });
}
