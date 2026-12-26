import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/licencas.dart';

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

  test('registrar duas vezes não duplica a licença', () async {
    registrarLicencasDoApp();
    var quantidade = 0;
    await for (final licenca in LicenseRegistry.licenses) {
      if (licenca.packages.contains('IBM Plex Sans')) quantidade++;
    }
    expect(quantidade, 1);
  });
}
