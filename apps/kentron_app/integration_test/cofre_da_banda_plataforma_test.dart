//! O **cofre do sistema** (ADR-0037, fatia E) numa plataforma de verdade:
//! Android Keystore no aparelho físico e Keychain no simulador iOS. O teste
//! hermético (`cofre_da_banda_test.dart`) usa `FlutterSecureStorage` falso; este
//! abre o cofre nativo, grava bytes, lê de outra instância, sobrescreve e apaga.
//!
//!   flutter test integration_test/cofre_da_banda_plataforma_test.dart -d <device>
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cofre nativo grava, lê, sobrescreve e apaga bytes', (
    tester,
  ) async {
    final chave =
        'teste-plataforma-${DateTime.now().microsecondsSinceEpoch.toString()}';
    final valor = Uint8List.fromList(
      List<int>.generate(64, (i) => (i * 7 + 3) % 256),
    );
    final cofre = CofreDoSistema();
    addTearDown(() async {
      await cofre.apagar(chave);
    });

    expect(await cofre.ler(chave), isNull, reason: 'chave nova começa vazia');

    await cofre.gravar(chave, valor);
    expect(await cofre.ler(chave), equals(valor));

    // Outra instância (outro repositório de segredos) lê o mesmo valor do
    // Keystore/Keychain: o cofre é do sistema, não da memória do Dart.
    final outra = CofreDoSistema();
    expect(await outra.ler(chave), equals(valor));

    final novo = Uint8List.fromList(<int>[1, 2, 3, 4, 5]);
    await outra.gravar(chave, novo);
    expect(await cofre.ler(chave), equals(novo));

    await cofre.apagar(chave);
    expect(await cofre.ler(chave), isNull);
  });
}
