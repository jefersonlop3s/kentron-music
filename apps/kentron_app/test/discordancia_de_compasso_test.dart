//! A regra do aviso de discordância cartão × grade (só informa; não decide).
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/discordancia_de_compasso.dart';

CompassoResumo _cartao({
  int batidas = 4,
  String? nome = '4/4',
  List<String> alternativas = const <String>[],
}) => CompassoResumo(
  batidas: batidas,
  nomeSugerido: nome,
  compassoS: 2,
  inicioS: 0,
  confiavel: true,
  alternativas: alternativas,
  margem: 0,
  confianca: 0,
  margemDobra: 0,
);

GradeRitmicaResumo _grade(int batidasPorCompasso) => GradeRitmicaResumo(
  fonte: 'mix+percussao',
  bpmMediano: 100,
  periodoMinS: 0.5,
  periodoMaxS: 0.7,
  batidasPorCompasso: batidasPorCompasso,
  faseCompasso: 0,
  tatumDivisor: 2,
  confianca: 0.1,
  confiavel: true,
  batidas: 100,
  compassos: BigInt.from(25),
);

void main() {
  group('família do cartão', () {
    test('o nome sugerido decide, e a alternativa ternária basta', () {
      expect(familiaDoCartao(_cartao(nome: '4/4')), FamiliaDeCompasso.binario);
      expect(familiaDoCartao(_cartao(nome: '6/8')), FamiliaDeCompasso.ternario);
      expect(
        familiaDoCartao(
          _cartao(batidas: 0, nome: null, alternativas: <String>['3/4', '6/8']),
        ),
        FamiliaDeCompasso.ternario,
        reason: 'sem decisão, as alternativas ainda dizem a família',
      );
    });

    test('sem nome, as batidas decidem; sem nada, o cartão não diz', () {
      expect(
        familiaDoCartao(_cartao(batidas: 3, nome: null)),
        FamiliaDeCompasso.ternario,
      );
      expect(
        familiaDoCartao(_cartao(batidas: 2, nome: null)),
        FamiliaDeCompasso.binario,
      );
      expect(familiaDoCartao(_cartao(batidas: 0, nome: null)), isNull);
      expect(familiaDoCartao(_cartao(batidas: 7, nome: null)), isNull);
    });
  });

  group('família da grade', () {
    test('3 e 6 são ternário; 2 e 4, binário; o resto e a ausência, nada', () {
      expect(familiaDaGrade(_grade(3)), FamiliaDeCompasso.ternario);
      expect(familiaDaGrade(_grade(6)), FamiliaDeCompasso.ternario);
      expect(familiaDaGrade(_grade(2)), FamiliaDeCompasso.binario);
      expect(familiaDaGrade(_grade(4)), FamiliaDeCompasso.binario);
      expect(familiaDaGrade(_grade(5)), isNull);
      expect(familiaDaGrade(_grade(0)), isNull);
      expect(familiaDaGrade(null), isNull);
    });
  });

  group('discordância', () {
    test('avisa nos dois sentidos', () {
      expect(compassoDiscorda(_cartao(nome: '4/4'), _grade(3)), isTrue);
      expect(
        compassoDiscorda(_cartao(batidas: 3, nome: '3/4'), _grade(4)),
        isTrue,
      );
    });

    test('não avisa quando concordam', () {
      expect(compassoDiscorda(_cartao(nome: '4/4'), _grade(4)), isFalse);
      expect(
        compassoDiscorda(_cartao(batidas: 3, nome: '3/4'), _grade(6)),
        isFalse,
      );
    });

    test('não avisa quando uma das leituras não existe', () {
      expect(compassoDiscorda(_cartao(nome: '4/4'), null), isFalse);
      expect(
        compassoDiscorda(_cartao(batidas: 0, nome: null), _grade(3)),
        isFalse,
      );
      expect(compassoDiscorda(_cartao(nome: '4/4'), _grade(5)), isFalse);
    });
  });
}
