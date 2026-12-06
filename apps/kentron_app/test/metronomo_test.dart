import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/metronomo.dart';

void main() {
  late DateTime agora;
  late List<int> cliques;
  late Metronomo metronomo;

  setUp(() {
    agora = DateTime(2026, 1, 1, 12);
    cliques = <int>[];
    metronomo = Metronomo(
      aoClique: () => cliques.add(agora.millisecond),
      relogio: () => agora,
    );
  });

  void passar(int ms) => agora = agora.add(Duration(milliseconds: ms));

  test('a 60 BPM clica uma vez por segundo', () {
    metronomo.sincronizar(Duration.zero, 60);
    passar(500);
    expect(metronomo.aoTick(60), isFalse);
    passar(500); // 1,0 s
    expect(metronomo.aoTick(60), isTrue);
    expect(cliques.length, 1);
    passar(200);
    expect(metronomo.aoTick(60), isFalse); // ainda não cruzou a próxima
    passar(800); // 2,0 s
    expect(metronomo.aoTick(60), isTrue);
    expect(cliques.length, 2);
  });

  test('o primeiro tique depois de sincronizar não clica', () {
    metronomo.sincronizar(const Duration(seconds: 10), 60);
    expect(metronomo.aoTick(60), isFalse);
    expect(cliques, isEmpty);
  });

  test('a velocidade muda o intervalo em tempo de relógio', () {
    metronomo.sincronizar(Duration.zero, 60);
    passar(1000);
    expect(metronomo.aoTick(60), isTrue); // batida 1
    metronomo.definirVelocidade(2.0);
    passar(250); // 0,5 s de mídia -> batida 1 ainda
    expect(metronomo.aoTick(60), isFalse);
    passar(250); // 2,0 s de mídia -> batida 2
    expect(metronomo.aoTick(60), isTrue);
  });

  test('parado, não clica', () {
    metronomo.sincronizar(Duration.zero, 60);
    metronomo.parar();
    passar(5000);
    expect(metronomo.aoTick(60), isFalse);
    expect(cliques, isEmpty);
  });
}
