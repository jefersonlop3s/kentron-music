/// O leitor do QR do convite (ADR-0037, fatia E).
///
/// A câmera fica atrás de uma função ([LeitorDeQr]) para a tela da banda poder
/// ser testada sem câmera: o teste injeta um leitor que devolve um texto. O que
/// a câmera devolve é **só texto**; quem decide se vale como convite é a ponte
/// (`lerConvite`), nunca esta tela.
///
/// Só Android, iOS e macOS têm câmera pelo `mobile_scanner`. No Windows e no
/// Linux [leitorDeQrDisponivel] é `false` e o músico cola o texto do convite.
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/entrar_na_banda.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Abre a câmera e devolve o texto do primeiro QR lido, ou `null` se o usuário
/// voltou sem ler.
typedef LeitorDeQr = Future<String?> Function(BuildContext context);

/// Esta plataforma lê QR com a câmera.
bool get leitorDeQrDisponivel =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

/// O leitor de verdade: uma tela cheia com a câmera.
Future<String?> lerQrComACamera(BuildContext context) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(builder: (_) => const _TelaDaCamera()),
  );
}

class _TelaDaCamera extends StatefulWidget {
  const _TelaDaCamera();

  @override
  State<_TelaDaCamera> createState() => _TelaDaCameraState();
}

class _TelaDaCameraState extends State<_TelaDaCamera> {
  final MobileScannerController _controle = MobileScannerController(
    formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _lido = false;

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  void _aoLer(BarcodeCapture captura) {
    if (_lido) return;
    for (final codigo in captura.barcodes) {
      final texto = codigo.rawValue;
      if (texto != null && texto.isNotEmpty) {
        _lido = true;
        Navigator.of(context).pop(texto);
        return;
      }
    }
  }

  Future<void> _colar() async {
    final texto = await colarConvite(context);
    if (texto == null || _lido || !mounted) return;
    _lido = true;
    Navigator.of(context).pop(texto);
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.bandaLerQrTitulo)),
      body: Column(
        children: <Widget>[
          Expanded(
            child: MobileScanner(
              controller: _controle,
              onDetect: _aoLer,
              errorBuilder: (context, erro) {
                final negada =
                    erro.errorCode == MobileScannerErrorCode.permissionDenied;
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      negada
                          ? l10n.bandaLerQrPermissao
                          : l10n.bandaLerQrSemCamera,
                      textAlign: TextAlign.center,
                      style: KentronType.bodyMd,
                    ),
                  ),
                );
              },
            ),
          ),
          KentronRodape(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(l10n.bandaSemCamera, style: KentronType.bodyMd),
                ),
                OutlinedButton.icon(
                  key: const Key('camera-colar-convite'),
                  onPressed: _colar,
                  icon: const Icon(Icons.content_paste),
                  label: Text(l10n.bandaColarConvite),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
