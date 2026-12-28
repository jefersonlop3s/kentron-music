import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/licencas.dart';
import 'package:kentron_app/src/stage/rastreador_de_batidas.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('OFL das fontes vai no bundle e é registrada no LicenseRegistry', () async {
    registrarLicencasDoApp();
    var achou = false;
    await for (final licenca in LicenseRegistry.licenses) {
      if (licenca.packages.contains('IBM Plex Sans') &&
          licenca.packages.contains('JetBrains Mono')) {
        achou = true;
        final texto = licenca.paragraphs.map((p) => p.text).join('\n');
        expect(texto, contains('SIL Open Font License'));
        expect(texto, contains('IBM Corp.'));
        expect(texto, contains('JetBrains Mono'));
      }
    }
    expect(achou, isTrue, reason: 'a licença OFL precisa estar registrada');
  });

  test('o rastreador de batidas vai no bundle com a licença MIT', () async {
    final peso = await rootBundle.load(caminhoDoRastreadorDeBatidas);
    expect(peso.lengthInBytes, greaterThan(9 * 1000 * 1000));
    registrarLicencasDoApp();
    var texto = '';
    await for (final licenca in LicenseRegistry.licenses) {
      if (licenca.packages.contains(rastreadorComMit)) {
        texto = licenca.paragraphs.map((p) => p.text).join('\n');
      }
    }
    expect(texto, contains('MIT License'));
    expect(texto, contains('JKU Linz'));
  });

  test('quem desenha a partitura vai com a licença Apache-2.0 e o aviso', () async {
    registrarLicencasDoApp();
    var texto = '';
    await for (final licenca in LicenseRegistry.licenses) {
      if (licenca.packages.contains(desenhoDaPartitura)) {
        texto = licenca.paragraphs.map((p) => p.text).join('\n');
      }
    }
    expect(texto, contains('Apache License'));
    expect(texto, contains('Spencer Churchill'));
  });

  test('registrar duas vezes não duplica a licença', () async {
    registrarLicencasDoApp();
    var quantidade = 0;
    await for (final licenca in LicenseRegistry.licenses) {
      if (licenca.packages.contains('IBM Plex Sans')) quantidade++;
    }
    expect(quantidade, 1);
  });
}
