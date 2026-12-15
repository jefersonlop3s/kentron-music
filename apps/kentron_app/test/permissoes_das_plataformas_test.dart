//! As permissões que a banda por QR exige em cada plataforma (ADR-0037, F5.4 e
//! F5.15). Nenhum teste de Dart pega a falta delas: o build verde e o
//! `DebugProfile` do macOS (sem sandbox) funcionam sem nenhuma, e é o **Release**
//! sandboxed, o iOS sem a descrição de uso e o Android sem a câmera que falham
//! na mão do músico. Por isso este teste lê os arquivos de plataforma.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _ler(String caminho) {
  final arquivo = File(caminho);
  expect(arquivo.existsSync(), isTrue, reason: '$caminho existe');
  return arquivo.readAsStringSync();
}

/// O valor que segue a `<key>` num plist: `true`, `false` ou o texto de um
/// `<string>`; `null` se a chave não existe.
String? _valorDoPlist(String xml, String chave) {
  final achado = RegExp(
    '<key>${RegExp.escape(chave)}</key>\\s*(<true/>|<false/>|<string>([^<]*)</string>)',
  ).firstMatch(xml);
  if (achado == null) return null;
  final bruto = achado.group(1)!;
  if (bruto == '<true/>') return 'true';
  if (bruto == '<false/>') return 'false';
  return achado.group(2);
}

void main() {
  group('iOS', () {
    late final String plist;
    setUpAll(() => plist = _ler('ios/Runner/Info.plist'));

    test('diz por que usa a câmera (o QR da banda)', () {
      final texto = _valorDoPlist(plist, 'NSCameraUsageDescription');
      expect(
        texto,
        isNotNull,
        reason: 'sem isto o app fecha ao abrir a câmera',
      );
      expect(texto!.trim(), isNotEmpty);
    });

    test('diz por que usa a rede local (pareamento e sessão da banda)', () {
      final texto = _valorDoPlist(plist, 'NSLocalNetworkUsageDescription');
      expect(
        texto,
        isNotNull,
        reason: 'sem isto o aviso de rede local não sai',
      );
      expect(texto!.trim(), isNotEmpty);
    });
  });

  group('macOS', () {
    test('o Info.plist diz por que usa a câmera', () {
      final texto = _valorDoPlist(
        _ler('macos/Runner/Info.plist'),
        'NSCameraUsageDescription',
      );
      expect(texto, isNotNull);
      expect(texto!.trim(), isNotEmpty);
    });

    for (final perfil in <String>['Release', 'DebugProfile']) {
      test('$perfil fala com a rede nos dois sentidos e usa a câmera', () {
        final xml = _ler('macos/Runner/$perfil.entitlements');
        for (final chave in <String>[
          'com.apple.security.network.client',
          'com.apple.security.network.server',
          'com.apple.security.device.camera',
        ]) {
          expect(_valorDoPlist(xml, chave), 'true', reason: '$perfil: $chave');
        }
      });
    }

    test('o Release continua sandboxed (a rede é declarada, não liberada)', () {
      final xml = _ler('macos/Runner/Release.entitlements');
      expect(
        _valorDoPlist(xml, 'com.apple.security.app-sandbox'),
        'true',
        reason: 'abrir o sandbox para "resolver" a rede seria o atalho errado',
      );
    });

    test('o Release não pede o grupo de chaveiro (o cofre usa o legado)', () {
      expect(
        _ler('macos/Runner/Release.entitlements'),
        isNot(contains('keychain-access-groups')),
        reason:
            'o grupo exige perfil de provisionamento; o CofreDoSistema usa o '
            'chaveiro legado justamente para não exigir',
      );
    });
  });

  group('Android', () {
    late final String manifesto;
    setUpAll(
      () => manifesto = _ler('android/app/src/main/AndroidManifest.xml'),
    );

    test('declara a internet e a câmera', () {
      expect(
        manifesto,
        contains(
          '<uses-permission android:name="android.permission.INTERNET"/>',
        ),
      );
      expect(
        manifesto,
        contains('<uses-permission android:name="android.permission.CAMERA"/>'),
      );
    });

    test('o backup do sistema não leva o cofre da banda (A-5)', () {
      expect(
        manifesto,
        contains('android:fullBackupContent="@xml/regras_de_backup_da_banda"'),
      );
      expect(
        manifesto,
        contains(
          'android:dataExtractionRules="@xml/regras_de_extracao_da_banda"',
        ),
      );
      const arquivos = <String>[
        'FlutterSecureStorage.xml',
        'FlutterSecureKeyStorage.xml',
        'FlutterSecureStorageConfiguration.xml',
      ];
      final antigo = _ler(
        'android/app/src/main/res/xml/regras_de_backup_da_banda.xml',
      );
      final novo = _ler(
        'android/app/src/main/res/xml/regras_de_extracao_da_banda.xml',
      );
      for (final a in arquivos) {
        final regra = '<exclude domain="sharedpref" path="$a"/>';
        expect(antigo, contains(regra), reason: '$a fora do backup antigo');
        expect(
          RegExp(RegExp.escape(regra)).allMatches(novo).length,
          2,
          reason:
              '$a fora do backup em nuvem e da transferência entre aparelhos',
        );
      }
    });

    test('a câmera é opcional: sem ela o músico cola o texto do convite', () {
      expect(
        manifesto,
        contains(
          '<uses-feature android:name="android.hardware.camera" '
          'android:required="false"/>',
        ),
      );
    });
  });
}
