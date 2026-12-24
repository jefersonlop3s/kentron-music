//! Medição no **cofre do sistema** (Keychain/Keystore) do aparelho físico com o
//! tamanho real do estado de um coral/banda cheio (ADR-0063): estado do host de
//! 96 membros = 10.428 bytes e credencial de 96 membros = 7.300 bytes (nomes
//! máximos), mais um controle pequeno de 64 bytes.
//!
//!   flutter test integration_test/cofre_96_membros_plataforma_test.dart -d <aparelho>
//!
//! O teste grava e lê cada tamanho cinco vezes com `CofreDoSistema` (o mesmo
//! caminho do app), confere a ida e volta dos bytes e imprime os tempos em µs
//! (primeira operação = fria, e a distribuição das demais). Não toca nos dados
//! do app: usa uma chave `teste-96-*` temporária e a apaga no fim.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';

const int _estadoDe96MembrosBytes = 10428;
const int _credencialDe96MembrosBytes = 7300;
const int _controleBytes = 64;
const int _rodadas = 5;

String _us(double micros) => micros.toStringAsFixed(1);

Future<void> _medir(
  CofreDoSistema cofre,
  String chave,
  String nome,
  int tamanho,
) async {
  final valor = Uint8List.fromList(
    List<int>.generate(tamanho, (i) => (i * 37 + 11) & 0xff),
  );
  final gravacoes = <double>[];
  final leituras = <double>[];
  for (var i = 0; i < _rodadas; i++) {
    final sw = Stopwatch()..start();
    await cofre.gravar(chave, valor);
    sw.stop();
    gravacoes.add(sw.elapsedMicroseconds.toDouble());

    final swLeitura = Stopwatch()..start();
    final lido = await cofre.ler(chave);
    swLeitura.stop();
    leituras.add(swLeitura.elapsedMicroseconds.toDouble());
    expect(lido, equals(valor), reason: '$nome rodada $i byte a byte');
    expect(lido!.length, tamanho, reason: '$nome rodada $i tamanho');
  }
  final gravacoesOrdenadas = <double>[...gravacoes]..sort();
  final leiturasOrdenadas = <double>[...leituras]..sort();
  // ignore: avoid_print
  print(
    'COFRE_96 $nome bytes=$tamanho '
    'gravar_us=${gravacoes.map(_us).join(",")} '
    'gravar_mediana_us=${_us(gravacoesOrdenadas[_rodadas ~/ 2])} '
    'gravar_max_us=${_us(gravacoesOrdenadas.last)} '
    'ler_us=${leituras.map(_us).join(",")} '
    'ler_mediana_us=${_us(leiturasOrdenadas[_rodadas ~/ 2])} '
    'ler_max_us=${_us(leiturasOrdenadas.last)}',
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cofre nativo grava e lê estado e credencial de 96 membros', (
    tester,
  ) async {
    final cofre = CofreDoSistema();
    final sufixo = DateTime.now().microsecondsSinceEpoch.toString();
    final chaves = <String>[
      for (final nome in <String>['estado', 'credencial', 'controle'])
        'teste-96-$nome-$sufixo',
    ];
    addTearDown(() async {
      for (final chave in chaves) {
        await cofre.apagar(chave);
      }
    });

    for (final chave in chaves) {
      expect(
        await cofre.ler(chave),
        isNull,
        reason: 'chave nova começa vazia: $chave',
      );
    }

    await _medir(cofre, chaves[0], 'estado_host_96', _estadoDe96MembrosBytes);
    await _medir(
      cofre,
      chaves[1],
      'credencial_96',
      _credencialDe96MembrosBytes,
    );
    await _medir(cofre, chaves[2], 'controle_64', _controleBytes);

    // Outra instância do cofre do sistema lê o mesmo estado gravado.
    final outra = CofreDoSistema();
    final estado = Uint8List.fromList(
      List<int>.generate(_estadoDe96MembrosBytes, (i) => (i * 37 + 11) & 0xff),
    );
    expect(await outra.ler(chaves[0]), equals(estado));

    // ignore: avoid_print
    print('COFRE_96_OK');
  });
}
