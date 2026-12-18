//! O Estudo com o editor nativo de cifra (ADR-0057, fatia 2): o botão só existe
//! com obra salva; ao salvar, o Estudo relê o texto no parser e atualiza a cifra
//! sem reiniciar nem pausar o player (a rota do editor é empilhada).
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/resultado_da_cifra.dart';

class _MotorDuble implements PlayerEngine {
  final StreamController<Duration> _posicao =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _duracao =
      StreamController<Duration?>.broadcast();
  final StreamController<EstadoPlayer> _estado =
      StreamController<EstadoPlayer>.broadcast();
  final List<String> chamadas = <String>[];

  @override
  Future<void> abrir(String caminho) async => chamadas.add('abrir:$caminho');
  @override
  Future<void> tocar() async => chamadas.add('tocar');
  @override
  Future<void> pausar() async => chamadas.add('pausar');
  @override
  Future<void> buscar(Duration posicao) async => chamadas.add('buscar');
  @override
  Future<void> definirVelocidade(double fator) async => chamadas.add('vel');
  @override
  Future<void> definirVolume(double volume) async => chamadas.add('vol');
  @override
  Future<void> definirLoop(Duration? inicio, Duration? fim) async {}
  @override
  Future<bool> definirPresenca({
    required bool ativa,
    required double db,
  }) async => false;
  @override
  Stream<Duration> get posicao => _posicao.stream;
  @override
  Stream<Duration?> get duracao => _duracao.stream;
  @override
  Stream<EstadoPlayer> get estado => _estado.stream;
  @override
  Future<void> liberar() async {
    await _posicao.close();
    await _duracao.close();
    await _estado.close();
  }
}

SongDetail _cifra(String palavra) => SongDetail(
  title: 'Santo',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: palavra,
          chords: const <ChordMark>[ChordMark(position: 0, chord: 'C')],
        ),
      ],
    ),
  ],
  core: 'teste',
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-estudo-editor');
  });

  tearDown(() async {
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  testWidgets(
    'Editar cifra no Estudo atualiza a cifra sem reiniciar o player',
    (tester) async {
      late _MotorDuble motor;
      var aberturas = 0;
      final lidos = <String>[];
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: temp.path,
            titulo: 'Santo',
            mix: '/tmp/mix.wav',
            cifra: _cifra('Antigo'),
            obraId: 'santo',
            criarEngine: (_) {
              motor = _MotorDuble();
              return motor;
            },
            abrirEditor:
                (
                  context, {
                  required String id,
                  required String titulo,
                  String? textoInicial,
                  Future<ResultadoDaCifra> Function(String chordpro)? salvar,
                }) async {
                  aberturas++;
                  expect(id, 'santo');
                  expect(titulo, 'Santo');
                  return CifraEditada(
                    resultado: resultadoDaPrimeira(id),
                    texto: '{title: Santo}\n[C]Novo\n',
                  );
                },
            lerCifra: (texto) async {
              lidos.add(texto);
              return _cifra('Novo');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('estudo-editar-cifra')), findsOneWidget);
      expect(find.text('Antigo'), findsWidgets);
      expect(
        motor.chamadas.where((c) => c == 'abrir:/tmp/mix.wav'),
        hasLength(1),
      );

      await tester.tap(find.byKey(const Key('estudo-editar-cifra')));
      await tester.pumpAndSettle();

      expect(aberturas, 1);
      expect(lidos, <String>['{title: Santo}\n[C]Novo\n']);
      expect(find.text('Novo'), findsWidgets);
      expect(find.text('Antigo'), findsNothing);
      expect(find.text('Cifra salva na obra'), findsOneWidget);
      expect(
        motor.chamadas.where((c) => c == 'abrir:/tmp/mix.wav'),
        hasLength(1),
        reason: 'o player não é recriado',
      );
      expect(motor.chamadas, isNot(contains('pausar')));
    },
  );

  testWidgets('sem obra salva o Estudo não oferece Editar cifra', (
    tester,
  ) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: StudyPage(
          raiz: temp.path,
          titulo: 'Santo',
          mix: '/tmp/mix.wav',
          cifra: _cifra('Antigo'),
          criarEngine: (_) => _MotorDuble(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('estudo-editar-cifra')), findsNothing);
  });
}
